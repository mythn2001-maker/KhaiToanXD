part of 'docx_export.dart';

// File Word của báo giá: cùng mục, cùng bảng và thứ tự như bản PDF
String _line(String t, {String label = '', int size = 22}) {
  String run(String s, bool b) =>
      '<w:r><w:rPr>${b ? '<w:b/>' : ''}<w:sz w:val="$size"/></w:rPr>'
      '<w:t xml:space="preserve">${_esc(s)}</w:t></w:r>';
  return '<w:p><w:pPr><w:spacing w:after="20"/></w:pPr>'
      '${label.isEmpty ? '' : run('$label: ', true)}${run(t, false)}</w:p>';
}

// align: mỗi cột một chữ l, c, r
String _qt(List<String> head, List<List<String>> rows, List<int> w, String align,
    String fill) {
  const a = {'l': 'left', 'c': 'center', 'r': 'right'};
  String cell(String s, int j, {bool h = false}) => _cell(
      s.split('\n').map((l) => _p(l,
          size: 20, bold: h, color: h ? 'FFFFFF' : null,
          align: h ? 'center' : a[align[j]]!, after: 20)).join(),
      w[j],
      fill: h ? fill : null);
  return _table(w, [
    _row([for (var j = 0; j < head.length; j++) cell(head[j], j, h: true)], header: true),
    for (final r in rows) _row([for (var j = 0; j < r.length; j++) cell(r[j], j)]),
  ]);
}

Uint8List buildQuoteDocx(Project pr, Company co, {required bool design}) {
  String hex(Object c) => (c as dynamic).toHex().substring(1, 7) as String;
  final pal = pdfStyle.palette;
  final accent = hex(pal.main), tint = hex(pal.tint);
  final dark = pdfStyle.modern ? '33363B' : accent;
  final t = termsOf(pr, design);
  final issued = DateTime.tryParse(t['date']!) ?? DateTime.now();
  final list = design ? pr.designItems : pr.items;
  final area = (design ? pr.designArea : pr.totalArea).toStringAsFixed(2);
  final q = design ? pr.designTotals : pr.buildTotals;
  final opt = design ? pr.dopt : pr.bopt;
  final logo = co.logo.isEmpty ? null : base64Decode(co.logo);
  final img = logo == null ? null : imageInfo(logo);
  final b = StringBuffer();
  var sec = 0;
  void heading(String s) => b.write(_p('${++sec}. $s',
      bold: true, size: 28, color: dark, align: 'left', before: 240, after: 100, keepNext: true));
  void right(String s, {bool bold = false, int size = 22, String? color}) =>
      b.write(_p(s, align: 'right', bold: bold, size: size, color: color, after: 20));
  void box(String s, String fill, {int size = 26, String? color}) => b
    ..write(_table(const [9354], [
      _row([_cell(_p(s, bold: true, size: size, color: color, align: 'right', after: 40), 9354, fill: fill)])
    ]))
    ..write(_p('', after: 0, size: 8));

  final head = [
    _p(co.name.toUpperCase(), bold: true, size: 28, align: 'left', after: 20),
    if (co.address.isNotEmpty) _line('Địa chỉ: ${co.address}', size: 20),
    if (co.phone.isNotEmpty) _line('Điện thoại: ${co.phone}', size: 20),
    if (co.taxId.isNotEmpty) _line('MST: ${co.taxId}', size: 20),
    if (co.email.isNotEmpty) _line('Email: ${co.email}', size: 20),
    if (co.website.isNotEmpty) _line(co.website, size: 20),
  ].join();
  b.write(img == null
      ? head
      : _table(const [1500, 7854], [
          _row([
            _cell('<w:p>${_logoRun(img)}</w:p>', 1500, noBorder: true),
            _cell(head, 7854, noBorder: true),
          ])
        ], borders: false));
  b.write(_p(design ? 'BÁO GIÁ THIẾT KẾ' : 'BÁO GIÁ THI CÔNG',
      bold: true, size: 44, color: dark, align: 'center', before: 240, after: 200));
  b.write(_table(const [9354], [
    _row([
      _cell([
        for (final e in [
          ['Số báo giá', t['no']!],
          ['Công trình', pr.title],
          ['Tên khách hàng', pr.customer],
          ['Số điện thoại', pr.phone],
          ['Địa chỉ', pr.address],
          ['Ngày lập', dmyDate(issued)],
        ])
          if (e[1].trim().isNotEmpty) _line(e[1], label: e[0])
      ].join(), 9354, fill: 'F4F4F5')
    ])
  ], borders: false));

  final note = list.any((e) => e.note.trim().isNotEmpty);
  heading('Diện tích');
  b.write(_qt(
      ['STT', 'Hạng mục', 'Cách tính', 'Hệ số', 'Diện tích (m²)', if (note) 'Ghi chú'],
      [
        for (var i = 0; i < list.length; i++)
          ['${i + 1}', list[i].name, list[i].dims, fmt(list[i].k),
            list[i].area.toStringAsFixed(2), if (note) list[i].note.trim()],
        ['', 'Tổng diện tích', '', '', area, if (note) ''],
      ],
      note ? const [600, 2100, 2154, 800, 1500, 2200] : const [700, 2800, 3154, 1000, 1700],
      note ? 'cllrrl' : 'cllrr',
      dark));

  heading('Chi phí');
  if (design) {
    final svc = pr.activeServices;
    final scope = pr.dtype.isEmpty
        ? ''
        : ' (${pr.dtype})\n${t['in']!.split('\n').map((l) => '- $l').join('\n')}';
    b.write(_qt(
        ['STT', 'Nội dung công việc', svc.isEmpty ? 'Diện tích (m²)' : 'Khối lượng', 'Đơn giá (đ)', 'Thành tiền (đ)'],
        svc.isEmpty
            ? [['1', 'Thiết kế$scope', area, group(pr.designPrice), group(pr.designCost)]]
            : [
                for (var i = 0; i < svc.length; i++)
                  ['${i + 1}',
                    [svc[i].name, for (final l in svc[i].scope.split('\n')) if (l.trim().isNotEmpty) '- ${l.trim()}'].join('\n'),
                    '${fmt2(svc[i].qtyOf(pr.designArea))} ${svc[i].unit}',
                    group(svc[i].price), group(svc[i].cost(pr.designArea))]
              ],
        const [600, 4154, 1400, 1400, 1800],
        'clrrr',
        dark));
  } else {
    b.write(_qt(const ['Hạng mục', 'Đơn giá', 'Thành tiền'], [
      ['Thi công ${pr.pack}${pr.pack == 'Trọn gói' ? ' (${pr.level})' : ''}'
            '${pr.surPct > 0 ? ', phụ phí ${fmt(pr.surPct)}%' : ''}',
        '${money(pr.buildPrice)}/m²', money(pr.buildCost)],
      for (final e in pr.extras) [e.name, '', money(e.amount)],
    ], const [4954, 2200, 2200], 'lrr', dark));
  }
  if (q.discount > 0 || q.vat > 0) {
    right('Cộng: ${money(q.subtotal)}');
    if (q.discount > 0) {
      right('Chiết khấu${opt.byPct ? ' (${fmt(opt.disc)}%)' : ''}: -${money(q.discount)}');
    }
    if (q.vat > 0) right('VAT ${fmt(opt.vat)}%: ${money(q.vat)}');
  }
  box('TỔNG CỘNG: ${money(q.sum)}', q.rounded ? 'EDEDED' : tint);
  if (q.rounded) {
    box('GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN): ${money(q.total)}', tint, size: 30, color: accent);
  }
  right('Bằng chữ: ${moneyWords(q.total)}.', size: 20);

  if (!design) {
    if (pr.pack.isNotEmpty) {
      heading('So sánh các gói (chưa gồm phát sinh)');
      b.write(_qt(const ['Gói', 'Đơn giá/m²', 'Thành tiền'], [
        for (final k in cfg.packs.keys)
          () {
            final price = k == pr.pack ? pr.buildPrice : (pr.packs[k] ?? cfg.packs[k]!);
            return [k, money(price), money(price * pr.totalArea * (1 + pr.surPct / 100))];
          }()
      ], const [4954, 2200, 2200], 'lrr', dark));
    }
    heading('Phạm vi công việc');
    if (pr.pack.isNotEmpty) b.write(_line(t['in']!, label: 'Bao gồm'));
    b.write(_line(t['out']!, label: 'Không bao gồm'));
    final mats = materialRows(pr);
    if (mats.isNotEmpty) {
      heading('Vật tư cam kết (${pr.pack})');
      b.write(_qt(materialHeader, mats, const [700, 4327, 4327], 'cll', dark));
    }
  }

  final pays = [for (final e in parsePayments(t['pay']!)) if (e.value > 0) e];
  final amts = splitPayments(q.total, [for (final e in pays) e.value]);
  if (pays.isNotEmpty) {
    heading('Đợt thanh toán');
    b.write(_qt(const ['Đợt', 'Tỷ lệ', 'Số tiền'], [
      for (var i = 0; i < pays.length; i++) [pays[i].key, '${fmt(pays[i].value)}%', money(amts[i])]
    ], const [4954, 2000, 2400], 'lll', dark));
  }
  if (pr.note.isNotEmpty) b.write(_line('Ghi chú: ${pr.note}'));
  final days = int.tryParse(t['days']!.trim());
  b.write(_p('Báo giá có hiệu lực ${t['days']} ngày kể từ ngày lập'
      '${days == null ? '' : ' (đến ${dmyDate(issued.add(Duration(days: days)))})'}.',
      align: 'left', size: 22, before: 240, after: 240, keepNext: true));
  String two(String x, String y, {bool bold = false}) => _row([
        for (final s in [x, y]) _cell(_p(s, bold: bold, size: 22, align: 'center', after: 0, keepNext: true), 4677, noBorder: true)
      ]);
  b.write(_table(const [4677, 4677], [
    two('KHÁCH HÀNG', 'ĐẠI DIỆN CÔNG TY', bold: true),
    two('(Ký và ghi rõ họ tên)', '(Ký, ghi rõ họ tên & đóng dấu)'),
  ], borders: false));
  b.write(_p('', after: 1600));

  final shell = ContractDoc(
      title: 'Báo giá', no: t['no']!, dateLine: '', basis: const [],
      partyATitle: '', partyA: const [], partyBTitle: '', partyB: const [],
      clauses: const [], signA: '', signB: '', signNameA: '', signNameB: '');
  return zipStore(docxParts(shell, logo: logo, raw: b.toString()));
}
