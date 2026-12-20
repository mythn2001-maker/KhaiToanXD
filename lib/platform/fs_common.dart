// Tên file ở cuối đường dẫn, chịu được cả dấu / và \ (Platform.pathSeparator không dùng được trên web)
String baseName(String path) => path.split(RegExp(r'[/\\]')).last;
