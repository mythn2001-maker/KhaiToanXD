import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'files.dart';
import 'materials_screen.dart';
import 'models.dart';

String _esc(String s) => s
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

// Ô công thức: lưu cả công thức và kết quả tính sẵn (để bản xem trước không cần tính lại)
class Fx {
  final String f;
  final num v;
  const Fx(this.f, this.v);
  @override
  String toString() => '$v';
}

String _sheet(List<List<Object>> rows) {
  final b = StringBuffer(
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<cols><col min="1" max="1" width="42" customWidth="1"/>'
      '<col min="2" max="5" width="18" customWidth="1"/></cols><sheetData>');
  for (final r in rows) {
    b.write('<row>');
    for (final v in r) {
      b.write(v is Fx
          ? '<c><f>${_esc(v.f)}</f><v>${v.v}</v></c>'
          : v is num
              ? '<c><v>$v</v></c>'
              : '<c t="inlineStr"><is><t>${_esc('$v')}</t></is></c>');
    }
    b.write('</row>');
  }
  b.write('</sheetData></worksheet>');
  return b.toString();
}

Map<String, List<List<Object>>> excelSheets(Project pr) {
  String day(int ms) => dmyDate(DateTime.fromMillisecondsSinceEpoch(ms));
  double r2(double v) => double.parse(v.toStringAsFixed(2));

  // Thu chi: dòng 1 là tiêu đề, dữ liệu từ dòng 2, cuối là dòng Tổng
  final nTc = pr.receipts.length + pr.expenses.length;
  final lastTc = nTc + 1 < 2 ? 2 : nTc + 1;
  final thu = pr.receipts.fold(0.0, (a, e) => a + e.amount);
  final chi = pr.spent;

  // Tiến độ: tiêu đề ở dòng 1, giai đoạn từ dòng 2
  final nSt = pr.stages.length;
  final lastSt = nSt + 1 < 2 ? 2 : nSt + 1;

  // Diện tích: mỗi nhóm có dòng Tổng bằng SUM
  List<List<Object>> areaRows() {
    final out = <List<Object>>[
      ['Hạng mục', 'Cách tính', 'Hệ số', 'Diện tích (m²)'],
    ];
    void block(String title, List<Item> items) {
      out.add([title, '', '', '']);
      final first = out.length + 1;
      for (final it in items) {
        out.add([it.name, it.dims, it.k, r2(it.area)]);
      }
      final sum = items.fold(0.0, (a, e) => a + e.area);
      out.add([
        'Tổng $title',
        '',
        '',
        items.isEmpty
            ? 0
            : Fx('SUM(D$first:D${out.length})', r2(sum))
      ]);
    }

    block('thi công', pr.items);
    block('thiết kế', pr.designItems);
    return out;
  }

  final dt = pr.designTotals, bt = pr.buildTotals;
  final tong = <List<Object>>[
    ['Công trình', pr.title],
    ['THIẾT KẾ', ''],
    ['Loại thiết kế', pr.dtype.isEmpty ? '(chưa chọn)' : pr.dtype],
    ['Diện tích thiết kế (m²)', r2(pr.designArea)],
    ['Đơn giá thiết kế (đ/m²)', pr.designPrice],
    ['Giá trị thiết kế (đ)', pr.designCost],
    ['Chiết khấu thiết kế (đ)', dt.discount],
    ['VAT thiết kế (đ)', dt.vat],
    if (dt.rounded) ['Tổng cộng thiết kế trước làm tròn (đ)', dt.sum],
    [dt.rounded ? 'Giá trị hợp đồng thiết kế (làm tròn) (đ)' : 'Tổng thanh toán thiết kế (đ)', pr.designPayable],
    ['THI CÔNG', ''],
    ['Diện tích quy đổi (m²)', r2(pr.totalArea)],
    ['Đơn giá thi công (đ/m²)', pr.buildPrice],
    ['Phụ phí (%)', pr.surPct],
    ['Giá trị thi công (đ)', pr.buildTotal],
    ['Chiết khấu thi công (đ)', bt.discount],
    ['VAT thi công (đ)', bt.vat],
    if (bt.rounded) ['Tổng cộng thi công trước làm tròn (đ)', bt.sum],
  ];
  tong.add([bt.rounded ? 'Giá trị hợp đồng thi công (làm tròn) (đ)' : 'Tổng thanh toán thi công (đ)', pr.buildPayable]);
  final rowBuild = tong.length; // dòng (tính từ 1) của tổng thanh toán thi công
  tong.addAll([
    ['DÒNG TIỀN', ''],
    ['Tổng đã thu (đ)', Fx("SUM('Thu chi'!C2:C$lastTc)", thu)],
  ]);
  final rowThu = tong.length;
  tong.addAll([
    ['Còn phải thu thi công (đ)', Fx('B$rowBuild-B$rowThu', pr.buildPayable - thu)],
    ['Tổng đã chi (đ)', Fx("SUM('Thu chi'!D2:D$lastTc)", chi)],
  ]);
  final rowChi = tong.length;
  tong.add(['Đang dư (đ)', Fx('B$rowThu-B$rowChi', thu - chi)]);

  return {
    'Tong hop': tong,
    'Dien tich': areaRows(),
    'Tien do': [
      ['Giai đoạn', 'Tỷ trọng', 'Hoàn thành (%)', 'Bắt đầu', 'Kết thúc'],
      for (final s in pr.stages)
        [
          s.name,
          s.w,
          s.pct,
          s.start > 0 ? day(s.start) : '',
          s.end > 0 ? day(s.end) : ''
        ],
      if (nSt > 0)
        [
          'Tiến độ chung (%)',
          '',
          Fx('SUMPRODUCT(B2:B$lastSt,C2:C$lastSt)/SUM(B2:B$lastSt)',
              r2(pr.progress)),
          '',
          ''
        ],
    ],
    'Thu chi': [
      ['Nội dung', 'Ngày', 'Thu (đ)', 'Chi (đ)', 'Nhóm'],
      for (final e in pr.receipts) [e.name, day(e.date), e.amount, '', ''],
      for (final e in pr.expenses) [e.name, day(e.date), '', e.amount, e.cat],
      ['Tổng', '', Fx('SUM(C2:C$lastTc)', thu), Fx('SUM(D2:D$lastTc)', chi), ''],
    ],
    'Vat tu': [
      ['Vật tư', 'Khối lượng'],
      for (final e in materialsOf(pr).entries)
        if (e.value > 0) [e.key, double.parse(e.value.toStringAsFixed(2))],
    ],
  };
}

Future<void> exportExcel(BuildContext context, Project pr) async {
  final sheets = excelSheets(pr);
  const ns = 'http://schemas.openxmlformats.org';
  const rel = '$ns/officeDocument/2006/relationships';
  const ct = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  final names = sheets.keys.toList();
  final ids = [for (var i = 1; i <= names.length; i++) i];
  final files = <String, String>{
    '[Content_Types].xml': '<Types xmlns="$ns/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="$ct.sheet.main+xml"/>'
        '${ids.map((i) => '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="$ct.worksheet+xml"/>').join()}'
        '</Types>',
    '_rels/.rels': '<Relationships xmlns="$ns/package/2006/relationships">'
        '<Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    'xl/workbook.xml':
        '<workbook xmlns="$ns/spreadsheetml/2006/main" xmlns:r="$rel"><sheets>'
            '${ids.map((i) => '<sheet name="${names[i - 1]}" sheetId="$i" r:id="rId$i"/>').join()}'
            '</sheets><calcPr fullCalcOnLoad="1"/></workbook>',
    'xl/_rels/workbook.xml.rels':
        '<Relationships xmlns="$ns/package/2006/relationships">'
            '${ids.map((i) => '<Relationship Id="rId$i" Type="$rel/worksheet" Target="worksheets/sheet$i.xml"/>').join()}'
            '</Relationships>',
    for (final i in ids) 'xl/worksheets/sheet$i.xml': _sheet(sheets[names[i - 1]]!),
  };
  final zip = Archive();
  files.forEach((name, text) {
    final bytes = utf8.encode(text);
    zip.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  final d = DateTime.now();
  await saveOrShare(
      context,
      Uint8List.fromList(ZipEncoder().encode(zip)!),
      fileName('Quản lý - ${pr.title} - ${d.day}-${d.month}-${d.year}', 'xlsx'),
      '$ct.sheet');
}
