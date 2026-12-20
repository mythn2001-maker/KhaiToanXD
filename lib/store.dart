import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'platform/fs.dart';
import 'models.dart';

// ───────── Đọc danh sách công trình ─────────

class LoadResult {
  final List<Project> projects;
  final int skipped; // -1: không đọc được cả danh sách
  final String? corruptRaw; // bản thô cần giữ lại để cứu dữ liệu
  final bool fromBackup; // dữ liệu lấy từ bản dự phòng .bak
  LoadResult(this.projects, this.skipped,
      {this.corruptRaw, this.fromBackup = false});
}

// Mỗi công trình đọc riêng: một bản ghi lỗi không kéo theo các bản còn lại
LoadResult parseProjects(String raw) {
  final list = <Project>[];
  var skipped = 0;
  try {
    final j = jsonDecode(raw);
    if (j is! List) return LoadResult([], -1, corruptRaw: raw);
    for (final e in j) {
      try {
        if (e is! Map) throw 'sai kiểu';
        list.add(Project.fromJson(e));
      } catch (_) {
        skipped++;
      }
    }
  } catch (_) {
    return LoadResult([], -1, corruptRaw: raw);
  }
  return LoadResult(list, skipped, corruptRaw: skipped == 0 ? null : raw);
}

// null nếu chưa có dữ liệu nào. Ưu tiên file chính, lỗi thì dùng .bak
Future<LoadResult?> loadProjects(Store st) async {
  final main = await st.read('projects.json');
  final bak = await st.read('projects.json.bak');
  if (main == null && bak == null) return null;
  final a = main == null ? null : parseProjects(main);
  if (a != null && a.skipped == 0) return a;
  final b = bak == null ? null : parseProjects(bak);
  if (b != null && b.skipped == 0) {
    return LoadResult(b.projects, 0,
        corruptRaw: a?.corruptRaw, fromBackup: true);
  }
  // cả hai đều có lỗi: lấy bản đọc được nhiều công trình hơn
  final useBak = b != null && (a == null || b.projects.length > a.projects.length);
  final best = useBak ? b : a!;
  return LoadResult(best.projects, best.skipped,
      corruptRaw: best.corruptRaw, fromBackup: useBak);
}

// ───────── Kho file ─────────

class SnapshotInfo {
  final String name; // tên file trong thư mục snapshots
  final String kindKey; // tu-dong | truoc-khoi-phuc
  final DateTime time;
  final int size;
  SnapshotInfo(this.name, this.kindKey, this.time, this.size);

  String get kind => Store.kinds[kindKey] ?? kindKey;
  String get path => 'snapshots/$name';
}

class Store {
  final Directory dir;
  Store(this.dir);

  static const kinds = {
    'tu-dong': 'Tự động',
    'truoc-khoi-phuc': 'Trước khi khôi phục',
    'truoc-cap-nhat': 'Trước khi cập nhật',
    'truoc-khi-xoa': 'Trước khi xoá',
    'truoc-dong-bo': 'Trước khi đồng bộ',
    'truoc-doi-tai-khoan': 'Trước khi đổi tài khoản',
  };

  // Bản tự lưu kèm cấu hình và danh bạ thợ: file đi kèm cùng tên, thêm .config / .workers
  static const sidecars = ['config', 'workers'];
  static String sidecarPath(String snapPath, String which) =>
      snapPath.replaceFirst(RegExp(r'\.json$'), '.$which.json');

  // Gọi sau mỗi lần ghi file thành công (đồng bộ lên máy chủ dùng để biết file nào vừa đổi)
  static void Function(String name, String content)? onWritten;

  File file(String n) => newFile('${dir.path}/$n');
  Future<bool> exists(String n) => file(n).exists();

  Future<String?> read(String n) async {
    try {
      final f = file(n);
      if (!await f.exists()) return null;
      return utf8.decode(await f.readAsBytes(), allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  // Ghi ra file tạm rồi đổi tên: mất điện giữa chừng thì file chính vẫn nguyên.
  // Trước khi thay, bản chính cũ được chép sang .bak.
  Future<void> writeAtomic(String n, String content) async {
    await dir.create(recursive: true);
    final f = file(n);
    final tmp = file('$n.tmp');
    await tmp.writeAsString(content, flush: true);
    if (await f.exists()) await f.copy(file('$n.bak').path);
    await tmp.rename(f.path);
    try {
      onWritten?.call(n, content);
    } catch (_) {}
  }

  static String stamp(DateTime t) =>
      '${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}${two(t.second)}';

  // ── Snapshot ──

  static final _snapName = RegExp(r'^([a-z-]+)-(\d{8})-(\d{6})\.json$');

  Future<List<SnapshotInfo>> listSnapshots() async {
    final d = newDir('${dir.path}/snapshots');
    if (!await d.exists()) return [];
    final out = <SnapshotInfo>[];
    await for (final e in d.list()) {
      if (e is! File) continue;
      final name = baseName(e.path);
      final m = _snapName.firstMatch(name);
      if (m == null) continue;
      final dt = m.group(2)!, tm = m.group(3)!;
      out.add(SnapshotInfo(
        name,
        m.group(1)!,
        DateTime(
          int.parse(dt.substring(0, 4)),
          int.parse(dt.substring(4, 6)),
          int.parse(dt.substring(6, 8)),
          int.parse(tm.substring(0, 2)),
          int.parse(tm.substring(2, 4)),
          int.parse(tm.substring(4, 6)),
        ),
        await e.length(),
      ));
    }
    out.sort((a, b) => b.time.compareTo(a.time));
    return out;
  }

  // Chép projects.json thành một bản lưu, giữ [keep] bản mới nhất của loại đó
  Future<void> snapshot(String kind, DateTime now, {int keep = 7}) async {
    final src = file('projects.json');
    if (!await src.exists() || await src.length() < 3) return;
    final d = newDir('${dir.path}/snapshots');
    await d.create(recursive: true);
    final base = '${d.path}/$kind-${stamp(now)}.json';
    await src.copy(base);
    for (final w in sidecars) {
      final f = file('$w.json');
      if (await f.exists()) await f.copy(sidecarPath(base, w));
    }
    final mine = (await listSnapshots()).where((s) => s.kindKey == kind);
    for (final s in mine.skip(keep)) {
      for (final p in [
        s.path,
        for (final w in sidecars) sidecarPath(s.path, w)
      ]) {
        try {
          await file(p).delete();
        } catch (_) {}
      }
    }
  }

  Future<bool> snapshotDue(DateTime now,
      {Duration every = const Duration(hours: 20)}) async {
    final auto =
        (await listSnapshots()).where((s) => s.kindKey == 'tu-dong').toList();
    return auto.isEmpty || now.difference(auto.first.time) > every;
  }

  // ── Bản thô khi từng đọc lỗi ──

  Future<void> saveCorrupt(String raw, DateTime now,
      {String tag = '', int keep = 5}) async {
    final d = newDir('${dir.path}/corrupt');
    await d.create(recursive: true);
    await newFile('${d.path}/projects-${stamp(now)}$tag.json').writeAsString(raw);
    final names = [
      await for (final e in d.list())
        if (e is File) e.path
    ]..sort();
    for (final p in names.reversed.skip(keep)) {
      try {
        await newFile(p).delete();
      } catch (_) {}
    }
  }

  Future<String?> latestCorrupt() async {
    final d = newDir('${dir.path}/corrupt');
    if (!await d.exists()) return null;
    final names = [
      await for (final e in d.list())
        if (e is File) e.path
    ]..sort();
    if (names.isEmpty) return null;
    return utf8.decode(await newFile(names.last).readAsBytes(),
        allowMalformed: true);
  }
}

// Lần mở đầu tiên sau khi cập nhật: giữ lại một bản dữ liệu trước khi
// phiên bản mới ghi gì lên đó. Trả về true nếu phiên bản vừa thay đổi.
Future<bool> snapshotOnUpdate(
    Store st, String? last, String current, DateTime now) async {
  if (last == current) return false;
  await st.snapshot('truoc-cap-nhat', now, keep: 3);
  return true;
}

// Chuyển dữ liệu từ SharedPreferences (v1.7 trở xuống) sang file.
// Chỉ chạy khi file chưa tồn tại, không ghi đè dữ liệu mới.
Future<bool> migrateLegacy(Store st,
    {String? projects,
    String? company,
    List<String> corrupt = const [],
    DateTime? now}) async {
  var did = false;
  if (projects != null && !await st.exists('projects.json')) {
    await st.writeAtomic('projects.json', projects);
    did = true;
  }
  if (company != null && !await st.exists('company.json')) {
    await st.writeAtomic('company.json', company);
    did = true;
  }
  if (did) {
    for (var i = 0; i < corrupt.length; i++) {
      await st.saveCorrupt(corrupt[i], now ?? DateTime.now(), tag: '-$i');
    }
  }
  return did;
}

// Các khóa SharedPreferences của v1.7 trở xuống có thể xoá khi dữ liệu đã nằm
// an toàn trong file (đọc sạch, đã có bản tự lưu).
List<String> legacyKeysToRemove(Iterable<String> keys,
        {required bool projectsSafe, required bool companySafe}) =>
    [
      for (final k in keys)
        if ((projectsSafe &&
                (k == 'projects_v2' || k.startsWith('projects_v2_loi_'))) ||
            (companySafe && k == 'company'))
          k
    ];

// ───────── Ghi có trì hoãn ─────────

// Gom nhiều lần thay đổi liên tiếp (ví dụ gõ từng ký tự) thành một lần ghi,
// và ghi lần lượt từng việc một để không chồng lên nhau.
class Saver {
  final Store store;
  final Duration delay;
  final void Function(Object error)? onError;
  final _pending = <String, String Function()>{};
  Timer? _timer;
  Future<void> _chain = Future.value();

  Saver(this.store,
      {this.delay = const Duration(milliseconds: 500), this.onError});

  void schedule(String name, String Function() build) {
    _pending[name] = build;
    _timer?.cancel();
    _timer = Timer(delay, flush);
  }

  Future<void> flush() {
    _timer?.cancel();
    final jobs = Map.of(_pending);
    _pending.clear();
    _chain = _chain.then((_) async {
      for (final e in jobs.entries) {
        try {
          await store.writeAtomic(e.key, e.value());
        } catch (err) {
          onError?.call(err);
        }
      }
    });
    return _chain;
  }
}
