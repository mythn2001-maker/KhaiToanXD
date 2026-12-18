import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/pdf_export.dart';
import 'package:xaydung_calc/pdf_style.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PdfStyle lưu và đọc lại đủ 2 kiểu x 4 màu', () {
    for (final l in PdfLayout.values) {
      for (final a in PdfAccent.values) {
        final s = PdfStyle(layout: l, accent: a);
        expect(PdfStyle.decode(s.encode()), s);
      }
    }
  });

  test('PdfStyle.decode chịu được chuỗi rỗng hoặc lạ, về mặc định', () {
    expect(PdfStyle.decode(null), const PdfStyle());
    expect(PdfStyle.decode(''), const PdfStyle());
    expect(PdfStyle.decode('xyz|abc'), const PdfStyle());
    expect(PdfStyle.decode('soft').layout, PdfLayout.soft);
    expect(PdfStyle.decode('soft').accent, PdfAccent.orange);
  });

  test('mỗi màu đều có bảng màu và tên hiển thị', () {
    for (final a in PdfAccent.values) {
      expect(palettes[a], isNotNull);
      expect(accentNames[a], isNotEmpty);
    }
    for (final l in PdfLayout.values) {
      expect(layoutNames[l], isNotEmpty);
      expect(layoutHints[l], isNotEmpty);
    }
  });

  test('xuất PDF được ở cả 8 tổ hợp, báo giá thiết kế và thi công', () async {
    final pr = Project(id: 'p1', name: 'Nhà A');
    final co = Company();
    for (final l in PdfLayout.values) {
      for (final a in PdfAccent.values) {
        for (final design in [true, false]) {
          final Uint8List b = await buildPdf(pr, co,
              design: design, style: PdfStyle(layout: l, accent: a));
          expect(String.fromCharCodes(b.take(4)), '%PDF');
        }
      }
    }
  });
}
