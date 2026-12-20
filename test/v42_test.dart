import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/platform/fs_common.dart';
import 'package:xaydung_calc/platform/mem_fs.dart';

void main() {
  setUp(memReset);

  test('ghi file tạm rồi đổi tên, có bản .bak (cách Store ghi dữ liệu)', () async {
    await MemDirectory('/docs/data').create(recursive: true);
    final tmp = MemFile('/docs/data/projects.json.tmp');
    final main = MemFile('/docs/data/projects.json');
    await tmp.writeAsString('{"a":1}', flush: true);
    await tmp.rename(main.path);
    expect(await main.exists(), true);
    expect(await tmp.exists(), false);
    await main.writeAsString('{"a":2}');
    await main.copy('/docs/data/projects.json.bak');
    expect(await MemFile('/docs/data/projects.json.bak').readAsString(), '{"a":2}');
    expect(utf8.decode(await main.readAsBytes()), '{"a":2}');
    expect(await main.length(), 7);
  });

  test('list: không đệ quy chỉ thấy file ở thư mục gốc', () async {
    await MemFile('/docs/log_1.jpg').writeAsBytes([1, 2, 3]);
    await MemFile('/docs/data/projects.json').writeAsString('[]');
    final names = [
      await for (final e in MemDirectory('/docs').list())
        if (e is File) baseName(e.path)
    ];
    expect(names, ['log_1.jpg']);
    final all = [
      await for (final e in MemDirectory('/docs').list(recursive: true))
        baseName(e.path)
    ]..sort();
    expect(all, ['log_1.jpg', 'projects.json']);
  });

  test('thư mục: tồn tại khi có file con, xoá thì mất file con', () async {
    await MemFile('/docs/data/a.json').writeAsString('x');
    expect(await MemDirectory('/docs/data').exists(), true);
    expect(await MemDirectory('/khong-co').exists(), false);
    await MemDirectory('/docs/data').delete(recursive: true);
    expect(await MemFile('/docs/data/a.json').exists(), false);
  });

  test('đọc file không có thì ném lỗi, bytes đồng bộ để vẽ ảnh', () async {
    await expectLater(MemFile('/docs/khong-co.jpg').readAsBytes(), throwsException);
    await MemFile('/docs/p.jpg').writeAsBytes([9, 8, 7]);
    expect(MemFile('/docs/p.jpg').bytes, [9, 8, 7]);
    expect(MemFile('/docs/khong-co.jpg').bytes, isEmpty);
  });

  test('baseName chịu cả / và \\', () {
    expect(baseName('C:\\a\\b.txt'), 'b.txt');
    expect(baseName('/x/y/z.json'), 'z.json');
    expect(baseName('plain'), 'plain');
  });
}
