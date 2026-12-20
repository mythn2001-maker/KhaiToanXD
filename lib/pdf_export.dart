import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'config.dart';
import 'contract.dart';
import 'models.dart';
import 'pdf_style.dart';
import 'quote_terms.dart';

pw.MemoryImage? _loadLogo(String b64) {
  if (b64.isEmpty) return null;
  try {
    return pw.MemoryImage(base64Decode(b64));
  } catch (_) {
    return null;
  }
}

// Đo khối với chiều cao không giới hạn để biết đúng chiều cao thật. Khối quá cao so với
// trang còn lại thì Inseparable đẩy nguyên khối sang trang mới, không cắt giữa chừng.
class _FullHeight extends pw.SingleChildWidget {
  _FullHeight(pw.Widget child) : super(child: child);

  @override
  void layout(pw.Context context, pw.BoxConstraints constraints,
      {bool parentUsesSize = false}) {
    child!.layout(
        context,
        pw.BoxConstraints(
            minWidth: constraints.minWidth, maxWidth: constraints.maxWidth),
        parentUsesSize: true);
    box = PdfRect.fromPoints(
        PdfPoint.zero, PdfPoint(child!.box!.width, child!.box!.height));
  }

  @override
  void paint(pw.Context context) {
    super.paint(context);
    paintChild(context);
  }
}

pw.Widget _keepTogether(List<pw.Widget> kids) => pw.Inseparable(
    child: _FullHeight(pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        mainAxisSize: pw.MainAxisSize.min,
        children: kids)));

// Bảng/khối nào gom lại không cắt trang thì chắc chắn vừa một trang; nếu thư viện báo
// lỗi (khối quá cao) thì dựng lại theo cách cũ để không bao giờ mất khả năng xuất PDF.
Future<Uint8List> buildPdf(Project pr, Company co,
    {required bool design, PdfStyle? style}) async {
  try {
    return await _buildPdf(pr, co, design: design, style: style, keep: true);
  } catch (_) {
    return _buildPdf(pr, co, design: design, style: style, keep: false);
  }
}

Future<Uint8List> _buildPdf(Project pr, Company co,
    {required bool design, PdfStyle? style, required bool keep}) async {
  final st = style ?? pdfStyle;
  final pal = st.palette;
  final modern = st.modern;
  final list = design ? pr.designItems : pr.items;
  final sumArea = design ? pr.designArea : pr.totalArea;
  final terms = termsOf(pr, design);
  final issued = DateTime.tryParse(terms['date']!) ?? DateTime.now();
  final reg =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
  final doc = pw.Document();

  final orange = pal.main; // màu nhấn theo bảng màu đã chọn
  const dark = PdfColor.fromInt(0xFF33363B);
  const soft = PdfColor.fromInt(0xFFF4F4F5);
  final titleColor = modern ? dark : pal.deep;
  final head = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  final white = pw.TextStyle(
      color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold);
  final headBg = pw.BoxDecoration(color: modern ? dark : pal.main);
  final grid =
      pw.TableBorder.all(color: modern ? PdfColors.grey300 : pal.line, width: .7);

  // Bảng dùng chung cho mọi mục để hai kiểu luôn đồng bộ
  pw.Widget tbl(List<String> headers, List<List<String>> data,
          {Map<int, pw.TableColumnWidth>? columnWidths,
          Map<int, pw.Alignment>? cellAlignments}) =>
      pw.TableHelper.fromTextArray(
        headers: headers,
        data: data,
        headerStyle: white,
        border: grid,
        headerDecoration: headBg,
        cellStyle: const pw.TextStyle(fontSize: 10),
        rowDecoration:
            modern ? null : const pw.BoxDecoration(color: PdfColors.white),
        oddRowDecoration: pw.BoxDecoration(
            color: modern ? const PdfColor.fromInt(0xFFFAFAFA) : pal.tint),
        columnWidths: columnWidths,
        cellAlignments: cellAlignments,
      );

  final logo = _loadLogo(co.logo);

  pw.Widget header() {
    if (logo == null &&
        co.name.isEmpty &&
        co.address.isEmpty &&
        co.phone.isEmpty) {
      return pw.SizedBox();
    }
    return pw.Column(children: [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        if (logo != null)
          pw.Container(
              width: 64,
              height: 64,
              child: pw.Image(logo, fit: pw.BoxFit.contain)),
        if (logo != null) pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            if (co.name.isNotEmpty)
              pw.Text(co.name.toUpperCase(),
                  style: pw.TextStyle(
                      fontSize: 14,
                      color: modern ? PdfColors.black : pal.deep,
                      fontWeight: pw.FontWeight.bold)),
            if (co.address.isNotEmpty)
              pw.Text('Địa chỉ: ${co.address}',
                  style: pw.TextStyle(fontSize: 10)),
            if (co.phone.isNotEmpty)
              pw.Text('Điện thoại: ${co.phone}',
                  style: pw.TextStyle(fontSize: 10)),
            if (co.taxId.isNotEmpty || co.email.isNotEmpty || co.website.isNotEmpty)
              pw.Text(
                  [
                    if (co.taxId.isNotEmpty) 'MST: ${co.taxId}',
                    if (co.email.isNotEmpty) 'Email: ${co.email}',
                    if (co.website.isNotEmpty) co.website,
                  ].join(' | '),
                  style: pw.TextStyle(fontSize: 10)),
          ]),
        ),
      ]),
      pw.SizedBox(height: 6),
      if (modern)
        pw.Row(children: [
          pw.Expanded(child: pw.Container(height: 4, color: orange)),
          pw.SizedBox(width: 3),
          pw.Expanded(child: pw.Container(height: 4, color: dark)),
        ])
      else
        pw.Container(height: 1.2, color: orange),
      pw.SizedBox(height: 10),
    ]);
  }

  pw.Widget heading(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
        child: pw.Row(children: [
          if (modern) ...[
            pw.Container(width: 4, height: 14, color: orange),
            pw.SizedBox(width: 6),
          ],
          pw.Text(t,
              style: pw.TextStyle(
                  fontSize: 14,
                  color: titleColor,
                  fontWeight: pw.FontWeight.bold)),
        ]),
      );

  // Gom các widget thành một khối không bị cắt giữa hai trang (khi keep và khối nhỏ)
  List<pw.Widget> grp(List<pw.Widget> kids, {bool small = true}) =>
      keep && small ? [_keepTogether(kids)] : kids;

  pw.Widget sign(String title, String hint) => pw.Column(children: [
        pw.Text(title, style: head),
        pw.SizedBox(height: 2),
        pw.Text(hint,
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
      ]);

  // Cột Ghi chú chỉ hiện khi có ít nhất một hạng mục có ghi chú kỹ thuật
  final hasNote = list.any((e) => e.note.trim().isNotEmpty);
  final areaRows = [
    for (var i = 0; i < list.length; i++)
      [
        '${i + 1}',
        list[i].name,
        list[i].dims,
        fmt(list[i].k),
        list[i].area.toStringAsFixed(2),
        if (hasNote) list[i].note.trim(),
      ],
    ['', 'Tổng diện tích', '', '', sumArea.toStringAsFixed(2), if (hasNote) ''],
  ];

  final List<List<String>> costRows;
  final double subtotal;
  final useSvc = design && pr.activeServices.isNotEmpty;
  if (useSvc) {
    costRows = [
      for (var i = 0; i < pr.activeServices.length; i++)
        [
          '${i + 1}',
          pr.activeServices[i].name +
              (pr.activeServices[i].scope.trim().isEmpty
                  ? ''
                  : '\n${pr.activeServices[i].scope.trim().split('\n').map((l) => '- ${l.trim()}').join('\n')}'),
          '${fmt2(pr.activeServices[i].qtyOf(pr.designArea))} ${pr.activeServices[i].unit}',
          group(pr.activeServices[i].price),
          group(pr.activeServices[i].cost(pr.designArea)),
        ],
    ];
    subtotal = pr.designCost;
  } else if (design) {
    final body = pr.dtype.isEmpty
        ? ''
        : ' (${pr.dtype})\n${terms['in']!.split('\n').map((l) => '- $l').join('\n')}';
    costRows = [
      [
        '1',
        'Thiết kế$body',
        sumArea.toStringAsFixed(2),
        group(pr.designPrice),
        group(pr.designCost)
      ],
    ];
    subtotal = pr.designCost;
  } else {
    costRows = [
      [
        'Thi công ${pr.pack}${pr.pack == 'Trọn gói' ? ' (${pr.level})' : ''}'
            '${pr.surPct > 0 ? ', phụ phí ${fmt(pr.surPct)}%' : ''}',
        '${money(pr.buildPrice)}/m²',
        money(pr.buildCost)
      ],
      for (final e in pr.extras) [e.name, '', money(e.amount)],
    ];
    subtotal = pr.buildTotal;
  }
  final opt = design ? pr.dopt : pr.bopt;
  final t = calcTotals(subtotal, opt);
  final total = t.total; // sau chiết khấu, đã gồm VAT
  final days = int.tryParse(terms['days']!.trim());

  // Đánh số mục theo thực tế: bảng so sánh gói chỉ hiện khi đã chọn gói,
  // vì khi chưa chọn thì giá trong bảng có thể khác đơn giá đang dùng ở mục 2
  final showCmp = !design && pr.pack.isNotEmpty;
  var sec = 2;
  final tCmp = showCmp ? '${++sec}. So sánh các gói (chưa gồm phát sinh)' : '';
  final tScope = design ? '' : '${++sec}. Phạm vi công việc';
  final mats = design ? <List<String>>[] : materialRows(pr);
  final tMat = mats.isEmpty ? '' : '${++sec}. Vật tư cam kết (${pr.pack})';
  final tPay = '${++sec}. Đợt thanh toán';
  final pays = [
    for (final e in parsePayments(terms['pay']!))
      if (e.value > 0) e
  ];
  final amts = splitPayments(total, [for (final e in pays) e.value]);

  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      theme: pw.ThemeData.withFont(base: reg, bold: bold),
      // kiểu nhẹ nhàng: nền kem nhạt phủ kín trang, kể cả phần lề
      buildBackground: modern
          ? null
          : (c) => pw.FullPage(
              ignoreMargins: true, child: pw.Container(color: pal.bg)),
    ),
    footer: (c) => pw.Column(children: [
      pw.Container(
          height: .8, color: modern ? PdfColors.grey300 : pal.line),
      pw.SizedBox(height: 4),
      pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Trang ${c.pageNumber}/${c.pagesCount}',
              style: pw.TextStyle(fontSize: 9))),
    ]),
    build: (c) => [
      header(),
      pw.Center(
          child: pw.Text(design ? 'BÁO GIÁ THIẾT KẾ' : 'BÁO GIÁ THI CÔNG',
              style: pw.TextStyle(
                  fontSize: 22,
                  color: titleColor,
                  fontWeight: pw.FontWeight.bold))),
      pw.SizedBox(height: 4),
      pw.Center(child: pw.Container(width: 60, height: 2.5, color: orange)),
      pw.SizedBox(height: 14),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(12),
        decoration: modern
            ? pw.BoxDecoration(
                color: soft,
                border: pw.Border(left: pw.BorderSide(color: orange, width: 4)))
            : pw.BoxDecoration(
                color: PdfColors.white,
                border: pw.Border.all(color: pal.line, width: .8),
                borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final e in [
                ['Số báo giá', terms['no']!],
                ['Công trình', pr.title],
                ['Tên khách hàng', pr.customer],
                ['Số điện thoại', pr.phone],
                ['Địa chỉ', pr.address],
                ['Ngày lập', dmyDate(issued)],
              ])
                if (e[1].trim().isNotEmpty)
                pw.RichText(
                    text: pw.TextSpan(
                        style: const pw.TextStyle(fontSize: 11, lineSpacing: 3),
                        children: [
                      pw.TextSpan(text: '${e[0]}: ', style: head),
                      pw.TextSpan(text: e[1]),
                    ])),
            ]),
      ),
      ...grp([
        heading('1. Diện tích'),
      tbl(
        ['STT', 'Hạng mục', 'Cách tính', 'Hệ số', 'Diện tích (m²)', if (hasNote) 'Ghi chú'],
        areaRows,
        cellAlignments: {
          0: pw.Alignment.center,
          1: pw.Alignment.centerLeft,
          2: pw.Alignment.centerLeft,
          3: pw.Alignment.centerRight,
          4: pw.Alignment.centerRight,
          if (hasNote) 5: pw.Alignment.centerLeft,
        },
        columnWidths: {
          0: const pw.FixedColumnWidth(32),
          1: const pw.FlexColumnWidth(2.5),
          2: const pw.FlexColumnWidth(3),
          3: const pw.FlexColumnWidth(1),
          4: const pw.FlexColumnWidth(1.6),
          if (hasNote) 5: const pw.FlexColumnWidth(2.6),
        },
      ),
      ], small: list.length <= 25),
      ...grp([
        heading('2. Chi phí'),
      tbl(
        design
            ? [
                'STT',
                'Nội dung công việc',
                useSvc ? 'Khối lượng' : 'Diện tích\n(m²)',
                useSvc ? 'Đơn giá\n(đ)' : 'Đơn giá\n(đ/m²)',
                'Thành tiền\n(đ)'
              ]
            : ['Hạng mục', 'Đơn giá', 'Thành tiền'],
        costRows,
        columnWidths: design
            ? {
                0: const pw.FixedColumnWidth(30),
                1: const pw.FlexColumnWidth(4),
                2: const pw.FlexColumnWidth(1.4),
                3: const pw.FlexColumnWidth(1.4),
                4: const pw.FlexColumnWidth(1.8),
              }
            : null,
        cellAlignments: design
            ? {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
              }
            : {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
              },
      ),
      ], small: pr.extras.length <= 15),
      pw.SizedBox(height: 12),
      if (t.discount > 0 || t.vat > 0)
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('Cộng: ${money(t.subtotal)}'),
            if (t.discount > 0)
              pw.Text(
                  'Chiết khấu${opt.byPct ? ' (${fmt(opt.disc)}%)' : ''}: -${money(t.discount)}'),
            if (t.vat > 0) pw.Text('VAT ${fmt(opt.vat)}%: ${money(t.vat)}'),
            pw.SizedBox(height: 4),
          ]),
        ),
      // Có làm tròn: ô TỔNG CỘNG nền xám nhạt, chữ như dòng Cộng/VAT để ô GIÁ TRỊ HỢP ĐỒNG nổi bật.
      // Không làm tròn: đây là ô giá trị cuối cùng nên giữ kiểu nổi bật.
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(8),
        alignment: pw.Alignment.centerRight,
        decoration: t.rounded
            ? pw.BoxDecoration(
                color: PdfColors.grey200,
                borderRadius: pw.BorderRadius.circular(modern ? 0 : 6))
            : modern
                ? pw.BoxDecoration(
                    color: pal.tint, border: pw.Border.all(color: orange))
                : pw.BoxDecoration(
                    color: pal.main,
                    borderRadius: pw.BorderRadius.circular(6)),
        child: pw.Text('TỔNG CỘNG: ${money(t.sum)}',
            style: t.rounded
                ? pw.TextStyle(
                    fontSize: 13, fontWeight: pw.FontWeight.bold)
                : pw.TextStyle(
                    fontSize: 15,
                    color: modern ? pal.ink : PdfColors.white,
                    fontWeight: pw.FontWeight.bold)),
      ),
      if (t.rounded) ...[
        pw.SizedBox(height: 4),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(8),
          alignment: pw.Alignment.centerRight,
          decoration: modern
              ? pw.BoxDecoration(
                  color: pal.tint, border: pw.Border.all(color: orange))
              : pw.BoxDecoration(
                  color: pal.main, borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Text('GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN): ${money(total)}',
              style: pw.TextStyle(
                  fontSize: 15,
                  color: modern ? pal.ink : PdfColors.white,
                  fontWeight: pw.FontWeight.bold)),
        ),
      ],
      pw.SizedBox(height: 2),
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Bằng chữ: ${moneyWords(total)}.',
            style: pw.TextStyle(fontSize: 10)),
      ),
      if (showCmp) ...grp([
        heading(tCmp),
        tbl(
          ['Gói', 'Đơn giá/m²', 'Thành tiền'],
          [
            for (final k in cfg.packs.keys)
              () {
                final price = k == pr.pack
                    ? pr.buildPrice
                    : (pr.packs[k] ?? cfg.packs[k]!);
                return [
                  k,
                  money(price),
                  money(price * pr.totalArea * (1 + pr.surPct / 100))
                ];
              }()
          ],
        ),
      ]),
      if (!design) ...[
        heading(tScope),
        if (pr.pack.isNotEmpty) pw.Text('Bao gồm: ${terms['in']}'),
        pw.Text('Không bao gồm: ${terms['out']}'),
      ],
      if (mats.isNotEmpty)
        ...grp([
          heading(tMat),
          tbl(
            materialHeader,
            mats,
            cellAlignments: {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
            },
            columnWidths: {
              0: const pw.FixedColumnWidth(32),
              1: const pw.FlexColumnWidth(3),
              2: const pw.FlexColumnWidth(3),
            },
          ),
        ], small: mats.length <= 15),
      // Đợt thanh toán, hiệu lực và chữ ký luôn đi cùng nhau: không đủ chỗ thì cả khối
      // sang trang mới; phần ký tên luôn chừa khoảng trống để ký tay và đóng dấu
      ...grp([
        if (pays.isNotEmpty) ...[
          heading(tPay),
          tbl(
            ['Đợt', 'Tỷ lệ', 'Số tiền'],
            [
              for (var i = 0; i < pays.length; i++)
                [pays[i].key, '${fmt(pays[i].value)}%', money(amts[i])]
            ],
          ),
        ],
        if (pr.note.isNotEmpty) pw.Text('Ghi chú: ${pr.note}'),
        pw.SizedBox(height: 16),
        pw.Text(
            'Báo giá có hiệu lực ${terms['days']} ngày kể từ ngày lập'
            '${days == null ? '' : ' (đến ${dmyDate(issued.add(Duration(days: days)))})'}.'),
        pw.SizedBox(height: 20),
        pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              sign('KHÁCH HÀNG', '(Ký và ghi rõ họ tên)'),
              sign('ĐẠI DIỆN CÔNG TY', '(Ký, ghi rõ họ tên & đóng dấu)'),
            ]),
        pw.SizedBox(height: 90),
      ], small: pays.length <= 8 && pr.note.length <= 600),
    ],
  ));

  return doc.save();
}
