import 'dart:convert';
import 'models.dart';

// Phần logic đồng bộ thuần Dart (không phụ thuộc Firebase) để kiểm tra bằng test.
//
// Quy tắc: mỗi công trình là một tài liệu riêng trên máy chủ. Bản có mốc sửa `updated`
// lớn hơn thì thắng. Xoá công trình = ghi một "bia mộ" (deleted) có mốc thời gian;
// công trình nào được sửa hoặc hoàn tác sau bia mộ thì thắng bia mộ.

// Mã tài liệu: chỉ giữ chữ, số, gạch dưới và gạch ngang
String docIdFor(String id) {
  final s = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  return s.isEmpty ? '_' : s;
}

class RemoteDoc {
  final String id;
  final int u;
  final bool deleted;
  final String json;
  RemoteDoc(this.id, this.u, this.deleted, this.json);

  static RemoteDoc? fromMap(Map<String, dynamic>? m) {
    if (m == null) return null;
    final id = m['id'];
    if (id is! String || id.isEmpty) return null;
    final u = m['u'];
    return RemoteDoc(id, u is num ? u.toInt() : 0, m['deleted'] == true,
        m['json'] is String ? m['json'] as String : '');
  }
}

enum SyncAct { none, add, replace, remove, push }

// So bản trên máy chủ với bản trong máy
SyncAct decide(Project? local, RemoteDoc r) {
  if (local == null) return r.deleted ? SyncAct.none : SyncAct.add;
  if (r.u > local.updated) return r.deleted ? SyncAct.remove : SyncAct.replace;
  if (r.u < local.updated) return SyncAct.push;
  return SyncAct.none;
}

// Nội dung công trình, bỏ mốc sửa: dùng để biết công trình có thật sự đổi không
String contentHash(Map<String, dynamic> json) {
  final m = Map<String, dynamic>.of(json)..remove('u');
  return jsonEncode(m);
}

// Theo dõi công trình nào đã đồng bộ ở trạng thái nào
class PushTracker {
  final _base = <String, String>{}; // id → nội dung đã đồng bộ
  final _u = <String, int>{}; // id → mốc sửa đã đồng bộ

  bool knows(String id) => _base.containsKey(id);
  int knownU(String id) => _u[id] ?? -1;

  void setSynced(String id, String hash, int u) {
    _base[id] = hash;
    _u[id] = u;
  }

  void forget(String id) {
    _base.remove(id);
    _u.remove(id);
  }

  void clear() {
    _base.clear();
    _u.clear();
  }

  // Trả về các công trình cần gửi lên. Công trình đã đồng bộ mà nội dung đổi thì mốc sửa
  // được nâng lên (phòng chỗ nào đó sửa mà quên cập nhật mốc), để máy khác nhận ra bản mới.
  List<Project> changed(Iterable<Project> list, [int? now]) {
    final out = <Project>[];
    for (final p in list) {
      final h = contentHash(p.toJson());
      if (!knows(p.id)) {
        out.add(p);
      } else if (h != _base[p.id]) {
        final t = now ?? DateTime.now().millisecondsSinceEpoch;
        final floor = knownU(p.id) + 1;
        if (p.updated < floor) p.updated = t > floor ? t : floor;
        out.add(p);
      }
    }
    return out;
  }
}

// ───────── Ảnh (biên lai, nhật ký) ─────────

// Tên file ảnh hợp lệ: chỉ chữ, số, gạch dưới, gạch ngang, chấm; không bắt đầu bằng chấm
final _photoNameRe = RegExp(r'^[A-Za-z0-9_\-][A-Za-z0-9_.\-]*$');
bool validPhotoName(String n) => n.length <= 100 && _photoNameRe.hasMatch(n);

// Ảnh có trong công trình, có file trong máy, nhưng chưa có trên máy chủ → cần gửi lên
List<String> photosToUpload(
        Set<String> refs, Set<String> remote, Set<String> local) =>
    [
      for (final n in refs)
        if (local.contains(n) && !remote.contains(n)) n
    ]..sort();

// Ảnh có trong công trình, có trên máy chủ, nhưng chưa có file trong máy → cần tải về
List<String> photosToDownload(
        Set<String> refs, Set<String> remote, Set<String> local) =>
    [
      for (final n in refs)
        if (remote.contains(n) && !local.contains(n)) n
    ]..sort();

// Ảnh trên máy chủ không còn công trình nào dùng → xoá. Có hai lớp an toàn:
// chỉ xoá ảnh đã gửi lên quá [graceMs] (máy khác có thể vừa gửi ảnh mà công trình
// chưa kịp về máy này), và không xoá gì nếu máy này không thấy ảnh nào được dùng
// trong khi máy chủ có ảnh (dấu hiệu dữ liệu trong máy đang thiếu).
List<String> photosToDelete(Set<String> refs, Map<String, int> remoteU, int now,
    {int graceMs = 7 * 24 * 3600 * 1000}) {
  if (refs.isEmpty && remoteU.isNotEmpty) return [];
  return [
    for (final e in remoteU.entries)
      if (!refs.contains(e.key) && now - e.value >= graceMs) e.key
  ]..sort();
}
