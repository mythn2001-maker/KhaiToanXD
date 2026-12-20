import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/config.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/log_section.dart' show orphanPhotos;
import 'package:xaydung_calc/receipt.dart';

void main() {
  test('đợt thanh toán thi công mặc định đúng 7 đợt theo mẫu v4.3', () {
    final b = parsePayments(Config().text['Đợt thanh toán']!);
    expect([for (final e in b) e.value], [15, 15, 30, 15, 15, 7, 3]);
    expect(b[2].key, 'Chia đều theo tiến độ đổ bê tông các sàn lầu & mái');
    expect(b[3].key,
        'Hoàn thành xây tô tường bao, tường ngăn & đi ống điện nước âm tường, chống thấm');
    expect(b[6].key, 'Thanh lý hợp đồng sau khi hết thời hạn bảo hành 12 tháng');
  });

  test('cấu hình v3.4 đang dùng mặc định cũ được chuyển sang câu chữ mới', () {
    final old = 'Ngay sau khi ký hợp đồng thi công;15\n'
        'Sau khi hoàn thành thi công phần móng;15\n'
        'Chia đều theo tiến độ đổ bê tông các sàn lầu và mái;25\n'
        'Hoàn thành xây tô tường bao, tường ngăn và chống thấm;25\n'
        'Hoàn thành ốp lát, sơn nước, lắp đặt thiết bị hoàn thiện;15\n'
        'Nghiệm thu, bàn giao công trình đưa vào sử dụng;5';
    final c = Config()..load({'text': {'Đợt thanh toán': old}});
    expect(c.text['Đợt thanh toán'], Config().text['Đợt thanh toán']);
    final mine = Config()..load({'text': {'Đợt thanh toán': 'Ký;60\nXong;40'}});
    expect(mine.text['Đợt thanh toán'], 'Ký;60\nXong;40');
  });

  test('bảng vật tư mặc định cũ được thay, bảng tự sửa được giữ', () {
    final c = Config()
      ..load({
        'text': {
          'Vật tư - Phần thô': 'Thép xây dựng;Theo thỏa thuận\n'
              'Xi măng;Theo thỏa thuận\n'
              'Cát, đá, gạch xây;Theo thỏa thuận\n'
              'Bê tông;Theo thỏa thuận\n'
              'Ống nước, dây điện âm tường;Theo thỏa thuận',
          'Vật tư - Trọn gói': 'Thép;Hòa Phát',
        }
      });
    expect(c.text['Vật tư - Phần thô'], Config().text['Vật tư - Phần thô']);
    expect(c.text['Vật tư - Trọn gói'], 'Thép;Hòa Phát');
  });

  test('gói Trọn gói gồm vật tư phần thô và hoàn thiện', () {
    final t = Config().text;
    final rough = t['Vật tư - Phần thô']!.split('\n');
    final full = t['Vật tư - Trọn gói']!.split('\n');
    expect(rough.length, 4);
    expect(full.length, 8);
    expect(full.sublist(0, 4), rough);
    expect(full[4], contains('320.000đ/m²'));
    expect(full.last, contains('Kim Sa Trung'));
  });

  test('dữ liệu cũ có dịch vụ đang bật thì bỏ loại thiết kế', () {
    final pr = Project(id: 'a1', name: 'Nhà A')
      ..dtype = 'Loại 1'
      ..dsvc = [DesignService('Kiến trúc', price: 80000)];
    final back = Project.fromJson(pr.toJson());
    expect(back.dtype, '');
    final off = Project(id: 'a2', name: 'Nhà B')
      ..dtype = 'Loại 2'
      ..dsvc = [DesignService('Kiến trúc', price: 80000, on: false)];
    expect(Project.fromJson(off.toJson()).dtype, 'Loại 2');
  });

  group('đọc biên lai', () {
    test('chuyển khoản không dấu, có nhãn nội dung trên cùng dòng', () {
      final r = parseReceipt('GIAO DICH THANH CONG\n1.600.000 VND\n'
          'Noi dung: Mua xi mang\nThoi gian 19/12/2026 14:50');
      expect(r.amount, 1600000);
      expect(r.note, 'Mua xi mang');
      expect(r.date, DateTime(2026, 12, 19));
      expect(r.income, false);
    });
    test('hoá đơn không có nhãn: lấy tên cửa hàng và dòng tổng cộng', () {
      final r = parseReceipt('CỬA HÀNG VLXD HOÀNG LONG\nXi măng Hà Tiên 20 bao\n'
          'Tổng cộng: 3.250.000đ\nNgày 05 tháng 12 năm 2026');
      expect(r.amount, 3250000);
      expect(r.note, 'CỬA HÀNG VLXD HOÀNG LONG');
      expect(r.date, DateTime(2026, 12, 5));
    });
    test('không lấy số tài khoản làm số tiền', () {
      final r = parseReceipt('Số tài khoản 0123456789\nSTK 1900123456789\n250.000đ');
      expect(r.amount, 250000);
    });
    test('phiếu thu là khoản thu', () {
      expect(parseReceipt('PHIẾU THU\nSố tiền: 5.000.000 đ').income, true);
    });
  });

  test('ảnh biên lai được lưu cùng khoản thu/chi và đọc lại đúng', () {
    final pr = Project(id: 'a3', name: 'Nhà C')
      ..expenses = [Expense('Xi măng', 1600000, 0, 'Vật tư', 'rc_123.jpg')]
      ..receipts = [Expense('Đợt 1', 5000000, 0, 'Khác')];
    final back = Project.fromJson(pr.toJson());
    expect(back.expenses.first.photo, 'rc_123.jpg');
    expect(back.receipts.first.photo, '');
    expect(back.receipts.first.toJson().containsKey('f'), false);
  });

  test('dọn ảnh: ảnh biên lai đang dùng thì giữ, không ai dùng quá 30 ngày thì xoá', () {
    final old = DateTime(2026, 1, 1), now = DateTime(2026, 12, 19);
    final r = orphanPhotos({'rc_1.jpg': old, 'rc_2.jpg': old, 'log_3.jpg': old},
        {'rc_1.jpg'}, const [], now);
    expect(r, ['rc_2.jpg', 'log_3.jpg']);
  });
}
