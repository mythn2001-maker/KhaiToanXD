import 'config.dart';
import 'format.dart';
import 'models.dart';
import 'pdf_style.dart';
import 'quote_terms.dart';
import 'quote_calc.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'contract.dart';
import 'zip_lite.dart';

// Xuất hợp đồng ra Word (.docx) từ cùng nội dung ContractDoc với bản PDF,
// để người dùng chỉnh sửa tiếp trong Word. Không cần thư viện ngoài.

part 'quote_docx.dart';

const docxMime =
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

// Một đoạn chữ. align: left, center, right, both (căn đều hai bên)
String _p(String text,
    {bool bold = false,
    int size = 24,
    String align = 'both',
    String? color,
    int indent = 0,
    int before = 0,
    int after = 60,
    bool keepNext = false,
    bool pageBreak = false}) {
  final rpr = '<w:rPr>${bold ? '<w:b/>' : ''}'
      '${color == null ? '' : '<w:color w:val="$color"/>'}'
      '<w:sz w:val="$size"/><w:szCs w:val="$size"/></w:rPr>';
  final ppr = '<w:pPr>${keepNext ? '<w:keepNext/>' : ''}'
      '${pageBreak ? '<w:pageBreakBefore/>' : ''}'
      '<w:spacing w:before="$before" w:after="$after"/>'
      '${indent > 0 ? '<w:ind w:left="$indent"/>' : ''}'
      '<w:jc w:val="$align"/></w:pPr>';
  return '<w:p>$ppr<w:r>$rpr<w:t xml:space="preserve">${_esc(text)}</w:t></w:r></w:p>';
}

String _cell(String content, int width,
    {String? fill, bool noBorder = false, bool center = false}) {
  final tcpr = '<w:tcPr><w:tcW w:w="$width" w:type="dxa"/>'
      '${center ? '<w:vAlign w:val="center"/>' : ''}'
      '${fill == null ? '' : '<w:shd w:val="clear" w:color="auto" w:fill="$fill"/>'}'
      '${noBorder ? '<w:tcBorders><w:top w:val="nil"/><w:left w:val="nil"/><w:bottom w:val="nil"/><w:right w:val="nil"/></w:tcBorders>' : ''}'
      '</w:tcPr>';
  return '<w:tc>$tcpr$content</w:tc>';
}

String _table(List<int> widths, List<String> rows, {bool borders = true}) {
  final b = borders
      ? '<w:tblBorders>'
          '<w:top w:val="single" w:sz="4" w:space="0" w:color="808080"/>'
          '<w:left w:val="single" w:sz="4" w:space="0" w:color="808080"/>'
          '<w:bottom w:val="single" w:sz="4" w:space="0" w:color="808080"/>'
          '<w:right w:val="single" w:sz="4" w:space="0" w:color="808080"/>'
          '<w:insideH w:val="single" w:sz="4" w:space="0" w:color="808080"/>'
          '<w:insideV w:val="single" w:sz="4" w:space="0" w:color="808080"/>'
          '</w:tblBorders>'
      : '';
  final total = widths.fold(0, (a, e) => a + e);
  return '<w:tbl><w:tblPr><w:tblW w:w="$total" w:type="dxa"/>$b'
      '<w:tblLayout w:type="fixed"/>'
      '<w:tblCellMar><w:left w:w="80" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tblCellMar>'
      '</w:tblPr><w:tblGrid>${widths.map((w) => '<w:gridCol w:w="$w"/>').join()}</w:tblGrid>'
      '${rows.join()}</w:tbl>';
}

String _row(List<String> cells, {bool header = false}) =>
    '<w:tr><w:trPr><w:cantSplit/>${header ? '<w:tblHeader/>' : ''}</w:trPr>${cells.join()}</w:tr>';

// Bảng có tiêu đề màu: cột đầu căn giữa, cột thứ hai căn trái, các cột còn lại căn phải
// (numbersRight) hoặc căn trái.
String _grid(List<String> header, List<List<String>> rows, List<int> widths,
    String accent,
    {bool numbersRight = true}) {
  String align(int j) => j == 0
      ? 'center'
      : (j == 1 || !numbersRight ? 'left' : 'right');
  final out = <String>[
    _row([
      for (var j = 0; j < header.length; j++)
        _cell(
            _p(header[j],
                bold: true,
                size: 20,
                align: 'center',
                color: 'FFFFFF',
                after: 20),
            widths[j],
            fill: accent)
    ], header: true),
  ];
  for (var i = 0; i < rows.length; i++) {
    final isSum = rows[i].isNotEmpty && rows[i][0].isEmpty;
    final last = i == rows.length - 1 && isSum;
    out.add(_row([
      for (var j = 0; j < rows[i].length; j++)
        _cell(
            _p(rows[i][j],
                bold: last,
                size: 20,
                align: align(j),
                after: 20),
            widths[j],
            fill: isSum ? 'F2F2F2' : null)
    ]));
  }
  return _table(widths, out);
}

String _kv(List<MapEntry<String, String>> rows) => _table(
      [2700, 6654],
      [
        for (final r in rows)
          _row([
            _cell(_p(r.key, after: 20, align: 'left'), 2700, noBorder: true),
            _cell(_p(': ${r.value}', after: 20, align: 'left'), 6654,
                noBorder: true),
          ])
      ],
      borders: false,
    );

// Đọc định dạng và kích thước ảnh (chỉ PNG và JPEG). null nếu không nhận ra.
class PicInfo {
  final String ext; // 'png' hoặc 'jpeg'
  final int width, height;
  const PicInfo(this.ext, this.width, this.height);
}

PicInfo? imageInfo(List<int> b) {
  int be32(int i) => (b[i] << 24) | (b[i + 1] << 16) | (b[i + 2] << 8) | b[i + 3];
  int be16(int i) => (b[i] << 8) | b[i + 1];
  if (b.length > 24 &&
      b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
    final w = be32(16), h = be32(20);
    return w > 0 && h > 0 ? PicInfo('png', w, h) : null;
  }
  if (b.length > 4 && b[0] == 0xFF && b[1] == 0xD8) {
    var i = 2;
    while (i + 9 < b.length) {
      if (b[i] != 0xFF) {
        i++;
        continue;
      }
      final m = b[i + 1];
      if (m == 0xFF) {
        i++;
        continue;
      }
      if (m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC) {
        final h = be16(i + 5), w = be16(i + 7);
        return w > 0 && h > 0 ? PicInfo('jpeg', w, h) : null;
      }
      if (m == 0xD8 || m == 0x01 || (m >= 0xD0 && m <= 0xD7)) {
        i += 2;
      } else {
        i += 2 + be16(i + 2);
      }
    }
  }
  return null;
}

// Ảnh nằm trong dòng chữ, vừa khung tối đa 3,5 × 1,6 cm (1 cm = 360000 EMU), giữ tỷ lệ
String _logoRun(PicInfo im) {
  const maxW = 1260000, maxH = 576000;
  final k = (maxW / im.width) < (maxH / im.height) ? maxW / im.width : maxH / im.height;
  final cx = (im.width * k).round(), cy = (im.height * k).round();
  return '<w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">'
      '<wp:extent cx="$cx" cy="$cy"/><wp:docPr id="1" name="Logo"/>'
      '<a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">'
      '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
      '<pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
      '<pic:nvPicPr><pic:cNvPr id="0" name="logo"/><pic:cNvPicPr/></pic:nvPicPr>'
      '<pic:blipFill><a:blip r:embed="rId3"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
      '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>'
      '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic>'
      '</a:graphicData></a:graphic></wp:inline></w:drawing></w:r>';
}

bool _subHeading(String l) => RegExp(r'^\d+\.\d+\.').hasMatch(l) && l.endsWith(':');

Map<String, List<int>> docxParts(ContractDoc d,
    {String accent = '1F2937', String company = '', List<int>? logo, String? raw}) {
  final img = logo == null ? null : imageInfo(logo);
  final body = StringBuffer();
  if (img != null) {
    // Logo bên trái, tên công ty bên phải
    final nameCell = company.isEmpty
        ? _p('', after: 0)
        : _p(company.toUpperCase(),
            bold: true, size: 22, color: accent, align: 'left', after: 0);
    body.write(_table([1900, 7454], [
      _row([
        _cell('<w:p><w:pPr><w:spacing w:before="0" w:after="0"/></w:pPr>${_logoRun(img)}</w:p>',
            1900, noBorder: true),
        _cell(nameCell, 7454, noBorder: true, center: true),
      ])
    ], borders: false));
    body.write(_p('', after: 60));
  } else if (company.isNotEmpty) {
    body.write(_p(company.toUpperCase(),
        bold: true, size: 22, color: accent, align: 'left', after: 120));
  }
  body
    ..write(_p('CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM',
        bold: true, size: 24, align: 'center', after: 0))
    ..write(_p('Độc lập - Tự do - Hạnh phúc',
        bold: true, size: 24, align: 'center', after: 0))
    ..write(_p('--------------------', align: 'center', after: 120))
    ..write(_p(d.title,
        bold: true, size: 30, color: accent, align: 'center', after: 20))
    ..write(_p('Số: ${d.no}', align: 'center', after: 120));
  for (final l in d.basis) {
    body.write(_p('- $l', after: 20));
  }
  body.write(_p(d.dateLine, before: 120));
  body
    ..write(_p(d.partyATitle, bold: true, before: 120, after: 40, align: 'left', keepNext: true))
    ..write(_kv(d.partyA))
    ..write(_p(d.partyBTitle, bold: true, before: 160, after: 40, align: 'left', keepNext: true))
    ..write(_kv(d.partyB))
    ..write(_p(
        'Sau khi bàn bạc, thỏa thuận, hai bên thống nhất ký kết hợp đồng với các điều khoản sau:',
        before: 160));

  for (var i = 0; i < d.clauses.length; i++) {
    final c = d.clauses[i];
    body.write(_p('ĐIỀU ${i + 1}: ${c.title}',
        bold: true, color: accent, before: 200, after: 60, align: 'left', keepNext: true));
    for (final l in c.lines) {
      final t = l.trimLeft();
      final nested = l.startsWith('  ');
      body.write(_p(t,
          bold: _subHeading(t), indent: nested ? 567 : 0, keepNext: _subHeading(t)));
    }
    if (c.rows.isNotEmpty) {
      body
        ..write(_grid(c.header, c.rows, const [600, 3300, 1250, 750, 1700, 1754], accent))
        ..write(_p('', after: 40));
    }
    for (final l in c.tail) {
      final t = l.trimLeft();
      body.write(_p(t, bold: _subHeading(t), keepNext: _subHeading(t)));
    }
  }

  // Chữ ký: hai cột không viền, chừa chỗ ký và đóng dấu
  body.write(_p('', after: 200));
  body.write(_table([4677, 4677], [
    _row([
      _cell(_p(d.signA, bold: true, align: 'center', after: 0), 4677, noBorder: true),
      _cell(_p(d.signB, bold: true, align: 'center', after: 0), 4677, noBorder: true),
    ]),
    _row([
      _cell(_p('(Ký, ghi rõ họ tên)', align: 'center', after: 0), 4677, noBorder: true),
      _cell(_p('(Ký, ghi rõ họ tên và đóng dấu)', align: 'center', after: 0), 4677, noBorder: true),
    ]),
    _row([
      _cell(_p('', after: 1400), 4677, noBorder: true),
      _cell(_p('', after: 1400), 4677, noBorder: true),
    ]),
    _row([
      _cell(_p(d.signNameA, bold: true, align: 'center', after: 0), 4677, noBorder: true),
      _cell(_p(d.signNameB, bold: true, align: 'center', after: 0), 4677, noBorder: true),
    ]),
  ], borders: false));

  if (d.appendixTitle.isNotEmpty && d.appendixRows.isNotEmpty) {
    body
      ..write(_p(d.appendixTitle,
          bold: true, size: 26, color: accent, align: 'left', pageBreak: true, after: 60))
      ..write(_p('Kèm theo Hợp đồng số ${d.no}.', after: 120))
      ..write(_grid(d.appendixHeader, d.appendixRows, const [700, 4327, 4327], accent,
          numbersRight: false))
      ..write(_p(
          'Bên B có thể thay thế bằng vật tư tương đương hoặc cao hơn về chất lượng khi có sự đồng ý bằng văn bản của Bên A.',
          before: 120));
  }

  const ns = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
      'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"';
  final document = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document $ns><w:body>${raw ?? body}'
      '<w:sectPr><w:footerReference w:type="default" r:id="rId2"/>'
      '<w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1418" w:header="567" w:footer="567" w:gutter="0"/>'
      '</w:sectPr></w:body></w:document>';

  const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  final styles = '$head<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr>'
      '<w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman" w:eastAsia="Times New Roman" w:cs="Times New Roman"/>'
      '<w:sz w:val="24"/><w:szCs w:val="24"/><w:lang w:val="vi-VN" w:eastAsia="vi-VN"/>'
      '</w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:after="60" w:line="276" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'
      '</w:styles>';
  final footer = '$head<w:ftr $ns><w:p><w:pPr><w:jc w:val="right"/></w:pPr>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:t xml:space="preserve">Trang </w:t></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:fldChar w:fldCharType="begin"/></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:fldChar w:fldCharType="separate"/></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:t>1</w:t></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:fldChar w:fldCharType="end"/></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:t xml:space="preserve"> / </w:t></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:fldChar w:fldCharType="begin"/></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:instrText xml:space="preserve"> NUMPAGES </w:instrText></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:fldChar w:fldCharType="separate"/></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:t>1</w:t></w:r>'
      '<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:fldChar w:fldCharType="end"/></w:r>'
      '</w:p></w:ftr>';
  final contentTypes = '$head<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '${img == null ? '' : '<Default Extension="${img.ext}" ContentType="image/${img.ext}"/>'}'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '<Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>'
      '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
      '</Types>';
  final rels = '$head<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
      '</Relationships>';
  final docRels = '$head<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer1.xml"/>'
      '${img == null ? '' : '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/logo.${img.ext}"/>'}'
      '</Relationships>';
  final core = '$head<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" '
      'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
      '<dc:title>${_esc(d.title)} ${_esc(d.no)}</dc:title></cp:coreProperties>';

  List<int> b(String s) => utf8.encode(s);
  return {
    '[Content_Types].xml': b(contentTypes),
    '_rels/.rels': b(rels),
    'word/document.xml': b(document),
    'word/styles.xml': b(styles),
    'word/footer1.xml': b(footer),
    'word/_rels/document.xml.rels': b(docRels),
    'docProps/core.xml': b(core),
    if (img != null) 'word/media/logo.${img.ext}': logo!,
  };
}

Uint8List buildDocx(ContractDoc d,
        {String accent = '1F2937', String company = '', List<int>? logo}) =>
    zipStore(docxParts(d, accent: accent, company: company, logo: logo));
