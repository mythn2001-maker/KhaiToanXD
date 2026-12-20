import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/sync_logic.dart';

void main() {
  test('tên ảnh hợp lệ', () {
    expect(validPhotoName('log_1766000000000000.jpg'), true);
    expect(validPhotoName('rc_123.jpg'), true);
    expect(validPhotoName('..'), false);
    expect(validPhotoName('.hidden'), false);
    expect(validPhotoName('a/b.jpg'), false);
    expect(validPhotoName(''), false);
    expect(validPhotoName('x' * 101), false);
  });

  test('ảnh cần gửi và cần tải', () {
    final refs = {'a.jpg', 'b.jpg', 'c.jpg', 'd.jpg'};
    final remote = {'b.jpg', 'c.jpg', 'z.jpg'};
    final local = {'a.jpg', 'b.jpg'};
    expect(photosToUpload(refs, remote, local), ['a.jpg']);
    expect(photosToDownload(refs, remote, local), ['c.jpg']);
    // d.jpg không có ở đâu cả: không gửi, không tải
  });

  test('dọn ảnh: chỉ xoá ảnh không ai dùng và đã gửi quá 7 ngày', () {
    const day = 24 * 3600 * 1000;
    final now = 100 * day;
    final remote = {
      'dung.jpg': now - 30 * day, // còn dùng
      'cu.jpg': now - 10 * day, // không dùng, đã quá hạn
      'moi.jpg': now - 1 * day, // không dùng nhưng mới gửi
    };
    expect(photosToDelete({'dung.jpg'}, remote, now), ['cu.jpg']);
  });

  test('dọn ảnh: máy không thấy ảnh nào được dùng thì không xoá gì', () {
    const day = 24 * 3600 * 1000;
    final remote = {'a.jpg': 0, 'b.jpg': 0};
    expect(photosToDelete({}, remote, 100 * day), isEmpty);
    expect(photosToDelete({}, {}, 100 * day), isEmpty);
  });
}
