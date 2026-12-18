import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/quick_gen.dart';
import 'package:xaydung_calc/reminders.dart';

const coef = {
  'Móng băng': 0.5,
  'Tầng hầm': 1.5,
  'Tầng trệt': 1.0,
  'Lầu': 1.0,
  'Sân thượng': 0.5,
  'Mái BTCT': 0.5,
};

void main() {
  group('tạo nhanh hạng mục', () {
    test('nhà 1 trệt 2 lầu, móng băng, mái BTCT', () {
      final l = quickItems(
          length: 5, width: 20, lau: 2, foundation: 'Móng băng', roof: 'Mái BTCT', coef: coef);
      expect(l.map((e) => e.name).toList(),
          ['Móng băng', 'Tầng trệt', 'Lầu 1', 'Lầu 2', 'Mái BTCT']);
      expect(l.map((e) => e.k).toList(), [0.5, 1.0, 1.0, 1.0, 0.5]);
      expect(l.fold(0.0, (a, e) => a + e.area), closeTo(100 * (0.5 + 1 + 1 + 1 + 0.5), 1e-9));
    });
    test('đủ hầm, sân thượng', () {
      final l = quickItems(
          length: 4, width: 10, lau: 1, basement: true, terrace: true, coef: coef);
      expect(l.map((e) => e.name).toList(),
          ['Tầng hầm', 'Tầng trệt', 'Lầu 1', 'Sân thượng']);
      expect(l.first.area, closeTo(60, 1e-9));
    });
    test('không có lầu, không móng, không mái', () {
      final l = quickItems(length: 5, width: 5, coef: coef);
      expect(l.length, 1);
      expect(l.first.name, 'Tầng trệt');
    });
    test('kích thước không hợp lệ', () {
      expect(quickItems(length: 0, width: 5, coef: coef), isEmpty);
      expect(quickItems(length: 5, width: -1, coef: coef), isEmpty);
    });
    test('thiếu hệ số thì dùng 1', () {
      final l = quickItems(length: 2, width: 3, foundation: 'Móng lạ', coef: {});
      expect(l.first.k, 1);
    });
    test('số lầu bị giới hạn', () {
      final l = quickItems(length: 2, width: 2, lau: 500, coef: coef);
      expect(l.length, 31);
      expect(quickItems(length: 2, width: 2, lau: -3, coef: coef).length, 1);
    });
    test('hạng mục lưu và đọc lại được', () {
      final l = quickItems(length: 5, width: 20, lau: 1, coef: coef);
      final back = Item.fromJson(jsonDecode(jsonEncode(l[1].toJson())));
      expect(back.area, l[1].area);
    });
  });

  group('dự toán chi', () {
    test('các mức cảnh báo', () {
      expect(budgetLevel(10, 0), BudgetLevel.none);
      expect(budgetLevel(10, 100), BudgetLevel.ok);
      expect(budgetLevel(80, 100), BudgetLevel.warn);
      expect(budgetLevel(100, 100), BudgetLevel.warn);
      expect(budgetLevel(100.5, 100), BudgetLevel.over);
    });
    Project make() {
      final p = Project(id: 'p', name: 'A');
      p.expenses.addAll([
        Expense('Xi măng', 60, 0, 'Vật tư'),
        Expense('Cát', 50, 0, 'Vật tư'),
        Expense('Thợ hồ', 30, 0, 'Nhân công'),
        Expense('Lặt vặt', 5, 0, 'Khác'),
      ]);
      return p;
    }

    test('chi theo nhóm', () {
      final p = make();
      expect(p.spentIn('Vật tư'), 110);
      expect(p.spentIn('Thiết bị'), 0);
    });
    test('vượt dự toán nhóm', () {
      final p = make()..budget = {'Vật tư': 100, 'Nhân công': 100};
      expect(p.budgetLevelOf('Vật tư'), BudgetLevel.over);
      expect(p.budgetLevelOf('Nhân công'), BudgetLevel.ok);
      expect(p.overBudget, {'Vật tư': 10});
    });
    test('nhóm chưa đặt dự toán thì không cảnh báo', () {
      final p = make()..budget = {'Vật tư': 200};
      expect(p.budgetLevelOf('Khác'), BudgetLevel.none);
      expect(p.overBudget, isEmpty);
    });
    test('tổng chỉ tính nhóm có dự toán', () {
      final p = make()..budget = {'Vật tư': 200, 'Nhân công': 0};
      expect(p.budgetTotal, 200);
      expect(p.spentBudgeted, 110);
      expect(p.budgetLevelAll, BudgetLevel.ok);
    });
    test('mức chung theo tổng', () {
      final p = make()..budget = {'Vật tư': 100, 'Nhân công': 30};
      expect(p.budgetLevelAll, BudgetLevel.over); // 140 / 130
    });
    test('lưu và đọc lại', () {
      final p = make()..budget = {'Vật tư': 500000, 'Nhân công': 300000};
      final b = Project.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(b.budget, {'Vật tư': 500000, 'Nhân công': 300000});
    });
    test('dữ liệu cũ không có dự toán', () {
      expect(Project.fromJson({'name': 'x'}).budget, isEmpty);
    });
  });

  group('lập lịch nhắc việc', () {
    final now = DateTime(2026, 12, 17, 9); // 9 giờ sáng
    int stageEnd(DateTime d) => d.millisecondsSinceEpoch;
    Project proj({List<Stage>? stages, String start = '', String end = ''}) =>
        Project(id: 'p', name: 'Nhà A', stages: stages ?? [], start: start, end: end);

    test('giai đoạn đến hạn ngày mai: nhắc đúng ngày và trước 1 ngày chưa qua giờ', () {
      final st = Stage('Móng', 20)..end = stageEnd(DateTime(2026, 12, 19));
      final r = planReminders([proj(stages: [st])], now);
      expect(r.length, 2);
      expect(r[0].when, DateTime(2026, 12, 18, 8));
      expect(r[0].body.contains('ngày mai'), true);
      expect(r[1].when, DateTime(2026, 12, 19, 8));
      expect(r[1].body.contains('hôm nay'), true);
      expect(r[0].title, 'Nhắc việc · Nhà A');
    });
    test('đến hạn hôm nay nhưng đã qua giờ nhắc thì bỏ', () {
      final st = Stage('Móng', 20)..end = stageEnd(DateTime(2026, 12, 17));
      expect(planReminders([proj(stages: [st])], now), isEmpty);
    });
    test('đến hạn hôm nay, chưa tới giờ nhắc', () {
      final st = Stage('Móng', 20)..end = stageEnd(DateTime(2026, 12, 17));
      final r = planReminders([proj(stages: [st])], DateTime(2026, 12, 17, 6));
      expect(r.length, 1);
      expect(r.first.when, DateTime(2026, 12, 17, 8));
    });
    test('giai đoạn đã xong thì không nhắc', () {
      final st = Stage('Móng', 100)..end = stageEnd(DateTime(2026, 12, 19));
      expect(planReminders([proj(stages: [st])], now), isEmpty);
    });
    test('giai đoạn không đặt ngày thì không nhắc', () {
      expect(planReminders([proj(stages: [Stage('Móng', 0)])], now), isEmpty);
    });
    test('quá hạn: nhắc một lần vào sáng mai nếu hôm nay đã qua giờ', () {
      final st = Stage('Móng', 40)..end = stageEnd(DateTime(2026, 12, 14));
      final r = planReminders([proj(stages: [st])], now);
      expect(r.length, 1);
      expect(r.first.when, DateTime(2026, 12, 18, 8));
      expect(r.first.body.contains('trễ 3 ngày'), true);
    });
    test('quá hạn: nhắc ngay hôm nay nếu chưa tới giờ', () {
      final st = Stage('Móng', 40)..end = stageEnd(DateTime(2026, 12, 14));
      final r = planReminders([proj(stages: [st])], DateTime(2026, 12, 17, 6));
      expect(r.first.when, DateTime(2026, 12, 17, 8));
    });
    test('ngày khởi công', () {
      final r = planReminders([proj(start: '2026-12-20')], now);
      expect(r.length, 2);
      expect(r[0].body, 'Khởi công vào ngày mai (20/12)');
      expect(r[0].when, DateTime(2026, 12, 19, 8));
      expect(r[1].body, 'Khởi công hôm nay (20/12)');
    });
    test('khởi công đã qua thì không nhắc', () {
      expect(planReminders([proj(start: '2026-12-01')], now), isEmpty);
    });
    test('hoàn thành dự kiến khi chưa xong', () {
      final r = planReminders([proj(end: '2026-12-25')], now);
      expect(r.length, 2);
      expect(r.last.body, 'Hoàn thành dự kiến hôm nay (25/12)');
    });
    test('đã hoàn thành 100% thì không nhắc ngày kết thúc', () {
      final st = Stage('Tất cả', 100);
      expect(planReminders([proj(stages: [st], end: '2026-12-25')], now), isEmpty);
    });
    test('quá hạn hoàn thành chỉ nhắc khi có giai đoạn', () {
      final st = Stage('Hoàn thiện', 50);
      final withStage = planReminders([proj(stages: [st], end: '2026-12-10')], now);
      expect(withStage.length, 1);
      expect(withStage.first.body.contains('Quá hạn hoàn thành 7 ngày'), true);
      expect(planReminders([proj(end: '2026-12-10')], now), isEmpty);
    });
    test('sắp theo thời gian và giới hạn số lượng', () {
      final ps = [
        for (var i = 0; i < 50; i++)
          proj(stages: [Stage('G$i', 0)..end = stageEnd(DateTime(2027, 1, 1 + i % 20))])
      ];
      final r = planReminders(ps, now, max: 30);
      expect(r.length, 30);
      for (var i = 1; i < r.length; i++) {
        expect(!r[i].when.isBefore(r[i - 1].when), true);
      }
    });
    test('giờ nhắc theo cấu hình', () {
      final st = Stage('Móng', 20)..end = stageEnd(DateTime(2026, 12, 19));
      final r = planReminders([proj(stages: [st])], now, hour: 17);
      expect(r.first.when.hour, 17);
    });
    test('không có công trình', () => expect(planReminders([], now), isEmpty));
  });
}
