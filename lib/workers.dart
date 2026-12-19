
// Lọc danh sách thợ từ sao lưu hoặc bộ nhớ: bỏ mục sai kiểu, thiếu tên
List<Map<String, String>> cleanWorkers(Object? raw) {
  final out = <Map<String, String>>[];
  if (raw is! List) return out;
  for (final e in raw) {
    if (e is! Map) continue;
    String s(Object? v) => v is String ? v.trim() : (v is num ? '$v' : '');
    // Tên bắt buộc phải là chuỗi; nghề/SĐT cho phép số (SĐT hay bị lưu dạng số)
    final rawName = e['n'];
    if (rawName is! String) continue;
    final n = rawName.trim();
    if (n.isEmpty) continue;
    out.add({'n': n, 'j': s(e['j']), 't': s(e['t'])});
  }
  return out;
}
