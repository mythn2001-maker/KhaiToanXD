
double p(String s) =>
    double.tryParse(s.trim().replaceAll(',', '.').replaceAll(' ', '')) ?? 0;

String fmt(double v) {
  if (!v.isFinite) return '0';
  final r = double.parse(v.toStringAsFixed(2)); // tránh 0.30000000000000004
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : '$r';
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

// Chia tổng tiền theo các đợt: mỗi đợt làm tròn đến `step` (mặc định 100.000 đ).
// Nếu tổng tỷ lệ đúng 100% thì đợt cuối nhận phần còn lại (cộng dồn phần lệch do làm tròn)
// để cộng lại khớp tổng.
const payRoundStep = 100000.0;

double roundK(double v) => (v / 1000).round() * 1000.0;

List<double> splitPayments(double total, List<double> pcts,
    {double step = payRoundStep}) {
  final full = pcts.isNotEmpty &&
      (pcts.fold(0.0, (a, b) => a + b) - 100).abs() < 0.001;
  final out = <double>[];
  var used = 0.0;
  for (var i = 0; i < pcts.length; i++) {
    final last = i == pcts.length - 1;
    final v = (full && last)
        ? total - used
        : (total * pcts[i] / 100 / step).round() * step;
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
