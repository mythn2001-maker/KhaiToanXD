import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/ui.dart';

void main() {
  testWidgets('moneyRow/highlightRow: nhãn dài + số tiền lớn không bị tràn',
      (t) async {
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 420,
                child: Column(children: [
                  moneyRow('GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN)', '1.102.000.000 đ',
                      bold: true),
                  highlightRow('Giá trị thi công', '1.102.000.000 đ'),
                ])))));
    expect(t.takeException(), isNull);
    expect(find.text('1.102.000.000 đ'), findsNWidgets(2));
  });
}
