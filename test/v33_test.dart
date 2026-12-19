import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/contract.dart';
import 'package:xaydung_calc/docx_export.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/zip_lite.dart';

Project sample() => Project(id: 'abc1234', name: 'Nhà A', buildPrice: 6000000)
  ..items = [Item('Tầng trệt', 'rect', [5, 10], 1)]
  ..customer = 'Nguyễn & Trần <A>'
  ..kind = 'Nhà phố';

Company co() => Company(name: 'Công ty "Phát Tiến"', taxId: '0318', rep: 'Trần B');

int u32(List<int> b, int i) => b[i] | (b[i + 1] << 8) | (b[i + 2] << 16) | (b[i + 3] << 24);
int u16(List<int> b, int i) => b[i] | (b[i + 1] << 8);

void main() {
  final d1 = DateTime(2026, 12, 19);

  test('crc32 đúng giá trị chuẩn', () {
    expect(crc32(utf8.encode('123456789')), 0xCBF43926);
    expect(crc32(const []), 0);
  });

  test('zipStore: có đủ mục, tên, nội dung, tổng kiểm đúng', () {
    final z = zipStore({
      'a.txt': utf8.encode('xin chào'),
      'dir/b.xml': utf8.encode('<x/>'),
    });
    // kết thúc bằng bản ghi EOCD, đếm đủ 2 mục
    final e = z.length - 22;
    expect(u32(z, e), 0x06054b50);
    expect(u16(z, e + 10), 2);
    // mục đầu: tiêu đề cục bộ, nén kiểu stored, tổng kiểm khớp
    expect(u32(z, 0), 0x04034b50);
    expect(u16(z, 8), 0);
    expect(u32(z, 14), crc32(utf8.encode('xin chào')));
    final nameLen = u16(z, 26);
    expect(utf8.decode(z.sublist(30, 30 + nameLen)), 'a.txt');
    final size = u32(z, 22);
    expect(utf8.decode(z.sublist(30 + nameLen, 30 + nameLen + size)), 'xin chào');
  });

  test('docx thi công có đủ các phần và nội dung hợp đồng', () {
    final pr = sample()..pack = 'Trọn gói';
    final doc = buildContract(pr, co(), false, d1);
    final parts = docxParts(doc, company: 'Công ty "Phát Tiến"');
    expect(parts.keys.toList(), [
      '[Content_Types].xml',
      '_rels/.rels',
      'word/document.xml',
      'word/styles.xml',
      'word/footer1.xml',
      'word/_rels/document.xml.rels',
      'docProps/core.xml',
    ]);
    final x = utf8.decode(parts['word/document.xml']!);
    expect(x.contains('HỢP ĐỒNG THI CÔNG XÂY DỰNG CÔNG TRÌNH'), true);
    expect(x.contains('ĐIỀU 1: NỘI DUNG, QUY MÔ VÀ PHẠM VI CÔNG VIỆC'), true);
    expect(x.contains('ĐIỀU 8: PHẠT VI PHẠM'), true);
    expect(x.contains('PHỤ LỤC 01'), true); // gói trọn gói có bảng vật tư
    expect(x.contains('Đợt 6 (5%)'), true);
    expect(x.contains(money(pr.buildPayable).replaceAll(' đ', '')), true);
    expect(x.contains('<w:tblHeader/>'), true);
    expect(x.contains('w:pgSz w:w="11906" w:h="16838"'), true);
  });

  test('docx thoát ký tự đặc biệt XML, giữ tiếng Việt', () {
    final doc = buildContract(sample(), co(), false, d1);
    final x = utf8.decode(docxParts(doc, company: 'A & B "C"')['word/document.xml']!);
    expect(x.contains('Nguyễn &amp; Trần &lt;A&gt;'), true);
    expect(x.contains('A &amp; B &quot;C&quot;'), true);
    expect(x.contains('Nguyễn & Trần'), false);
    expect(x.contains('<A>'), false);
  });

  test('docx hợp đồng thiết kế: không có phụ lục, có chữ ký hai bên', () {
    final pr = sample()
      ..dsvc = [DesignService('Thiết kế kiến trúc', scope: 'Mặt bằng\nPhối cảnh', price: 180000)];
    final doc = buildContract(pr, co(), true, d1);
    final x = utf8.decode(docxParts(doc)['word/document.xml']!);
    expect(x.contains('PHỤ LỤC'), false);
    expect(x.contains('ĐẠI DIỆN BÊN A'), true);
    expect(x.contains('ĐẠI DIỆN BÊN B'), true);
    expect(x.contains('Thiết kế kiến trúc'), true);
    final bytes = buildDocx(doc);
    expect(u32(bytes, 0), 0x04034b50);
  });

  test('footer có số trang', () {
    final doc = buildContract(sample(), co(), false, d1);
    final f = utf8.decode(docxParts(doc)['word/footer1.xml']!);
    expect(f.contains(' PAGE '), true);
    expect(f.contains(' NUMPAGES '), true);
  });
}
