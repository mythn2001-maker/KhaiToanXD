import 'dart:io';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;
import 'mem_fs.dart';

// Bản cho trình duyệt: file nằm trong bộ nhớ (xem mem_fs.dart)

File newFile(String path) => MemFile(path);
Directory newDir(String path) => MemDirectory(path);
Future<Directory> docsDir() async => MemDirectory('/docs');
Future<Directory> tempDir() async => MemDirectory('/tmp');

Widget fileImage(File f,
        {double? width,
        double? height,
        BoxFit? fit,
        int? cacheWidth,
        ImageErrorWidgetBuilder? errorBuilder}) =>
    Image.memory((f as MemFile).bytes,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        errorBuilder: errorBuilder);

// Tải file về máy qua trình duyệt
void downloadBytes(String name, List<int> bytes, String mime) {
  final blob = web.Blob(
      [Uint8List.fromList(bytes).toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  final a = web.document.createElement('a') as web.HTMLAnchorElement;
  a.href = url;
  a.download = name;
  web.document.body?.append(a);
  a.click();
  a.remove();
  web.URL.revokeObjectURL(url);
}

void reloadPage() => web.window.location.reload();
