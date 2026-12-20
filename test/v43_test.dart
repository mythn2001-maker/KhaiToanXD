import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/config.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/ui.dart';

void main() {
  test('mặc định 6 đợt của v3.5 đến v4.2 được chuyển sang 7 đợt, bản tự sửa được giữ', () {
    const v35 = 'Ngay sau khi ký hợp đồng thi công;15\n'
        'Sau khi hoàn thành thi công phần móng;15\n'
        'Chia đều theo tiến độ đổ bê tông các sàn lầu & mái;25\n'
        'Hoàn thành xây tô tường bao, tường ngăn & chống thấm;25\n'
        'Hoàn thành ốp lát, sơn nước, lắp đặt thiết bị hoàn thiện;15\n'
        'Nghiệm thu, bàn giao công trình đưa vào sử dụng;5';
    final c = Config()..load({'text': {'Đợt thanh toán': v35}});
    expect(c.text['Đợt thanh toán'], Config().text['Đợt thanh toán']);
    expect(parsePayments(c.text['Đợt thanh toán']!).length, 7);
    final mine = Config()
      ..load({'text': {'Đợt thanh toán': 'Ký;60\nXong;40'}});
    expect(mine.text['Đợt thanh toán'], 'Ký;60\nXong;40');
  });

  test('chia đợt: làm tròn trăm nghìn, phần lệch dồn về đợt cuối', () {
    final a = splitPayments(464700000, [15, 15, 30, 15, 15, 7, 3]);
    expect(a.length, 7);
    for (var i = 0; i < 6; i++) {
      expect(a[i] % 100000, 0);
    }
    expect(a.fold(0.0, (x, y) => x + y), 464700000);
    // tổng khác 100%: không bù phần dư
    expect(splitPayments(1000000, [50, 40]), [500000, 400000]);
  });

  test('sao chép hạng mục qua JSON tạo bản độc lập', () {
    final a = Item('Sàn trước', 'rect', [3, 5], 0.5)..note = 'ghi chú';
    final b = Item.fromJson(a.toJson());
    b.v[0] = 4;
    expect(a.v[0], 3);
    expect(b.name, 'Sàn trước');
    expect(b.note, 'ghi chú');
    expect(b.area, 10);
  });

  testWidgets('dòng tiền có nhãn dài không bị tràn trên màn hình hẹp', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 300,
          child: Column(children: [
            moneyRow('GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN)', '464.700.000 đ', bold: true),
            moneyRowTint('Giá trị thi công', '464.700.000 đ'),
            moneyStack('GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN)', '464.700.000 đ',
                note: 'Bằng chữ: Bốn trăm sáu mươi bốn triệu bảy trăm nghìn đồng chẵn.'),
          ]),
        ),
      ),
    ));
    expect(t.takeException(), isNull);
    expect(find.text('464.700.000 đ'), findsNWidgets(3));
  });
}
