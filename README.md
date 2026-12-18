# Khái toán XD

App Flutter nội bộ: báo giá thiết kế, báo giá thi công, quản lý thông tin/tiến độ/chi phí công trình, xuất PDF và Excel.

## Build APK bằng GitHub Actions
1. Đẩy toàn bộ nội dung thư mục này lên repo GitHub (nhánh `main`), nhớ có `.github/workflows/build_apk.yml` ở gốc repo.
2. Tab **Actions** → **Build APK** (tự chạy khi push, hoặc *Run workflow*).
3. Chạy xong, tải artifact `xaydung-calc-apk` → `app-release.apk`.

Thư mục `android/` do workflow tự tạo. Tên app và icon lấy từ `android_res/`
(ảnh logo gốc: `branding/logo_1024.png`). Font Roboto (Apache 2.0) trong `assets/fonts/` dùng cho PDF.
Workflow có chạy `flutter test` (chặn build nếu test lỗi) và `flutter analyze` (chỉ báo cáo).

## Cập nhật và chuyển dữ liệu

**Đang dùng "Khái toán XD 2":** cài APK mới đè lên, không gỡ app. Dữ liệu giữ nguyên.

**Còn bản cũ (trước "XD 2") trên máy:** đây là app riêng nên Android không cho đọc dữ liệu của nhau.
Chuyển một lần: bản cũ → Sao lưu → Xuất file sao lưu; bản mới → Sao lưu → Khôi phục từ file.
Kiểm tra công trình, ảnh nhật ký, danh bạ thợ, hệ số/đơn giá và thông tin công ty, rồi mới gỡ bản cũ.
Công trình trùng thì giữ bản sửa gần nhất. Hệ số/đơn giá và thông tin công ty đã nhập ở bản mới không bị ghi đè.

**Không được đổi** khi phát hành bản mới: khóa ký (`signing/`) và tên gói `vn.khaitoan.xaydung_calc`
(`--org`, `--project-name` trong workflow). Mỗi lần phát hành, tăng `version` trong `pubspec.yaml`
và `lib/version.dart`. `versionCode` do workflow tự tăng; số sau dấu `+` chỉ dùng khi build tay.

## Việc nên làm

### 1. Phiên bản thư viện và Flutter
`pubspec.lock` đã có trong repo. Workflow ghim Flutter `3.47.x` (`flutter-version` trong `build_apk.yml`),
khớp yêu cầu của `pubspec.lock`. Muốn nâng cấp Flutter: đổi số này, chạy workflow, đảm bảo test đạt,
rồi tải artifact `pubspec-lock` chép đè vào repo.

### 2. Chuyển khóa ký sang GitHub Secrets (giữ nguyên khóa để app cập nhật không mất dữ liệu)
Hiện khóa nằm trong `signing/debug.keystore`. Workflow đã hỗ trợ cả hai cách, ưu tiên Secrets:
1. Trên máy có file `signing/debug.keystore`, chạy: `base64 -w0 signing/debug.keystore`
2. GitHub → Settings → Secrets and variables → Actions → New repository secret,
   tên `KEYSTORE_BASE64`, dán chuỗi vừa tạo.
3. Chạy workflow. Bước "Kiểm tra chữ ký" so với `signing/sha256.txt` phải đạt, nghĩa là khóa không đổi.
4. Khi đạt, xoá `signing/debug.keystore` khỏi repo (giữ lại `signing/sha256.txt`) và cất một bản ngoại tuyến.
   Không tạo khóa mới nếu chưa sao lưu dữ liệu, vì đổi khóa buộc phải gỡ app cũ.
Giữ repo ở chế độ **Private** (khóa vẫn còn trong lịch sử git).

## Lịch sử phiên bản

### v2.7.2
- Workflow: kiểm tra khóa ký ngay sau khi chép khóa (trước bước Build APK), in rõ nguồn khóa (Secrets hay repo),
  vân tay cần có và vân tay thực tế; bước kiểm tra APK cũng in cả hai để dễ tìm nguyên nhân. Gradle được trỏ cố định
  tới `~/.android/debug.keystore`. Secret được bỏ khoảng trắng/xuống dòng trước khi giải mã.

### v2.7.1
- Sửa lỗi test `cleanWorkers`: danh bạ thợ giờ bỏ mục có tên không phải chuỗi (ví dụ `{'n': 5}`); nghề và SĐT vẫn nhận số.

### v2.7
- **Hệ số/đơn giá và danh bạ thợ chuyển từ SharedPreferences sang file** `config.json`, `workers.json` trong thư mục `data/`
  (ghi an toàn, có bản `.bak`). Lần mở đầu tiên app tự chuyển dữ liệu cũ sang file rồi xoá khóa cũ.
- Bản tự lưu kèm cả hệ số/đơn giá và danh bạ thợ; khôi phục bản tự lưu cũng khôi phục luôn hai thứ này (nếu bản đó có).
- Sao lưu .zip ghi theo luồng ra file tạm (ảnh không nạp hết vào bộ nhớ). Khôi phục từ file vẫn đọc cả file vào bộ nhớ.
- Excel: sheet Tổng hợp có phần thiết kế và dòng tiền (công thức SUM), thêm sheet Diện tích và Tiến độ, sheet Thu chi
  có dòng Tổng và cột Nhóm. Mở bằng Excel thì công thức tự tính lại.
- Màn hình Nhắc việc hiện số nhắc đã đặt. Thêm test cho sao lưu, cấu hình, bản tự lưu, Excel, biên lai.

### v2.6
- **Chốt báo giá:** khi xuất PDF lần đầu, app lưu số báo giá, ngày lập, hiệu lực, đợt thanh toán và nội dung gói
  cho từng công trình (thiết kế và thi công riêng). Xuất lại hoặc sửa cấu hình sau đó không đổi báo giá cũ.
  Nút "Lập lại báo giá" (màn Xem báo giá) lấy ngày và điều khoản hiện tại. Công trình cũ chưa chốt thì in theo cấu hình hiện tại.
- Báo giá thiết kế có mục **Đợt thanh toán** (mặc định 50% / 50%, sửa trong Hệ số và đơn giá).
- Hệ số diện tích và phụ phí cho **thêm, xoá mục riêng**, nút **Khôi phục mặc định**; ô để trống có cảnh báo.
- Menu Sao lưu có **Dọn file đã xuất**; file xuất quá 7 ngày trong Tải xuống/KhaiToanXD tự xoá khi mở app.

### v2.5
- Sửa lỗi có thể làm sập màn hình: tiến độ giai đoạn bị kẹp trong 0–100; hộp chọn ngày tự kẹp ngày về khoảng
  2020 đến năm hiện tại + 15; danh bạ thợ từ sao lưu được lọc và kiểm tra kiểu.
- Chống mất dữ liệu: nếu không giữ được bản thô của dữ liệu lỗi (máy đầy bộ nhớ) thì app không ghi đè file chính.
- Xoá công trình: tự lưu bản "Trước khi xoá" và có nút Hoàn tác. Ảnh nhật ký không còn dùng được dọn khi mở app,
  chỉ xoá ảnh quá 30 ngày và không nằm trong công trình hay bản lưu nào.
- Ô nhập tiền không còn nhảy con trỏ; chặn khoản thu/chi và hạng mục bằng 0; số thập phân làm tròn 2 số lẻ;
  Excel lọc ký tự điều khiển; PDF bỏ dòng thông tin trống.
- Build APK chỉ cho máy 64-bit (`android-arm64`) để giảm dung lượng; ghim Flutter 3.47.x.

### v2.4
- Giao diện mới (tông cam), tìm kiếm và lọc công trình; nút gọi điện và Zalo cho thợ và khách.
- PDF báo giá thiết kế và thi công theo mẫu mới; báo giá thiết kế có Loại 1 và Loại 2 (giá, nội dung sửa được).
- Chia sẻ file qua thư mục `Download/KhaiToanXD` để giữ đúng tên; sửa lỗi đọc biên lai ở bản release (ML Kit).

### v2.2 – v2.3
- Chọn thợ từ danh bạ điện thoại; ghi chú nhật ký bằng giọng nói; chụp biên lai để tự ghi thu/chi (nhận dạng chữ trên máy).
- Xem trực tiếp PDF và Excel; lưu file vào máy hoặc chia sẻ; PDF thêm tên khách, địa chỉ, số điện thoại và "ĐẠI DIỆN CÔNG TY".

### v2.1
- Đổi tên app thành "Khái toán XD"; các bản sau cài đè lên.
- Tự lưu bản "Trước khi cập nhật" khi mở phiên bản mới (giữ 3 bản).
- Màn hình trống có nút "Chuyển dữ liệu từ bản cũ"; menu Sao lưu hiện số phiên bản.
- Workflow tự tăng `versionCode` và kiểm tra tên gói trước khi xuất APK.

### v2.0
- **Tạo nhanh hạng mục**: ở màn hình báo giá, nút "Tạo nhanh" cạnh "Thêm". Nhập dài, rộng, số lầu, chọn móng, mái,
  tầng hầm, sân thượng thì app tạo sẵn các hạng mục (móng, trệt, lầu 1..n, mái...) với hệ số lấy từ bảng
  "Hệ số và đơn giá". Hạng mục được thêm vào danh sách hiện có và sửa được như bình thường.
- **Dự toán chi theo nhóm** (Vật tư, Nhân công, Thiết bị, Khác): nút "Dự toán chi" trong mục Dòng tiền.
  Mỗi nhóm hiện "đã chi / dự toán", chuyển cam khi đã chi từ 80% và đỏ khi vượt. Khi thêm hoặc sửa khoản chi làm
  vượt, app báo ngay. Thẻ công trình ở màn hình chính ghi các nhóm chi vượt dự toán.
- **Nhắc việc bằng thông báo** (biểu tượng chuông trên màn hình chính): nhắc trước 1 ngày và đúng ngày cho giai đoạn
  đến hạn, ngày khởi công, ngày hoàn thành dự kiến; giai đoạn hoặc công trình trễ hạn được nhắc một lần mỗi khi
  mở app. Chọn giờ nhắc từ 6 đến 20 giờ, có nút gửi thông báo thử. Lịch nhắc tự đặt lại sau mỗi thay đổi dữ liệu
  và được Android giữ lại sau khi khởi động máy.
- Thông báo dùng gói `flutter_local_notifications` 22.x (cần Flutter 3.38.1 trở lên). Workflow chạy thêm
  `tools/patch_android.py` để bật desugaring và khai báo receiver trong `android/`, vì thư mục này được sinh lại
  mỗi lần build. Nếu script báo thiếu mục nào thì build dừng và nói rõ mục đó.
- Lưu ý khi dùng: Android 13 trở lên hỏi quyền thông báo khi bật. Nhắc việc đặt ở chế độ không chính xác tuyệt đối
  nên có thể lệch vài phút; một số hãng máy (Xiaomi, Oppo, Samsung...) có chế độ tiết kiệm pin làm trễ hoặc chặn
  thông báo, khi đó cần cho app chạy nền không bị hạn chế. Nhắc việc chỉ dựa trên ngày đã nhập
  (ngày kết thúc từng giai đoạn trong Gantt, ngày khởi công và hoàn thành dự kiến trong thông tin công trình).

### v1.9
- Báo giá thiết kế và thi công đều có **chiết khấu** (theo % hoặc theo số tiền, không vượt quá tổng) và **VAT**
  (chọn nhanh 8% hoặc 10%, hoặc nhập tỷ lệ khác). VAT tính trên phần sau chiết khấu. Mỗi báo giá có thiết lập riêng.
- Thêm **số tiền bằng chữ** ở màn hình báo giá, PDF và văn bản sao chép.
- Tổng sau chiết khấu và VAT được dùng cho: thẻ công trình ở màn hình chính, chia đợt thanh toán, dòng tiền
  (giá trị thi công, còn phải thu) và sheet Excel tổng hợp.
- PDF: thêm số điện thoại khách, ngày hết hiệu lực cụ thể (tính từ ngày lập), số trang.
- Dọn dữ liệu cũ trong SharedPreferences (công trình, công ty, bản thô lỗi cũ). Chỉ xoá khi dữ liệu mới đọc sạch
  và đã có bản tự lưu. Sau bước này không hạ cấp về v1.7 trở xuống được nữa nếu không khôi phục từ file sao lưu.
- Cấu hình hệ số, đơn giá và danh bạ thợ vẫn nằm trong SharedPreferences (dung lượng nhỏ).
- Lưu ý: báo giá đã xuất PDF trước v1.9 không bị ảnh hưởng. Công trình cũ mặc định không có chiết khấu và VAT,
  nên tổng tiền giữ nguyên như trước.

### v1.8
- Dữ liệu công trình và thông tin công ty chuyển từ SharedPreferences sang file JSON trong thư mục `data/` của app.
  Lần mở đầu tiên app tự chuyển dữ liệu cũ; khóa cũ trong SharedPreferences vẫn được giữ làm bản dự phòng
  (sẽ dọn ở v1.9 sau khi chạy ổn định).
- Ghi nguyên tử: ghi file tạm rồi đổi tên, bản trước chép sang `.bak`. File chính hỏng thì tự dùng `.bak`.
- Ghi có trì hoãn 0,5 giây: gõ liên tục chỉ ghi một lần, rời app là ghi ngay (trước đây ghi lại toàn bộ sau mỗi ký tự).
- Tự lưu mỗi ngày một bản (giữ 7 bản). Trước khi khôi phục từ file hoặc từ bản tự lưu, app lưu thêm bản
  "Trước khi khôi phục" (giữ 3 bản). Xem và khôi phục: Sao lưu → Bản tự lưu trong máy.
- Bản tự lưu nằm trong bộ nhớ của app, mất khi gỡ app. Muốn giữ lâu dài vẫn cần Sao lưu → Xuất file sao lưu.
  Bản tự lưu không gồm ảnh nhật ký.

### v1.7
- Đọc dữ liệu an toàn: một công trình lỗi không còn làm app kẹt ở màn hình chờ. Công trình lỗi bị bỏ qua,
  dữ liệu gốc được giữ lại và xuất được qua Sao lưu → Xuất dữ liệu lỗi.
- Sao lưu dạng `.zip` (ảnh lưu nhị phân, gọn hơn). Vẫn khôi phục được file `.json` của bản cũ.
- Khôi phục: kiểm tra toàn bộ file trước, hợp lệ mới ghi ảnh, danh bạ và gộp công trình.
- Chia đợt thanh toán làm tròn đến nghìn đồng, đợt cuối nhận phần dư nên tổng luôn khớp.
  Màn hình Hệ số và đơn giá cảnh báo khi tổng tỷ lệ các đợt khác 100%.
- PDF: bảng so sánh gói chỉ hiện khi đã chọn gói (tránh lệch giá với mục Chi phí), các mục tự đánh số lại.
- Tiến độ chung tính theo tỷ trọng từng giai đoạn (chạm tên giai đoạn để đặt; mặc định 1, kết quả như cũ).
- Nhân bản công trình đặt lại tiến độ và ngày.
- Ghim `archive` ở nhánh 3.x; thêm test và `flutter analyze` vào CI; khóa ký đọc từ Secrets nếu có.

### v1.3
- Bản cài song song bản cũ (tên "Khái toán XD 2").
- Sao lưu: nút trên màn hình chính → Xuất file sao lưu.
