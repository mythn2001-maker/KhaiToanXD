import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'models.dart';
import 'store.dart';

// Hệ số/đơn giá và danh bạ thợ nằm trong file JSON (thư mục data/) như dữ liệu công trình:
// ghi an toàn, có bản .bak và đi cùng bản tự lưu. Gỡ app thì mất cùng dữ liệu khác,
// nhưng không còn nằm riêng trong SharedPreferences.

Future<Store> openStore() async => Store(
    Directory('${(await getApplicationDocumentsDirectory()).path}/data'));

// ───────── Cấu hình ─────────

String configJson() => jsonEncode(cfg.toJson());

// Đọc config.json (lỗi thì .bak) vào [c]. false nếu chưa có file nào đọc được.
Future<bool> readConfigInto(Store st, Config c) async {
  for (final n in ['config.json', 'config.json.bak']) {
    final raw = await st.read(n);
    if (raw == null) continue;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) continue;
      c.load(j);
      return true;
    } catch (_) {}
  }
  return false;
}

// Mở app: đọc từ file; chưa có thì chuyển từ SharedPreferences (bản ≤ v2.6) sang file một lần
Future<void> loadConfig(Store st, SharedPreferences? prefs) async {
  if (await readConfigInto(st, cfg)) return;
  final old = prefs?.getString('config');
  if (old == null) return;
  try {
    cfg.load(jsonDecode(old));
    await st.writeAtomic('config.json', configJson());
    if (await st.read('config.json') != null) await prefs!.remove('config');
  } catch (_) {}
}

Future<void> saveConfigNow() async =>
    (await openStore()).writeAtomic('config.json', configJson());

// ───────── Danh bạ thợ ─────────

// null: chưa có file nào đọc được
Future<List<Map<String, String>>?> readWorkers(Store st) async {
  for (final n in ['workers.json', 'workers.json.bak']) {
    final raw = await st.read(n);
    if (raw == null) continue;
    try {
      final j = jsonDecode(raw);
      if (j is List) return cleanWorkers(j);
    } catch (_) {}
  }
  return null;
}

Future<List<Map<String, String>>> loadWorkers(Store st) async {
  final r = await readWorkers(st);
  if (r != null) return r;
  try {
    final prefs = await SharedPreferences.getInstance();
    final old = prefs.getString('workers');
    if (old == null) return [];
    final list = cleanWorkers(jsonDecode(old));
    await st.writeAtomic('workers.json', jsonEncode(list));
    if (await st.read('workers.json') != null) await prefs.remove('workers');
    return list;
  } catch (_) {
    return [];
  }
}

Future<void> saveWorkers(Store st, List list) =>
    st.writeAtomic('workers.json', jsonEncode(cleanWorkers(list)));
