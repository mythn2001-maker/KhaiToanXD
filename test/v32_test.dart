import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/config.dart';
import 'package:xaydung_calc/contract.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/numbering.dart';
import 'package:xaydung_calc/quote_terms.dart';
import 'package:xaydung_calc/reminders.dart';

Project mk(String id, {double price = 6000000}) =>
    Project(id: id, name: 'CT $id', buildPrice: price)
      ..items = [Item('Tầng trệt', 'rect', [5, 10], 1)];

void main() {
  final d1 = DateTime(2026, 12, 19, 9);

  void restore() {
    allProjects = () => const [];
  }

  test('renderNo thay biến, số thứ tự thêm số 0', () {
    expect(renderNo('{n2}/{yyyy}/BG-TK', n: 1, now: d1, id: 'ab12'), '01/2026/BG-TK');
    expect(renderNo('BG{n3}-{yy}{mm}{dd}-{id}', n: 12, now: d1, id: 'ab12'), 'BG012-261219-ab12');
    expect(renderNo('{n}', n: 7, now: d1, id: 'x'), '7');
    expect(renderNo('Không biến', n: 1, now: d1, id: 'x'), 'Không biến');
  });

  test('nextSeq lấy số lớn nhất đã dùng trong năm rồi cộng 1', () {
    const t = '{n2}/{yyyy}/BG-TK';
    expect(nextSeq(t, d1, const []), 1);
    expect(nextSeq(t, d1, ['01/2026/BG-TK', '07/2026/BG-TK', '03/2026/BG-TK']), 8);
    // số của năm khác hoặc mẫu khác không tính: sang năm mới bắt đầu lại từ 1
    expect(nextSeq(t, d1, ['09/2025/BG-TK', 'TK-261218-ab12']), 1);
    expect(nextSeq(t, DateTime(2027, 1, 5), ['07/2026/BG-TK']), 1);
    expect(nextSeq('TK-{yy}{mm}{dd}-{id}', d1, ['TK-261219-ab12']), 1); // không có {n}
  });

  test('số báo giá theo mẫu tăng dần giữa các công trình, bản chốt giữ nguyên', () {
    final saved = Map.of(cfg.text);
    addTearDown(() {
      cfg.text
        ..clear()
        ..addAll(saved);
      restore();
    });
    cfg.text['Mẫu số báo giá thi công'] = '{n2}/{yyyy}/BG-TC';
    final a = mk('aaaa1111'), b = mk('bbbb2222'), c = mk('cccc3333');
    allProjects = () => [a, b, c];
    expect(termsOf(a, false, d1)['no'], '01/2026/BG-TC');
    freezeQuote(a, false, d1);
    expect(a.bsnap['no'], '01/2026/BG-TC');
    expect(termsOf(b, false, d1)['no'], '02/2026/BG-TC');
    freezeQuote(b, false, d1);
    expect(termsOf(c, false, d1)['no'], '03/2026/BG-TC');
    // đổi mẫu sau đó không đổi số đã chốt
    cfg.text['Mẫu số báo giá thi công'] = 'X-{n}';
    expect(termsOf(a, false, d1)['no'], '01/2026/BG-TC');
    // báo giá thiết kế đếm riêng
    expect(termsOf(a, true, d1)['no'].toString().startsWith('TK-'), true);
  });

  test('mẫu mặc định giữ dạng số cũ; số hợp đồng cũng theo mẫu', () {
    final saved = Map.of(cfg.text);
    addTearDown(() {
      cfg.text
        ..clear()
        ..addAll(saved);
      restore();
    });
    final a = mk('aaaa1111');
    expect(termsOf(a, false, d1)['no'], 'TC-261219-1111');
    expect(termsOf(a, true, d1)['no'], 'TK-261219-1111');
    expect(contractOf(a, false, d1)['no'], 'HĐTC-261219-1111');
    cfg.text['Mẫu số hợp đồng thi công'] = '{n3}/{yyyy}/HĐTC';
    final b = mk('bbbb2222');
    allProjects = () => [a, b];
    freezeContract(a, false, d1);
    expect(a.bcon['no'], '001/2026/HĐTC');
    expect(contractOf(b, false, d1)['no'], '002/2026/HĐTC');
  });

  test('hạn thu: đặt, quá hạn, xoá, bỏ khi đợt không còn', () {
    final pr = mk('aaaa1111');
    final now = DateTime(2026, 12, 19, 9);
    setDue(pr, 'TC:0', DateTime(2026, 12, 10));
    setDue(pr, 'TC:1', DateTime(2026, 12, 30));
    final plan = payPlan(pr, false);
    expect(plan[0].due, '2026-12-10');
    expect(plan[0].overdue(now), true);
    expect(plan[1].overdue(now), false);
    expect(plan[2].overdue(now), false); // chưa đặt hạn
    expect(overdueAmount(pr, now), plan[0].amount);
    pr.receipts.add(Expense('Đợt 1', plan[0].amount, 0, 'TC:0'));
    expect(payPlan(pr, false)[0].overdue(now), false); // thu đủ thì hết quá hạn
    expect(overdueAmount(pr, now), 0);
    setDue(pr, 'TC:1', null);
    expect(pr.pdue.containsKey('TC:1'), false);
    setDue(pr, 'TC:4', DateTime(2027, 1, 1));
    setPayments(pr, false, 'A;50\nB;50', now); // còn 2 đợt: hạn đợt 5 bị bỏ
    expect(pr.pdue.containsKey('TC:4'), false);
    expect(pr.pdue.containsKey('TC:0'), true);
    final back = Project.fromJson(pr.toJson());
    expect(back.pdue['TC:0'], '2026-12-10');
  });

  test('nhắc việc có đợt thanh toán đến hạn và quá hạn', () {
    final pr = mk('aaaa1111');
    final now = DateTime(2026, 12, 19, 7); // trước giờ nhắc 8h
    setDue(pr, 'TC:0', DateTime(2026, 12, 20)); // ngày mai
    setDue(pr, 'TC:1', DateTime(2026, 12, 10)); // quá hạn
    final plan = payPlan(pr, false);
    final rs = planReminders([pr], now);
    final txt = [for (final r in rs) '${r.title} | ${r.body}'].join('\n');
    expect(txt.contains('Thu đợt 1 thi công (${money(plan[0].left)}) vào ngày mai (20/12)'), true);
    expect(txt.contains('Thu đợt 1 thi công (${money(plan[0].left)}) hôm nay (20/12)'), true);
    expect(txt.contains('Đợt 2 thi công quá hạn thu 9 ngày'), true);
    // thu đủ đợt 1 thì hết nhắc đợt 1
    pr.receipts.add(Expense('Đợt 1', plan[0].amount, 0, 'TC:0'));
    final txt2 = [for (final r in planReminders([pr], now)) r.body].join('\n');
    expect(txt2.contains('Thu đợt 1'), false);
    expect(txt2.contains('Đợt 2 thi công quá hạn'), true);
  });

  test('bộ cấu hình: lưu, dùng, cập nhật, xoá và lưu đọc lại', () {
    final c = Config();
    c.packs[c.packs.keys.first] = 5000000;
    c.text['Hiệu lực báo giá (ngày)'] = '15';
    c.saveProfile('Nhà phố');
    c.packs[c.packs.keys.first] = 9000000;
    c.text['Hiệu lực báo giá (ngày)'] = '30';
    c.saveProfile('Biệt thự');
    expect(c.profiles.keys.toList(), ['Nhà phố', 'Biệt thự']);
    expect(c.applyProfile('Nhà phố'), true);
    expect(c.packs[c.packs.keys.first], 5000000);
    expect(c.text['Hiệu lực báo giá (ngày)'], '15');
    expect(c.profiles.length, 2); // dùng bộ không làm mất các bộ khác
    // bộ lưu tách hẳn khỏi cấu hình đang dùng
    c.packs[c.packs.keys.first] = 1;
    expect(c.profiles['Nhà phố']!['packs'][c.packs.keys.first], 5000000);
    // đọc lại từ JSON
    final d = Config()..load(c.toJson());
    expect(d.profiles.keys.toList(), ['Nhà phố', 'Biệt thự']);
    expect(d.applyProfile('Biệt thự'), true);
    expect(d.packs[d.packs.keys.first], 9000000);
    expect(d.applyProfile('Không có'), false);
    // khôi phục mặc định không xoá các bộ đã lưu
    d.reset();
    expect(d.profiles.length, 2);
    expect(Config().toJson().containsKey('profiles'), false);
  });
}
