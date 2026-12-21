import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'platform/fs.dart';
import 'files.dart';
import 'models.dart';
import 'store.dart';
import 'ui.dart';

Future<File> photoFile(String name) async =>
    newFile('${(await docsDir()).path}/${name.split('/').last}');

// Do app đồng bộ đặt vào: tải ảnh từ máy chủ khi trong máy chưa có file (true nếu tải được)
Future<bool> Function(String name)? photoFetcher;

// Như photoFile, nhưng nếu ảnh chưa có trong máy thì thử tải từ máy chủ trước
Future<File> photoFileReady(String name) async {
  final f = await photoFile(name);
  final fetch = photoFetcher;
  if (fetch != null && !await f.exists()) {
    try {
      await fetch(name);
    } catch (_) {}
  }
  return f;
}

class LogSection extends StatelessWidget {
  final Project pr;
  final VoidCallback changed;
  const LogSection({super.key, required this.pr, required this.changed});

  Future<void> _add(BuildContext context, ImageSource? src) async {
    var photo = '';
    if (src != null) {
      final x = await ImagePicker()
          .pickImage(source: src, maxWidth: 1280, imageQuality: 70);
      if (x == null) return;
      photo = 'log_${DateTime.now().microsecondsSinceEpoch}.jpg';
      await (await photoFile(photo)).writeAsBytes(await x.readAsBytes());
    }
    if (!context.mounted) return;
    final note = await askText(context, 'Nhật ký công trường', 'Ghi chú');
    if (note == null && photo.isEmpty) return;
    pr.logs.insert(
        0, Log(DateTime.now().millisecondsSinceEpoch, note ?? '', photo));
    changed();
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        sectionTitle(context, 'Nhật ký công trường'),
        Wrap(spacing: 6, children: [
          if (!kIsWeb) ActionChip(
              label: const Text('Chụp ảnh'),
              onPressed: () => _add(context, ImageSource.camera)),
          if (!kIsWeb) ActionChip(
              label: const Text('Chọn ảnh'),
              onPressed: () => _add(context, ImageSource.gallery)),
          if (!kIsWeb)
            ActionChip(
              avatar: const Icon(Icons.mic),
              label: const Text('Giọng nói'),
              onPressed: () async {
                try {
                  final s = await native.invokeMethod<String>('speak');
                  if (s == null || s.isEmpty) return;
                  pr.logs.insert(
                      0, Log(DateTime.now().millisecondsSinceEpoch, s, ''));
                  changed();
                } on PlatformException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${e.message}')));
                  }
                }
              }),
          ActionChip(
              label: const Text('Ghi chú'),
              onPressed: () => _add(context, null)),
        ]),
        for (var i = 0; i < pr.logs.length; i++)
          Card(
            key: ObjectKey(pr.logs[i]),
            child: Column(children: [
              if (!kIsWeb && pr.logs[i].photo.isNotEmpty)
                FutureBuilder<File>(
                  future: photoFileReady(pr.logs[i].photo),
                  builder: (_, s) => s.data == null
                      ? const SizedBox()
                      : fileImage(s.data!,
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Text('Không tìm thấy ảnh')),
                ),
              ListTile(
                title: Text(pr.logs[i].note),
                subtitle: Text(() {
                  final d = DateTime.fromMillisecondsSinceEpoch(pr.logs[i].date);
                  return '${dmyDate(d)} ${two(d.hour)}:${two(d.minute)}';
                }()),
                trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () =>
                        removeWithUndo(context, pr.logs, i, changed)),
              ),
            ]),
          ),
      ]);
}

// log_: ảnh nhật ký, rc_: ảnh biên lai thu/chi
final _logPhoto = RegExp(r'^(log|rc)_\d+\.jpg$');

// Ảnh nhật ký không công trình nào dùng, không nằm trong bản lưu nào và quá [days] ngày
List<String> orphanPhotos(Map<String, DateTime> files, Set<String> used,
    Iterable<String> savedRaw, DateTime now,
    {int days = 30}) =>
    [
      for (final e in files.entries)
        if (_logPhoto.hasMatch(e.key) &&
            !used.contains(e.key) &&
            now.difference(e.value).inDays >= days &&
            !savedRaw.any((r) => r.contains(e.key)))
          e.key
    ];

// Chạy khi khởi động, chỉ khi dữ liệu đọc sạch. Đọc không được bản lưu nào thì bỏ qua.
Future<void> cleanPhotos(Store st, List<Project> projects) async {
  final dir = await docsDir();
  final files = <String, DateTime>{};
  await for (final e in dir.list()) {
    if (e is File) files[baseName(e.path)] = e.lastModifiedSync();
  }
  if (files.keys.every((n) => !_logPhoto.hasMatch(n))) return;
  final raws = <String>[];
  for (final s in await st.listSnapshots()) {
    final r = await st.read('snapshots/${s.name}');
    if (r == null) return;
    raws.add(r);
  }
  for (final n in ['projects.json', 'projects.json.bak']) {
    final r = await st.read(n);
    if (r != null) raws.add(r);
  }
  final c = await st.latestCorrupt();
  if (c != null) raws.add(c);
  final used = {
    for (final p in projects)
      ...[
        for (final g in p.logs)
          if (g.photo.isNotEmpty) g.photo.split('/').last,
        for (final e in [...p.receipts, ...p.expenses])
          if (e.photo.isNotEmpty) e.photo.split('/').last,
      ]
  };
  for (final n in orphanPhotos(files, used, raws, DateTime.now())) {
    try {
      await newFile('${dir.path}/$n').delete();
    } catch (_) {}
  }
}
