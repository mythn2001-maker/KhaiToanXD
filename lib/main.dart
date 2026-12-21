import 'project_screen.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'platform/fs.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'log_section.dart';
import 'files.dart';
import 'models.dart';
import 'ui.dart';
import 'quote_screen.dart';
import 'manage_screen.dart';
import 'companies_screen.dart';
import 'backup.dart';
import 'workers_screen.dart';
import 'config.dart';
import 'config_screen.dart';
import 'settings_store.dart';
import 'store.dart';
import 'notifier.dart';
import 'reminders.dart';
import 'version.dart';
import 'contract.dart' show overdueAmount;
import 'contract_screen.dart';
import 'numbering.dart' as numbering;
import 'cloud.dart';
import 'cloud_screen.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Khái toán XD',
        debugShowCheckedModeBanner: false,
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: appTheme(),
        // chừa chỗ cho thanh điều hướng của Android ở mọi màn hình
        builder: (c, child) => ColoredBox(
            color: Theme.of(c).scaffoldBackgroundColor,
            child: SafeArea(
                top: false,
                child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1280),
                        child: child!)))),
        home: const ListScreen(),
      );
}

class ListScreen extends StatefulWidget {
  const ListScreen({super.key});
  @override
  State<ListScreen> createState() => _ListState();
}

class _ListState extends State<ListScreen>
    with WidgetsBindingObserver
    implements CloudHost {
  List<Project> projects = [];
  Company company = Company();
  SharedPreferences? prefs;
  bool loaded = false;
  String? _rawCorrupt; // bản sao dữ liệu thô khi từng đọc lỗi
  Store? store;
  Saver? saver;
  Timer? _remTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    numbering.allProjects = () => projects; // dò số báo giá, hợp đồng đã dùng
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Cloud.I.removeListener(_cloudChanged);
    _remTimer?.cancel();
    saver?.flush();
    super.dispose();
  }

  // Rời app là ghi ngay phần đang chờ, kẻo bị hệ thống tắt giữa chừng
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) saver?.flush();
  }

  Future<void> _load() async {
    prefs = await SharedPreferences.getInstance();
    final root = await docsDir();
    final st = Store(newDir('${root.path}/data'));
    store = st;
    saver = Saver(st, onError: (e) => _msg('Không ghi được dữ liệu: $e'));

    // Dữ liệu từ v1.7 trở xuống nằm trong SharedPreferences: chuyển sang file một lần.
    // Khóa cũ được giữ nguyên làm bản dự phòng.
    try {
      final loi = prefs!
          .getKeys()
          .where((k) => k.startsWith('projects_v2_loi_'))
          .toList()
        ..sort();
      await migrateLegacy(st,
          projects: prefs!.getString('projects_v2'),
          company: prefs!.getString('company'),
          corrupt: [
            for (final k in loi)
              if (prefs!.getString(k) != null) prefs!.getString(k)!
          ]);
    } catch (e) {
      _msg('Không chuyển được dữ liệu cũ: $e');
    }

    // Chạy trước mọi thao tác ghi của phiên bản mới. Lỗi thì lần mở sau thử lại.
    try {
      if (await snapshotOnUpdate(st, prefs!.getString('app_version'),
          appVersion, DateTime.now())) {
        await prefs!.setString('app_version', appVersion);
      }
    } catch (e) {
      _msg('Không lưu được bản trước cập nhật: $e');
    }
    try {
      await st.writeAtomic(
          'meta.json', '{"schema":$schemaVersion,"app":"$appVersion"}');
    } catch (_) {}

    var skipped = 0;
    var fromBackup = false;
    final r = await loadProjects(st);
    if (r != null) {
      projects = r.projects;
      skipped = r.skipped;
      fromBackup = r.fromBackup;
      projects.sort((a, b) => b.updated.compareTo(a.updated));
      try {
        if (r.corruptRaw != null) {
          try {
            await st.saveCorrupt(r.corruptRaw!, DateTime.now());
          } catch (_) {
            _unsavedRaw = r.corruptRaw; // chưa giữ được bản thô: chặn ghi đè
          }
        }
        // mỗi ngày tự lưu một bản, giữ 7 bản gần nhất
        if (skipped == 0 && !fromBackup && await st.snapshotDue(DateTime.now())) {
          await st.snapshot('tu-dong', DateTime.now());
        }
      } catch (_) {}
    }
    try {
      _rawCorrupt = await st.latestCorrupt();
    } catch (_) {}
    _rawCorrupt ??= _unsavedRaw;
    try {
      await loadConfig(st, prefs);
    } catch (_) {}
    try {
      final c = await st.read('company.json');
      if (c != null) company = Company.fromJson(jsonDecode(c));
    } catch (_) {}
    // Dữ liệu đã nằm an toàn trong file (đọc sạch và đã có bản tự lưu) thì
    // xoá bản cũ trong SharedPreferences, tránh giữ hai bản dữ liệu khách hàng
    try {
      final safe = r != null &&
          skipped == 0 &&
          !fromBackup &&
          (await st.listSnapshots()).isNotEmpty;
      final del = legacyKeysToRemove(prefs!.getKeys(),
          projectsSafe: safe, companySafe: await st.exists('company.json'));
      for (final k in del) {
        await prefs!.remove(k);
      }
    } catch (_) {}
    setState(() => loaded = true);
    if (skipped != 0 || fromBackup) _save(); // ghi lại bản sạch
    // Đăng nhập và đồng bộ (chỉ chạy khi đã điền lib/firebase_config.dart).
    // Không chờ: app dùng ngay dữ liệu trong máy, có mạng thì tự đồng bộ.
    // Dữ liệu đọc lỗi thì không đồng bộ, kẻo đưa bản thiếu lên máy chủ.
    if (skipped == 0 && !fromBackup && _unsavedRaw == null) {
      Cloud.I.addListener(_cloudChanged);
      photoFetcher = Cloud.I.ensurePhoto;
      Cloud.I.init(prefs!, st, this);
    }
    cleanExports(days: 7).catchError((_) => 0); // file xuất quá 7 ngày
    if (r != null && skipped == 0 && !fromBackup) {
      cleanPhotos(st, projects).catchError((_) {});
    }
    if (_unsavedRaw != null) {
      _msg('Không lưu được bản dữ liệu gốc (máy có thể đầy bộ nhớ). App tạm '
          'không ghi đè dữ liệu. Hãy giải phóng bộ nhớ hoặc chọn Sao lưu > Xuất dữ liệu lỗi.');
    }
    _syncReminders();
    if (skipped != 0) {
      _msg(skipped < 0
          ? 'Không đọc được danh sách công trình. Bản dữ liệu gốc vẫn được giữ, '
              'hãy chọn Sao lưu > Xuất dữ liệu lỗi.'
          : 'Có $skipped công trình đọc lỗi nên bị bỏ qua. Bản dữ liệu gốc vẫn '
              'được giữ, hãy chọn Sao lưu > Xuất dữ liệu lỗi.');
    } else if (fromBackup) {
      _msg('File dữ liệu chính bị lỗi, đã khôi phục từ bản dự phòng gần nhất.');
    }
  }

  // Ghi có trì hoãn: gõ liên tục chỉ ghi một lần, rời app là ghi ngay
  String? _unsavedRaw;

  Future<void> _retryRaw() async {
    try {
      await store!.saveCorrupt(_unsavedRaw!, DateTime.now());
      _unsavedRaw = null;
      _save();
    } catch (_) {
      _msg('Chưa ghi được dữ liệu vì máy đầy bộ nhớ. Thay đổi mới chưa được lưu.');
    }
  }

  void _save() {
    if (_unsavedRaw != null) {
      _retryRaw();
      return;
    }
    saver?.schedule('projects.json',
        () => jsonEncode(projects.map((e) => e.toJson()).toList()));
    _syncReminders();
    Cloud.I.projectsChanged();
  }

  // ───────── Đồng bộ (CloudHost) ─────────

  bool _prompted = false;

  void _cloudChanged() {
    if (!mounted) return;
    setState(() {});
    // Lần đầu có thể đăng nhập: mở màn hình đăng nhập một lần
    // Bản web không lưu dữ liệu trong trình duyệt nên luôn cần đăng nhập
    if (Cloud.I.state == CloudState.ready) _prompted = false;
    if (Cloud.I.state == CloudState.signedOut &&
        !_prompted &&
        (kIsWeb || !(prefs?.getBool('cloud_prompted') ?? false))) {
      _prompted = true;
      if (!kIsWeb) prefs?.setBool('cloud_prompted', true);
      _go(const CloudScreen());
    }
  }

  @override
  void addProject(Project p) => projects.add(p);

  @override
  void removeProject(Project p) => projects.remove(p);

  @override
  void remoteApplied() {
    projects.sort((a, b) => b.updated.compareTo(a.updated));
    _save();
    if (mounted) setState(() {});
    Cloud.refreshUi();
  }

  @override
  Future<void> applyShared(String key, String json) async {
    final j = jsonDecode(json);
    final st = store;
    if (st == null) return;
    if (key == 'config' && j is Map) {
      cfg.load(j);
      await st.writeAtomic('config.json', configJson());
    } else if (key == 'company' && j is Map) {
      company = Company.fromJson(j);
      await st.writeAtomic('company.json', jsonEncode(company.toJson()));
    } else if (key == 'workers' && j is List) {
      await st.writeAtomic('workers.json', json);
    } else {
      return;
    }
    if (mounted) setState(() {});
    Cloud.refreshUi();
  }

  @override
  Set<String> referencedPhotos() => {
        for (final p in projects) ...[
          for (final l in p.logs)
            if (l.photo.isNotEmpty) l.photo,
          for (final e in [...p.receipts, ...p.expenses])
            if (e.photo.isNotEmpty) e.photo,
        ]
      };

  @override
  Future<File> photoFileFor(String name) => photoFile(name);

  @override
  Future<void> switchAccount() async {
    final st = store;
    if (st == null) return;
    await saver?.flush();
    await st.snapshot('truoc-doi-tai-khoan', DateTime.now(), keep: 3);
    projects.clear();
    company = Company();
    cfg.load(Config().toJson());
    await st.writeAtomic('projects.json', '[]');
    await st.writeAtomic('company.json', jsonEncode(company.toJson()));
    await st.writeAtomic('config.json', configJson());
    await st.writeAtomic('workers.json', '[]');
    if (mounted) setState(() {});
    Cloud.refreshUi();
  }

  @override
  Future<void> beforeFirstSync() async {
    await saver?.flush();
    await store?.snapshot('truoc-dong-bo', DateTime.now(), keep: 2);
  }

  // Đặt lại lịch nhắc việc sau mỗi thay đổi (gom lại, chờ vài giây cho đỡ tốn)
  void _syncReminders() {
    _remTimer?.cancel();
    if (!(prefs?.getBool('rem_on') ?? false)) return;
    _remTimer = Timer(const Duration(seconds: 3), _syncNow);
  }

  int? _remCount; // số nhắc đã đặt được ở lần đặt lịch gần nhất

  Future<void> _syncNow() async {
    try {
      _remCount = await Notifier.sync(planReminders(projects, DateTime.now(),
          hour: prefs?.getInt('rem_hour') ?? 8));
    } catch (_) {}
  }

  // Bật tắt nhắc việc, chọn giờ nhắc, gửi thông báo thử
  Future<void> _reminders() async {
    if (kIsWeb) {
      _msg('Nhắc việc bằng thông báo chỉ có trên điện thoại. Bản web không có thông báo.');
      return;
    }
    var on = prefs?.getBool('rem_on') ?? false;
    var hour = prefs?.getInt('rem_hour') ?? 8;
    await showDialog<void>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: const Text('Nhắc việc'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bật nhắc việc'),
                value: on,
                onChanged: (v) async {
                  if (v && !await Notifier.requestPermission()) {
                    _msg('Chưa được cấp quyền thông báo. Hãy bật trong Cài đặt của máy.');
                    return;
                  }
                  on = v;
                  await prefs?.setBool('rem_on', v);
                  if (v) {
                    await _syncNow();
                  } else {
                    _remTimer?.cancel();
                    await Notifier.clear();
                  }
                  setS(() {});
                },
              ),
              Row(children: [
                const Expanded(child: Text('Giờ nhắc')),
                DropdownButton<int>(
                  value: hour,
                  items: [
                    for (var h = 6; h <= 20; h++)
                      DropdownMenuItem(value: h, child: Text('${two(h)}:00')),
                  ],
                  onChanged: (v) async {
                    if (v == null) return;
                    hour = v;
                    await prefs?.setInt('rem_hour', v);
                    if (on) await _syncNow();
                    setS(() {});
                  },
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                      !on
                          ? 'Nhắc việc đang tắt'
                          : 'Đã đặt ${_remCount ?? planReminders(projects, DateTime.now(), hour: hour).length} nhắc sắp tới',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: brand)),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                  'App nhắc trước 1 ngày và đúng ngày cho: giai đoạn đến hạn, '
                  'ngày khởi công, ngày hoàn thành dự kiến. Giai đoạn trễ hạn được '
                  'nhắc một lần mỗi khi bạn mở app. Giờ nhắc có thể lệch vài phút.',
                  style: TextStyle(fontSize: 13)),
              TextButton(
                onPressed: () async {
                  try {
                    if (await Notifier.requestPermission()) {
                      await Notifier.showTest();
                    } else {
                      _msg('Chưa được cấp quyền thông báo.');
                    }
                  } catch (e) {
                    _msg('Không gửi được thông báo thử: $e');
                  }
                },
                child: const Text('Gửi thông báo thử'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Đóng')),
          ],
        ),
      ),
    );
  }

  void _saveCompany() =>
      saver?.schedule('company.json', () => jsonEncode(company.toJson()));

  void _saveConfig() => saver?.schedule('config.json', configJson);

  // Xem các bản tự lưu trong máy và khôi phục
  Future<void> _snapshots() async {
    final st = store;
    if (st == null) return;
    final list = await st.listSnapshots();
    if (!mounted) return;
    if (list.isEmpty) {
      _msg('Chưa có bản tự lưu nào. App tự lưu mỗi ngày khi bạn mở.');
      return;
    }
    final pick = await showDialog<SnapshotInfo>(
      context: context,
      builder: (d) => SimpleDialog(
        title: const Text('Bản tự lưu trong máy'),
        children: [
          for (final x in list)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(d, x),
              child: Text('${dmyDate(x.time)} ${two(x.time.hour)}:${two(x.time.minute)}'
                  ' · ${x.kind} · ${(x.size / 1024).ceil()} KB'),
            ),
        ],
      ),
    );
    if (pick == null) return;
    final raw = await st.read(pick.path);
    final r = raw == null ? null : parseProjects(raw);
    if (r == null || r.projects.isEmpty) {
      _msg('Bản này không đọc được hoặc không có công trình.');
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Khôi phục bản tự lưu?'),
        content: Text('Thay ${projects.length} công trình hiện có bằng '
            '${r.projects.length} công trình trong bản này. Nếu bản này có kèm hệ số/đơn giá và danh bạ thợ thì khôi phục luôn. '
            'Dữ liệu hiện tại '
            'được lưu thành một bản "Trước khi khôi phục" nên vẫn lấy lại được. '
            'Ảnh nhật ký không bị ảnh hưởng.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Khôi phục')),
        ],
      ),
    );
    if (ok != true) return;
    await saver!.flush();
    await st.snapshot('truoc-khoi-phuc', DateTime.now(), keep: 3);
    projects = r.projects;
    if (Cloud.I.active) {
      // bản khôi phục phải thắng bản đang có trên máy chủ
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final p in projects) {
        p.updated = now;
      }
    }
    projects.sort((a, b) => b.updated.compareTo(a.updated));
    _save();
    await saver!.flush();
    // Hệ số/đơn giá và danh bạ thợ của bản lưu (nếu có) cũng được khôi phục
    for (final w in Store.sidecars) {
      final raw = await st.read(Store.sidecarPath(pick.path, w));
      if (raw == null) continue;
      try {
        final j = jsonDecode(raw);
        if (w == 'config' && j is Map) cfg.load(j);
        if (w == 'workers' && j is! List) continue;
        await st.writeAtomic('$w.json', raw);
      } catch (_) {}
    }
    setState(() {});
    _msg('Đã khôi phục ${r.projects.length} công trình');
  }

  Future<void> _backup(String v) async {
    try {
      if (v == 'clean') {
        final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('Dọn file đã xuất?'),
            content: const Text('Xoá các file báo giá PDF và Excel app đã lưu '
                'trong thư mục Tải xuống/KhaiToanXD. Dữ liệu công trình không bị ảnh hưởng.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(d, false),
                  child: const Text('Huỷ')),
              FilledButton(
                  onPressed: () => Navigator.pop(d, true),
                  child: const Text('Dọn')),
            ],
          ),
        );
        if (ok != true) return;
        final n = await cleanExports();
        _msg(n == 0 ? 'Không có file nào để dọn' : 'Đã xoá $n file');
        return;
      }
      if (v == 'out') {
        await exportBackup(projects, company);
        return;
      }
      if (v == 'snap') {
        await _snapshots();
        return;
      }
      if (v == 'raw') {
        if (_rawCorrupt != null) await exportRawText(_rawCorrupt!);
        return;
      }
      // pickBackup chỉ đọc và kiểm tra; hợp lệ mới ghi ảnh, danh bạ và gộp công trình
      final r = await pickBackup();
      if (r == null) return;
      await saver!.flush();
      await store!.snapshot('truoc-khoi-phuc', DateTime.now(), keep: 3);
      await applyBackupFiles(r);
      final n = mergeBackup(r, projects, company);
      projects.sort((a, b) => b.updated.compareTo(a.updated));
      _save();
      _saveCompany();
      if (r.config != null && !await store!.exists('config.json')) {
        cfg.load(r.config!);
        _saveConfig();
      }
      setState(() {});
      _msg('Đã khôi phục $n công trình');
    } catch (e) {
      _msg('Không thực hiện được: $e');
    }
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _go(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    projects.sort((a, b) => b.updated.compareTo(a.updated));
    setState(() {});
  }

  Future<void> _new() async {
    final n = await askText(context, 'Công trình mới', 'Tên công trình / khách hàng');
    if (n == null) return;
    final last = projects.isEmpty ? null : projects.first;
    projects.insert(
      0,
      Project(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: n,
        designPrice: last?.designPrice ?? 150000,
        buildPrice: last?.buildPrice ?? 6500000,
      ),
    );
    _save();
    setState(() {});
  }

  Future<void> _rename(Project pr) async {
    final n = await askText(context, 'Đổi tên', 'Tên công trình / khách hàng', pr.name);
    if (n == null) return;
    pr.name = n;
    pr.updated = DateTime.now().millisecondsSinceEpoch;
    _save();
    setState(() {});
  }

  void _duplicate(Project src) {
    final c = Project.fromJson(jsonDecode(jsonEncode(src.toJson())));
    c.id = DateTime.now().microsecondsSinceEpoch.toString();
    c.name = '${src.title} (bản sao)';
    c.updated = DateTime.now().millisecondsSinceEpoch;
    c.dsnap = {};
    c.bsnap = {};
    c.dcon = {};
    c.bcon = {};
    c.receipts.clear();
    c.expenses.clear();
    c.logs.clear();
    // bản sao là công trình mới: đặt lại tiến độ và ngày
    c.start = '';
    c.end = '';
    for (final st in c.stages) {
      st.pct = 0;
      st.start = 0;
      st.end = 0;
    }
    projects.insert(0, c);
    _save();
    setState(() {});
  }

  Future<void> _delete(Project pr) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Xoá "${pr.title}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true), child: const Text('Xoá')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await saver?.flush();
      await store?.snapshot('truoc-khi-xoa', DateTime.now(), keep: 5);
    } catch (_) {}
    final at = projects.indexOf(pr);
    projects.remove(pr);
    Cloud.I.deleteProject(pr.id);
    _save();
    setState(() {});
    if (!mounted) return;
    final m = ScaffoldMessenger.of(context);
    m.clearSnackBars();
    m.showSnackBar(SnackBar( showCloseIcon: true, persist: false,
      content: Text('Đã xoá "${pr.title}"'),
      duration: const Duration(seconds: 8),
      action: SnackBarAction(
          label: 'Hoàn tác',
          onPressed: () {
            // mốc sửa mới hơn dấu xoá trên máy chủ thì công trình được giữ lại ở mọi máy
            pr.updated = DateTime.now().millisecondsSinceEpoch;
            projects.insert(at.clamp(0, projects.length).toInt(), pr);
            _save();
            if (mounted) setState(() {});
          }),
    ));
  }

  String _q = '', _tab = 'Tất cả';

  bool _match(Project pr) {
    final st = pr.progress >= 100
        ? 'Hoàn thành'
        : (pr.progress > 0 || pr.start.isNotEmpty ? 'Đang thi công' : 'Báo giá');
    return (_tab == 'Tất cả' || _tab == st) &&
        '${pr.title} ${pr.customer} ${pr.address}'
            .toLowerCase()
            .contains(_q.toLowerCase());
  }

  Widget _sum(String a, double v, Color c) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          Text(money(v),
              style: TextStyle(fontWeight: FontWeight.w700, color: c)),
        ]),
      );

  Widget _narrow(Widget w) => Center(
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760), child: w));

  void _open(Project pr) => _go(ProjectScreen(project: pr, company: company, onSave: _save, pages: [
        () => QuoteScreen(project: pr, design: true, company: company.byId(pr.companyId), onSave: _save),
        () => QuoteScreen(project: pr, design: false, company: company.byId(pr.companyId), onSave: _save),
        () => ContractScreen(project: pr, company: company.byId(pr.companyId), onSave: _save),
        () => ManageScreen(project: pr, onSave: _save),
      ]));

  Widget _card(Project pr) => Card(
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: InkWell(
        onTap: () => _open(pr),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Column(children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(pr.title,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                      '${pr.totalArea.toStringAsFixed(1)} m²  ·  Tiến độ ${pr.progress.round()}%',
                      style: const TextStyle(color: Colors.black54)),
                  if (pr.overBudget.isNotEmpty)
                    Text('Chi vượt dự toán: ${pr.overBudget.keys.join(', ')}',
                        style: TextStyle(
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.bold,
                            fontSize: 13)),
                ]),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'ren') _rename(pr);
                  if (v == 'dup') _duplicate(pr);
                  if (v == 'del') _delete(pr);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'ren', child: Text('Đổi tên')),
                  PopupMenuItem(value: 'dup', child: Text('Nhân bản')),
                  PopupMenuItem(value: 'del', child: Text('Xoá')),
                ],
              ),
            ]),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(children: [
                LinearProgressIndicator(
                    value: pr.progress / 100,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    backgroundColor: const Color(0xFFE5E7EB)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: const Color(0xFFF5F6F8),
                      borderRadius: BorderRadius.circular(10)),
                  child: Row(children: [
                    _sum('Thiết kế', pr.designPayable, ink),
                    _sum('Thi công', pr.buildPayable, brand),
                  ]),
                ),
                if (pr.designPayable + pr.buildPayable > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                          'Đã thu ${money(pr.received)} · Còn phải thu ${money(pr.receivable)}'
                          '${overdueAmount(pr, DateTime.now()) > 0 ? ' · Quá hạn ${money(overdueAmount(pr, DateTime.now()))}' : ''}',
                          style: TextStyle(
                              fontSize: 12.5,
                              color: overdueAmount(pr, DateTime.now()) > 0
                                  ? Colors.red.shade700
                                  : null)),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
            ]),
        )),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Bỏ chữ tiêu đề: thanh có 6 nút nên chữ bị cắt thành "Khái..."
        leading: ListenableBuilder(
          listenable: Cloud.I,
          builder: (context, _) => IconButton(
            tooltip: cloudTip(Cloud.I),
            icon: cloudAccountIcon(context, Cloud.I),
            onPressed: loaded ? () => _go(const CloudScreen()) : null,
          ),
        ),
        titleSpacing: 0,
        title: ListenableBuilder(
          listenable: Cloud.I,
          builder: (_, __) => Text(Cloud.I.displayName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13)),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.backup),
            tooltip: 'Sao lưu',
            enabled: loaded,
            onSelected: _backup,
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'out', child: Text('Xuất file sao lưu')),
              const PopupMenuItem(value: 'clean', child: Text('Dọn file đã xuất')),
              const PopupMenuItem(value: 'in', child: Text('Khôi phục từ file')),
              const PopupMenuItem(
                  value: 'snap', child: Text('Bản tự lưu trong máy')),
              if (_rawCorrupt != null)
                const PopupMenuItem(
                    value: 'raw', child: Text('Xuất dữ liệu lỗi')),
              const PopupMenuItem(
                  enabled: false, child: Text('Phiên bản $appVersion')),
            ],
          ),
          IconButton(
            tooltip: 'Nhắc việc',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: loaded ? _reminders : null,
          ),
          IconButton(
            tooltip: 'Hệ số và đơn giá',
            icon: const Icon(Icons.tune),
            onPressed: loaded
                ? () => _go(_narrow(ConfigScreen(onSave: _saveConfig)))
                : null,
          ),
          IconButton(
            tooltip: 'Danh bạ thợ',
            icon: const Icon(Icons.contacts),
            onPressed: loaded ? () => _go(const WorkersScreen()) : null,
          ),
          IconButton(
            tooltip: 'Thông tin công ty',
            icon: const Icon(Icons.business),
            onPressed: () =>
                _go(_narrow(CompaniesScreen(company: company, onSave: _saveCompany))),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: const Text('Công trình mới'),
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : projects.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('Chưa có công trình. Bấm "Công trình mới".',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 24),
                      const Text(
                          'Đang dùng bản cũ? Mở bản cũ, chọn Sao lưu > Xuất file '
                          'sao lưu, rồi quay lại đây và chọn file đó.',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.restore),
                        label: const Text('Chuyển dữ liệu từ bản cũ'),
                        onPressed: () => _backup('in'),
                      ),
                    ]),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(top: 6, bottom: 88),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                      child: TextField(
                        onChanged: (v) => setState(() => _q = v),
                        decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Tìm kiếm công trình...',
                            isDense: true),
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(children: [
                        for (final t in const [
                          'Tất cả', 'Đang thi công', 'Báo giá', 'Hoàn thành'
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                                label: Text(t),
                                showCheckmark: false,
                                selected: _tab == t,
                                onSelected: (_) => setState(() => _tab = t)),
                          ),
                      ]),
                    ),
                    LayoutBuilder(builder: (_, box) {
                      final n = box.maxWidth >= 1100 ? 3 : (box.maxWidth >= 720 ? 2 : 1);
                      return Wrap(children: [
                        for (final pr in projects.where(_match))
                          SizedBox(width: box.maxWidth / n, child: _card(pr)),
                      ]);
                    }),
                  ],
                ),
    );
  }
}
