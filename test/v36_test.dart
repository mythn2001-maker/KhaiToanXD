import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/models.dart' hide group;

void main() {
  test('không chọn làm tròn thì giá trị hợp đồng bằng TỔNG CỘNG', () {
    final t = calcTotals(14560000, QuoteOpt()..vat = 10);
    expect(t.rounded, false);
    expect(t.sum, 16016000);
    expect(t.total, 16016000);
  });

  test('thiết kế làm tròn hàng trăm nghìn: 16.016.000 -> 16.000.000', () {
    final t = calcTotals(14560000, QuoteOpt()..vat = 10..round = 100000);
    expect(t.rounded, true);
    expect(t.sum, 16016000);
    expect(t.total, 16000000);
  });

  test('thi công làm tròn hàng triệu: 1.102.295.700 -> 1.102.000.000', () {
    final t = calcTotals(1002087000, QuoteOpt()..vat = 10..round = 1000000);
    expect(t.sum, 1102295700);
    expect(t.total, 1102000000);
    expect(moneyWords(t.total),
        'Một tỷ một trăm lẻ hai triệu đồng chẵn');
  });

  test('làm tròn lên khi phần lẻ từ một nửa trở lên', () {
    final t = calcTotals(16550000, QuoteOpt()..round = 100000);
    expect(t.total, 16600000);
  });

  test('mức làm tròn được lưu và đọc lại, dữ liệu cũ mặc định không làm tròn', () {
    final o = QuoteOpt()..round = 1000000;
    final back = QuoteOpt.fromJson(jsonDecode(jsonEncode(o.toJson())));
    expect(back.round, 1000000);
    expect(QuoteOpt.fromJson({'bp': true, 'd': 0, 'v': 10}).round, 0);
  });

  test('chia đợt lấy tổng đã làm tròn, phần lẻ dồn vào đợt cuối', () {
    final t = calcTotals(1002087000, QuoteOpt()..vat = 10..round = 1000000);
    final a = splitPayments(t.total, [30, 30, 30, 10]);
    expect(a.fold(0.0, (x, y) => x + y), t.total);
    expect(a[0], 330600000);
    expect(a.last, t.total - a[0] - a[1] - a[2]);
  });

  test('chia đợt khi tổng không tròn: đợt cuối nhận phần dư để cộng khớp', () {
    final a = splitPayments(16000000, [33, 33, 34]);
    expect(a.fold(0.0, (x, y) => x + y), 16000000);
  });
}
