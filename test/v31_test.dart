import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/config.dart';
import 'package:xaydung_calc/contract.dart';
import 'package:xaydung_calc/models.dart' hide group;

Project sample() => Project(id: 'abc1234', name: 'Nhà A', buildPrice: 6000000)
  ..items = [Item('Tầng trệt', 'rect', [5, 10], 1)]
  ..customer = 'Nguyễn Văn A'
  ..kind = 'Nhà phố';

Company co() => Company(name: 'Công ty Phát Tiến', taxId: '0318', rep: 'Trần B');

String allText(ContractDoc d) => [
      for (final c in d.clauses) ...[
        c.title,
        ...c.lines,
        for (final r in c.rows) r.join(' | '),
        ...c.tail,
      ],
    ].join('\n');

void main() {
  final d1 = DateTime(2026, 12, 19);

  test('ghi chú hạng mục lưu đọc lại; dữ liệu cũ không có ghi chú vẫn đọc được', () {
    final it = Item('Móng', 'rect', [4, 5], 0.5)..note = 'Móng băng, bê tông M300';
    final back = Item.fromJson(it.toJson());
    expect(back.note, 'Móng băng, bê tông M300');
    expect(Item.fromJson({'n': 'Cũ', 't': 'rect', 'v': [1, 2], 'k': 1}).note, '');
    expect(it.toJson().containsKey('nt'), true);
    expect(Item('A', 'rect', [1, 1], 1).toJson().containsKey('nt'), false);
    final pr = sample();
    pr.items.first.note = 'Tính 100% diện tích';
    expect(pr.designItems.first.note, 'Tính 100% diện tích'); // bản chép sang thiết kế giữ ghi chú
  });

  test('dịch vụ thiết kế: khối lượng, đơn vị gói và bật tắt', () {
    final auto = DesignService('KT', price: 180000); // m², qty<=0: theo diện tích thiết kế
    expect(auto.qtyOf(320), 320);
    expect(auto.cost(320), 57600000);
    final nt = DesignService('NT', qty: 260, price: 180000);
    expect(nt.cost(320), 46800000);
    final goi = DesignService('Xin phép', unit: 'Gói', price: 5000000);
    expect(goi.qtyOf(320), 1);
    expect(goi.cost(320), 5000000);
    final off = DesignService('CQ', price: 150000, on: false);
    expect(off.cost(320), 0);
  });

  test('designCost: có dịch vụ thì tính theo dòng, không có thì theo m² như cũ', () {
    final pr = sample()..designPrice = 100000; // 50 m² × 100.000 = 5.000.000
    expect(pr.designCost, 5000000);
    pr.dsvc = [
      DesignService('KT', price: 180000), // 50 × 180.000 = 9.000.000
      DesignService('Xin phép', unit: 'Gói', price: 2000000),
      DesignService('CQ', price: 150000, on: false),
    ];
    expect(pr.designCost, 11000000);
    pr.dopt
      ..vat = 8
      ..disc = 10
      ..byPct = true;
    // (11.000.000 - 10%) × 1,08
    expect(pr.designPayable, 10692000);
    for (final e in pr.dsvc) {
      e.on = false;
    }
    expect(pr.designCost, 5000000); // tất cả tắt: quay về cách cũ
  });

  test('dịch vụ thiết kế lưu đọc lại', () {
    final pr = sample()
      ..dsvc = [DesignService('KT', scope: 'a\nb', unit: 'm²', qty: 12.5, price: 99, on: false)];
    final b = Project.fromJson(pr.toJson());
    expect(b.dsvc.length, 1);
    expect([b.dsvc[0].name, b.dsvc[0].scope, b.dsvc[0].qty, b.dsvc[0].price, b.dsvc[0].on],
        ['KT', 'a\nb', 12.5, 99, false]);
    expect(Project.fromJson({'id': 'o', 'name': 'Cũ'}).dsvc, isEmpty);
  });

  test('hợp đồng thiết kế liệt kê dịch vụ và phạm vi, tổng khớp báo giá', () {
    final pr = sample()
      ..dsvc = [
        DesignService('Thiết kế kiến trúc', scope: 'Mặt bằng\nPhối cảnh', price: 180000),
        DesignService('Hồ sơ xin phép', unit: 'Gói', price: 3000000),
      ];
    final doc = buildContract(pr, co(), true, d1);
    final all = allText(doc);
    expect(all.contains('- Thiết kế kiến trúc:'), true);
    expect(all.contains('  + Phối cảnh'), true);
    final rows = doc.clauses.firstWhere((c) => c.rows.isNotEmpty).rows;
    expect(rows.first[1], 'Thiết kế kiến trúc');
    expect(rows[1][3], 'Gói');
    expect(rows.last.last, money(pr.designPayable).replaceAll(' đ', ''));
  });

  test('bảng vật tư cam kết theo gói', () {
    final pr = sample()..pack = 'Phần thô';
    final rows = materialRows(pr);
    expect(rows.length, 4);
    expect(rows.first, [
      '1',
      'Kết cấu & Xây tô',
      'Thép Việt Nhật / Hòa Phát; Xi măng Insee / Hà Tiên; Bê tông tươi M250-300; Gạch Tuynel Đồng Nai'
    ]);
    expect(materialRows(sample()..pack = 'Nhân công'), isEmpty);
    expect(materialRows(sample()), isEmpty); // chưa chọn gói
    expect(materialRows(sample()..pack = 'Trọn gói').length, 8);
    final saved = Map.of(cfg.text);
    addTearDown(() => cfg.text
      ..clear()
      ..addAll(saved));
    cfg.text['Vật tư - Phần thô'] = 'Thép;Hòa Phát\n\nXi măng\nGạch;Tuynel; loại A';
    final r = materialRows(sample()..pack = 'Phần thô');
    expect(r.length, 3);
    expect(r[0], ['1', 'Thép', 'Hòa Phát']);
    expect(r[1], ['2', 'Xi măng', '']);
    expect(r[2], ['3', 'Gạch', 'Tuynel; loại A']);
  });

  test('hợp đồng thi công có Phụ lục 01 khi gói có bảng vật tư', () {
    final pr = sample()..pack = 'Trọn gói';
    final doc = buildContract(pr, co(), false, d1);
    expect(doc.appendixRows.length, 10);
    expect(doc.appendixTitle.contains('TRỌN GÓI'), true);
    expect(allText(doc).contains('Phụ lục 01 kèm theo hợp đồng'), true);
    final none = buildContract(sample()..pack = 'Nhân công', co(), false, d1);
    expect(none.appendixRows, isEmpty);
    expect(none.appendixTitle, '');
    expect(allText(none).contains('Phụ lục 01'), false);
    final design = buildContract(pr, co(), true, d1);
    expect(design.appendixRows, isEmpty);
  });
}
