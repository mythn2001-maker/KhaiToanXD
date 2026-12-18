import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/store.dart';
import 'package:xaydung_calc/version.dart';

Future<void> withStore(Future<void> Function(Store st) body) async {
  final d = Directory.systemTemp.createTempSync('kt_store_');
  try {
    await body(Store(d));
  } finally {
    d.deleteSync(recursive: true);
  }
}

String proj(String id, String name) =>
    jsonEncode(Project(id: id, name: name).toJson());

String list(List<String> items) => '[${items.join(',')}]';

void main() {
  group('cập nhật phiên bản', () {
    test('đổi phiên bản thì lưu một bản, cùng phiên bản thì thôi',
        () => withStore((st) async {
              await st.writeAtomic('projects.json', list([proj('1', 'A')]));
              final now = DateTime(2026, 12, 17, 8);
              expect(await snapshotOnUpdate(st, null, '2.1.0', now), true);
              expect(await snapshotOnUpdate(st, '2.1.0', '2.1.0', now), false);
              final s = await st.listSnapshots();
              expect(s.length, 1);
              expect(s.first.kindKey, 'truoc-cap-nhat');
            }));
    test('version.dart khớp pubspec.yaml', () {
      final v = RegExp(r'^version: ([\d.]+)', multiLine: true)
          .firstMatch(File('pubspec.yaml').readAsStringSync())!
          .group(1);
      expect(appVersion, v);
    });
  });

  group('ghi nguyên tử', () {
    test('tạo file và không để lại file tạm', () => withStore((st) async {
          await st.writeAtomic('a.json', '1');
          expect(await st.read('a.json'), '1');
          expect(await st.exists('a.json.tmp'), false);
        }));
    test('lần ghi thứ hai chép bản cũ sang .bak', () => withStore((st) async {
          await st.writeAtomic('a.json', 'cu');
          await st.writeAtomic('a.json', 'moi');
          expect(await st.read('a.json'), 'moi');
          expect(await st.read('a.json.bak'), 'cu');
        }));
    test('đọc file không tồn tại', () => withStore((st) async {
          expect(await st.read('khong-co.json'), null);
        }));
  });

  group('nạp công trình', () {
    test('chưa có dữ liệu', () => withStore((st) async {
          expect(await loadProjects(st), null);
        }));
    test('file chính tốt', () => withStore((st) async {
          await st.writeAtomic('projects.json', list([proj('1', 'A'), proj('2', 'B')]));
          final r = (await loadProjects(st))!;
          expect(r.projects.length, 2);
          expect(r.skipped, 0);
          expect(r.fromBackup, false);
        }));
    test('file chính hỏng thì dùng .bak', () => withStore((st) async {
          await st.writeAtomic('projects.json', list([proj('1', 'A')]));
          await st.writeAtomic('projects.json', list([proj('1', 'A'), proj('2', 'B')]));
          await st.file('projects.json').writeAsString('{hong');
          final r = (await loadProjects(st))!;
          expect(r.fromBackup, true);
          expect(r.projects.length, 1);
          expect(r.corruptRaw, '{hong');
        }));
    test('bỏ qua phần tử lỗi, giữ bản thô', () => withStore((st) async {
          final raw = list([proj('1', 'A'), '"rac"', proj('2', 'B')]);
          await st.writeAtomic('projects.json', raw);
          final r = (await loadProjects(st))!;
          expect(r.projects.length, 2);
          expect(r.skipped, 1);
          expect(r.corruptRaw, raw);
        }));
    test('chỉ còn .bak', () => withStore((st) async {
          await st.file('projects.json.bak').create(recursive: true);
          await st.file('projects.json.bak').writeAsString(list([proj('1', 'A')]));
          final r = (await loadProjects(st))!;
          expect(r.fromBackup, true);
          expect(r.projects.length, 1);
        }));
    test('danh sách không phải JSON mảng', () {
      final r = parseProjects('{"a":1}');
      expect(r.skipped, -1);
      expect(r.projects.length, 0);
    });
  });

  group('snapshot', () {
    test('giữ 7 bản tự động mới nhất', () => withStore((st) async {
          await st.writeAtomic('projects.json', list([proj('1', 'A')]));
          final t0 = DateTime(2026, 12, 1, 8);
          for (var i = 0; i < 9; i++) {
            await st.snapshot('tu-dong', t0.add(Duration(days: i)));
          }
          final l = await st.listSnapshots();
          expect(l.length, 7);
          expect(l.first.time, DateTime(2026, 12, 9, 8));
          expect(l.last.time, DateTime(2026, 12, 3, 8));
        }));
    test('mỗi loại được cắt riêng', () => withStore((st) async {
          await st.writeAtomic('projects.json', list([proj('1', 'A')]));
          final t0 = DateTime(2026, 12, 1, 8);
          for (var i = 0; i < 5; i++) {
            await st.snapshot('truoc-khoi-phuc', t0.add(Duration(hours: i)), keep: 3);
          }
          await st.snapshot('tu-dong', t0);
          final l = await st.listSnapshots();
          expect(l.where((s) => s.kindKey == 'truoc-khoi-phuc').length, 3);
          expect(l.where((s) => s.kindKey == 'tu-dong').length, 1);
        }));
    test('không có dữ liệu thì không tạo bản lưu', () => withStore((st) async {
          await st.snapshot('tu-dong', DateTime(2026, 12, 1));
          expect((await st.listSnapshots()).length, 0);
        }));
    test('đến hạn tự lưu', () => withStore((st) async {
          await st.writeAtomic('projects.json', list([proj('1', 'A')]));
          final t = DateTime(2026, 12, 1, 8);
          expect(await st.snapshotDue(t), true);
          await st.snapshot('tu-dong', t);
          expect(await st.snapshotDue(t.add(const Duration(hours: 3))), false);
          expect(await st.snapshotDue(t.add(const Duration(hours: 21))), true);
        }));
    test('bỏ qua file lạ trong thư mục', () => withStore((st) async {
          await st.writeAtomic('projects.json', list([proj('1', 'A')]));
          await st.snapshot('tu-dong', DateTime(2026, 12, 1, 8));
          await File('${st.dir.path}/snapshots/rac.txt').writeAsString('x');
          expect((await st.listSnapshots()).length, 1);
        }));
    test('đọc lại được nội dung bản lưu', () => withStore((st) async {
          await st.writeAtomic('projects.json', list([proj('1', 'A'), proj('2', 'B')]));
          await st.snapshot('tu-dong', DateTime(2026, 12, 1, 8));
          final s = (await st.listSnapshots()).first;
          final r = parseProjects((await st.read(s.path))!);
          expect(r.projects.length, 2);
        }));
  });

  group('bản thô khi lỗi', () {
    test('giữ 5 bản, lấy bản mới nhất', () => withStore((st) async {
          final t0 = DateTime(2026, 12, 1, 8);
          for (var i = 0; i < 7; i++) {
            await st.saveCorrupt('raw$i', t0.add(Duration(minutes: i)));
          }
          expect(await st.latestCorrupt(), 'raw6');
          final n = Directory('${st.dir.path}/corrupt').listSync().length;
          expect(n, 5);
        }));
    test('chưa có thì null', () => withStore((st) async {
          expect(await st.latestCorrupt(), null);
        }));
  });

  group('chuyển dữ liệu từ bản cũ', () {
    test('chép dự án và công ty khi chưa có file', () => withStore((st) async {
          final did = await migrateLegacy(st,
              projects: list([proj('1', 'A')]), company: '{"name":"X"}');
          expect(did, true);
          expect((await loadProjects(st))!.projects.length, 1);
          expect(await st.read('company.json'), '{"name":"X"}');
        }));
    test('không ghi đè dữ liệu mới', () => withStore((st) async {
          await st.writeAtomic('projects.json', list([proj('9', 'Moi')]));
          final did = await migrateLegacy(st, projects: list([proj('1', 'Cu')]));
          expect(did, false);
          expect((await loadProjects(st))!.projects.first.name, 'Moi');
        }));
    test('không có gì để chuyển', () => withStore((st) async {
          expect(await migrateLegacy(st), false);
        }));
    test('chuyển cả bản thô lỗi cũ', () => withStore((st) async {
          await migrateLegacy(st, projects: '[]', corrupt: ['raw-cu']);
          expect(await st.latestCorrupt(), 'raw-cu');
        }));
  });

  group('ghi có trì hoãn', () {
    test('gom nhiều lần thay đổi thành một lần ghi', () => withStore((st) async {
          final s = Saver(st, delay: const Duration(milliseconds: 20));
          var builds = 0;
          var v = 'a';
          String build() {
            builds++;
            return v;
          }

          s.schedule('x.json', build);
          v = 'b';
          s.schedule('x.json', build);
          v = 'c';
          s.schedule('x.json', build);
          await s.flush();
          expect(builds, 1);
          expect(await st.read('x.json'), 'c');
        }));
    test('tự ghi sau khoảng chờ', () => withStore((st) async {
          final s = Saver(st, delay: const Duration(milliseconds: 20));
          s.schedule('x.json', () => 'ok');
          await Future.delayed(const Duration(milliseconds: 200));
          await s.flush();
          expect(await st.read('x.json'), 'ok');
        }));
    test('lỗi ghi được báo ra, không làm sập', () async {
      final d = Directory.systemTemp.createTempSync('kt_err_');
      final blocker = File('${d.path}/data')..writeAsStringSync('chan');
      Object? err;
      final s = Saver(Store(Directory(blocker.path)),
          delay: const Duration(milliseconds: 10), onError: (e) => err = e);
      s.schedule('x.json', () => 'v');
      await s.flush();
      expect(err != null, true);
      d.deleteSync(recursive: true);
    });
  });
}
