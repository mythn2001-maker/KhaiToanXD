import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/config.dart';
import 'package:xaydung_calc/models.dart';
import 'package:xaydung_calc/quote_terms.dart';

void main() {
  final d1 = DateTime(2026, 12, 18), d2 = DateTime(2027, 3, 5);

  test('báo giá đã chốt không đổi khi sửa cấu hình', () {
    final saved = Map.of(cfg.text);
    addTearDown(() => cfg.text
      ..clear()
      ..addAll(saved));
    final pr = Project(id: 'abc1234', name: 'Nhà A')..pack = 'Phần thô';
    freezeQuote(pr, false, d1);
    final no = pr.bsnap['no'];
    cfg.text['Đợt thanh toán'] = 'Ký hợp đồng;100';
    cfg.text['Hiệu lực báo giá (ngày)'] = '99';
    final t = termsOf(pr, false, d2);
    expect(t['no'], no);
    expect(t['date'], '2026-12-18');
    expect(t['days'], '30');
    expect(parsePayments(t['pay']!).length, 6);
    // chưa chốt thì lấy theo hiện tại
    expect(termsOf(pr, true, d2)['date'], '2027-03-05');
  });

  test('lập lại báo giá lấy điều khoản mới', () {
    final pr = Project(id: 'abc1234', name: 'Nhà A');
    freezeQuote(pr, true, d1);
    expect(isFrozen(pr, true), true);
    reissueQuote(pr, true);
    expect(isFrozen(pr, true), false);
    freezeQuote(pr, true, d2);
    expect(pr.dsnap['date'], '2027-03-05');
  });

  test('bản chốt lưu và đọc lại qua JSON', () {
    final pr = Project(id: 'abc1234', name: 'Nhà A');
    freezeQuote(pr, false, d1);
    final back = Project.fromJson(pr.toJson());
    expect(back.bsnap, pr.bsnap);
    expect(back.dsnap, isEmpty);
  });

  test('báo giá thiết kế có đợt thanh toán mặc định 100%', () {
    expect(cfg.paymentSum('Đợt thanh toán thiết kế'), 100);
  });

  test('cấu hình đọc lại được mục tự thêm và mục đã xoá', () {
    final a = Config();
    a.coef.remove('Mái tôn');
    a.coef['Gara'] = 0.8;
    a.sur['Giếng trời'] = 1.5;
    final b = Config()..load(a.toJson());
    expect(b.coef.containsKey('Mái tôn'), false);
    expect(b.coef['Gara'], 0.8);
    expect(b.sur['Giếng trời'], 1.5);
  });

  test('reset về mặc định', () {
    final a = Config();
    a.coef['Gara'] = 0.8;
    a.coef.remove('Ban công');
    a.reset();
    expect(a.coef.containsKey('Gara'), false);
    expect(a.coef['Ban công'], 0.7);
  });
}
