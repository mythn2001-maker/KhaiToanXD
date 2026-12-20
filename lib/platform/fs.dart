// Điểm vào duy nhất cho phần phụ thuộc nền tảng (Android hay trình duyệt)
export 'fs_common.dart';
export 'fs_native.dart' if (dart.library.js_interop) 'fs_web.dart';
