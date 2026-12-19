import 'json_util.dart';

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
      o.disc = jNum(j['d']);
      o.vat = jNum(j['v']);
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
