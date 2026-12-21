import 'config.dart';
import 'models.dart';
import 'numbering.dart';
import 'quote_terms.dart';

// Hợp đồng sinh từ báo giá đã chốt. File này chỉ có logic thuần (không có giao diện),
// để dễ viết test: số tiền, đợt thanh toán, theo dõi thu tiền và nội dung điều khoản.

// ───────── Đợt thanh toán và theo dõi thu tiền ─────────

// Mã đợt gắn vào khoản thu (Expense.cat): 'TK:0' = đợt 1 thiết kế, 'TC:2' = đợt 3 thi công.
// Khoản thu cũ (cat 'Khác') coi là của thi công, chưa gắn đợt.
String payKey(bool design, int i) => '${design ? 'TK' : 'TC'}:$i';
bool isDesignReceipt(Expense e) => e.cat.startsWith('TK:');

class PayStage {
  final int index;
  final String key, name;
  final double pct, amount, paid;
  final String due; // hạn thu yyyy-MM-dd, rỗng nếu chưa có
  final String link; // tên giai đoạn tiến độ đang gắn, rỗng nếu không gắn
  const PayStage(
      this.index, this.key, this.name, this.pct, this.amount, this.paid,
      [this.due = '', this.link = '']);
  double get left => amount > paid ? amount - paid : 0;
  bool get done => amount > 0 && paid >= amount - 0.5;

  DateTime? get dueDate {
    final d = DateTime.tryParse(due);
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  // Quá hạn: có hạn, chưa thu đủ và hạn đã qua so với đầu ngày hôm nay
  bool overdue(DateTime now) {
    final d = dueDate;
    if (d == null || done) return false;
    return d.isBefore(DateTime(now.year, now.month, now.day));
  }
}

double paidOf(Project pr, String key) => pr.receipts
    .where((e) => e.cat == key)
    .fold(0.0, (a, e) => a + e.amount);

// Tổng đã thu của một loại (thiết kế hoặc thi công), kể cả khoản chưa gắn đợt
double paidTotal(Project pr, bool design) => pr.receipts
    .where((e) => isDesignReceipt(e) == design)
    .fold(0.0, (a, e) => a + e.amount);

double receivableOf(Project pr, bool design) {
  final v = (design ? pr.designPayable : pr.buildPayable) - paidTotal(pr, design);
  return v > 0 ? v : 0;
}

// Đợt thanh toán lấy từ điều khoản báo giá (bản chốt nếu đã chốt): một nguồn duy nhất
// cho báo giá, hợp đồng và theo dõi thu tiền.
List<PayStage> payPlan(Project pr, bool design) {
  final pays = parsePayments(termsOf(pr, design)['pay'] ?? '');
  final total = design ? pr.designPayable : pr.buildPayable;
  final amts = splitPayments(total, [for (final e in pays) e.value]);
  return [
    for (var i = 0; i < pays.length; i++)
      PayStage(i, payKey(design, i), pays[i].key, pays[i].value, amts[i],
          paidOf(pr, payKey(design, i)), dueIso(pr, payKey(design, i)),
          pr.plink[payKey(design, i)] ?? '')
  ];
}

// Đợt đầu tiên chưa thu đủ
PayStage? nextStage(Project pr, bool design) {
  for (final s in payPlan(pr, design)) {
    if (!s.done) return s;
  }
  return null;
}

String payText(List<MapEntry<String, double>> l) => [
      for (final e in l)
        '${e.key.replaceAll(RegExp(r'[;\n]'), ',')};${fmt(e.value)}'
    ].join('\n');

double paySumOf(String text) =>
    parsePayments(text).fold(0.0, (a, e) => a + e.value);

// Sửa đợt thanh toán của một công trình: báo giá và hợp đồng dùng chung bản này.
void setPayments(Project pr, bool design, String text, [DateTime? now]) {
  freezeQuote(pr, design, now);
  (design ? pr.dsnap : pr.bsnap)['pay'] = text;
  // Bỏ hạn thu và liên kết của các đợt không còn
  final n = parsePayments(text).length;
  bool gone(String k) {
    if (!k.startsWith(design ? 'TK:' : 'TC:')) return false;
    final i = int.tryParse(k.substring(3));
    return i == null || i >= n;
  }

  pr.pdue.removeWhere((k, _) => gone(k));
  pr.plink.removeWhere((k, _) => gone(k));
}

// Giai đoạn tiến độ đang gắn với đợt (null nếu không gắn hoặc giai đoạn đã bị xoá, đổi tên)
Stage? linkedStage(Project pr, String key) {
  final n = pr.plink[key];
  if (n == null) return null;
  for (final s in pr.stages) {
    if (s.name == n) return s;
  }
  return null;
}

// Hạn thu của đợt: theo ngày kết thúc giai đoạn đã gắn (nếu giai đoạn có ngày), không thì ngày nhập tay
String dueIso(Project pr, String key) {
  final s = linkedStage(pr, key);
  if (s != null && s.end > 0) {
    final d = DateTime.fromMillisecondsSinceEpoch(s.end);
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }
  return pr.pdue[key] ?? '';
}

// Đặt hoặc xoá (null) hạn thu nhập tay của một đợt. Đặt ngày tay thì bỏ liên kết giai đoạn;
// xoá thì bỏ cả ngày tay lẫn liên kết.
void setDue(Project pr, String key, DateTime? d) {
  pr.plink.remove(key);
  if (d == null) {
    pr.pdue.remove(key);
  } else {
    pr.pdue[key] = '${d.year}-${two(d.month)}-${two(d.day)}';
  }
}

// Gắn đợt với một giai đoạn tiến độ (theo tên); null để bỏ liên kết (giữ ngày nhập tay nếu có)
void setLink(Project pr, String key, String? stageName) {
  if (stageName == null || stageName.isEmpty) {
    pr.plink.remove(key);
  } else {
    pr.plink[key] = stageName;
  }
}

// Các đợt đã quá hạn thu của công trình (cả thiết kế và thi công)
List<MapEntry<bool, PayStage>> overdueStages(Project pr, DateTime now) => [
      for (final design in [true, false])
        for (final s in payPlan(pr, design))
          if (s.overdue(now)) MapEntry(design, s)
    ];

double overdueAmount(Project pr, DateTime now) =>
    overdueStages(pr, now).fold(0.0, (a, e) => a + e.value.left);

// ───────── Thông tin hợp đồng (số, ngày, thời gian, bảo hành) ─────────

Map<String, String> currentContract(Project pr, bool design, DateTime now) {
  return {
    'no': newNo(
        design ? 'hdtk' : 'hdtc',
        cfg.text[design ? 'Mẫu số hợp đồng thiết kế' : 'Mẫu số hợp đồng thi công'] ?? '',
        pr,
        now),
    'date': '${now.year}-${two(now.month)}-${two(now.day)}',
    'place': '',
    'days': cfg.text[
            design ? 'Thời gian thiết kế (ngày)' : 'Thời gian thi công (ngày)'] ??
        '',
    'wStruct': cfg.text['Bảo hành kết cấu (tháng)'] ?? '60',
    'wFinish': cfg.text['Bảo hành chống thấm, hoàn thiện (tháng)'] ?? '12',
  };
}

bool contractFrozen(Project pr, bool design) =>
    (design ? pr.dcon : pr.bcon).isNotEmpty;

Map<String, String> contractOf(Project pr, bool design, [DateTime? now]) {
  final cur = currentContract(pr, design, now ?? DateTime.now());
  return {...cur, ...(design ? pr.dcon : pr.bcon)};
}

void _setContract(Project pr, bool design, Map<String, String> m) {
  if (design) {
    pr.dcon = m;
  } else {
    pr.bcon = m;
  }
}

// Chốt số, ngày hợp đồng khi xuất lần đầu. Báo giá cũng được chốt cùng lúc.
void freezeContract(Project pr, bool design, [DateTime? now]) {
  freezeQuote(pr, design, now);
  if (contractFrozen(pr, design)) return;
  _setContract(pr, design, contractOf(pr, design, now));
}

// Lưu các trường người dùng sửa (số HĐ, ngày ký, nơi ký, thời gian, bảo hành)
void saveContract(Project pr, bool design, Map<String, String> m) {
  _setContract(pr, design, {...contractOf(pr, design), ...m});
}

void reissueContract(Project pr, bool design) => _setContract(pr, design, {});

// Các thông tin còn thiếu trước khi in hợp đồng
List<String> missingInfo(Project pr, Company co, bool design) {
  final m = <String>[];
  void need(bool bad, String s) {
    if (bad) m.add(s);
  }

  need(pr.customer.trim().isEmpty, 'Tên chủ đầu tư');
  need(pr.idNo.trim().isEmpty, 'CCCD / MST chủ đầu tư');
  need(pr.homeAddr.trim().isEmpty, 'Địa chỉ thường trú chủ đầu tư');
  need(pr.address.trim().isEmpty, 'Địa điểm xây dựng');
  need(co.name.trim().isEmpty, 'Tên công ty');
  need(co.taxId.trim().isEmpty, 'Mã số thuế công ty');
  need(co.rep.trim().isEmpty, 'Người đại diện công ty');
  need((design ? pr.designArea : pr.totalArea) <= 0, 'Hạng mục diện tích');
  final s = paySumOf(termsOf(pr, design)['pay'] ?? '');
  need((s - 100).abs() > 0.001,
      'Tổng các đợt thanh toán phải bằng 100% (hiện ${fmt(s)}%)');
  return m;
}

// ───────── Nội dung văn bản ─────────

class Clause {
  final String title; // "ĐIỀU 1: ..." do bộ dựng PDF tự đánh số
  final List<String> lines;
  final List<String> header; // tiêu đề cột của bảng (nếu có)
  final List<List<String>> rows;
  final List<String> tail; // đoạn sau bảng
  const Clause(this.title, this.lines,
      {this.header = const [],
      this.rows = const [],
      this.tail = const []});
}

class ContractDoc {
  final String title, no, dateLine;
  final List<String> basis;
  final List<MapEntry<String, String>> partyA, partyB;
  final String partyATitle, partyBTitle;
  final List<Clause> clauses;
  final String signA, signB, signNameA, signNameB;
  final String appendixTitle; // phụ lục in sau chữ ký (rỗng: không có)
  final List<String> appendixHeader;
  final List<List<String>> appendixRows;
  final bool plain; // báo giá: đề mục không đánh số "ĐIỀU"
  final List<List<String>> table; // TT, hạng mục, giá trị
  const ContractDoc({
    this.plain = false,
    this.table = const [],
    this.appendixTitle = '',
    this.appendixHeader = const [],
    this.appendixRows = const [],
    required this.title,
    required this.no,
    required this.dateLine,
    required this.basis,
    required this.partyATitle,
    required this.partyA,
    required this.partyBTitle,
    required this.partyB,
    required this.clauses,
    required this.signA,
    required this.signB,
    required this.signNameA,
    required this.signNameB,
  });
}

String fillTemplate(String t, Map<String, String> v) => t.replaceAllMapped(
    RegExp(r'\{\{(\w+)\}\}'), (m) => v[m[1]] ?? m[0]!);

List<String> _lines(String t) =>
    [for (final l in t.split('\n')) if (l.trim().isNotEmpty) l.trim()];

String _v(String s) => s.trim().isEmpty ? '................' : s.trim();
String _area(double v) => v.toStringAsFixed(2);
String fmt2(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
String _dotDate(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? '.../.../......' : dmyDate(d);
}

const contractKinds = ['Nhà phố', 'Biệt thự', 'Cải tạo, sửa chữa'];

// Quy định đặc thù theo loại công trình (chỉ thi công)
List<String> kindClauses(String kind) {
  switch (kind) {
    case 'Nhà phố':
      return [
        'Trước khi khởi công đào móng, hai bên phối hợp lập biên bản khảo sát, chụp ảnh (hoặc lập vi bằng) hiện trạng các công trình liền kề.',
        'Bên B gia cố vách hố đào, che chắn bụi, vật rơi và tuân thủ khung giờ vận chuyển vật tư theo quy định của địa phương. Nếu lỗi kỹ thuật thi công của Bên B gây nứt, lún nhà liền kề thì Bên B khắc phục hoặc bồi thường theo thực tế.',
      ];
    case 'Biệt thự':
      return [
        'Bên B lập biện pháp thi công chi tiết cho các hạng mục kỹ thuật phức tạp (tầng hầm, hồ bơi, hố thang máy, mái dốc, lợp ngói) trình Bên A phê duyệt trước khi triển khai.',
        'Với chi tiết phào chỉ mặt tiền, ốp đá khổ lớn và vật tư hoàn thiện cao cấp, Bên B làm mẫu (mock-up) tại công trường để Bên A kiểm tra, ký duyệt trước khi thi công đại trà.',
      ];
    case 'Cải tạo, sửa chữa':
      return [
        'Bên B tháo dỡ các hạng mục cũ theo bản vẽ hiện trạng, phá dỡ và vận chuyển xà bần ra khỏi công trình đúng quy định.',
        'Vật tư, thiết bị cũ có giá trị tái sử dụng được hai bên kiểm kê, lập biên bản bàn giao bảo quản.',
        'Nếu khi đục phá phát hiện kết cấu cũ xuống cấp, rò rỉ đường ống ngầm hoặc sai khác so với hồ sơ khảo sát, hai bên lập biên bản hiện trường để thống nhất phương án và chi phí phát sinh trước khi thực hiện.',
      ];
  }
  return [];
}

// Bảng vật tư cam kết của gói đang chọn (rỗng nếu chưa chọn gói hoặc gói không có bảng)
List<List<String>> materialRows(Project pr) {
  final t = cfg.text['Vật tư - ${pr.pack}'] ?? '';
  final rows = <List<String>>[];
  for (final l in _lines(t)) {
    final i = l.indexOf(';');
    final name = i < 0 ? l : l.substring(0, i).trim();
    final brand = i < 0 ? '' : l.substring(i + 1).trim();
    if (name.isNotEmpty) rows.add(['${rows.length + 1}', name, brand]);
  }
  return rows;
}

const materialHeader = ['STT', 'Hạng mục vật tư', 'Thương hiệu, quy cách'];

// Bảng giá trị hợp đồng: các dòng nội dung rồi các dòng cộng, chiết khấu, VAT, tổng
List<List<String>> valueRows(Project pr, bool design) {
  final rows = <List<String>>[];
  var n = 0;
  if (design && pr.activeServices.isNotEmpty) {
    for (final e in pr.activeServices) {
      rows.add([
        '${++n}',
        e.name,
        fmt2(e.qtyOf(pr.designArea)),
        e.unit,
        group(e.price),
        group(e.cost(pr.designArea)),
      ]);
    }
  } else if (design) {
    rows.add([
      '${++n}',
      pr.dtype.isEmpty ? 'Thiết kế công trình' : 'Thiết kế công trình - ${pr.dtype}',
      _area(pr.designArea),
      'm²',
      group(pr.designPrice),
      group(pr.designCost),
    ]);
  } else {
    final unit = pr.buildPrice * (1 + pr.surPct / 100);
    rows.add([
      '${++n}',
      pr.pack.isEmpty ? 'Thi công xây dựng' : 'Thi công xây dựng - ${pr.pack}',
      _area(pr.totalArea),
      'm²',
      group(unit),
      group(pr.buildCost),
    ]);
    for (final e in pr.extras) {
      rows.add(['${++n}', e.name, '1', 'Gói', group(e.amount), group(e.amount)]);
    }
  }
  final t = design ? pr.designTotals : pr.buildTotals;
  final o = design ? pr.dopt : pr.bopt;
  rows.add(['', 'Cộng tiền (trước chiết khấu và thuế)', '', '', '', group(t.subtotal)]);
  if (t.discount > 0) {
    rows.add([
      '',
      'Chiết khấu${o.byPct ? ' (${fmt(o.disc)}%)' : ''}',
      '',
      '',
      '',
      '-${group(t.discount)}'
    ]);
  }
  if (t.vat > 0) {
    rows.add(['', 'Thuế GTGT (VAT ${fmt(o.vat)}%)', '', '', '', group(t.vat)]);
  }
  if (t.rounded) {
    rows.add(['', 'TỔNG CỘNG', '', '', '', group(t.sum)]);
    rows.add(['', 'GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN) (VNĐ)', '', '', '', group(t.total)]);
  } else {
    rows.add(['', 'TỔNG GIÁ TRỊ HỢP ĐỒNG (VNĐ)', '', '', '', group(t.total)]);
  }
  return rows;
}

const valueHeader = [
  'STT',
  'Nội dung công việc',
  'Khối lượng',
  'ĐVT',
  'Đơn giá (VNĐ)',
  'Thành tiền (VNĐ)'
];

List<String> _payLines(List<PayStage> plan) => [
      for (final s in plan)
        'Đợt ${s.index + 1} (${fmt(s.pct)}%): ${money(s.amount)}, ${_lc(s.name)}.'
    ];

String _lc(String s) {
  final t = s.trim();
  if (t.isEmpty) return t;
  return t[0].toLowerCase() + t.substring(1);
}

ContractDoc buildContract(Project pr, Company co, bool design, [DateTime? now]) {
  final t = termsOf(pr, design, now);
  final c = contractOf(pr, design, now);
  final issued = DateTime.tryParse(c['date']!) ?? (now ?? DateTime.now());
  final totals = design ? pr.designTotals : pr.buildTotals;
  final plan = payPlan(pr, design);
  final days = c['days']!.trim().isEmpty ? '......' : c['days']!.trim();
  final quoteDate = dmy(t['date'] ?? '');
  final vars = {
    'tong': money(totals.total),
    'so_hd': c['no']!,
    'so_bao_gia': t['no'] ?? '',
    'ben_a': pr.customer,
    'ben_b': co.name,
    'bao_hanh_kc': c['wStruct']!,
    'bao_hanh_hoan_thien': c['wFinish']!,
  };

  String join(String a, String b) => [a, b].where((e) => e.trim().isNotEmpty).join(' / ');
  final partyA = <MapEntry<String, String>>[
    MapEntry('Ông/Bà (hoặc tổ chức)', _v(pr.customer)),
    MapEntry('CCCD / MST', _v(pr.idNo)),
    MapEntry('Ngày cấp / Nơi cấp', join(pr.idDate, pr.idPlace).isEmpty ? '................' : join(pr.idDate, pr.idPlace)),
    MapEntry('Địa chỉ thường trú', _v(pr.homeAddr)),
    MapEntry('Điện thoại', _v(pr.phone)),
    MapEntry('Email', _v(pr.email)),
  ];
  final bank = co.account.trim().isEmpty && co.bank.trim().isEmpty
      ? '................'
      : '${_v(co.account)} tại ${_v(co.bank)}';
  final partyB = <MapEntry<String, String>>[
    MapEntry('Tên đơn vị', _v(co.name.toUpperCase())),
    MapEntry('Mã số thuế', _v(co.taxId)),
    MapEntry('Địa chỉ trụ sở', _v(co.address)),
    MapEntry('Điện thoại', _v(co.phone)),
    MapEntry('Người đại diện', _v(co.rep)),
    MapEntry('Chức vụ', _v(co.repTitle)),
    MapEntry('Tài khoản số', bank),
  ];

  final basis = [
    for (final l in _lines(cfg.text[design ? 'Căn cứ HĐ thiết kế' : 'Căn cứ HĐ thi công'] ?? ''))
      'Căn cứ ${fillTemplate(l, vars)}'.replaceAll(RegExp(r'[;.]$'), '') + ';',
  ];
  if (!design) {
    basis.insert(
        basis.length > 1 ? basis.length - 1 : basis.length,
        'Căn cứ Giấy phép xây dựng số ${_v(pr.permit)};');
  }
  if (basis.isNotEmpty) {
    basis[basis.length - 1] = basis.last.replaceAll(RegExp(r';$'), '.');
  }

  final general = [
    for (final l in _lines(cfg.text[design ? 'Điều khoản chung HĐ thiết kế' : 'Điều khoản chung HĐ thi công'] ?? ''))
      fillTemplate(l, vars)
  ];
  final includes = _lines(t['in'] ?? '');
  final kindText = pr.kind.isEmpty ? '................' : pr.kind;
  final materials = design ? <List<String>>[] : materialRows(pr);
  final clauses = <Clause>[];

  if (design) {
    clauses.add(Clause('THÔNG TIN CÔNG TRÌNH VÀ PHẠM VI CÔNG VIỆC', [
      '1.1. Thông tin công trình:',
      '- Loại hình công trình: $kindText',
      '- Địa điểm xây dựng: ${_v(pr.address)}',
      '- Quy mô dự kiến: ${_v(pr.scale)}',
      '- Tổng diện tích thiết kế tạm tính: ${_area(pr.designArea)} m² (diện tích chính xác được quyết toán theo bản vẽ chốt mặt bằng).',
      '1.2. Phạm vi công việc${pr.dtype.isEmpty ? '' : ' (${pr.dtype})'}:',
      if (pr.activeServices.isNotEmpty)
        for (final e in pr.activeServices) ...[
          '- ${e.name}${e.scope.trim().isEmpty ? '' : ':'}',
          for (final l in _lines(e.scope)) '  + $l',
        ]
      else if (includes.isEmpty)
        '- Theo Báo giá thiết kế số ${t['no']}.'
      else
        for (final l in includes) '- $l',
      '1.3. Căn cứ giá: Báo giá thiết kế số ${t['no']} ngày $quoteDate.',
    ]));
    clauses.add(Clause('TIẾN ĐỘ THỰC HIỆN', [
      'Thời gian thực hiện dự kiến là $days ngày làm việc (không tính Chủ nhật, ngày lễ, Tết và thời gian chờ Bên A duyệt phương án).',
      'Bên A phản hồi, góp ý và ký duyệt phương án từng giai đoạn trong vòng 03 ngày làm việc kể từ khi nhận hồ sơ từ Bên B.',
    ]));
    clauses.add(Clause(
      'GIÁ TRỊ HỢP ĐỒNG VÀ PHƯƠNG THỨC THANH TOÁN',
      ['3.1. Giá trị hợp đồng:'],
      header: valueHeader,
      rows: valueRows(pr, design),
      tail: [
        'Bằng chữ: ${moneyWords(totals.total)}.',
        '3.2. Tiến độ thanh toán (tiền mặt hoặc chuyển khoản):',
        ..._payLines(plan),
      ],
    ));
    clauses.add(Clause('QUY ĐỊNH VỀ CHỈNH SỬA PHƯƠNG ÁN', [
      'Bên A được yêu cầu chỉnh sửa miễn phí tối đa 03 lần đối với phương án mặt bằng 2D và 03 lần đối với phối cảnh 3D, trên cơ sở nhiệm vụ thiết kế đã thống nhất ban đầu.',
      'Nếu Bên A thay đổi hoàn toàn quy mô (tăng, giảm tầng), đổi phong cách kiến trúc hoặc yêu cầu sửa lại hạng mục đã ký duyệt ở giai đoạn trước, hai bên thỏa thuận chi phí phát sinh và gia hạn tiến độ bằng phụ lục hợp đồng.',
    ]));
    clauses.add(Clause('QUYỀN VÀ NGHĨA VỤ CỦA HAI BÊN', [
      '5.1. Bên A (Chủ đầu tư):',
      '- Cung cấp đầy đủ hồ sơ pháp lý khu đất (giấy chứng nhận quyền sử dụng đất, chỉ giới xây dựng, bản vẽ hiện trạng) trước khi Bên B triển khai thiết kế.',
      '- Thanh toán đầy đủ, đúng hạn theo Điều 3. Không tự ý sửa đổi kết cấu chịu lực khi chưa có đồng ý bằng văn bản của Bên B; không sao chép, dùng hồ sơ thiết kế cho công trình khác.',
      '5.2. Bên B (Đơn vị tư vấn thiết kế):',
      '- Thiết kế bảo đảm thẩm mỹ, công năng, an toàn chịu lực và tuân thủ quy chuẩn, tiêu chuẩn xây dựng Việt Nam hiện hành.',
      '- Bảo mật thông tin của Bên A.',
    ]));
    clauses.add(Clause('PHẠT VI PHẠM, CHẤM DỨT HỢP ĐỒNG VÀ ĐIỀU KHOẢN CHUNG', general));
  } else {
    final special = kindClauses(pr.kind);
    clauses.add(Clause('NỘI DUNG, QUY MÔ VÀ PHẠM VI CÔNG VIỆC', [
      '1.1. Bên A giao cho Bên B thi công xây dựng công trình:',
      '- Loại công trình: $kindText',
      '- Địa điểm xây dựng: ${_v(pr.address)}',
      '- Quy mô xây dựng: ${_v(pr.scale)}',
      '- Tổng diện tích xây dựng quy đổi: ${_area(pr.totalArea)} m²',
      '- Hình thức thi công: ${pr.pack.isEmpty ? '................' : pr.pack}',
      '1.2. Phạm vi công việc của Bên B:',
      if (includes.isEmpty)
        '- Theo Báo giá thi công số ${t['no']}.'
      else
        for (final l in includes) '- $l',
      '- Vệ sinh công nghiệp sạch sẽ toàn bộ công trình trước khi nghiệm thu bàn giao.',
      '1.3. Không bao gồm: ${(t['out'] ?? '').isEmpty ? '................' : t['out']}',
      if (special.isNotEmpty) ...[
        '1.4. Quy định đặc thù đối với công trình ${pr.kind.toLowerCase()}:',
        for (final l in special) '- $l',
      ],
    ]));
    clauses.add(Clause('TIÊU CHUẨN KỸ THUẬT VÀ CHẤT LƯỢNG VẬT TƯ', [
      'Công trình thi công theo hồ sơ thiết kế bản vẽ thi công được duyệt và các Tiêu chuẩn Quốc gia (TCVN) hiện hành về xây dựng dân dụng.',
      'Vật tư đưa vào sử dụng đúng chủng loại, thương hiệu, quy cách đã cam kết trong Báo giá thi công số ${t['no']}${materials.isEmpty ? '' : ' và Phụ lục 01 kèm theo hợp đồng'}, mới 100%, có chứng chỉ xuất xưởng, CO-CQ theo quy định.',
      'Bên A có quyền kiểm tra đột xuất chất lượng vật tư tại công trường và từ chối nghiệm thu nếu vật tư không đúng cam kết. Bên B di dời vật tư không đạt chuẩn ra khỏi công trường trong vòng 24 giờ.',
    ]));
    clauses.add(Clause('THỜI GIAN VÀ TIẾN ĐỘ THỰC HIỆN', [
      'Ngày khởi công dự kiến: ${_dotDate(pr.start)} (sau khi Bên A bàn giao mặt bằng sạch và thanh toán đợt 1).',
      'Tổng thời gian thi công: $days ngày làm việc (không tính ngày nghỉ lễ, Tết theo quy định của Nhà nước).',
      'Ngày hoàn thành và bàn giao dự kiến: ${_dotDate(pr.end)}.',
      'Các trường hợp được gia hạn tiến độ: thiên tai, bão lũ, dịch bệnh bất khả kháng; Bên A chậm bàn giao mặt bằng, chậm phê duyệt mẫu vật tư hoặc yêu cầu thay đổi thiết kế làm tăng khối lượng công việc.',
    ]));
    clauses.add(Clause(
      'GIÁ TRỊ HỢP ĐỒNG VÀ PHƯƠNG THỨC THANH TOÁN',
      ['4.1. Giá trị hợp đồng (theo Báo giá thi công số ${t['no']} ngày $quoteDate):'],
      header: valueHeader,
      rows: valueRows(pr, design),
      tail: [
        'Bằng chữ: ${moneyWords(totals.total)}.',
        '4.2. Loại giá: giá hợp đồng trọn gói theo bản vẽ thiết kế và danh mục vật tư đã duyệt, không thay đổi trong suốt quá trình thi công, trừ phát sinh tăng, giảm khối lượng theo Điều 5.',
        '4.3. Tiến độ thanh toán, gắn với các mốc nghiệm thu thực tế tại công trường:',
        ..._payLines(plan),
        '4.4. Hình thức thanh toán: tiền mặt hoặc chuyển khoản vào tài khoản của Bên B trong vòng 03 ngày làm việc kể từ ngày hai bên ký biên bản nghiệm thu giai đoạn.',
      ],
    ));
    clauses.add(Clause('PHÁT SINH TĂNG, GIẢM KHỐI LƯỢNG', [
      'Mọi thay đổi, bổ sung hoặc cắt giảm hạng mục so với bản vẽ thiết kế gốc phải được hai bên thống nhất bằng văn bản hoặc phụ lục hợp đồng kèm bảng dự toán phát sinh trước khi thi công.',
      'Hạng mục chưa có trong dự toán thì hai bên thỏa thuận đơn giá theo mặt bằng thị trường tại thời điểm phát sinh.',
      'Giá trị phát sinh tăng, giảm được thanh toán hoặc khấu trừ vào đợt thanh toán kế tiếp hoặc khi quyết toán công trình.',
    ]));
    clauses.add(Clause('NGHIỆM THU, BÀN GIAO VÀ BẢO HÀNH', [
      'Nghiệm thu giai đoạn: Bên B thông báo cho Bên A (hoặc tư vấn giám sát của Bên A) trước 24 giờ để nghiệm thu các công việc khuất lấp (cốt thép móng, dầm, sàn, hệ thống ống âm tường, thử áp lực đường ống) trước khi chuyển bước thi công.',
      'Bảo hành kết cấu chịu lực: ${c['wStruct']} tháng. Bảo hành chống thấm và phần hoàn thiện do Bên B thực hiện: ${c['wFinish']} tháng. Thời hạn tính từ ngày ký biên bản bàn giao.',
      'Trong thời gian bảo hành, nếu có hư hỏng do lỗi kỹ thuật thi công hoặc vật tư của Bên B, Bên B khắc phục miễn phí trong vòng 48 giờ kể từ khi nhận thông báo của Bên A.',
    ]));
    clauses.add(Clause('QUYỀN, NGHĨA VỤ CÁC BÊN VÀ AN TOÀN LAO ĐỘNG', [
      '7.1. Bên A:',
      '- Bàn giao mặt bằng sạch, cung cấp nguồn điện, nước phục vụ thi công tại chân công trình; cử người đại diện giám sát và ký biên bản nghiệm thu kịp thời.',
      '- Thanh toán đầy đủ, đúng hạn cho Bên B theo Điều 4.',
      '7.2. Bên B:',
      '- Thi công đúng bản vẽ thiết kế, bảo đảm chất lượng, mỹ thuật và tiến độ cam kết; bố trí chỉ huy trưởng công trình có chuyên môn thường trực giám sát kỹ thuật.',
      '- Trang bị bảo hộ lao động, mua bảo hiểm tai nạn cho công nhân, đăng ký tạm trú cho người lao động, giữ gìn vệ sinh, an ninh trật tự khu vực xung quanh. Bên B chịu hoàn toàn trách nhiệm về an toàn lao động trong suốt quá trình thi công.',
    ]));
    clauses.add(Clause('PHẠT VI PHẠM, CHẤM DỨT HỢP ĐỒNG VÀ ĐIỀU KHOẢN CHUNG', general));
  }

  return ContractDoc(
    title: design
        ? 'HỢP ĐỒNG TƯ VẤN THIẾT KẾ CÔNG TRÌNH'
        : 'HỢP ĐỒNG THI CÔNG XÂY DỰNG CÔNG TRÌNH',
    no: c['no']!,
    dateLine:
        'Hôm nay, ngày ${two(issued.day)} tháng ${two(issued.month)} năm ${issued.year}, tại ${_v(c['place']!)}, chúng tôi gồm có:',
    basis: basis,
    partyATitle: design ? 'BÊN A (CHỦ ĐẦU TƯ):' : 'BÊN GIAO THẦU (CHỦ ĐẦU TƯ, GỌI TẮT LÀ BÊN A):',
    partyA: partyA,
    partyBTitle: design
        ? 'BÊN B (ĐƠN VỊ TƯ VẤN THIẾT KẾ):'
        : 'BÊN NHẬN THẦU (NHÀ THẦU THI CÔNG, GỌI TẮT LÀ BÊN B):',
    partyB: partyB,
    clauses: clauses,
    signA: design ? 'ĐẠI DIỆN BÊN A' : 'ĐẠI DIỆN BÊN A (CHỦ ĐẦU TƯ)',
    signB: design ? 'ĐẠI DIỆN BÊN B' : 'ĐẠI DIỆN BÊN B (NHÀ THẦU THI CÔNG)',
    signNameA: pr.customer,
    signNameB: co.rep,
    appendixTitle: materials.isEmpty
        ? ''
        : 'PHỤ LỤC 01: BẢNG VẬT TƯ CAM KẾT (${pr.pack.toUpperCase()})',
    appendixHeader: materialHeader,
    appendixRows: materials,
  );
}
