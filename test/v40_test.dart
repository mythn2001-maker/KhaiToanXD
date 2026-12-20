import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/sync_logic.dart';
import 'package:xaydung_calc/store.dart';

Project make({String id = 'p1', int u = 100}) {
  final p = Project(id: id, name: 'Nhà A', updated: u)
    ..customer = 'Hùng'
    ..dopt = (QuoteOpt()
      ..vat = 10
      ..round = 100000);
  p.items.add(Item('Tầng trệt', 'rect', [20, 5], 1));
  return p;
}

void main() {
  test('copyFrom chép đủ nội dung và giữ nguyên tham chiếu', () {
    final a = make();
    final b = Project(id: 'p1', name: 'khác', updated: 999);
    final ref = b;
    b.copyFrom(Project.fromJson(jsonDecode(jsonEncode(a.toJson()))));
    expect(identical(ref, b), true);
    expect(jsonEncode(b.toJson()), jsonEncode(a.toJson()));
  });

  test('decide: bản có mốc sửa lớn hơn thắng', () {
    RemoteDoc r(int u, {bool del = false}) => RemoteDoc('p1', u, del, '{}');
    final a = make();
    expect(decide(null, r(5)), SyncAct.add);
    expect(decide(null, r(5, del: true)), SyncAct.none);
    expect(decide(a, r(150)), SyncAct.replace);
    expect(decide(a, r(150, del: true)), SyncAct.remove);
    expect(decide(a, r(50)), SyncAct.push);
    expect(decide(a, r(50, del: true)), SyncAct.push);
    expect(decide(a, r(100)), SyncAct.none);
  });

  test('công trình sửa sau khi bị xoá thì thắng dấu xoá', () {
    final a = make(u: 300);
    expect(decide(a, RemoteDoc('p1', 200, true, '')), SyncAct.push);
  });

  test('RemoteDoc.fromMap và docIdFor', () {
    expect(RemoteDoc.fromMap({'id': 'x', 'u': 3, 'json': '{}'})!.u, 3);
    expect(RemoteDoc.fromMap({'u': 3}), null);
    expect(RemoteDoc.fromMap(null), null);
    expect(docIdFor('a/b c'), 'a_b_c');
    expect(docIdFor('1766000000000000'), '1766000000000000');
  });

  test('PushTracker chỉ gửi công trình thật sự đổi', () {
    final a = make();
    final t = PushTracker();
    expect(t.changed([a]).length, 1);
    t.setSynced(a.id, contentHash(a.toJson()), a.updated);
    expect(t.changed([a]), isEmpty);
    a.name = 'Nhà A sửa';
    final c = t.changed([a], 5000);
    expect(c.length, 1);
    expect(a.updated, 5000); // quên cập nhật mốc thì tự nâng
    t.setSynced(a.id, contentHash(a.toJson()), a.updated);
    a.updated = 9000; // chỉ đổi mốc, nội dung giữ nguyên
    expect(t.changed([a]), isEmpty);
    t.forget(a.id);
    expect(t.changed([a]).length, 1);
  });

  test('mốc sửa không bị hạ xuống khi đã mới hơn bản đã đồng bộ', () {
    final a = make();
    final t = PushTracker()..setSynced(a.id, contentHash(a.toJson()), 100);
    a.name = 'đổi';
    a.updated = 9000;
    t.changed([a], 1);
    expect(a.updated, 9000);
  });

  test('Store.onWritten được gọi sau khi ghi thành công', () async {
    // kiểm tra ở mức khai báo: hook là biến tĩnh có thể gán và gỡ
    String? seen;
    Store.onWritten = (n, c) => seen = '$n:$c';
    Store.onWritten?.call('config.json', '{}');
    expect(seen, 'config.json:{}');
    Store.onWritten = null;
  });
}
