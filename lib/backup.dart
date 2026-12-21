import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'platform/fs.dart';
import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';
import 'config.dart';
import 'log_section.dart';
import 'models.dart';
import 'settings_store.dart';

// Ghi file sao lưu .zip theo luồng ra đĩa: data.json + photos/ (ảnh lưu nguyên, không nén lại).
// Không nạp toàn bộ ảnh vào bộ nhớ nên nhiều trăm ảnh vẫn an toàn.
Future<void> writeBackupZip(
    String path, Map<String, dynamic> data, Map<String, File> photos) async {
  final dataFile = newFile('$path.data.tmp');
  await dataFile.writeAsString(jsonEncode(data));
  final enc = ZipFileEncoder()..create(path);
  try {
    await enc.addFile(dataFile, 'data.json');
    for (final e in photos.entries) {
      await enc.addFile(e.value, 'photos/${e.key}', ZipFileEncoder.STORE);
    }
  } finally {
    await enc.close();
    try {
      await dataFile.delete();
    } catch (_) {}
  }
}

Future<void> exportBackup(List<Project> projects, Company co) async {
  final st = await openStore();
  final d = DateTime.now();
  final zipName = 'khaitoan-${d.year}${two(d.month)}${two(d.day)}.zip';
  final photos = <String, File>{};
  for (final pr in projects) {
    for (final name in [
      for (final l in pr.logs) l.photo,
      for (final e in [...pr.receipts, ...pr.expenses]) e.photo,
    ]) {
      if (name.isEmpty) continue;
      final f = await photoFile(name);
      if (await f.exists()) photos[name.split('/').last] = f;
    }
  }
  final data = {
    'app': 'khaitoanxd',
    'format': 2,
    'workers': await loadWorkers(st),
    'company': co.toJson(),
    'config': cfg.toJson(),
    'projects': projects.map((e) => e.toJson()).toList(),
  };
  if (kIsWeb) {
    // Trình duyệt: ghép file .zip trong bộ nhớ rồi tải về máy
    final zip = Archive();
    final jsonBytes = utf8.encode(jsonEncode(data));
    zip.addFile(ArchiveFile('data.json', jsonBytes.length, jsonBytes));
    for (final e in photos.entries) {
      final b = await e.value.readAsBytes();
      zip.addFile(ArchiveFile('photos/${e.key}', b.length, b));
    }
    downloadBytes(zipName, ZipEncoder().encode(zip)!, 'application/zip');
    return;
  }
  final tmp = newDir('${(await tempDir()).path}/backup');
  if (await tmp.exists()) await tmp.delete(recursive: true);
  await tmp.create(recursive: true);
  final path = '${tmp.path}/$zipName';
  await writeBackupZip(path, data, photos);
  await SharePlus.instance.share(ShareParams(
      files: [XFile(path, mimeType: 'application/zip')]));
}

// Xuất bản sao dữ liệu thô khi app từng đọc lỗi, để cứu dữ liệu
Future<void> exportRawText(String text) async {
  final bytes = Uint8List.fromList(utf8.encode(text));
  if (kIsWeb) {
    downloadBytes('khaitoan-du-lieu-loi.json', bytes, 'application/json');
    return;
  }
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'application/json')],
    fileNameOverrides: ['khaitoan-du-lieu-loi.json'],
  ));
}

class Backup {
  final List<Project> projects;
  final Company company;
  final Map? config;
  final List workers;
  final Map<String, List<int>> photos;
  Backup(this.projects, this.company, this.config,
      [this.workers = const [], this.photos = const {}]);
}

final _photoName = RegExp(r'^[A-Za-z0-9_.\-]+$');

// Phân tích dữ liệu sao lưu (thuần bộ nhớ, chưa ghi gì ra máy)
Backup parseBackupMap(Map j, [Map<String, List<int>> photos = const {}]) {
  if (j['app'] != 'khaitoanxd') {
    throw 'đây không phải file sao lưu Khái toán XD';
  }
  final list = j['projects'];
  if (list is! List) throw 'file sao lưu thiếu danh sách công trình';
  return Backup(
    [
      for (final e in list)
        if (e is Map) Project.fromJson(e)
    ],
    Company.fromJson(j['company'] is Map ? j['company'] : null),
    j['config'] is Map ? j['config'] : null,
    j['workers'] is List ? j['workers'] : const [],
    photos,
  );
}

// Đọc và kiểm tra toàn bộ file. Bước này KHÔNG ghi gì lên máy.
Future<Backup?> pickBackup() async {
  final f = await openFile();
  if (f == null) return null;
  return parseBackupBytes(await f.readAsBytes());
}

// Nhận dạng .zip hoặc .json cũ; lỗi thì ném chuỗi tiếng Việt
Backup parseBackupBytes(Uint8List bytes) {
  try {
    if (bytes.length > 2 && bytes[0] == 0x50 && bytes[1] == 0x4B) {
      // file .zip (từ v1.7)
      final zip = ZipDecoder().decodeBytes(bytes);
      List<int>? data;
      final photos = <String, List<int>>{};
      for (final e in zip.files) {
        if (!e.isFile) continue;
        final content = e.content as List<int>;
        if (e.name == 'data.json') {
          data = content;
        } else if (e.name.startsWith('photos/')) {
          final n = e.name.substring(7);
          if (_photoName.hasMatch(n)) photos[n] = content;
        }
      }
      if (data == null) throw 'thiếu data.json';
      return parseBackupMap(jsonDecode(utf8.decode(data)) as Map, photos);
    }
    // file .json (bản cũ, ảnh nằm trong JSON dạng base64)
    final j = jsonDecode(utf8.decode(bytes));
    if (j is! Map) throw 'sai định dạng';
    final photos = <String, List<int>>{};
    final raw = j['photos'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final n = '${e.key}'.split('/').last;
        if (e.value is String && _photoName.hasMatch(n)) {
          photos[n] = base64Decode(e.value as String);
        }
      }
    }
    return parseBackupMap(j, photos);
  } on String {
    rethrow;
  } catch (_) {
    throw 'file sao lưu bị hỏng hoặc sai định dạng';
  }
}

// Chỉ gọi sau khi pickBackup thành công: ghi ảnh và gộp danh bạ thợ
Future<void> applyBackupFiles(Backup b) async {
  for (final e in b.photos.entries) {
    await (await photoFile(e.key)).writeAsBytes(e.value);
  }
  final add = cleanWorkers(b.workers);
  if (add.isEmpty) return;
  final st = await openStore();
  final workers = <String>{
    for (final w in await loadWorkers(st)) jsonEncode(w),
    for (final w in add) jsonEncode(w),
  };
  await st.writeAtomic('workers.json', '[${workers.join(',')}]');
}

// Trùng công trình thì giữ bản mới hơn; trả về số công trình được cập nhật
int mergeBackup(Backup b, List<Project> cur, Company co) {
  var n = 0;
  for (final pr in b.projects) {
    final i = cur.indexWhere((e) => e.id == pr.id);
    if (i < 0) {
      cur.add(pr);
    } else if (pr.updated > cur[i].updated) {
      cur[i] = pr;
    } else {
      continue;
    }
    n++;
  }
  if (co.name.isEmpty && co.logo.isEmpty) {
    co.name = b.company.name;
    co.address = b.company.address;
    co.phone = b.company.phone;
    co.logo = b.company.logo;
  }
  for (final o in b.company.others) {
    if (!co.all.any((e) => e.id == o.id)) co.others.add(o);
  }
  return n;
}
