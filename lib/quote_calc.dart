import 'json_util.dart';

class QuoteOpt {
  bool byPct = true; // true: chiết khấu theo %, false: theo số tiền
  double disc = 0; // % hoặc đồng
  double vat = 0; // % VAT, 0 = không tính
  double round = 0; // bước làm tròn giá trị hợp đồng (đ): 0 = không, 100000, 1000000
  QuoteOpt();
  Map<String, dynamic> toJson() => {'bp': byPct, 'd': disc, 'v': vat, 'r': round};
  factory QuoteOpt.fromJson(dynamic j) {
    final o = QuoteOpt();
    if (j is Map) {
      o.byPct = j['bp'] is bool ? j['bp'] as bool : true;
      o.disc = jNum(j['d']);
      o.vat = jNum(j['v']);
      o.round = jNum(j['r']);
    }
    return o;
  }
}

class QuoteTotals {
  // total: giá trị cuối cùng (đã làm tròn nếu có chọn); sum: TỔNG CỘNG trước khi làm tròn
  final double subtotal, discount, vat, total, sum, step;
  QuoteTotals(this.subtotal, this.discount, this.vat, this.total,
      {double? sum, this.step = 0})
      : sum = sum ?? total;
  bool get rounded => step > 0;
}

// Làm tròn đến bội số gần nhất của [step] (step <= 0: giữ nguyên)
double roundTo(double v, double step) =>
    step > 0 ? (v / step).round() * step : v;

// Tổng tiền → trừ chiết khấu (không vượt quá tổng) → cộng VAT trên phần còn lại
// → TỔNG CỘNG → làm tròn (nếu chọn) thành Giá trị hợp đồng
QuoteTotals calcTotals(double subtotal, QuoteOpt o) {
  final cap = subtotal < 0 ? 0.0 : subtotal;
  var d = o.byPct ? subtotal * o.disc / 100 : o.disc;
  d = d < 0 ? 0 : (d > cap ? cap : d);
  d = d.roundToDouble();
  final after = subtotal - d;
  final v = (o.vat > 0 ? after * o.vat / 100 : 0.0).roundToDouble();
  final sum = after + v;
  final step = o.round > 0 ? o.round : 0.0;
  return QuoteTotals(subtotal, d, v, roundTo(sum, step), sum: sum, step: step);
}

// ───────── Cách tính diện tích ─────────

// Các mức làm tròn cho người dùng chọn
const roundSteps = <String, double>{
  'Không làm tròn': 0,
  'Hàng trăm nghìn': 100000,
  'Hàng triệu': 1000000,
};
