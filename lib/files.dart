import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'platform/fs.dart';
import 'package:share_plus/share_plus.dart';

const native = MethodChannel('app/native');

// Giữ nguyên dấu tiếng Việt, chỉ bỏ ký tự không được dùng trong tên file
String fileName(String base, String ext) {
  var s = base.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ').trim();
  if (s.runes.length > 70) s = String.fromCharCodes(s.runes.take(70));
  return '$s.$ext';
}

const _viLetters = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
  'A': 'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴ',
  'E': 'ÈÉẸẺẼÊỀẾỆỂỄ',
  'I': 'ÌÍỊỈĨ',
  'O': 'ÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠ',
  'U': 'ÙÚỤỦŨƯỪỨỰỬỮ',
  'Y': 'ỲÝỴỶỸ',
  'D': 'Đ',
};

String _stripAccents(String s) {
  final map = <int, String>{
    for (final e in _viLetters.entries)
      for (final r in e.value.runes) r: e.key
  };
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x300 && r <= 0x36F) continue; // dấu rời (chuỗi NFD)
    b.write(map[r] ?? String.fromCharCode(r));
  }
  return b.toString();
}

// Tên file để chia sẻ qua Zalo và các app chat: chỉ chữ không dấu, số và dấu gạch dưới
// (như "Huong_dan_su_dung_Khai_toan_XD.pdf"). Tên có dấu, khoảng trắng, dấu chấm... làm
// Zalo tự thêm chuỗi mã ngẫu nhiên vào đầu tên file.
String shareFileName(String base, String ext) {
  var s = _stripAccents(base)
      .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  if (s.length > 70) s = s.substring(0, 70).replaceAll(RegExp(r'_+$'), '');
  if (s.isEmpty) s = 'file';
  return '$s.$ext';
}

// Đổi tên có đuôi (vd "Báo giá thiết kế - A.pdf") sang tên an toàn để chia sẻ
String shareNameOf(String name) {
  final i = name.lastIndexOf('.');
  if (i <= 0 || i == name.length - 1) return shareFileName(name, 'bin');
  return shareFileName(name.substring(0, i), name.substring(i + 1));
}

// Hỏi người dùng: lưu vào máy hay chia sẻ
Future<void> saveOrShare(
    BuildContext context, List<int> bytes, String name, String mime) async {
  if (kIsWeb) {
    // Trình duyệt: tải thẳng về máy (thư mục Tải xuống), không có hộp chia sẻ
    try {
      downloadBytes(name, bytes, mime);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Đã tải $name về máy')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không tải được: $e')));
      }
    }
    return;
  }
  final save = await showModalBottomSheet<bool>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('Lưu file vào máy'),
            onTap: () => Navigator.pop(c, true)),
        ListTile(
            leading: const Icon(Icons.share),
            title: const Text('Chia sẻ'),
            onTap: () => Navigator.pop(c, false)),
      ]),
    ),
  );
  if (save == null) return;
  try {
    // Ghi file thật đúng tên để app nhận (Zalo...) không đổi thành mã ngẫu nhiên
    // Lưu vào máy giữ nguyên tên có dấu; chia sẻ dùng tên không dấu để Zalo không đổi tên
    final outName = save ? name : shareNameOf(name);
    final dir = newDir('${(await tempDir()).path}/out');
    await dir.create(recursive: true);
    final f = await newFile('${dir.path}/$outName').writeAsBytes(bytes);
    if (!save) {
      // Chia sẻ qua thư mục Tải xuống để app nhận đọc đúng tên file
      final done = await native.invokeMethod<bool>(
          'share', {'path': f.path, 'name': outName, 'mime': mime});
      if (done == true) return;
      await SharePlus.instance.share(
          ShareParams(files: [XFile(f.path, mimeType: mime, name: outName)]));
      return;
    }
    final ok = await native.invokeMethod<bool>(
        'save', {'path': f.path, 'name': name, 'mime': mime});
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Đã lưu $name')));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không thực hiện được: $e')));
    }
  }
}

// Dọn file báo giá đã xuất ra thư mục Tải xuống của app. days = 0: dọn hết.
// Trả về số file đã xoá. File người dùng tự chọn nơi lưu thì không đụng tới.
Future<int> cleanExports({int days = 0}) async {
  if (kIsWeb) return 0;
  var n = 0;
  try {
    n = await native.invokeMethod<int>('cleanExports', {'days': days}) ?? 0;
  } catch (_) {}
  try {
    final tmp = newDir('${(await tempDir()).path}/out');
    if (await tmp.exists()) await tmp.delete(recursive: true);
  } catch (_) {}
  return n;
}
