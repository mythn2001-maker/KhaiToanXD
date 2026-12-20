import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/models.dart' hide group;

void main() {
  group('diện tích', () {
    test('chữ nhật', () => expect(calcBase('rect', [10, 5], ''), 50));
    test('hình thang',
        () => expect(calcBase('trap', [4, 6, 10], ''), closeTo(50, 1e-9)));
    test('tam giác 3-4-5',
        () => expect(calcBase('tri', [3, 4, 5], ''), closeTo(6, 1e-9)));
    test('tam giác không tồn tại', () => expect(calcBase('tri', [1, 1, 5], ''), 0));
    test('đa giác hình vuông',
        () => expect(polyArea('0 0\n4 0\n4 4\n0 4'), closeTo(16, 1e-9)));
    test('đa giác dưới 3 đỉnh', () => expect(polyArea('0 0\n4 0'), 0));
    test('hệ số nhân vào diện tích',
        () => expect(Item('Móng', 'rect', [10, 5], 0.3).area, closeTo(15, 1e-9)));
  });

  group('định dạng số', () {
    test('money', () => expect(money(6500000), '6.500.000 đ'));
    test('money âm', () => expect(money(-1500), '-1.500 đ'));
    test('pm bỏ dấu ngăn cách', () => expect(pm('6.500.000'), 6500000));
    test('p nhận dấu phẩy', () => expect(p('2,5'), 2.5));
  });

  group('chia đợt thanh toán', () {
    test('tổng 100% thì cộng lại đúng tổng', () {
      const total = 1234567891.0;
      final a = splitPayments(total, [20, 20, 30, 25, 5]);
      expect(a.fold(0.0, (x, y) => x + y), total);
    });
    test('các đợt (trừ đợt cuối) làm tròn trăm nghìn đồng', () {
      final a = splitPayments(1234567891, [20, 20, 30, 25, 5]);
      for (var i = 0; i < a.length - 1; i++) {
        expect(a[i] % 100000, 0);
      }
    });
    test('phần lệch do làm tròn dồn vào đợt cuối', () {
      final a = splitPayments(464700000, [15, 15, 30, 15, 15, 7, 3]);
      expect(a.take(6).toList(),
          [69700000, 69700000, 139400000, 69700000, 69700000, 32500000]);
      expect(a.last, 464700000 - a.take(6).fold(0.0, (x, y) => x + y));
      expect(a.fold(0.0, (x, y) => x + y), 464700000);
    });
    test('chia 3 phần lẻ vẫn khớp', () {
      final a = splitPayments(1000000, [34, 33, 33]);
      expect(a.fold(0.0, (x, y) => x + y), 1000000);
    });
    test('tổng khác 100% thì không bù phần dư', () {
      final a = splitPayments(1000000, [50, 40]);
      expect(a, [500000, 400000]);
    });
    test('không có đợt nào', () => expect(splitPayments(1000, []), isEmpty));
  });

  group('tiến độ có trọng số', () {
    test('trọng số bằng nhau = trung bình cộng', () {
      final pr = Project(id: '1', stages: [Stage('A', 100), Stage('B', 0)]);
      expect(pr.progress, closeTo(50, 1e-9));
    });
    test('giai đoạn nặng hơn ảnh hưởng nhiều hơn', () {
      final a = Stage('Móng', 100)..w = 3;
      final pr = Project(id: '1', stages: [a, Stage('Hoàn thiện', 0)]);
      expect(pr.progress, closeTo(75, 1e-9));
    });
    test('không có giai đoạn', () => expect(Project(id: '1').progress, 0));
    test('tỷ trọng được lưu và đọc lại', () {
      final pr = Project(id: '1', stages: [Stage('A', 10)..w = 2.5]);
      final back = Project.fromJson(jsonDecode(jsonEncode(pr.toJson())));
      expect(back.stages.first.w, 2.5);
    });
    test('dữ liệu cũ không có tỷ trọng thì mặc định 1', () {
      final s = Stage.fromJson({'n': 'A', 'p': 40, 's': 0, 'e': 0});
      expect(s.w, 1);
    });
  });

  group('đọc dữ liệu lỗi hoặc thiếu trường', () {
    test('công trình thiếu giá và id vẫn đọc được', () {
      final pr = Project.fromJson({'name': 'Nhà A'});
      expect(pr.name, 'Nhà A');
      expect(pr.id.isNotEmpty, true);
      expect(pr.buildPrice, 6500000);
    });
    test('bỏ qua phần tử sai kiểu trong danh sách', () {
      final pr = Project.fromJson({
        'id': 'x',
        'items': [
          {'n': 'Tầng 1', 't': 'rect', 'v': [4, 5], 'k': 1},
          'rác',
          null,
        ],
      });
      expect(pr.items.length, 1);
      expect(pr.totalArea, closeTo(20, 1e-9));
    });
    test('hạng mục dạng cũ dài × rộng', () {
      final it = Item.fromJson({'n': 'Cũ', 'l': 3, 'w': 4, 'k': 1});
      expect(it.area, closeTo(12, 1e-9));
    });
    test('công ty null', () => expect(Company.fromJson(null).name, ''));
    test('vòng đọc ghi giữ nguyên dữ liệu', () {
      final pr = Project(id: 'a', name: 'B', items: [
        Item('Lầu 1', 'rect', [5, 8], 1)
      ]);
      pr.sur = {'Hai mặt tiền': 2};
      final back = Project.fromJson(jsonDecode(jsonEncode(pr.toJson())));
      expect(back.totalArea, pr.totalArea);
      expect(back.surPct, 2);
    });
  });
}
