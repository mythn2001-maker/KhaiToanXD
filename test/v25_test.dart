import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/log_section.dart';
import 'package:xaydung_calc/models.dart';
import 'package:xaydung_calc/ui.dart';

void main() {
  test('Stage kẹp tiến độ trong 0-100', () {
    expect(Stage.fromJson({'n': 'A', 'p': 250}).pct, 100);
    expect(Stage.fromJson({'n': 'A', 'p': -5}).pct, 0);
    expect(Stage.fromJson({'n': 'A', 'p': 40}).pct, 40);
  });

  test('fmt làm tròn 2 số lẻ', () {
    expect(fmt(0.1 + 0.2), '0.3');
    expect(fmt(2), '2');
    expect(fmt(1.456), '1.46');
  });

  test('cleanWorkers bỏ mục lỗi', () {
    final r = cleanWorkers([
      {'n': ' A ', 'j': 'xây', 't': 123},
      {'j': 'điện'},
      'x',
      {'n': 5},
    ]);
    expect(r.length, 1);
    expect(r.first, {'n': 'A', 'j': 'xây', 't': '123'});
    expect(cleanWorkers('sai'), isEmpty);
  });

  test('MoneyFormatter giữ vị trí con trỏ', () {
    final r = MoneyFormatter().formatEditUpdate(
        const TextEditingValue(text: '1.234'),
        const TextEditingValue(
            text: '19.234', selection: TextSelection.collapsed(offset: 2)));
    expect(r.text, '19.234');
    expect(r.selection.baseOffset, 2);
    final r2 = MoneyFormatter().formatEditUpdate(
        const TextEditingValue(text: '999'),
        const TextEditingValue(
            text: '9.9991', selection: TextSelection.collapsed(offset: 1)));
    expect(r2.text, '99.991');
    expect(r2.selection.baseOffset, 1);
  });

  test('clampDate kẹp vào khoảng cho phép', () {
    expect(clampDate(DateTime(1999)), dateFirst);
    expect(clampDate(DateTime(2999)), dateLast);
  });

  test('orphanPhotos chỉ chọn ảnh thật sự mồ côi', () {
    final now = DateTime(2026, 12, 18);
    final old = now.subtract(const Duration(days: 40));
    final files = {
      'log_1.jpg': old, // đang dùng
      'log_2.jpg': old, // có trong bản lưu
      'log_3.jpg': old, // mồ côi
      'log_4.jpg': now, // mới
      'khac.jpg': old, // không phải ảnh nhật ký
    };
    expect(
        orphanPhotos(files, {'log_1.jpg'}, ['..."f":"log_2.jpg"...'], now),
        ['log_3.jpg']);
  });
}
