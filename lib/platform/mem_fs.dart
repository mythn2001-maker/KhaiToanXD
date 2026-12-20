import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// Hệ thống file ảo nằm trong bộ nhớ, dùng cho bản web (trình duyệt không có thư mục máy).
// Chỉ làm những hàm app đang gọi; hàm khác báo lỗi rõ ràng. Dữ liệu thật của bản web
// nằm trên máy chủ (Firestore), bộ nhớ này chỉ là chỗ làm việc trong phiên.

class _Entry {
  Uint8List bytes;
  DateTime modified = DateTime.now();
  _Entry(this.bytes);
}

final Map<String, _Entry> _files = {};
final Set<String> _dirs = {};

String memNorm(String p) {
  var s = p.replaceAll('\\', '/').replaceAll(RegExp(r'/+'), '/');
  if (s.length > 1 && s.endsWith('/')) s = s.substring(0, s.length - 1);
  return s;
}

String _parentOf(String p) {
  final i = p.lastIndexOf('/');
  return i <= 0 ? '/' : p.substring(0, i);
}

// Chỉ dùng cho test: xoá sạch hệ thống file ảo
void memReset() {
  _files.clear();
  _dirs.clear();
}

class MemFile implements File {
  MemFile(String p) : path = memNorm(p);

  @override
  final String path;

  // Nội dung hiện tại (rỗng nếu chưa có file), để vẽ ảnh ngay không cần chờ
  Uint8List get bytes => _files[path]?.bytes ?? Uint8List(0);

  _Entry _need() {
    final e = _files[path];
    if (e == null) throw Exception('Không tìm thấy file $path');
    return e;
  }

  @override
  Directory get parent => MemDirectory(_parentOf(path));

  @override
  Future<bool> exists() async => _files.containsKey(path);

  @override
  bool existsSync() => _files.containsKey(path);

  @override
  Future<int> length() async => _need().bytes.length;

  @override
  DateTime lastModifiedSync() => _need().modified;

  @override
  Future<Uint8List> readAsBytes() async => Uint8List.fromList(_need().bytes);

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async =>
      encoding.decode(_need().bytes);

  @override
  Future<File> writeAsBytes(List<int> bytes,
      {FileMode mode = FileMode.write, bool flush = false}) async {
    _files[path] = _Entry(Uint8List.fromList(bytes));
    return this;
  }

  @override
  Future<File> writeAsString(String contents,
          {FileMode mode = FileMode.write,
          Encoding encoding = utf8,
          bool flush = false}) =>
      writeAsBytes(encoding.encode(contents));

  @override
  Future<File> copy(String newPath) async {
    final e = _need();
    final f = MemFile(newPath);
    await f.writeAsBytes(e.bytes);
    return f;
  }

  @override
  Future<File> rename(String newPath) async {
    final e = _need();
    final n = memNorm(newPath);
    _files.remove(path);
    e.modified = DateTime.now();
    _files[n] = e;
    return MemFile(n);
  }

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    _files.remove(path);
    return this;
  }

  @override
  Future<File> create({bool recursive = false, bool exclusive = false}) async {
    _files.putIfAbsent(path, () => _Entry(Uint8List(0)));
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} chưa hỗ trợ trên web');
}

class MemDirectory implements Directory {
  MemDirectory(String p) : path = memNorm(p);

  @override
  final String path;

  @override
  Future<Directory> create({bool recursive = false}) async {
    _dirs.add(path);
    return this;
  }

  @override
  Future<bool> exists() async =>
      _dirs.contains(path) || _files.keys.any((k) => k.startsWith('$path/'));

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    _files.removeWhere((k, _) => k.startsWith('$path/'));
    _dirs.remove(path);
    return this;
  }

  @override
  Stream<FileSystemEntity> list(
      {bool recursive = false, bool followLinks = true}) async* {
    final pre = path == '/' ? '/' : '$path/';
    for (final k in _files.keys.toList()) {
      if (!k.startsWith(pre)) continue;
      if (!recursive && k.substring(pre.length).contains('/')) continue;
      yield MemFile(k);
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} chưa hỗ trợ trên web');
}
