import 'platform/fs.dart' show reloadPage;
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_config.dart';
import 'models.dart';
import 'store.dart';
import 'sync_logic.dart';

// Màn hình danh sách (nơi giữ dữ liệu trong bộ nhớ) cung cấp cho lớp đồng bộ
// Tạm tắt đồng bộ ảnh: ảnh chỉ nằm trên điện thoại đã chụp. Đặt true để bật lại.
const bool photoSync = false;

abstract class CloudHost {
  List<Project> get projects;
  void addProject(Project p);
  void removeProject(Project p);
  // Sau khi nhận thay đổi từ máy chủ: sắp xếp lại, ghi file, vẽ lại màn hình
  void remoteApplied();
  // Nhận cấu hình / thông tin công ty / danh bạ thợ từ máy chủ: key = config | company | workers
  Future<void> applyShared(String key, String json);
  // Giữ một bản sao dữ liệu trong máy trước lần đồng bộ đầu tiên
  Future<void> beforeFirstSync();
  // Máy đang giữ dữ liệu của tài khoản khác: lưu một bản rồi xoá dữ liệu trong máy
  // để nạp dữ liệu của tài khoản vừa đăng nhập
  Future<void> switchAccount();
  // Tên các file ảnh (biên lai, nhật ký) mà công trình đang dùng
  Set<String> referencedPhotos();
  Future<File> photoFileFor(String name);
}

enum CloudState { off, loading, signedOut, ready }

enum SyncStatus { synced, pending, offline, error }

const sharedFiles = {
  'config.json': 'config',
  'company.json': 'company',
  'workers.json': 'workers',
};

class Cloud extends ChangeNotifier {
  Cloud._();
  static final Cloud I = Cloud._();

  CloudState state = CloudState.off;
  SyncStatus status = SyncStatus.synced;
  String uid = '';
  String? lastError; // lỗi gần nhất, hiện cho người dùng
  String? initError; // lỗi khi khởi tạo Firebase

  FirebaseAuth? _auth;
  FirebaseFirestore? _db;
  SharedPreferences? _prefs;
  Store? _store;
  CloudHost? _host;
  final _tracker = PushTracker();
  StreamSubscription? _subUser, _subProjects, _subShared;
  Timer? _debounce;
  bool _applying = false;
  bool _gotFirstProjects = false;
  bool _gotFirstShared = false;
  final _sharedPushed = <String, String>{}; // key → nội dung đã gửi/nhận

  // Ảnh: chỉ mục trên máy chủ (tên → mốc gửi), ảnh đang gửi, ảnh bị bỏ qua
  final _remotePhotos = <String, int>{};
  final _inflight = <String>{};
  final _skipped = <String>{};
  StreamSubscription? _subPhotos;
  Timer? _photoTimer;
  bool _gotPhotoIndex = false;
  bool _photoRunning = false;
  bool _photoAgain = false;
  int photosPending = 0; // số ảnh đang chờ gửi hoặc tải

  bool get configured => FirebaseSettings.configured;
  bool get active => state == CloudState.ready;

  // Dữ liệu của mỗi tài khoản nằm riêng dưới users/{uid}
  DocumentReference<Map<String, dynamic>> get _root => _db!.collection('users').doc(uid);
  User? get user => _auth?.currentUser;
  String get email => (user?.email ?? '').toLowerCase();

  void _set({CloudState? s, SyncStatus? st}) {
    if (s != null) state = s;
    if (st != null) status = st;
    notifyListeners();
  }

  // ───────── Khởi tạo ─────────

  Future<void> init(SharedPreferences prefs, Store store, CloudHost host) async {
    _prefs = prefs;
    _store = store;
    _host = host;
    if (!configured) {
      state = CloudState.off;
      notifyListeners();
      return;
    }
    try {
      await Firebase.initializeApp(
          options: FirebaseOptions(
        apiKey: kIsWeb ? FirebaseSettings.webApiKey : FirebaseSettings.apiKey,
        appId: kIsWeb ? FirebaseSettings.webAppId : FirebaseSettings.appId,
        messagingSenderId: FirebaseSettings.messagingSenderId,
        projectId: FirebaseSettings.projectId,
        authDomain: kIsWeb ? '${FirebaseSettings.projectId}.firebaseapp.com' : null,
        storageBucket: FirebaseSettings.storageBucket.isEmpty
            ? null
            : FirebaseSettings.storageBucket,
      ));
      _auth = FirebaseAuth.instance;
      _db = FirebaseFirestore.instance;
      // Bộ nhớ đệm giảm lượt đọc; trên web dùng chung được giữa nhiều thẻ
      _db!.settings = Settings(
          persistenceEnabled: true,
          webPersistentTabManager: WebPersistentMultipleTabManager(),
          cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
      Store.onWritten = _fileWritten;
      _set(s: CloudState.loading);
      _subUser = _auth!.userChanges().listen(_onUser, onError: (e) {
        lastError = '$e';
        _set(s: CloudState.signedOut);
      });
    } catch (e) {
      initError = '$e';
      _set(s: CloudState.off);
    }
  }

  Future<void> _onUser(User? u) async {
    // Đổi tên hiển thị cũng phát sự kiện này: không khởi động lại đồng bộ
    if (u != null && u.uid == uid && state == CloudState.ready) {
      notifyListeners();
      return;
    }
    _stopSync();
    uid = '';
    if (u == null) {
      _set(s: CloudState.signedOut);
      return;
    }
    _set(s: CloudState.loading);
    try {
      // Máy đang giữ dữ liệu của tài khoản khác thì không được trộn vào tài khoản này
      final owner = _prefs?.getString('cloud_owner');
      if (owner != null && owner != u.uid) {
        await _host?.switchAccount();
      }
      await _prefs?.setString('cloud_owner', u.uid);
    } catch (e) {
      lastError = 'Không chuyển được dữ liệu sang tài khoản mới: $e';
      await _auth?.signOut();
      return;
    }
    uid = u.uid;
    lastError = null;
    _set(s: CloudState.ready);
    _startSync();
  }

  // ───────── Tài khoản ─────────

  // Android: hộp chọn tài khoản Google ngay trong app (không mở trình duyệt, nên không còn
  // trang lỗi "missing initial state"). Cần điền googleServerClientId trong firebase_config.dart;
  // để trống hoặc gặp lỗi cấu hình thì quay về cách cũ (mở trình duyệt).
  Future<String?> signInGoogle() => _guard(() async {
        if (kIsWeb) {
          await _auth!.signInWithPopup(GoogleAuthProvider());
          return;
        }
        if (FirebaseSettings.googleServerClientId.isNotEmpty) {
          try {
            final g = GoogleSignIn(
                serverClientId: FirebaseSettings.googleServerClientId,
                scopes: const ['email']);
            final acc = await g.signIn();
            if (acc == null) return; // người dùng đóng hộp chọn tài khoản
            final au = await acc.authentication;
            await _auth!.signInWithCredential(GoogleAuthProvider.credential(
                idToken: au.idToken, accessToken: au.accessToken));
            return;
          } on PlatformException catch (e) {
            if (e.code == 'sign_in_canceled') return;
            // lỗi cấu hình (thiếu SHA-1, sai mã máy khách...): dùng cách cũ
          }
        }
        await _auth!.signInWithProvider(GoogleAuthProvider());
      });

  Future<String?> signInEmail(String mail, String pass) => _guard(() async {
        await _auth!.signInWithEmailAndPassword(email: mail.trim(), password: pass);
      });

  Future<String?> register(String mail, String pass) => _guard(() async {
        final c = await _auth!
            .createUserWithEmailAndPassword(email: mail.trim(), password: pass);
        await c.user?.sendEmailVerification();
      });

  Future<String?> resetPassword(String mail) => _guard(() async {
        await _auth!.sendPasswordResetEmail(email: mail.trim());
      });

  String get displayName => user?.displayName?.trim() ?? '';

  Future<String?> rename(String name) => _guard(() async {
        await user!.updateDisplayName(name.trim());
        await user!.reload();
        notifyListeners();
      });

  Future<void> signOut() async {
    _stopSync();
    // Web: chỉ xoá bộ nhớ đệm khi mọi thay đổi đã lên máy chủ
    var sent = false;
    if (kIsWeb) {
      try {
        await _db!.waitForPendingWrites().timeout(const Duration(seconds: 5));
        sent = true;
      } catch (_) {}
    }
    _tracker.clear();
    await _auth?.signOut();
    if (!kIsWeb && FirebaseSettings.googleServerClientId.isNotEmpty) {
      try {
        await GoogleSignIn().signOut(); // lần sau hiện lại hộp chọn tài khoản
      } catch (_) {}
    }
    if (sent) {
      try {
        await _db!.terminate();
        await _db!.clearPersistence();
      } catch (_) {} // còn thẻ khác đang mở
      reloadPage();
    }
  }

  Future<String?> _guard(Future<void> Function() f) async {
    try {
      await f();
      return null;
    } catch (e) {
      return _viError(e);
    }
  }

  static String _viError(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'Email không hợp lệ.';
        case 'user-disabled':
          return 'Tài khoản này đã bị khoá.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Sai email hoặc mật khẩu.';
        case 'email-already-in-use':
          return 'Email này đã có tài khoản. Hãy đăng nhập, hoặc chọn Quên mật khẩu.';
        case 'weak-password':
          return 'Mật khẩu quá yếu, cần ít nhất 6 ký tự.';
        case 'network-request-failed':
          return 'Không có mạng. Kiểm tra kết nối rồi thử lại.';
        case 'too-many-requests':
          return 'Thử quá nhiều lần. Chờ một lát rồi thử lại.';
        case 'operation-not-allowed':
          return 'Cách đăng nhập này chưa được bật trong Firebase Console.';
        case 'web-context-canceled':
        case 'canceled':
        case 'popup-closed-by-user':
          return 'Đã huỷ đăng nhập.';
      }
      return 'Lỗi đăng nhập (${e.code}). ${e.message ?? ''}'.trim();
    }
    if (e is FirebaseException) {
      if (e.code == 'permission-denied') {
        return 'Không có quyền ghi dữ liệu. Kiểm tra đã dán đúng luật bảo mật trong Firebase chưa.';
      }
      if (e.code == 'unavailable') return 'Không có mạng hoặc máy chủ chưa phản hồi.';
      return 'Lỗi máy chủ (${e.code}).';
    }
    return '$e';
  }

  // ───────── Đồng bộ ─────────

  void _stopSync() {
    _subProjects?.cancel();
    _subShared?.cancel();
    _subProjects = _subShared = null;
    _subPhotos?.cancel();
    _subPhotos = null;
    _photoTimer?.cancel();
    _remotePhotos.clear();
    _inflight.clear();
    _gotPhotoIndex = false;
    photosPending = 0;
    _debounce?.cancel();
    _gotFirstProjects = false;
    _gotFirstShared = false;
    _tracker.clear();
    _sharedPushed.clear();
    status = SyncStatus.synced;
  }

  void _startSync() {
    _subProjects = _root
        .collection('projects')
        .snapshots(includeMetadataChanges: true)
        .listen(_onProjects, onError: _syncError);
    _subShared = _root
        .collection('shared')
        .snapshots(includeMetadataChanges: true)
        .listen(_onShared, onError: _syncError);
    // Chỉ mục ảnh rất nhẹ (tên, mốc, dung lượng); nội dung ảnh nằm ở bộ sưu tập photodata
    // và chỉ tải khi cần.
    if (!photoSync) return;
    _subPhotos = _root
        .collection('photos')
        .snapshots(includeMetadataChanges: true)
        .listen(_onPhotoIndex, onError: _syncError);
  }

  void _syncError(Object e) {
    lastError = _viError(e);
    _set(st: SyncStatus.error);
  }

  void _updateStatus(SnapshotMetadata m) {
    final next = m.hasPendingWrites
        ? SyncStatus.pending
        : (m.isFromCache ? SyncStatus.offline : SyncStatus.synced);
    if (next != status) _set(st: next);
  }

  Project? _find(String id) {
    for (final p in _host!.projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> _onProjects(QuerySnapshot<Map<String, dynamic>> s) async {
    final host = _host;
    if (host == null) return;
    _updateStatus(s.metadata);
    // Chỉ coi là "lần đầu" khi dữ liệu đã được máy chủ xác nhận, kẻo bộ nhớ đệm còn trống
    // bị hiểu nhầm là máy chủ chưa có gì rồi ghi đè bản mới hơn.
    final first = !_gotFirstProjects && !s.metadata.isFromCache;
    if (first) {
      // Trước lần đồng bộ đầu tiên trên máy này: giữ một bản dữ liệu trong máy
      if (!(_prefs?.getBool('cloud_first_$uid') ?? false)) {
        try {
          await host.beforeFirstSync();
        } catch (_) {}
        await _prefs?.setBool('cloud_first_$uid', true);
      }
      _gotFirstProjects = true;
    }
    var applied = false;
    final seen = <String>{};
    for (final c in s.docChanges) {
      final doc = c.doc;
      if (c.type == DocumentChangeType.removed) continue;
      final r = RemoteDoc.fromMap(doc.data());
      if (r == null) continue;
      seen.add(r.id);
      if (doc.metadata.hasPendingWrites) continue; // thay đổi do chính máy này vừa ghi
      final local = _find(r.id);
      switch (decide(local, r)) {
        case SyncAct.none:
          if (local != null && !_tracker.knows(r.id)) {
            // lấy nội dung trên máy chủ làm mốc: nếu máy này đã sửa mà chưa gửi thì sẽ được gửi
            final p = _parse(r);
            _tracker.setSynced(
                r.id, contentHash((p ?? local).toJson()), r.u);
          }
          break;
        case SyncAct.add:
          final p = _parse(r);
          if (p == null) break;
          host.addProject(p);
          _tracker.setSynced(p.id, contentHash(p.toJson()), r.u);
          applied = true;
          break;
        case SyncAct.replace:
          final p = _parse(r);
          if (p == null || local == null) break;
          local.copyFrom(p);
          _tracker.setSynced(local.id, contentHash(local.toJson()), r.u);
          applied = true;
          break;
        case SyncAct.remove:
          if (local != null) {
            host.removeProject(local);
            applied = true;
          }
          _tracker.forget(r.id);
          break;
        case SyncAct.push:
          if (local != null) _push(local);
          break;
      }
    }
    if (first) {
      // Công trình chỉ có trong máy (chưa có trên máy chủ): đưa lên
      final remoteIds = {
        for (final d in s.docs)
          if (d.data()['id'] is String) d.data()['id'] as String
      };
      for (final p in List.of(host.projects)) {
        if (!remoteIds.contains(p.id)) _push(p);
      }
    }
    if (applied) host.remoteApplied();
    if (first) projectsChanged(); // gửi các thay đổi làm lúc không có mạng
    _schedulePhotos();
  }

  Project? _parse(RemoteDoc r) {
    try {
      final j = jsonDecode(r.json);
      if (j is! Map) return null;
      return Project.fromJson(j);
    } catch (_) {
      return null;
    }
  }

  // Gọi mỗi khi dữ liệu công trình đổi (sau _save của màn hình danh sách)
  void projectsChanged() {
    if (!active || _host == null || !_gotFirstProjects) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      for (final p in _tracker.changed(List.of(_host!.projects))) {
        _push(p);
      }
      _schedulePhotos();
    });
  }

  void _push(Project p) {
    final db = _db;
    if (db == null || !active) return;
    final j = p.toJson();
    final json = jsonEncode(j);
    if (json.length > 900000) {
      lastError = 'Công trình "${p.title}" quá lớn để đồng bộ (gần 1 MB).';
      _set(st: SyncStatus.error);
      return;
    }
    _tracker.setSynced(p.id, contentHash(j), p.updated);
    _root.collection('projects').doc(docIdFor(p.id)).set({
      'id': p.id,
      'u': p.updated,
      'deleted': false,
      'json': json,
      'by': email,
    }).then((_) {
      if (status == SyncStatus.error) _set(st: SyncStatus.synced);
    }).catchError((Object e) {
      _tracker.forget(p.id); // lần lưu sau sẽ thử gửi lại
      lastError = _viError(e);
      _set(st: SyncStatus.error);
    });
  }

  // Xoá công trình trên mọi máy
  void deleteProject(String id) {
    final db = _db;
    if (db == null || !active) return;
    _tracker.forget(id);
    _root.collection('projects').doc(docIdFor(id)).set({
      'id': id,
      'u': DateTime.now().millisecondsSinceEpoch,
      'deleted': true,
      'json': '',
      'by': email,
    }).catchError((Object e) {
      lastError = _viError(e);
      _set(st: SyncStatus.error);
    });
  }

  // ── Cấu hình, thông tin công ty, danh bạ thợ ──

  int _localU(String key) => _prefs?.getInt('cloud_u_${uid}_$key') ?? 0;

  void _fileWritten(String name, String content) {
    final key = sharedFiles[name];
    if (key == null || _applying || !active || !_gotFirstShared) return;
    if (_sharedPushed[key] == content) return;
    _pushShared(key, content);
  }

  void _pushShared(String key, String content) {
    final db = _db;
    if (db == null) return;
    if (content.length > 900000) {
      lastError = 'Dữ liệu "$key" quá lớn để đồng bộ.';
      _set(st: SyncStatus.error);
      return;
    }
    final u = DateTime.now().millisecondsSinceEpoch;
    _sharedPushed[key] = content;
    _prefs?.setInt('cloud_u_${uid}_$key', u);
    _root.collection('shared').doc(key).set({
      'id': key,
      'u': u,
      'json': content,
      'by': email,
    }).catchError((Object e) {
      _sharedPushed.remove(key);
      lastError = _viError(e);
      _set(st: SyncStatus.error);
    });
  }

  Future<void> _onShared(QuerySnapshot<Map<String, dynamic>> s) async {
    final host = _host, st = _store;
    if (host == null || st == null) return;
    final first = !_gotFirstShared && !s.metadata.isFromCache;
    final seen = <String>{};
    for (final c in s.docChanges) {
      final doc = c.doc;
      if (c.type == DocumentChangeType.removed) continue;
      final key = doc.id;
      if (!sharedFiles.containsValue(key)) continue;
      seen.add(key);
      if (doc.metadata.hasPendingWrites) continue;
      final d = doc.data() ?? {};
      final json = d['json'] is String ? d['json'] as String : '';
      final u = d['u'] is num ? (d['u'] as num).toInt() : 0;
      if (json.isEmpty) continue;
      _sharedPushed[key] = json;
      if (u > _localU(key)) {
        _applying = true;
        try {
          await host.applyShared(key, json);
          await _prefs?.setInt('cloud_u_${uid}_$key', u);
        } catch (_) {
        } finally {
          _applying = false;
        }
      }
    }
    if (first) {
      _gotFirstShared = true;
      // Mục nào máy chủ chưa có thì đưa bản trong máy lên
      for (final e in sharedFiles.entries) {
        if (seen.contains(e.value)) continue;
        final raw = await st.read(e.key);
        if (raw != null && raw.trim().isNotEmpty) _pushShared(e.value, raw);
      }
    }
  }

  // ── Ảnh biên lai và ảnh nhật ký ──
  //
  // Mỗi ảnh gồm hai tài liệu: photos/{mã} (chỉ mục nhẹ) và photodata/{mã} (nội dung ảnh).
  // App chỉ lắng nghe chỉ mục. Ảnh nào công trình dùng mà máy chủ chưa có thì gửi lên,
  // ảnh nào máy chủ có mà máy này chưa có thì tải về.

  static const _maxPhotoBytes = 700000; // tài liệu Firestore tối đa 1 MiB

  void _onPhotoIndex(QuerySnapshot<Map<String, dynamic>> s) {
    for (final c in s.docChanges) {
      final d = c.doc.data();
      final name = d?['name'];
      if (name is! String) continue;
      if (c.type == DocumentChangeType.removed) {
        _remotePhotos.remove(name);
      } else {
        _remotePhotos[name] = d?['u'] is num ? (d!['u'] as num).toInt() : 0;
        _inflight.remove(name);
      }
    }
    if (!s.metadata.isFromCache && !_gotPhotoIndex) {
      _gotPhotoIndex = true;
      if (kIsWeb) refreshUi(); // ảnh đang chờ chỉ mục thì vẽ lại để tải
    }
    _schedulePhotos();
  }

  void _schedulePhotos([Duration after = const Duration(seconds: 2)]) {
    if (!active || !_gotFirstProjects || !_gotPhotoIndex) return;
    _photoTimer?.cancel();
    _photoTimer = Timer(after, _photoWork);
  }

  Future<void> _photoWork() async {
    if (_photoRunning) {
      _photoAgain = true;
      return;
    }
    _photoRunning = true;
    var more = false;
    try {
      do {
        _photoAgain = false;
        final host = _host;
        if (host == null || !active) break;
        final refs = host.referencedPhotos().where(validPhotoName).toSet();
        final local = <String>{};
        for (final n in refs) {
          if (await (await host.photoFileFor(n)).exists()) local.add(n);
        }
        final remote = _remotePhotos.keys.toSet();
        // Bản web chỉ tải ảnh khi cần xem (mỗi lần mở trang bộ nhớ ảo trống, tải hết sẽ tốn lượt đọc)
        final down = kIsWeb ? <String>[] : photosToDownload(refs, remote, local);
        final up = photosToUpload(refs, remote, local)
            .where((n) => !_inflight.contains(n) && !_skipped.contains(n))
            .toList();
        photosPending = down.length + up.length;
        notifyListeners();
        var got = 0;
        for (final n in down) {
          if (!active) break;
          if (await _downloadPhoto(n)) {
            got++;
            if (got % 5 == 0) refreshUi();
          }
          photosPending--;
        }
        if (got > 0) refreshUi();
        // Mỗi lượt gửi tối đa 200 ảnh để không dồn dập; còn thì hẹn lượt sau
        for (final n in up.take(200)) {
          if (!active) break;
          await _uploadPhoto(n);
          photosPending--;
        }
        more = up.length > 200;
        await _cleanupPhotos(refs);
      } while (_photoAgain && active);
    } catch (e) {
      lastError = _viError(e);
      _set(st: SyncStatus.error);
    } finally {
      _photoRunning = false;
      photosPending = 0;
      notifyListeners();
    }
    if (more) _schedulePhotos(const Duration(minutes: 1));
  }

  Future<void> _uploadPhoto(String name) async {
    final host = _host;
    if (host == null) return;
    try {
      final bytes = await (await host.photoFileFor(name)).readAsBytes();
      if (bytes.length > _maxPhotoBytes) {
        _skipped.add(name);
        lastError = 'Ảnh $name quá lớn (trên 700 KB) nên không đồng bộ được.';
        notifyListeners();
        return;
      }
      final id = docIdFor(name);
      final b = _db!.batch();
      b.set(_root.collection('photodata').doc(id),
          {'name': name, 'data': Blob(bytes)});
      b.set(_root.collection('photos').doc(id), {
        'name': name,
        'u': DateTime.now().millisecondsSinceEpoch,
        'size': bytes.length,
      });
      _inflight.add(name);
      try {
        await b.commit().timeout(const Duration(seconds: 25));
      } on TimeoutException {
        // Không có mạng: lệnh ghi nằm trong hàng đợi của Firestore, có mạng sẽ tự gửi
      }
    } catch (e) {
      _inflight.remove(name);
      lastError = _viError(e);
      _set(st: SyncStatus.error);
    }
  }

  final _fetching = <String, Future<bool>>{};

  // Tải một ảnh từ máy chủ khi cần xem (nếu trong máy chưa có). true nếu ảnh đã sẵn sàng.
  Future<bool> ensurePhoto(String name) async {
    final host = _host;
    if (host == null || !active || !validPhotoName(name)) return false;
    final f = await host.photoFileFor(name);
    if (await f.exists()) return true;
    if (!_remotePhotos.containsKey(name)) return false;
    return _fetching[name] ??=
        _downloadPhoto(name).whenComplete(() => _fetching.remove(name));
  }

  Future<bool> _downloadPhoto(String name) async {
    final host = _host;
    if (host == null) return false;
    try {
      final d = await _root.collection('photodata').doc(docIdFor(name)).get();
      final blob = d.data()?['data'];
      if (blob is! Blob) return false;
      await (await host.photoFileFor(name)).writeAsBytes(blob.bytes);
      return true;
    } catch (_) {
      return false; // lần sau thử lại
    }
  }

  // Dọn ảnh trên máy chủ không còn công trình nào dùng. Mỗi ngày một lần.
  Future<void> _cleanupPhotos(Set<String> refs) async {
    final prefs = _prefs;
    if (prefs == null || !_gotPhotoIndex || !_gotFirstProjects) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final key = 'cloud_clean_$uid';
    if (now - (prefs.getInt(key) ?? 0) < 24 * 3600 * 1000) return;
    final del = photosToDelete(refs, _remotePhotos, now);
    for (var i = 0; i < del.length; i += 200) {
      final b = _db!.batch();
      for (final n in del.skip(i).take(200)) {
        final id = docIdFor(n);
        b.delete(_root.collection('photodata').doc(id));
        b.delete(_root.collection('photos').doc(id));
      }
      try {
        await b.commit().timeout(const Duration(seconds: 25));
      } on TimeoutException {
        return; // không có mạng, ngày mai dọn tiếp
      }
    }
    await prefs.setInt(key, now);
  }

  // Vẽ lại mọi màn hình đang mở để thấy ngay dữ liệu vừa nhận
  static void refreshUi() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void visit(Element e) {
        e.markNeedsBuild();
        e.visitChildren(visit);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(visit);
    });
    WidgetsBinding.instance.scheduleFrame();
  }
}
