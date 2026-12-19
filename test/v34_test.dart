import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/contract.dart';
import 'package:xaydung_calc/docx_export.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/reminders.dart';

Project mk() => Project(id: 'abc1234', name: 'Nhà A', buildPrice: 6000000)
  ..items = [Item('Tầng trệt', 'rect', [5, 10], 1)]
  ..customer = 'Nguyễn Văn A'
  ..kind = 'Nhà phố';

int ms(int y, int m, int d) => DateTime(y, m, d).millisecondsSinceEpoch;

// Đầu tệp PNG tối thiểu: chữ ký + IHDR có rộng, cao
List<int> pngHeader(int w, int h) => [
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13,
      0x49, 0x48, 0x44, 0x52,
      (w >> 24) & 255, (w >> 16) & 255, (w >> 8) & 255, w & 255,
      (h >> 24) & 255, (h >> 16) & 255, (h >> 8) & 255, h & 255,
      8, 6, 0, 0, 0,
    ];

// Đầu tệp JPEG: SOI, một đoạn APP0 ngắn rồi SOF0 có cao, rộng
List<int> jpegHeader(int w, int h) => [
      0xFF, 0xD8,
      0xFF, 0xE0, 0, 4, 0, 0,
      0xFF, 0xC0, 0, 11, 8, (h >> 8) & 255, h & 255, (w >> 8) & 255, w & 255,
      1, 1, 0x11, 0,
    ];

void main() {
  final now = DateTime(2026, 12, 19, 7);

  test('gắn đợt với giai đoạn: hạn thu theo ngày kết thúc giai đoạn', () {
    final pr = mk();
    pr.stages = [Stage('Móng', 0)..start = ms(2027, 1, 5)..end = ms(2027, 1, 20), Stage('Phần thô', 0)];
    setLink(pr, 'TC:1', 'Móng');
    expect(payPlan(pr, false)[1].due, '2027-01-20');
    expect(payPlan(pr, false)[1].link, 'Móng');
    // dời giai đoạn thì hạn tự dời theo
    pr.stages[0].end = ms(2027, 2, 3);
    expect(payPlan(pr, false)[1].due, '2027-02-03');
    // giai đoạn chưa có ngày: dùng ngày nhập tay (nếu có), không thì rỗng
    setLink(pr, 'TC:2', 'Phần thô');
    expect(payPlan(pr, false)[2].due, '');
    pr.pdue['TC:2'] = '2027-03-01';
    expect(payPlan(pr, false)[2].due, '2027-03-01');
  });

  test('đặt ngày tay thì bỏ liên kết; xoá hạn bỏ cả hai', () {
    final pr = mk();
    pr.stages = [Stage('Móng', 0)..start = ms(2027, 1, 5)..end = ms(2027, 1, 20)];
    setLink(pr, 'TC:1', 'Móng');
    setDue(pr, 'TC:1', DateTime(2027, 5, 5));
    expect(pr.plink.containsKey('TC:1'), false);
    expect(payPlan(pr, false)[1].due, '2027-05-05');
    setLink(pr, 'TC:1', 'Móng');
    setDue(pr, 'TC:1', null);
    expect(pr.plink, isEmpty);
    expect(pr.pdue, isEmpty);
    setLink(pr, 'TC:0', 'Móng');
    setLink(pr, 'TC:0', null);
    expect(pr.plink, isEmpty);
  });

  test('giai đoạn bị đổi tên hoặc xoá: liên kết không còn tác dụng, không lỗi', () {
    final pr = mk();
    pr.stages = [Stage('Móng', 0)..start = ms(2027, 1, 5)..end = ms(2027, 1, 20)];
    setLink(pr, 'TC:1', 'Móng');
    pr.stages[0].name = 'Móng băng';
    expect(linkedStage(pr, 'TC:1'), null);
    expect(payPlan(pr, false)[1].due, '');
    expect(payPlan(pr, false)[1].link, 'Móng'); // vẫn hiện để người dùng biết cần gắn lại
  });

  test('đổi số đợt thanh toán thì bỏ liên kết của đợt không còn; lưu đọc lại', () {
    final pr = mk();
    pr.stages = [Stage('Móng', 0)..start = ms(2027, 1, 5)..end = ms(2027, 1, 20)];
    setLink(pr, 'TC:1', 'Móng');
    setLink(pr, 'TC:4', 'Móng');
    final back = Project.fromJson(pr.toJson());
    expect(back.plink['TC:1'], 'Móng');
    setPayments(pr, false, 'A;50\nB;50', now);
    expect(pr.plink.containsKey('TC:1'), true);
    expect(pr.plink.containsKey('TC:4'), false);
    expect(Project.fromJson({'id': 'o', 'name': 'Cũ'}).plink, isEmpty);
  });

  test('nhắc việc và quá hạn đi theo ngày kết thúc giai đoạn đã gắn', () {
    final pr = mk();
    pr.stages = [Stage('Móng', 0)..start = ms(2026, 12, 1)..end = ms(2026, 12, 10)];
    setLink(pr, 'TC:1', 'Móng');
    final plan = payPlan(pr, false);
    expect(plan[1].overdue(now), true);
    expect(overdueAmount(pr, now), plan[1].amount);
    final txt = [for (final r in planReminders([pr], now)) r.body].join('\n');
    expect(txt.contains('Đợt 2 thi công quá hạn thu 9 ngày'), true);
  });

  test('nhận biết ảnh PNG và JPEG, bỏ qua định dạng khác', () {
    final p = imageInfo(pngHeader(200, 100))!;
    expect([p.ext, p.width, p.height], ['png', 200, 100]);
    final j = imageInfo(jpegHeader(640, 480))!;
    expect([j.ext, j.width, j.height], ['jpeg', 640, 480]);
    expect(imageInfo(utf8.encode('GIF89a....................')), null);
    expect(imageInfo(const []), null);
    expect(imageInfo(pngHeader(0, 5)), null);
  });

  test('docx có logo: thêm ảnh, quan hệ và kiểu nội dung; không logo thì không có', () {
    final doc = buildContract(mk(), Company(name: 'Công ty A', rep: 'B'), false, now);
    final withLogo = docxParts(doc, company: 'Công ty A', logo: pngHeader(300, 100));
    expect(withLogo.containsKey('word/media/logo.png'), true);
    expect(utf8.decode(withLogo['[Content_Types].xml']!).contains('Extension="png"'), true);
    expect(utf8.decode(withLogo['word/_rels/document.xml.rels']!).contains('media/logo.png'), true);
    final x = utf8.decode(withLogo['word/document.xml']!);
    expect(x.contains('<w:drawing>'), true);
    expect(x.contains('r:embed="rId3"'), true);
    // 300×100 vào khung 1260000×576000: giới hạn theo chiều rộng → 1260000 × 420000
    expect(x.contains('<wp:extent cx="1260000" cy="420000"/>'), true);
    final none = docxParts(doc, company: 'Công ty A');
    expect(none.keys.any((k) => k.startsWith('word/media')), false);
    expect(utf8.decode(none['word/document.xml']!).contains('<w:drawing>'), false);
    // ảnh không nhận ra được thì bỏ qua, vẫn ra tên công ty
    final bad = docxParts(doc, company: 'Công ty A', logo: utf8.encode('khong phai anh 0123456789'));
    expect(bad.keys.any((k) => k.startsWith('word/media')), false);
    expect(utf8.decode(bad['word/document.xml']!).contains('CÔNG TY A'), true);
    // JPEG
    final jp = docxParts(doc, logo: jpegHeader(100, 100));
    expect(jp.containsKey('word/media/logo.jpeg'), true);
    expect(utf8.decode(jp['[Content_Types].xml']!).contains('image/jpeg'), true);
  });
}
