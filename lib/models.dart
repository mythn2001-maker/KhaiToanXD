import 'dart:math' as math;

double p(String s) =>
    double.tryParse(s.trim().replaceAll(',', '.').replaceAll(' ', '')) ?? 0;

String fmt(double v) {
  if (!v.isFinite) return '0';
  final r = double.parse(v.toStringAsFixed(2)); // tránh 0.30000000000000004
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : '$r';
}

Map<String, String> _strMap(Object? v) =>
    v is Map ? {for (final e in v.entries) '${e.key}': '${e.value}'} : {};

// Lọc danh sách thợ từ sao lưu hoặc bộ nhớ: bỏ mục sai kiểu, thiếu tên
List<Map<String, String>> cleanWorkers(Object? raw) {
  final out = <Map<String, String>>[];
  if (raw is! List) return out;
  for (final e in raw) {
    if (e is! Map) continue;
    String s(Object? v) => v is String ? v.trim() : (v is num ? '$v' : '');
    // Tên bắt buộc phải là chuỗi; nghề/SĐT cho phép số (SĐT hay bị lưu dạng số)
    final rawName = e['n'];
    if (rawName is! String) continue;
    final n = rawName.trim();
    if (n.isEmpty) continue;
    out.add({'n': n, 'j': s(e['j']), 't': s(e['t'])});
  }
  return out;
}

String money(num v) {
  final s = v.round().abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '$b đ';
}

// Số tiền: dấu . , khoảng trắng chỉ để ngăn hàng nghìn
double pm(String s) =>
    double.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
String group(num v) => money(v).replaceAll(' đ', '');

String two(int n) => n.toString().padLeft(2, '0');
String dmyDate(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';
String dmy(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? 'Chưa chọn' : dmyDate(d);
}

// Đọc JSON an toàn: thiếu hoặc sai kiểu thì dùng giá trị mặc định
double _n(dynamic v, [double d = 0]) => v is num ? v.toDouble() : d;
int _i(dynamic v, [int d = 0]) => v is num ? v.toInt() : d;
String _s(dynamic v, [String d = '']) => v is String ? v : d;
List<T> _maps<T>(dynamic l, T Function(Map) f) => [
      if (l is List)
        for (final e in l)
          if (e is Map) f(e)
    ];

// Chia tổng tiền theo các đợt: làm tròn đến nghìn đồng.
// Nếu tổng tỷ lệ đúng 100% thì đợt cuối nhận phần còn lại để cộng lại khớp tổng.
double roundK(double v) => (v / 1000).round() * 1000.0;

List<double> splitPayments(double total, List<double> pcts) {
  final full = pcts.isNotEmpty &&
      (pcts.fold(0.0, (a, b) => a + b) - 100).abs() < 0.001;
  final out = <double>[];
  var used = 0.0;
  for (var i = 0; i < pcts.length; i++) {
    final last = i == pcts.length - 1;
    final v = (full && last) ? total - used : roundK(total * pcts[i] / 100);
    out.add(v);
    used += v;
  }
  return out;
}

// ───────── Số tiền bằng chữ ─────────

const _dg = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín'];

// full = true khi đã có nhóm lớn hơn đứng trước, cần đọc "không trăm", "lẻ"
String _read3(int n, {required bool full}) {
  final h = n ~/ 100, t = (n ~/ 10) % 10, u = n % 10;
  final w = <String>[];
  if (h > 0 || full) w.add('${_dg[h]} trăm');
  if (t == 0) {
    if (u > 0) {
      if (h > 0 || full) w.add('lẻ');
      w.add(_dg[u]);
    }
  } else if (t == 1) {
    w.add('mười');
    if (u > 0) w.add(u == 5 ? 'lăm' : _dg[u]);
  } else {
    w.add('${_dg[t]} mươi');
    if (u > 0) w.add(u == 1 ? 'mốt' : (u == 5 ? 'lăm' : _dg[u]));
  }
  return w.join(' ');
}

// 1234567891 -> "Một tỷ hai trăm ba mươi bốn triệu ... chín mươi mốt đồng chẵn"
String moneyWords(num v) {
  var n = v.round();
  if (n <= 0) return 'Không đồng';
  final g = <int>[];
  while (n > 0) {
    g.add(n % 1000);
    n ~/= 1000;
  }
  const names = ['', 'nghìn', 'triệu', 'tỷ'];
  String unit(int i) => i < 4 ? names[i] : '${names[i - 3]} tỷ';
  final parts = <String>[];
  for (var i = g.length - 1; i >= 0; i--) {
    if (g[i] == 0) continue;
    final s = _read3(g[i], full: parts.isNotEmpty);
    parts.add(unit(i).isEmpty ? s : '$s ${unit(i)}');
  }
  final text = parts.join(' ');
  return '${text[0].toUpperCase()}${text.substring(1)} đồng chẵn';
}

// ───────── Dự toán chi ─────────

const expenseCats = ['Vật tư', 'Nhân công', 'Thiết bị', 'Khác'];

enum BudgetLevel { none, ok, warn, over }

// none: chưa đặt dự toán; warn: đã chi từ 80% dự toán; over: chi vượt dự toán
BudgetLevel budgetLevel(double spent, double budget, {double warnAt = 0.8}) {
  if (budget <= 0) return BudgetLevel.none;
  if (spent > budget) return BudgetLevel.over;
  if (spent >= budget * warnAt) return BudgetLevel.warn;
  return BudgetLevel.ok;
}

// ───────── Chiết khấu và VAT ─────────

class QuoteOpt {
  bool byPct = true; // true: chiết khấu theo %, false: theo số tiền
  double disc = 0; // % hoặc đồng
  double vat = 0; // % VAT, 0 = không tính
  QuoteOpt();
  Map<String, dynamic> toJson() => {'bp': byPct, 'd': disc, 'v': vat};
  factory QuoteOpt.fromJson(dynamic j) {
    final o = QuoteOpt();
    if (j is Map) {
      o.byPct = j['bp'] is bool ? j['bp'] as bool : true;
      o.disc = _n(j['d']);
      o.vat = _n(j['v']);
    }
    return o;
  }
}

class QuoteTotals {
  final double subtotal, discount, vat, total;
  QuoteTotals(this.subtotal, this.discount, this.vat, this.total);
}

// Tổng tiền → trừ chiết khấu (không vượt quá tổng) → cộng VAT trên phần còn lại
QuoteTotals calcTotals(double subtotal, QuoteOpt o) {
  final cap = subtotal < 0 ? 0.0 : subtotal;
  var d = o.byPct ? subtotal * o.disc / 100 : o.disc;
  d = d < 0 ? 0 : (d > cap ? cap : d);
  d = d.roundToDouble();
  final after = subtotal - d;
  final v = (o.vat > 0 ? after * o.vat / 100 : 0.0).roundToDouble();
  return QuoteTotals(subtotal, d, v, after + v);
}

// ───────── Cách tính diện tích ─────────

List<List<double>> parsePoly(String s) {
  final pts = <List<double>>[];
  for (final line in s.split('\n')) {
    final parts =
        line.trim().split(RegExp(r'[\s;]+')).where((e) => e.isNotEmpty).toList();
    if (parts.length >= 2) {
      final x = double.tryParse(parts[0].replaceAll(',', '.'));
      final y = double.tryParse(parts[1].replaceAll(',', '.'));
      if (x != null && y != null) pts.add([x, y]);
    }
  }
  return pts;
}

double polyArea(String s) {
  final pts = parsePoly(s);
  if (pts.length < 3) return 0;
  var sum = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final a = pts[i], b = pts[(i + 1) % pts.length];
    sum += a[0] * b[1] - b[0] * a[1];
  }
  return sum.abs() / 2;
}

// type: rect | direct | trap | tri | poly
double calcBase(String type, List<double> v, String poly) {
  double g(int i) => i < v.length ? v[i] : 0;
  switch (type) {
    case 'direct':
      return g(0);
    case 'trap':
      return (g(0) + g(1)) / 2 * g(2);
    case 'tri':
      final a = g(0), b = g(1), c = g(2);
      final s = (a + b + c) / 2;
      final t = s * (s - a) * (s - b) * (s - c);
      return t > 0 ? math.sqrt(t) : 0;
    case 'poly':
      return polyArea(poly);
    default:
      return g(0) * g(1);
  }
}

String dimsText(String type, List<double> v, String poly) {
  String g(int i) => fmt(i < v.length ? v[i] : 0);
  switch (type) {
    case 'direct':
      return 'Nhập trực tiếp ${g(0)} m²';
    case 'trap':
      return 'Hình thang (${g(0)} + ${g(1)})/2 × ${g(2)}';
    case 'tri':
      return 'Tam giác ${g(0)} / ${g(1)} / ${g(2)}';
    case 'poly':
      return 'Đa giác ${parsePoly(poly).length} đỉnh';
    default:
      return '${g(0)} × ${g(1)}';
  }
}

// ───────── Dữ liệu ─────────

class Item {
  String name;
  String type;
  List<double> v;
  String poly;
  double k;
  Item(this.name, this.type, this.v, this.k, [this.poly = '']);

  double get base => calcBase(type, v, poly);
  double get area => base * k;
  String get dims => dimsText(type, v, poly);

  Map<String, dynamic> toJson() =>
      {'n': name, 't': type, 'v': v, 'p': poly, 'k': k};

  factory Item.fromJson(Map j) {
    final name = _s(j['n'], 'Hạng mục');
    if (j.containsKey('l')) {
      // dữ liệu bản cũ: dài × rộng
      return Item(name, 'rect', [_n(j['l']), _n(j['w'])], _n(j['k'], 1));
    }
    return Item(
        name,
        _s(j['t'], 'rect'),
        [
          if (j['v'] is List)
            for (final e in j['v']) _n(e)
        ],
        _n(j['k'], 1),
        _s(j['p']));
  }
}

class Extra {
  String name;
  double amount;
  Extra(this.name, this.amount);
  Map<String, dynamic> toJson() => {'n': name, 'a': amount};
  factory Extra.fromJson(Map j) =>
      Extra(_s(j['n'], 'Khoản khác'), _n(j['a']));
}

class Stage {
  String name;
  double pct;
  double w = 1; // tỷ trọng của giai đoạn trong tiến độ chung
  int start = 0, end = 0;
  Stage(this.name, this.pct);
  Map<String, dynamic> toJson() =>
      {'n': name, 'p': pct, 's': start, 'e': end, 'w': w};
  factory Stage.fromJson(Map j) {
    final w = _n(j['w'], 1);
    final p = _n(j['p']);
    return Stage(_s(j['n'], 'Giai đoạn'), p.isFinite ? p.clamp(0.0, 100.0).toDouble() : 0.0)
      ..start = _i(j['s'])
      ..end = _i(j['e'])
      ..w = w.isFinite && w > 0 ? w : 1;
  }
}

class Expense {
  String name;
  double amount;
  int date;
  String cat;
  Expense(this.name, this.amount, this.date, [this.cat = 'Khác']);
  Map<String, dynamic> toJson() => {'n': name, 'a': amount, 'd': date, 'c': cat};
  factory Expense.fromJson(Map j) => Expense(
      _s(j['n']), _n(j['a']), _i(j['d']), _s(j['c'], 'Khác'));
}

class Log {
  int date;
  String note, photo;
  Log(this.date, this.note, this.photo);
  Map<String, dynamic> toJson() => {'d': date, 't': note, 'f': photo};
  factory Log.fromJson(Map j) =>
      Log(_i(j['d']), _s(j['t']), _s(j['f']));
}

class Company {
  String name, address, phone, logo; // logo: base64
  Company({this.name = '', this.address = '', this.phone = '', this.logo = ''});
  Map<String, dynamic> toJson() =>
      {'name': name, 'address': address, 'phone': phone, 'logo': logo};
  factory Company.fromJson(Map? j) => Company(
      name: _s(j?['name']),
      address: _s(j?['address']),
      phone: _s(j?['phone']),
      logo: _s(j?['logo']));
}

class Project {
  String id, name, address, phone, start, end;
  double designPrice, buildPrice;
  List<Item> items;
  List<Extra> extras;
  List<Stage> stages;
  List<Expense> expenses;
  int updated;
  List<Expense> receipts = [];
  List<Log> logs = [];
  Map<String, double> qty = {}; // khối lượng công tác
  String customer = '', note = '';
  List<Item>? _design; // hạng mục thiết kế, tách khỏi thi công
  // Dữ liệu cũ: chép một lần từ danh sách chung, sau đó độc lập
  List<Item> get designItems =>
      _design ??= [for (final e in items) Item.fromJson(e.toJson())];
  double get designArea => designItems.fold(0.0, (a, e) => a + e.area);
  Map<String, String> dsnap = {}, bsnap = {}; // điều khoản đã chốt: thiết kế, thi công
  String pack = '', level = 'Trung bình', dtype = ''; // dtype: loại thiết kế
  Map<String, double> sur = {}, packs = {}; // chốt theo công trình
  QuoteOpt dopt = QuoteOpt(), bopt = QuoteOpt(); // chiết khấu, VAT: thiết kế, thi công
  Map<String, double> budget = {}; // dự toán chi theo nhóm (Vật tư, Nhân công...)

  Project({
    required this.id,
    this.name = '',
    this.address = '',
    this.phone = '',
    this.start = '',
    this.end = '',
    this.designPrice = 150000,
    this.buildPrice = 6500000,
    List<Item>? items,
    List<Extra>? extras,
    List<Stage>? stages,
    List<Expense>? expenses,
    int? updated,
  })  : items = items ?? [],
        extras = extras ?? [],
        stages = stages ?? [],
        expenses = expenses ?? [],
        updated = updated ?? DateTime.now().millisecondsSinceEpoch;

  double get totalArea => items.fold(0.0, (a, e) => a + e.area);
  double get designCost => designArea * designPrice;
  double get surPct => sur.values.fold(0.0, (a, e) => a + e);
  double get buildCost => totalArea * buildPrice * (1 + surPct / 100);
  double get extraCost => extras.fold(0.0, (a, e) => a + e.amount);
  double get buildTotal => buildCost + extraCost;
  double spentIn(String cat) =>
      expenses.where((e) => e.cat == cat).fold(0.0, (a, e) => a + e.amount);
  double get budgetTotal => budget.values.fold(0.0, (a, b) => a + (b > 0 ? b : 0));
  // Đã chi trong các nhóm có đặt dự toán
  double get spentBudgeted => [
        for (final c in budget.keys)
          if ((budget[c] ?? 0) > 0) spentIn(c)
      ].fold(0.0, (a, b) => a + b);
  BudgetLevel budgetLevelOf(String cat) =>
      budgetLevel(spentIn(cat), budget[cat] ?? 0);
  BudgetLevel get budgetLevelAll => budgetLevel(spentBudgeted, budgetTotal);
  // Các nhóm đã chi vượt dự toán, kèm số tiền vượt
  Map<String, double> get overBudget => {
        for (final c in budget.keys)
          if (budgetLevelOf(c) == BudgetLevel.over)
            c: spentIn(c) - (budget[c] ?? 0)
      };
  QuoteTotals get designTotals => calcTotals(designCost, dopt);
  QuoteTotals get buildTotals => calcTotals(buildTotal, bopt);
  double get designPayable => designTotals.total; // sau chiết khấu, đã gồm VAT
  double get buildPayable => buildTotals.total;
  double get spent => expenses.fold(0.0, (a, e) => a + e.amount);
  // Tiến độ chung có trọng số theo từng giai đoạn (mặc định bằng nhau)
  double get progress {
    final tw = stages.fold(0.0, (a, e) => a + e.w);
    if (tw <= 0) return 0;
    return stages.fold(0.0, (a, e) => a + e.pct * e.w) / tw;
  }
  String get title => name.isEmpty ? 'Chưa đặt tên' : name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'addr': address,
        'phone': phone,
        'start': start,
        'end': end,
        'dp': designPrice,
        'bp': buildPrice,
        'items': items.map((e) => e.toJson()).toList(),
        'extras': extras.map((e) => e.toJson()).toList(),
        'stages': stages.map((e) => e.toJson()).toList(),
        'expenses': expenses.map((e) => e.toJson()).toList(),
        'u': updated,
        'qty': qty,
        'receipts': receipts.map((e) => e.toJson()).toList(),
        'logs': logs.map((e) => e.toJson()).toList(),
        'pack': pack,
        'level': level,
        'dtype': dtype,
        'dsnap': dsnap,
        'bsnap': bsnap,
        'sur': sur,
        'packs': packs,
        'dopt': dopt.toJson(),
        'bopt': bopt.toJson(),
        'budget': budget,
        'cus': customer,
        'note': note,
        'ditems': designItems.map((e) => e.toJson()).toList(),
      };

  factory Project.fromJson(Map j) => Project(
        id: _s(j['id'], DateTime.now().microsecondsSinceEpoch.toString()),
        name: _s(j['name']),
        address: _s(j['addr']),
        phone: _s(j['phone']),
        start: _s(j['start']),
        end: _s(j['end']),
        designPrice: _n(j['dp'], 150000),
        buildPrice: _n(j['bp'], 6500000),
        items: _maps(j['items'], Item.fromJson),
        extras: _maps(j['extras'], Extra.fromJson),
        stages: _maps(j['stages'], Stage.fromJson),
        expenses: _maps(j['expenses'], Expense.fromJson),
        updated: j['u'] is num ? (j['u'] as num).toInt() : null,
      )
        ..receipts = _maps(j['receipts'], Expense.fromJson)
        ..logs = _maps(j['logs'], Log.fromJson)
        ..qty = _nums(j['qty'])
        ..pack = _s(j['pack'])
        ..dtype = _s(j['dtype'])
        ..dsnap = _strMap(j['dsnap'])
        ..bsnap = _strMap(j['bsnap'])
        ..level = _s(j['level'], 'Trung bình')
        ..sur = _nums(j['sur'])
        ..packs = _nums(j['packs'])
        ..dopt = QuoteOpt.fromJson(j['dopt'])
        ..bopt = QuoteOpt.fromJson(j['bopt'])
        ..budget = _nums(j['budget'])
        ..customer = _s(j['cus'])
        ..note = _s(j['note'])
        .._design = j['ditems'] is List ? _maps(j['ditems'], Item.fromJson) : null;

  static Map<String, double> _nums(dynamic m) => {
        if (m is Map)
          for (final e in m.entries)
            if (e.value is num) '${e.key}': (e.value as num).toDouble()
      };

  String quoteText(bool design) {
    final b = StringBuffer(
        design ? 'BÁO GIÁ THIẾT KẾ: $title\n' : 'BÁO GIÁ THI CÔNG: $title\n');
    for (final e in design ? designItems : items) {
      b.writeln(
          '- ${e.name}: ${e.dims} × hệ số ${fmt(e.k)} = ${e.area.toStringAsFixed(2)} m²');
    }
    b.writeln('Tổng diện tích: ${(design ? designArea : totalArea).toStringAsFixed(2)} m²');
    if (design) {
      b.writeln('Thiết kế (${money(designPrice)}/m²): ${money(designCost)}');
    } else {
      b.writeln('Thi công (${money(buildPrice)}/m²): ${money(buildCost)}');
      if (surPct > 0) b.writeln('Đã gồm phụ phí ${fmt(surPct)}%');
      for (final e in extras) {
        b.writeln('${e.name}: ${money(e.amount)}');
      }
    }
    final t = design ? designTotals : buildTotals;
    final o = design ? dopt : bopt;
    if (t.discount > 0) {
      b.writeln(
          'Chiết khấu${o.byPct ? ' (${fmt(o.disc)}%)' : ''}: -${money(t.discount)}');
    }
    if (t.vat > 0) b.writeln('VAT ${fmt(o.vat)}%: ${money(t.vat)}');
    b.writeln('TỔNG CỘNG: ${money(t.total)}');
    b.write('Bằng chữ: ${moneyWords(t.total)}.');
    return b.toString();
  }
}
