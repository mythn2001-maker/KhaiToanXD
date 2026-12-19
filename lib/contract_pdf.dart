import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'contract.dart';
import 'models.dart';
import 'pdf_style.dart';

// PDF hợp đồng A4: quốc hiệu, các bên, các Điều (tự đánh số), bảng giá trị, chữ ký.
Future<Uint8List> buildContractPdf(Project pr, Company co,
    {required bool design, PdfStyle? style, DateTime? now}) async {
  final st = style ?? pdfStyle;
  final pal = st.palette;
  final doc0 = buildContract(pr, co, design, now);
  final reg =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));

  const dark = PdfColor.fromInt(0xFF33363B);
  final accent = st.modern ? dark : pal.deep;
  final grid = pw.TableBorder.all(
      color: st.modern ? PdfColors.grey400 : pal.line, width: .7);
  const body = pw.TextStyle(fontSize: 10.5, lineSpacing: 2);
  final b = pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold);

  pw.MemoryImage? logo;
  if (co.logo.isNotEmpty) {
    try {
      logo = pw.MemoryImage(base64Decode(co.logo));
    } catch (_) {}
  }

  pw.Widget para(String t, {pw.TextStyle? style, double top = 2}) => pw.Padding(
        padding: pw.EdgeInsets.only(top: top),
        child: pw.Text(t, style: style ?? body, textAlign: pw.TextAlign.justify),
      );

  pw.Widget party(String title, List<MapEntry<String, String>> rows) =>
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.SizedBox(height: 8),
        pw.Text(title, style: b),
        for (final r in rows)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 2),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.SizedBox(width: 130, child: pw.Text(r.key, style: body)),
              pw.Expanded(child: pw.Text(': ${r.value}', style: body)),
            ]),
          ),
      ]);

  pw.Widget table(Clause c) {
    final totalRows = <int>{};
    for (var i = 0; i < c.rows.length; i++) {
      if (c.rows[i][0].isEmpty) totalRows.add(i);
    }
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 4, bottom: 4),
      child: pw.Table(
        border: grid,
        columnWidths: {
          0: const pw.FixedColumnWidth(28),
          1: const pw.FlexColumnWidth(4),
          2: const pw.FlexColumnWidth(1.4),
          3: const pw.FixedColumnWidth(34),
          4: const pw.FlexColumnWidth(1.6),
          5: const pw.FlexColumnWidth(1.9),
        },
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: st.modern ? dark : pal.main),
            children: [
              for (final h in c.header)
                pw.Padding(
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Text(h,
                      style: pw.TextStyle(
                          fontSize: 9.5,
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold),
                      textAlign: pw.TextAlign.center),
                ),
            ],
          ),
          for (var i = 0; i < c.rows.length; i++)
            pw.TableRow(
              decoration: totalRows.contains(i)
                  ? pw.BoxDecoration(color: pal.tint)
                  : null,
              children: [
                for (var j = 0; j < c.rows[i].length; j++)
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(4),
                    child: pw.Text(
                      c.rows[i][j],
                      style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: i == c.rows.length - 1
                              ? pw.FontWeight.bold
                              : pw.FontWeight.normal),
                      textAlign: j == 1 ? pw.TextAlign.left : (j == 0 ? pw.TextAlign.center : pw.TextAlign.right),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  final children = <pw.Widget>[
    if (co.name.isNotEmpty || logo != null)
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        if (logo != null)
          pw.Container(
              width: 48, height: 48, child: pw.Image(logo, fit: pw.BoxFit.contain)),
        if (logo != null) pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Text(co.name.toUpperCase(),
              style: pw.TextStyle(
                  fontSize: 11, fontWeight: pw.FontWeight.bold, color: accent)),
        ),
      ]),
    pw.SizedBox(height: 8),
    pw.Center(
        child: pw.Text('CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold))),
    pw.Center(
        child: pw.Text('Độc lập - Tự do - Hạnh phúc',
            style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold))),
    pw.Center(child: pw.Text('--------------------', style: body)),
    pw.SizedBox(height: 10),
    pw.Center(
        child: pw.Text(doc0.title,
            style: pw.TextStyle(
                fontSize: 15, fontWeight: pw.FontWeight.bold, color: accent))),
    pw.SizedBox(height: 2),
    pw.Center(child: pw.Text('Số: ${doc0.no}', style: body)),
    pw.SizedBox(height: 6),
    for (final l in doc0.basis) para('- $l', top: 1),
    para(doc0.dateLine, top: 6),
    party(doc0.partyATitle, doc0.partyA),
    party(doc0.partyBTitle, doc0.partyB),
    para(
        'Sau khi bàn bạc, thỏa thuận, hai bên thống nhất ký kết hợp đồng với các điều khoản sau:',
        top: 8),
  ];

  for (var i = 0; i < doc0.clauses.length; i++) {
    final c = doc0.clauses[i];
    children.add(pw.SizedBox(height: 8));
    children.add(pw.Text('ĐIỀU ${i + 1}: ${c.title}',
        style: pw.TextStyle(
            fontSize: 11, fontWeight: pw.FontWeight.bold, color: accent)));
    for (final l in c.lines) {
      children.add(para(l));
    }
    if (c.rows.isNotEmpty) children.add(table(c));
    for (final l in c.tail) {
      children.add(para(l));
    }
  }

  // Chữ ký: luôn đi cùng nhau, có khoảng trống để ký và đóng dấu
  children.add(pw.SizedBox(height: 14));
  children.add(pw.Inseparable(
    child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Expanded(
        child: pw.Column(children: [
          pw.Text(doc0.signA, style: b, textAlign: pw.TextAlign.center),
          pw.Text('(Ký, ghi rõ họ tên)', style: body),
          pw.SizedBox(height: 70),
          pw.Text(doc0.signNameA, style: b, textAlign: pw.TextAlign.center),
        ]),
      ),
      pw.Expanded(
        child: pw.Column(children: [
          pw.Text(doc0.signB, style: b, textAlign: pw.TextAlign.center),
          pw.Text('(Ký, ghi rõ họ tên và đóng dấu)', style: body),
          pw.SizedBox(height: 70),
          pw.Text(doc0.signNameB, style: b, textAlign: pw.TextAlign.center),
        ]),
      ),
    ]),
  ));

  // Phụ lục (bảng vật tư cam kết) sang trang mới sau chữ ký
  if (doc0.appendixTitle.isNotEmpty && doc0.appendixRows.isNotEmpty) {
    children.add(pw.NewPage());
    children.add(pw.Text(doc0.appendixTitle,
        style: pw.TextStyle(
            fontSize: 12, fontWeight: pw.FontWeight.bold, color: accent)));
    children.add(para('Kèm theo Hợp đồng số ${doc0.no}.', top: 4));
    children.add(pw.SizedBox(height: 6));
    children.add(pw.Table(
      border: grid,
      columnWidths: {
        0: const pw.FixedColumnWidth(30),
        1: const pw.FlexColumnWidth(3),
        2: const pw.FlexColumnWidth(3),
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: st.modern ? dark : pal.main),
          children: [
            for (final h in doc0.appendixHeader)
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(h,
                    style: pw.TextStyle(
                        fontSize: 9.5,
                        color: PdfColors.white,
                        fontWeight: pw.FontWeight.bold),
                    textAlign: pw.TextAlign.center),
              ),
          ],
        ),
        for (final r in doc0.appendixRows)
          pw.TableRow(children: [
            for (var j = 0; j < r.length; j++)
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(r[j],
                    style: const pw.TextStyle(fontSize: 9.5),
                    textAlign:
                        j == 0 ? pw.TextAlign.center : pw.TextAlign.left),
              ),
          ]),
      ],
    ));
    children.add(para(
        'Bên B có thể thay thế bằng vật tư tương đương hoặc cao hơn về chất lượng khi có sự đồng ý bằng văn bản của Bên A.',
        top: 8));
  }

  final doc = pw.Document();
  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(48, 42, 42, 42),
      theme: pw.ThemeData.withFont(base: reg, bold: bold),
    ),
    footer: (c) => pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text('Trang ${c.pageNumber}/${c.pagesCount}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
    ),
    build: (_) => children,
  ));
  return doc.save();
}
