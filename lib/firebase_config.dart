// Thông tin kết nối Firebase. Điền theo HUONG_DAN_FIREBASE.md (các giá trị này lấy trong
// Firebase Console > Project settings > Your apps > Android app).
// Để trống apiKey thì app chạy như cũ, chỉ lưu trên máy, không có đăng nhập và đồng bộ.
class FirebaseSettings {
  static const apiKey = 'AIzaSyAf3FX8ZrYwIHOlOyhTRiN0BjeQMIEJZyI';
  static const appId = '1:1045948395593:android:4960f6a89aaba0c7f34f98'; // dạng 1:1234567890:android:abcdef...
  static const messagingSenderId = '1045948395593'; // dãy số, là phần giữa của appId
  static const projectId = 'khai-toan-xd';
  static const storageBucket = 'khai-toan-xd.firebasestorage.app'; // có thể để trống ở v4.0

  static bool get configured =>
      apiKey.isNotEmpty && appId.isNotEmpty && projectId.isNotEmpty;
}
