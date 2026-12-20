# Bật đăng nhập và đồng bộ (v4.0)

Làm một lần, khoảng 20 phút. Chưa làm thì app vẫn chạy như bản cũ (chỉ lưu trên máy).

## 1. Tạo dự án Firebase
1. Vào https://console.firebase.google.com, đăng nhập bằng tài khoản Google của bạn.
2. **Create a project**, đặt tên (ví dụ `khai-toan-xd`). Tắt Google Analytics cũng được.

## 2. Thêm app Android
1. Trong dự án, bấm biểu tượng Android để thêm app.
2. **Android package name**: `vn.khaitoan.xaydung_calc` (phải đúng từng chữ).
3. Sau khi thêm, vào **Project settings > Your apps > Android app > Add fingerprint**, thêm cả hai dấu vân tay của khoá ký trong repo:
   - SHA-1: `EF:98:C2:22:FE:0A:C2:CC:96:FF:A5:01:73:9C:27:1A:0A:B0:4B:A3`
   - SHA-256: `A9:76:61:15:7C:E8:7E:1F:21:2B:D1:55:B3:F2:95:CC:4D:60:98:23:81:2B:C8:F2:2C:32:53:2A:8D:F6:87:81`
   (Nếu bạn đã chuyển khoá ký sang GitHub Secrets bằng đúng file `signing/debug.keystore` thì giá trị vẫn như trên.)
4. Bấm **Download google-services.json** (chỉ để đọc thông tin, không cần đưa vào repo).

## 3. Điền thông tin vào `lib/firebase_config.dart`
Mở file `google-services.json` vừa tải và chép:

| Trong `firebase_config.dart` | Lấy ở đâu trong `google-services.json` |
|---|---|
| `apiKey` | `client[0].api_key[0].current_key` |
| `appId` | `client[0].client_info.mobilesdk_app_id` (dạng `1:123...:android:abc...`) |
| `messagingSenderId` | `project_info.project_number` |
| `projectId` | `project_info.project_id` |
| `storageBucket` | `project_info.storage_bucket` (có thể bỏ trống ở v4.0) |

Các giá trị này không phải mật khẩu, để trong mã nguồn được. Quyền truy cập dữ liệu do luật ở bước 5 quyết định.

## 4. Bật đăng nhập
**Build > Authentication > Get started > Sign-in method**:
- Bật **Email/Password**.
- Bật **Google** (chọn email hỗ trợ của dự án, bấm Save).

## 5. Tạo cơ sở dữ liệu và luật bảo mật
1. **Build > Firestore Database > Create database**. Chọn vị trí gần nhất (ví dụ `asia-southeast1`), chế độ **production**.
2. Tab **Rules**: xoá hết, dán toàn bộ nội dung file `firebase/firestore.rules`, bấm **Publish**.
   Luật này chỉ cho mỗi tài khoản đọc và ghi dữ liệu của chính tài khoản đó. Tài khoản khác không xem được.

## 6. Build và dùng
1. Đẩy mã lên GitHub như mọi lần. Workflow build APK như cũ.
2. Cài APK đè lên bản cũ. Lần đầu mở app sẽ hiện màn hình đăng nhập.
3. Đăng nhập bằng Google, hoặc tạo tài khoản bằng email và mật khẩu. Dữ liệu đang có trong máy thuộc về tài khoản **đầu tiên** đăng nhập và được đưa lên máy chủ. Trước đó app tự lưu một bản trong máy (Sao lưu > Bản tự lưu trong máy > "Trước khi đồng bộ").
4. Đăng nhập cùng tài khoản trên thiết bị khác thì dữ liệu tự về.

## Mỗi tài khoản một kho dữ liệu riêng
- Dữ liệu (công trình, hệ số/đơn giá, thông tin công ty, danh bạ thợ) thuộc về tài khoản đã đăng nhập, không liên quan đến tài khoản khác.
- Đăng nhập tài khoản **khác** trên cùng một máy: app lưu dữ liệu đang có trong máy thành một bản tự lưu ("Trước khi đổi tài khoản"), xoá dữ liệu trong máy rồi nạp dữ liệu của tài khoản mới. Dữ liệu tài khoản cũ vẫn nằm trên máy chủ của tài khoản đó.
- Đăng xuất rồi đăng nhập lại đúng tài khoản cũ thì không mất gì.

## Cách đồng bộ hoạt động
- Mỗi công trình là một bản ghi riêng.
- Cùng một tài khoản sửa **cùng một công trình** trên hai thiết bị cùng lúc: bản lưu sau cùng thắng.
- Mất mạng vẫn nhập được, có mạng tự gửi lên.
- Xoá công trình ở thiết bị nào thì mất ở mọi thiết bị của tài khoản. Bấm "Hoàn tác" ngay sau khi xoá thì công trình quay lại.
- Ảnh biên lai và ảnh nhật ký đồng bộ từ v4.1: ảnh chụp xong tự gửi lên khi có mạng, máy khác tự tải về nền. Chưa tải xong thì hiện khung chờ.
- Ảnh không còn công trình nào dùng (ví dụ bạn xoá ảnh hay xoá công trình) được dọn khỏi máy chủ, mỗi ngày kiểm tra một lần, chỉ xoá ảnh đã gửi lên quá 7 ngày.
- Biểu tượng đám mây góc trái: dấu tích là đã đồng bộ, mũi tên lên là đang gửi, gạch chéo là không có mạng, dấu chấm than là lỗi (bấm vào xem chi tiết).

## Nếu gặp lỗi
- **Đăng nhập Google báo lỗi**: kiểm tra đã thêm đủ SHA-1 và SHA-256 ở bước 2, đã bật Google ở bước 4.
- **"Không có quyền ghi dữ liệu"**: chưa dán luật ở bước 5, hoặc dán chưa Publish.
- **Build lỗi ở bước `flutter pub get`**: gửi tôi dòng báo lỗi, thường chỉ cần chỉnh khoảng phiên bản các gói Firebase trong `pubspec.yaml`.
- Sau build thành công đầu tiên, tải artifact `pubspec-lock` và chép đè `pubspec.lock` vào repo để các lần sau ổn định.

## Ảnh lưu ở đâu và giới hạn
Ảnh được lưu ngay trong Firestore (không cần nhập thẻ, không dùng Storage). Gói miễn phí của Firestore cho **1 GB lưu trữ chung cho cả dự án Firebase** (tất cả tài khoản cộng lại, kể cả dữ liệu công trình), tương đương khoảng 4.000–5.000 ảnh ở mức 200–250 KB mỗi ảnh. Mỗi ảnh tốn 2 lượt ghi, hạn mức miễn phí là 20.000 lượt ghi mỗi ngày.
- Ảnh trên 700 KB không đồng bộ được (app báo lỗi, ảnh vẫn dùng bình thường trên máy). Ảnh chụp trong app đã tự nén nên thường chỉ 150–300 KB.
- Theo dõi dung lượng ở Firebase Console > Firestore Database > Usage. Gần đầy thì cần nâng gói hoặc chuyển ảnh sang kho riêng (Firebase Storage hoặc Cloudflare R2). Phần còn lại của app không phải làm lại.
- Luật bảo mật ở bước 5 đã bao gồm ảnh, không cần sửa gì thêm.
