import 'package:flutter/foundation.dart' show kIsWeb;

// Thông tin kết nối Firebase. Điền theo HUONG_DAN_FIREBASE.md (các giá trị này lấy trong
// Firebase Console > Project settings > Your apps).
// Để trống thì app chạy như cũ, chỉ lưu trên máy, không có đăng nhập và đồng bộ.
class FirebaseSettings {
  // App Android (lấy từ google-services.json)
  static const apiKey = 'AIzaSyAf3FX8ZrYwIHOlOyhTRiN0BjeQMIEJZyI';
  static const appId = '1:1045948395593:android:4960f6a89aaba0c7f34f98';
  static const messagingSenderId = '1045948395593';
  static const projectId = 'khai-toan-xd';
  static const storageBucket = 'khai-toan-xd.firebasestorage.app';

  // Mã máy khách Web (Web client ID) để đăng nhập Google ngay trong app, không mở trình duyệt.
  // Lấy ở Firebase Console > Authentication > Sign-in method > Google > Web SDK configuration
  // > Web client ID (dạng 1045948395593-xxxx.apps.googleusercontent.com). Để trống thì app
  // mở trình duyệt để đăng nhập như cũ (có thể hiện trang báo lỗi "missing initial state").
  static const googleServerClientId = '';

  // App Web (đăng ký thêm một "Web app" trong Firebase, xem HUONG_DAN_FIREBASE.md mục v4.2).
  // Bản web dùng khoá và mã riêng, khác app Android.
  static const webApiKey = 'AIzaSyCwNOmyg88c7PMMxuDiY-TU4TtC94-BpZg';
  static const webAppId = '1:1045948395593:web:7ca7c1a9b263df1ef34f98'; // dạng 1:1045948395593:web:abcdef...

  static bool get configured => kIsWeb
      ? webApiKey.isNotEmpty && webAppId.isNotEmpty && projectId.isNotEmpty
      : apiKey.isNotEmpty && appId.isNotEmpty && projectId.isNotEmpty;
}
