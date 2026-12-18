import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/receipt.dart';

void main() {
  test('chuyển khoản đi', () {
    final r = parseReceipt('Giao dịch thành công\n5,000,000 VND\n'
        'Số tài khoản 0123456789\n17/12/2026 09:30\nNội dung\nTra tien cat');
    expect(r.amount, 5000000);
    expect(r.date, DateTime(2026, 12, 17));
    expect(r.note, 'Tra tien cat');
    expect(r.income, false);
  });
  test('tiền vào', () {
    final r = parseReceipt('Bạn nhận được +20.000.000đ');
    expect(r.amount, 20000000);
    expect(r.income, true);
  });
}
