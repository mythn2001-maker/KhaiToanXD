import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/backup.dart';
import 'package:xaydung_calc/config.dart';
import 'package:xaydung_calc/excel_export.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/receipt.dart';
import 'package:xaydung_calc/settings_store.dart';
import 'package:xaydung_calc/store.dart';

Future<void> withDir(Future<void> Function(Directory d) body) async {
  final d = Directory.systemTemp.createTempSync('kt_v27_');
  try {
    await body(d);
  } finally {
    d.deleteSync(recursive: true);
  }
}

void main() {
  test('parseBackupMap đọc đủ và từ chối file lạ', () {
    final pr = Project(id: 'p1', name: 'Nhà A');
    final b = parseBackupMap({
      'app': 'khaitoanxd',
      'projects': [pr.toJson()],
      'workers': [
        {'n': 'A. Tuấn', 'j': 'Sáng lắp', 't': '0976'}
      ],
    });
    expect(b.projects.length, 1);
    expect(b.projects.first.name, 'Nhà A');
    expect(b.workers.length, 1);
    expect(() => parseBackupMap({'app': 'khac', 'projects': []}),
        throwsA(isA<String>()));
    expect(() => parseBackupMap({'app': 'khaitoanxd'}), throwsA(isA<String>()));
  });

  test('sao lưu .zip ghi ra file rồi đọc lại đủ dữ liệu và ảnh',
      () => withDir((d) async {
            final photo = File('${d.path}/log_1.jpg')
              ..writeAsBytesSync([1, 2, 3, 4, 5]);
            final pr = Project(id: 'p1', name: 'Nhà A');
            final zip = '${d.path}/out.zip';
            await writeBackupZip(zip, {
              'app': 'khaitoanxd',
              'format': 2,
              'workers': [
                {'n': 'A', 'j': '', 't': '1'}
              ],
              'company': Company().toJson(),
              'config': Config().toJson(),
              'projects': [pr.toJson()],
            }, {
              'log_1.jpg': photo
            });
            final b = parseBackupBytes(Uint8List.fromList(File(zip).readAsBytesSync()));
            expect(b.projects.single.id, 'p1');
            expect(b.workers.length, 1);
            expect(b.photos['log_1.jpg'], [1, 2, 3, 4, 5]);
            expect(File('$zip.data.tmp').existsSync(), false);
          }));

  test('cấu hình ghi ra file và đọc lại, lỗi thì dùng .bak',
      () => withDir((d) async {
            final st = Store(Directory('${d.path}/data'));
            final a = Config();
            a.packs['Nhân công'] = 2100000;
            a.coef['Gara'] = 0.8;
            await st.writeAtomic('config.json', jsonEncode(a.toJson()));
            await st.writeAtomic('config.json', jsonEncode(a.toJson())); // tạo .bak
            final b = Config();
            expect(await readConfigInto(st, b), true);
            expect(b.packs['Nhân công'], 2100000);
            expect(b.coef['Gara'], 0.8);
            await st.file('config.json').writeAsString('{hỏng');
            final c = Config();
            expect(await readConfigInto(st, c), true);
            expect(c.packs['Nhân công'], 2100000);
            expect(await readConfigInto(Store(Directory('${d.path}/trong')), Config()),
                false);
          }));

  test('danh bạ thợ ghi ra file, lọc mục lỗi, lỗi thì dùng .bak',
      () => withDir((d) async {
            final st = Store(Directory('${d.path}/data'));
            expect(await readWorkers(st), isNull);
            await saveWorkers(st, [
              {'n': 'A', 'j': 'xây', 't': '1'},
              {'j': 'thiếu tên'},
            ]);
            await saveWorkers(st, [
              {'n': 'A', 'j': 'xây', 't': '1'},
            ]);
            expect((await readWorkers(st))!.length, 1);
            await st.file('workers.json').writeAsString('khong phai json');
            expect((await readWorkers(st))!.length, 1);
          }));

  test('bản tự lưu kèm cấu hình và danh bạ, xoá bản cũ thì xoá cả file kèm',
      () => withDir((d) async {
            final st = Store(Directory('${d.path}/data'));
            await st.writeAtomic('projects.json',
                jsonEncode([Project(id: '1', name: 'A').toJson()]));
            await st.writeAtomic('config.json', '{"packs":{}}');
            await st.writeAtomic('workers.json', '[]');
            await st.snapshot('tu-dong', DateTime(2026, 12, 18, 8), keep: 1);
            var list = await st.listSnapshots();
            expect(list.length, 1);
            final p1 = list.first.path;
            expect(st.file(Store.sidecarPath(p1, 'config')).existsSync(), true);
            expect(st.file(Store.sidecarPath(p1, 'workers')).existsSync(), true);
            await st.snapshot('tu-dong', DateTime(2026, 12, 19, 8), keep: 1);
            list = await st.listSnapshots();
            expect(list.length, 1);
            expect(st.file(p1).existsSync(), false);
            expect(st.file(Store.sidecarPath(p1, 'config')).existsSync(), false);
          }));

  test('Excel có công thức tổng và sheet tiến độ', () {
    final pr = Project(id: 'p1', name: 'Nhà A')
      ..receipts = [Expense('Ký hợp đồng', 1000000, 0)]
      ..expenses = [Expense('Cát', 300000, 0, 'Vật tư')]
      ..stages = [Stage('Móng', 50), Stage('Thân', 100)];
    final s = excelSheets(pr);
    expect(s.keys, containsAll(['Tong hop', 'Dien tich', 'Tien do', 'Thu chi', 'Vat tu']));
    final tc = s['Thu chi']!;
    final tong = tc.last;
    expect(tong.first, 'Tổng');
    expect((tong[2] as Fx).f, 'SUM(C2:C3)');
    expect((tong[2] as Fx).v, 1000000);
    expect((tong[3] as Fx).v, 300000);
    final td = s['Tien do']!;
    expect((td.last[2] as Fx).v, 75);
    // mọi dòng của mỗi sheet không rộng hơn dòng tiêu đề
    for (final rows in s.values) {
      for (final r in rows) {
        expect(r.length <= rows.first.length, true);
      }
    }
  });

  test('parseReceipt: số tiền, ngày, nội dung, thu/chi', () {
    final a = parseReceipt(
        'Chuyển khoản thành công\nSố tiền\n1.500.000 VND\n17/12/2026 09:30\nNội dung: Cat lap');
    expect(a.amount, 1500000);
    expect(a.date, DateTime(2026, 12, 17));
    expect(a.note, 'Cat lap');
    expect(a.income, false);
    final b = parseReceipt('Bạn đã nhận được\n+2.000.000 VND');
    expect(b.amount, 2000000);
    expect(b.income, true);
    final c = parseReceipt('Số tiền 100.000đ\n45/13/2026');
    expect(c.amount, 100000);
    expect(c.date, isNull);
  });
}
