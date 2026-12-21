import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

// Bản cho Android: dùng thẳng dart:io và path_provider

void reloadPage() {}

File newFile(String path) => File(path);
Directory newDir(String path) => Directory(path);
Future<Directory> docsDir() => getApplicationDocumentsDirectory();
Future<Directory> tempDir() => getTemporaryDirectory();

Widget fileImage(File f,
        {double? width,
        double? height,
        BoxFit? fit,
        int? cacheWidth,
        ImageErrorWidgetBuilder? errorBuilder}) =>
    Image.file(f,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        errorBuilder: errorBuilder);

// Chỉ có ý nghĩa trên web
void downloadBytes(String name, List<int> bytes, String mime) =>
    throw UnsupportedError('Chỉ dùng trên web');
