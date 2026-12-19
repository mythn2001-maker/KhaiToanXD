import 'dart:math' as math;
import 'format.dart';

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
