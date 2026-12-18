import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/store.dart';

void main() {
  group('số tiền bằng chữ', () {
    test('không', () => expect(moneyWords(0), 'Không đồng'));
    test('đơn vị', () => expect(moneyWords(5), 'Năm đồng chẵn'));
    test('mười lăm', () => expect(moneyWords(15), 'Mười lăm đồng chẵn'));
    test('hai mươi mốt', () => expect(moneyWords(21), 'Hai mươi mốt đồng chẵn'));
    test('hai mươi lăm', () => expect(moneyWords(25), 'Hai mươi lăm đồng chẵn'));
    test('lẻ', () => expect(moneyWords(105), 'Một trăm lẻ năm đồng chẵn'));
    test('sáu triệu rưỡi',
        () => expect(moneyWords(6500000), 'Sáu triệu năm trăm nghìn đồng chẵn'));
    test('không trăm lẻ giữa các nhóm',
        () => expect(moneyWords(1000005), 'Một triệu không trăm lẻ năm đồng chẵn'));
    test('nhóm giữa có số mười',
        () => expect(moneyWords(1010), 'Một nghìn không trăm mười đồng chẵn'));
    test('một nghìn lẻ một',
        () => expect(moneyWords(1001), 'Một nghìn không trăm lẻ một đồng chẵn'));
    test(
        'số lớn',
        () => expect(
            moneyWords(1234567891),
            'Một tỷ hai trăm ba mươi bốn triệu năm trăm sáu mươi bảy nghìn '
            'tám trăm chín mươi mốt đồng chẵn'));
    test('nghìn tỷ',
        () => expect(moneyWords(2000000000000), 'Hai nghìn tỷ đồng chẵn'));
    test('số âm coi như không', () => expect(moneyWords(-5), 'Không đồng'));
  });

  group('chiết khấu và VAT', () {
    test('không chiết khấu, không VAT', () {
      final t = calcTotals(1000000, QuoteOpt());
      expect(t.total, 1000000);
      expect(t.discount, 0);
      expect(t.vat, 0);
    });
    test('chiết khấu theo %', () {
      final t = calcTotals(1000000, QuoteOpt()..disc = 5);
      expect(t.discount, 50000);
      expect(t.total, 950000);
    });
    test('chiết khấu theo số tiền', () {
      final t = calcTotals(
          1000000,
          QuoteOpt()
            ..byPct = false
            ..disc = 120000);
      expect(t.total, 880000);
    });
    test('VAT tính trên phần sau chiết khấu', () {
      final t = calcTotals(
          1000000,
          QuoteOpt()
            ..disc = 10
            ..vat = 10);
      expect(t.discount, 100000);
      expect(t.vat, 90000);
      expect(t.total, 990000);
    });
    test('chiết khấu không vượt quá tổng', () {
      final t = calcTotals(
          500000,
          QuoteOpt()
            ..byPct = false
            ..disc = 900000);
      expect(t.discount, 500000);
      expect(t.total, 0);
    });
    test('chiết khấu âm bị bỏ qua', () {
      final t = calcTotals(1000000, QuoteOpt()..disc = -5);
      expect(t.total, 1000000);
    });
    test('tổng bằng 0', () => expect(calcTotals(0, QuoteOpt()..vat = 10).total, 0));
    test('đọc ghi lại giữ nguyên', () {
      final o = QuoteOpt()
        ..byPct = false
        ..disc = 250000
        ..vat = 8;
      final b = QuoteOpt.fromJson(jsonDecode(jsonEncode(o.toJson())));
      expect(b.byPct, false);
      expect(b.disc, 250000);
      expect(b.vat, 8);
    });
    test('dữ liệu cũ không có chiết khấu', () {
      final o = QuoteOpt.fromJson(null);
      expect(o.byPct, true);
      expect(o.disc, 0);
      expect(o.vat, 0);
    });
  });

  group('công trình có chiết khấu và VAT', () {
    Project make() => Project(id: 'p', name: 'Nhà A', items: [
          Item('Tầng 1', 'rect', [10, 10], 1)
        ], buildPrice: 5000000, designPrice: 100000);
    test('mặc định giống trước', () {
      final pr = make();
      expect(pr.buildPayable, pr.buildTotal);
      expect(pr.designPayable, pr.designCost);
    });
    test('thiết kế và thi công có thiết lập riêng', () {
      final pr = make();
      pr.bopt.vat = 10;
      pr.dopt.disc = 10;
      expect(pr.buildPayable, closeTo(500000000 * 1.1, 1e-6));
      expect(pr.designPayable, closeTo(10000000 * 0.9, 1e-6));
    });
    test('lưu và đọc lại', () {
      final pr = make();
      pr.bopt.vat = 8;
      pr.dopt
        ..byPct = false
        ..disc = 1000000;
      final back = Project.fromJson(jsonDecode(jsonEncode(pr.toJson())));
      expect(back.bopt.vat, 8);
      expect(back.dopt.byPct, false);
      expect(back.dopt.disc, 1000000);
    });
    test('văn bản sao chép có chiết khấu, VAT và bằng chữ', () {
      final pr = make();
      pr.bopt
        ..disc = 10
        ..vat = 10;
      final tx = pr.quoteText(false);
      expect(tx.contains('Chiết khấu (10%): -50.000.000 đ'), true);
      expect(tx.contains('VAT 10%: 45.000.000 đ'), true);
      expect(tx.contains('TỔNG CỘNG: 495.000.000 đ'), true);
      expect(tx.contains('Bằng chữ: Bốn trăm chín mươi lăm triệu đồng chẵn.'), true);
    });
    test('văn bản thiết kế không có dòng chiết khấu khi không dùng', () {
      final tx = make().quoteText(true);
      expect(tx.contains('Chiết khấu'), false);
      expect(tx.contains('VAT'), false);
      expect(tx.contains('TỔNG CỘNG: 10.000.000 đ'), true);
    });
    test('chia đợt theo tổng đã gồm VAT', () {
      final pr = make()..bopt.vat = 10;
      final a = splitPayments(pr.buildPayable, [50, 50]);
      expect(a.fold(0.0, (x, y) => x + y), pr.buildPayable);
    });
  });

  group('dọn khóa cũ trong SharedPreferences', () {
    final keys = [
      'projects_v2',
      'company',
      'config',
      'workers',
      'projects_v2_loi_123',
    ];
    test('khi dữ liệu đã an toàn', () {
      final d = legacyKeysToRemove(keys, projectsSafe: true, companySafe: true);
      expect(d, ['projects_v2', 'company', 'projects_v2_loi_123']);
    });
    test('chưa an toàn thì không xoá gì', () {
      final d = legacyKeysToRemove(keys, projectsSafe: false, companySafe: false);
      expect(d, isEmpty);
    });
    test('chỉ công ty an toàn', () {
      final d = legacyKeysToRemove(keys, projectsSafe: false, companySafe: true);
      expect(d, ['company']);
    });
    test('không động đến config và danh bạ thợ', () {
      final d = legacyKeysToRemove(['config', 'workers'],
          projectsSafe: true, companySafe: true);
      expect(d, isEmpty);
    });
  });
}
