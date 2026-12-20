import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/config.dart';
import 'package:xaydung_calc/contract.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/quote_terms.dart';

// Công trình mẫu: tầng trệt 5 × 10 = 50 m², đơn giá 6.000.000 đ/m² → 300.000.000 đ
Project sample() => Project(id: 'abc1234', name: 'Nhà A', buildPrice: 6000000)
  ..items = [Item('Tầng trệt', 'rect', [5, 10], 1)]
  ..pack = 'Phần thô'
  ..customer = 'Nguyễn Văn A'
  ..idNo = '079090000000'
  ..homeAddr = '1 Đường A, TP.HCM'
  ..address = 'KDC Nam Long, Quận 7'
  ..kind = 'Nhà phố'
  ..scale = '1 trệt, 2 lầu';

Company co() => Company(
    name: 'Công ty Phát Tiến',
    taxId: '0318889999',
    rep: 'Trần Văn B',
    address: '128 Nguyễn Văn Linh');

String allText(ContractDoc d) => [
      ...d.basis,
      for (final r in [...d.partyA, ...d.partyB]) '${r.key}: ${r.value}',
      for (final c in d.clauses) ...[
        c.title,
        ...c.lines,
        for (final r in c.rows) r.join(' | '),
        ...c.tail,
      ],
    ].join('\n');

void main() {
  final d1 = DateTime(2026, 12, 18), d2 = DateTime(2027, 3, 5);

  test('đợt thanh toán mặc định: thi công 7 đợt, thiết kế 2 đợt, đều đủ 100%', () {
    final b = parsePayments(cfg.text['Đợt thanh toán']!);
    expect([for (final e in b) e.value], [15, 15, 30, 15, 15, 7, 3]);
    expect(cfg.paymentSum(), 100);
    expect(parsePayments(cfg.text['Đợt thanh toán thiết kế']!).length, 2);
    expect(cfg.paymentSum('Đợt thanh toán thiết kế'), 100);
  });

  test('cấu hình cũ 5 đợt mặc định được chuyển sang 7 đợt, bản tự sửa được giữ', () {
    const old =
        'Ký hợp đồng;20\nXong móng;20\nXong phần thô;30\nXong hoàn thiện;25\nBàn giao;5';
    final a = Config()..load({'text': {'Đợt thanh toán': old}});
    expect(parsePayments(a.text['Đợt thanh toán']!).length, 7);
    final b = Config()..load({'text': {'Đợt thanh toán': 'Ký;60\nXong;40'}});
    expect(b.text['Đợt thanh toán'], 'Ký;60\nXong;40');
  });

  test('payPlan chia tiền theo đợt và cộng lại đúng tổng', () {
    final pr = sample();
    final plan = payPlan(pr, false);
    expect(plan.length, 7);
    expect([for (final s in plan) s.amount],
        [45000000, 45000000, 90000000, 45000000, 45000000, 21000000, 9000000]);
    expect(plan.fold<double>(0, (a, s) => a + s.amount), pr.buildPayable);
    expect(plan.first.key, 'TC:0');
  });

  test('thu tiền theo đợt: gắn mã đợt, tách thiết kế và thi công', () {
    final pr = sample();
    pr.designItems
      ..clear()
      ..add(Item('Thiết kế', 'rect', [5, 10], 1));
    pr.designPrice = 100000; // 5.000.000 đ
    pr.receipts.add(Expense('Đợt 1', 45000000, 0, 'TC:0'));
    pr.receipts.add(Expense('Cọc thiết kế', 2500000, 0, 'TK:0'));
    pr.receipts.add(Expense('Thu cũ', 1000000, 0, 'Khác')); // chưa gắn đợt: tính vào thi công
    expect(paidTotal(pr, false), 46000000);
    expect(paidTotal(pr, true), 2500000);
    expect(payPlan(pr, false).first.done, true);
    expect(payPlan(pr, false)[1].done, false);
    expect(nextStage(pr, false)!.index, 1);
    expect(payPlan(pr, true).first.left, 0);
    expect(receivableOf(pr, false), 300000000 - 46000000);
    expect(pr.received, 48500000);
    expect(pr.receivable, 305000000 - 48500000);
  });

  test('sửa đợt thanh toán: chốt báo giá, báo giá và hợp đồng dùng chung', () {
    final pr = sample();
    setPayments(pr, false, 'Ký hợp đồng;60\nBàn giao;40', d1);
    expect(isFrozen(pr, false), true);
    final plan = payPlan(pr, false);
    expect([for (final s in plan) s.name], ['Ký hợp đồng', 'Bàn giao']);
    expect(plan[0].amount, 180000000);
    // đổi cấu hình sau đó không đổi đợt đã chốt
    final saved = Map.of(cfg.text);
    addTearDown(() => cfg.text
      ..clear()
      ..addAll(saved));
    cfg.text['Đợt thanh toán'] = 'Khác;100';
    expect(payPlan(pr, false).length, 2);
    final back = Project.fromJson(pr.toJson());
    expect(payPlan(back, false).length, 2);
  });

  test('payText bỏ ký tự phá định dạng và đọc lại được', () {
    final t = payText([MapEntry('Xong; móng\nlầu 1', 12.5), MapEntry('Bàn giao', 87.5)]);
    final back = parsePayments(t);
    expect(back.length, 2);
    expect(back[0].value, 12.5);
    expect(paySumOf(t), 100);
  });

  test('hợp đồng thiết kế: đúng nội dung đã chốt, không có mục đã bỏ', () {
    final pr = sample()..dtype = 'Loại 1';
    final doc = buildContract(pr, co(), true, d1);
    final all = allText(doc);
    expect(doc.title, 'HỢP ĐỒNG TƯ VẤN THIẾT KẾ CÔNG TRÌNH');
    expect(all.contains('Giám sát tác giả'), false);
    expect(all.contains('giám sát tác giả'), false);
    expect(all.contains('file gốc'), false);
    expect(all.contains('Đợt 1 (50%)'), true);
    expect(all.contains('Đợt 2 (50%)'), true);
    expect(all.contains('Nguyễn Văn A'), true);
    expect(all.contains('0318889999'), true);
    expect(doc.clauses.length, 6);
  });

  test('hợp đồng thi công: 7 đợt, bảo hành 12 tháng, tổng khớp báo giá', () {
    final pr = sample();
    final doc = buildContract(pr, co(), false, d1);
    final all = allText(doc);
    for (var i = 1; i <= 7; i++) {
      expect(all.contains('Đợt $i ('), true);
    }
    expect(all.contains('Đợt 1 (15%): 45.000.000 đ'), true);
    expect(all.contains('Đợt 6 (7%): 21.000.000 đ'), true);
    expect(all.contains('Đợt 7 (3%): 9.000.000 đ'), true);
    expect(all.contains('chống thấm và phần hoàn thiện do Bên B thực hiện: 12 tháng'), true);
    final value = doc.clauses.firstWhere((c) => c.rows.isNotEmpty);
    expect(value.rows.last.last, money(pr.buildPayable).replaceAll(' đ', ''));
    expect(all.contains(moneyWords(pr.buildPayable)), true);
    expect(all.contains('Báo giá thi công số ${termsOf(pr, false, d1)['no']}'), true);
  });

  test('quy định đặc thù theo loại công trình', () {
    final pr = sample();
    expect(allText(buildContract(pr, co(), false, d1)).contains('liền kề'), true);
    pr.kind = 'Biệt thự';
    expect(allText(buildContract(pr, co(), false, d1)).contains('mock-up'), true);
    pr.kind = 'Cải tạo, sửa chữa';
    expect(allText(buildContract(pr, co(), false, d1)).contains('tháo dỡ'), true);
    pr.kind = '';
    expect(allText(buildContract(pr, co(), false, d1)).contains('1.4.'), false);
  });

  test('chốt hợp đồng giữ số và ngày; lập lại lấy số mới', () {
    final pr = sample();
    freezeContract(pr, false, d1);
    final no = pr.bcon['no'];
    expect(contractOf(pr, false, d2)['no'], no);
    expect(contractOf(pr, false, d2)['date'], '2026-12-18');
    expect(isFrozen(pr, false), true); // báo giá chốt cùng lúc
    saveContract(pr, false, {'place': 'Văn phòng công ty', 'days': '180'});
    final back = Project.fromJson(pr.toJson());
    expect(contractOf(back, false, d2)['place'], 'Văn phòng công ty');
    expect(contractOf(back, false, d2)['days'], '180');
    reissueContract(pr, false);
    expect(contractFrozen(pr, false), false);
    expect(contractOf(pr, false, d2)['date'], '2027-03-05');
  });

  test('missingInfo báo thiếu rồi hết khi đủ thông tin', () {
    final empty = Project(id: 'x1', name: 'Trống');
    expect(missingInfo(empty, Company(), false).length >= 6, true);
    expect(missingInfo(sample(), co(), false), isEmpty);
    final bad = sample();
    setPayments(bad, false, 'A;60\nB;30', d1);
    expect(missingInfo(bad, co(), false).any((e) => e.contains('100%')), true);
  });

  test('thông tin công ty và chủ đầu tư lưu đọc lại đủ trường mới', () {
    final c = Company(
        name: 'A', taxId: '123', email: 'a@b.vn', website: 'b.vn',
        rep: 'Nguyễn B', repTitle: 'Giám đốc', bank: 'ACB', account: '999');
    final c2 = Company.fromJson(c.toJson());
    expect([c2.taxId, c2.email, c2.website, c2.rep, c2.bank, c2.account],
        ['123', 'a@b.vn', 'b.vn', 'Nguyễn B', 'ACB', '999']);
    expect(Company.fromJson({'name': 'Cũ'}).repTitle, 'Giám đốc'); // dữ liệu v2.x
    final pr = sample()
      ..idDate = '01/01/2020'
      ..idPlace = 'Cục CS'
      ..email = 'x@y.vn'
      ..permit = '12/GP';
    final p2 = Project.fromJson(pr.toJson());
    expect([p2.idNo, p2.idDate, p2.idPlace, p2.homeAddr, p2.email, p2.kind, p2.scale, p2.permit],
        ['079090000000', '01/01/2020', 'Cục CS', '1 Đường A, TP.HCM', 'x@y.vn', 'Nhà phố', '1 trệt, 2 lầu', '12/GP']);
    // dữ liệu cũ không có trường hợp đồng vẫn đọc được
    final old = Project.fromJson({'id': 'o1', 'name': 'Cũ'});
    expect(old.idNo, '');
    expect(old.dcon, isEmpty);
  });

  test('fillTemplate thay biến, giữ nguyên biến lạ', () {
    expect(fillTemplate('Tổng {{tong}} và {{la}}', {'tong': '1 đ'}), 'Tổng 1 đ và {{la}}');
  });
}
