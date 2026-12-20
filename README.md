# Khái toán XD

App Flutter nội bộ: báo giá thiết kế, báo giá thi công, quản lý thông tin/tiến độ/chi phí công trình, xuất PDF và Excel.

## Build APK bằng GitHub Actions
1. Đẩy toàn bộ nội dung thư mục này lên repo GitHub (nhánh `main`), nhớ có `.github/workflows/build_apk.yml` ở gốc repo.
2. Tab **Actions** → **Build APK** (tự chạy khi push, hoặc *Run workflow*).
3. Chạy xong, tải artifact `xaydung-calc-apk` → `app-release.apk`.

Thư mục `android/` do workflow tự tạo. Tên app và icon lấy từ `android_res/`
(ảnh logo gốc: `branding/logo_1024.png`). Font Roboto (Apache 2.0) trong `assets/fonts/` dùng cho PDF.
Workflow có chạy `flutter test` (chặn build nếu test lỗi) và `flutter analyze` (chỉ báo cáo).

## Đăng nhập và đồng bộ (v4.0)
Mỗi tài khoản có dữ liệu riêng. Làm theo `HUONG_DAN_FIREBASE.md`, điền `lib/firebase_config.dart`, dán luật `firebase/firestore.rules`.
Để trống cấu hình thì app chạy như cũ, chỉ lưu trên máy.

## Bản web (v4.2)
Workflow `Build Web` build bản web và (khi có secret) đưa lên Firebase Hosting. Xem phần "Bản web" trong `HUONG_DAN_FIREBASE.md`.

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

### v4.3.0
- **Dòng tiền (Quản lý):** các dòng Giá trị thiết kế, Giá trị thi công, Đã chi có nền cam nhạt, chữ đậm. Khối Thiết kế đưa lên trên Thi công, mỗi khối có Đã thu và Còn phải thu; chỉ hiện khi có giá trị thiết kế hoặc đã thu tiền thiết kế.
- **PDF báo giá:** khi có làm tròn, ô TỔNG CỘNG nền xám nhạt, chữ như dòng Cộng/VAT, ô GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN) nổi bật hơn (cả kiểu hiện đại và cổ điển, báo giá thiết kế và thi công).
- **Màn báo giá:** sửa dòng GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN) bị lấn ra ngoài (sửa chung ở `moneyRow`, áp dụng mọi màn); bố cục mới: nhãn, số tiền lớn, bằng chữ. Thêm nút sao chép hạng mục diện tích qua lại giữa báo giá thiết kế và thi công (chọn hạng mục, Thêm vào hoặc Thay thế, có Hoàn tác).
- **Đợt thanh toán thi công** mặc định 7 đợt 15-15-30-15-15-7-3. Số tiền các đợt làm tròn đến 100.000 đ, phần lệch cộng dồn về đợt cuối.
- **Tài khoản:** nút đổi sang biểu tượng hình người kèm chấm trạng thái đồng bộ; bỏ chữ tiêu đề bị cắt ở màn hình chính; đăng nhập Google ngay trong app (cần điền `googleServerClientId`, xem `HUONG_DAN_FIREBASE.md`) để hết trang báo lỗi "missing initial state".

### v3.5.1
- **Lưu ảnh biên lai**: "Chụp biên lai" và "Ảnh biên lai có sẵn" giữ lại ảnh cùng khoản Thu tiền khách hoặc Chi phí. Dòng thu/chi hiện ảnh nhỏ, bấm để xem cỡ lớn và phóng to.
  Trong hộp thoại Khoản thu/Khoản chi có thể gỡ ảnh, hoặc đính kèm ảnh cho khoản nhập tay và khoản đã có. Huỷ không lưu thì ảnh tạm bị xoá.
- Ảnh lưu thành `rc_<số>.jpg` cạnh ảnh nhật ký, được đưa vào file sao lưu .zip và khôi phục cùng dữ liệu. Ảnh không còn khoản nào dùng được dọn sau 30 ngày như ảnh nhật ký.
- Dữ liệu: thêm trường `f` trong khoản thu/chi (chỉ ghi khi có ảnh). Dữ liệu v3.5.0 đọc bình thường. Test: `test/v35_test.dart`.

### v3.5.0
- **Loại thiết kế bật/tắt**: Loại 1 và Loại 2 là hai công tắc. Bật loại này thì loại kia tự tắt; khi chưa dùng Dịch vụ thiết kế thì không tắt được cả hai.
- **Dịch vụ thiết kế loại trừ Loại thiết kế**: bật bất kỳ dịch vụ nào thì cả hai loại tự tắt. Chọn lại một loại thì các dịch vụ tự tắt (danh sách dịch vụ vẫn giữ để bật lại).
  Dữ liệu cũ vừa có dịch vụ đang bật vừa có loại thì bỏ loại khi mở.
- **Chụp biên lai tự điền nội dung và số tiền**: bộ đọc không phân biệt dấu và hoa thường (ảnh chụp hay mất dấu), nhận thêm dạng "1.600.000đ", "₫", "VND", "Ngày 05 tháng 12 năm 2026", nhãn "Nội dung/Diễn giải/Lời nhắn/Ghi chú".
  Hoá đơn không có nhãn thì lấy dòng tên cửa hàng làm nội dung. Không đọc được số tiền thì ô để trống thay vì hiện "0".
- **Đợt thanh toán thi công** mặc định 7 đợt 15-15-30-15-15-7-3 (từ v4.3; trước đó là 6 đợt 15-15-25-25-15-5). Cấu hình đang dùng mặc định cũ tự chuyển sang; đã sửa tay thì giữ nguyên.
- **Vật tư mặc định** Phần thô (4 nhóm) và Trọn gói (Phần thô + 4 dòng Hoàn thiện) theo thương hiệu mới. Bảng đã sửa tay thì giữ nguyên; muốn lấy bảng mới: Hệ số và đơn giá → Đặt lại mặc định.
- Test mới: `test/v35_test.dart`.

### v3.4.0
- **Logo trong bản Word**: logo công ty (PNG hoặc JPEG) hiện ở đầu hợp đồng .docx, bên trái tên công ty, tự co vừa khung 3,5 × 1,6 cm và giữ tỷ lệ.
  Định dạng khác (ví dụ WebP) hoặc ảnh lỗi thì bỏ qua logo, vẫn in tên công ty.
- **Hạn thu gắn với giai đoạn tiến độ**: bấm biểu tượng lịch của đợt thanh toán, chọn "Gắn với giai đoạn tiến độ". Hạn thu là ngày kết thúc của giai đoạn đó
  và tự đổi khi bạn dời giai đoạn trong màn hình Tiến độ. Nhắc việc, cảnh báo quá hạn và dòng "Quá hạn" ở thẻ công trình đều đi theo hạn này.
  Liên kết theo tên giai đoạn: đổi tên hoặc xoá giai đoạn thì liên kết hết tác dụng (đợt vẫn ghi tên giai đoạn cũ để bạn gắn lại).
  Giai đoạn chưa có ngày thì dùng ngày nhập tay nếu có. Chọn ngày cụ thể sẽ bỏ liên kết; "Bỏ hạn thu" hoặc nhấn giữ xoá cả hai.
- Dữ liệu: thêm trường `plink` trong công trình. Dữ liệu v3.3 đọc bình thường. Test mới: `test/v34_test.dart`.

### v3.3.0
- **Xuất hợp đồng ra Word (.docx)**: ở màn hình Xem hợp đồng, bấm biểu tượng tài liệu cạnh nút chia sẻ để xuất file Word chỉnh sửa tiếp.
  Nội dung giống hệt bản PDF (các bên, các Điều, bảng giá trị, đợt thanh toán, chữ ký, Phụ lục 01), font Times New Roman 12, khổ A4, số trang ở chân trang,
  màu tiêu đề theo màu PDF đang chọn. Xuất lần đầu cũng chốt số và ngày hợp đồng như khi xuất PDF. Chưa có logo trong bản Word.
  Không dùng thư viện ngoài: `lib/docx_export.dart` dựng các phần XML, `lib/zip_lite.dart` ghi zip.
- **Tách mã nguồn**: `models.dart` từ 639 xuống 243 dòng, chỉ còn `Project`. Phần còn lại ra các file riêng, `models.dart` vẫn xuất lại nên các nơi dùng không đổi import:
  `format.dart` (định dạng tiền, ngày, số tiền bằng chữ, chia đợt), `area_calc.dart` (tính diện tích), `quote_calc.dart` (chiết khấu, VAT),
  `records.dart` (hạng mục, dịch vụ thiết kế, giai đoạn, khoản thu chi), `company.dart`, `workers.dart`, `json_util.dart` (đọc JSON an toàn, dùng nội bộ).
- Hành vi không đổi: toàn bộ test cũ (v2.6 đến v3.2) vẫn đạt sau khi tách. Test mới: `test/v33_test.dart`.

### v3.2.0
- **Nhắc đợt thanh toán đến hạn**: ở màn hình Hợp đồng, mỗi đợt có biểu tượng lịch để đặt hạn thu (nhấn giữ để xoá hạn).
  Khi bật Nhắc việc, app nhắc trước 1 ngày và đúng ngày hạn, và nhắc một lần khi đã quá hạn mà chưa thu đủ. Thu đủ đợt nào thì hết nhắc đợt đó.
  Thẻ công trình ở màn hình chính hiện "Quá hạn" màu đỏ kèm số tiền. Hạn lưu theo từng công trình, đổi số đợt thì hạn của đợt không còn bị bỏ.
- **Số văn bản theo mẫu**: bốn khoá "Mẫu số báo giá thiết kế", "Mẫu số báo giá thi công", "Mẫu số hợp đồng thiết kế", "Mẫu số hợp đồng thi công" trong "Nội dung PDF".
  Biến: `{n}` số thứ tự (`{n2}`, `{n3}` thêm số 0), `{yyyy}` `{yy}` `{mm}` `{dd}`, `{id}`. Ví dụ `{n2}/{yyyy}/BG-TK` cho 01/2026/BG-TK.
  Số thứ tự lấy số lớn nhất đã dùng trong các công trình rồi cộng 1 (không có bộ đếm riêng nên không lệch khi khôi phục bản sao lưu).
  Mẫu có năm hoặc tháng thì số tự bắt đầu lại khi sang năm hoặc tháng mới. Mặc định giữ đúng dạng số cũ (`TK-261219-ab12`). Số đã chốt không đổi khi đổi mẫu.
- **Bộ cấu hình**: ở màn hình Hệ số và đơn giá, lưu cấu hình hiện tại thành bộ có tên (Nhà phố, Biệt thự...), bấm vào bộ để dùng, có nút cập nhật và xoá (có hoàn tác).
  Dùng bộ nào thì thay hệ số, đơn giá, nội dung PDF bằng bộ đó; báo giá và hợp đồng đã chốt không đổi. "Khôi phục mặc định" không xoá các bộ đã lưu.
  Các bộ nằm trong `config.json` nên đi cùng sao lưu.
- Test: `test/v32_test.dart`.

### v3.1.0
- **Dịch vụ thiết kế nhiều dòng**: báo giá thiết kế vào mục "Dịch vụ thiết kế" để chia thành các dòng (kiến trúc, nội thất, cảnh quan, hồ sơ xin phép...).
  Mỗi dòng có phạm vi công việc, đơn vị (m² hoặc Gói), khối lượng và đơn giá riêng, bật tắt được. Có bộ dịch vụ mẫu để bắt đầu.
  Khối lượng để trống với đơn vị m² thì lấy theo tổng diện tích thiết kế. Chưa có dịch vụ nào đang bật thì tính như cũ (tổng diện tích × đơn giá).
  PDF báo giá, hợp đồng thiết kế (Điều 1 và bảng giá trị) đều theo các dòng này.
- **Ghi chú kỹ thuật cho hạng mục diện tích**: PDF báo giá tự thêm cột Ghi chú khi có ít nhất một hạng mục có ghi chú.
- **Bảng vật tư cam kết theo gói**: khoá "Vật tư - <tên gói>" trong "Nội dung PDF", mỗi dòng "Hạng mục;Thương hiệu hoặc quy cách".
  Gói có bảng thì báo giá thi công in mục "Vật tư cam kết" và hợp đồng thi công có "Phụ lục 01" (sang trang mới sau chữ ký).
  Mặc định có sẵn tên hạng mục, cột thương hiệu ghi "Theo thỏa thuận" để bạn thay bằng thương hiệu thật.
- Dữ liệu v3.0 đọc bình thường, trường mới (`nt`, `dsvc`) để trống. Test: `test/v31_test.dart`.

### v3.0.0
- **Hợp đồng** (nút "Hợp đồng" ở mỗi công trình, hai tab Thiết kế và Thi công): hợp đồng tự sinh từ báo giá đã chốt.
  Giá trị, VAT, chiết khấu, số tiền bằng chữ, đợt thanh toán và nội dung gói lấy từ báo giá nên hai văn bản luôn khớp nhau.
  Xuất PDF A4 (quốc hiệu, các bên, các Điều tự đánh số, bảng giá trị, chữ ký), dùng chung kiểu và màu PDF đã chọn.
  Thiếu thông tin thì in dấu chấm để điền tay; màn hình nhắc các mục còn thiếu.
- **Hợp đồng thiết kế** không còn mục bàn giao file hồ sơ và giám sát tác giả.
- **Đợt thanh toán sửa theo từng công trình**, đổi ở màn hình Hợp đồng là báo giá và hợp đồng cùng đổi (lưu trong bản chốt báo giá).
  Mặc định thiết kế 2 đợt 50/50; thi công 7 đợt 15/15/30/15/15/7/3. Cấu hình cũ còn đúng mặc định 5 đợt (v2.x) hoặc 6 đợt (v3.5 đến v4.2) tự chuyển sang 7 đợt.
- **Theo dõi thu tiền theo đợt**: chạm một đợt để ghi tiền đã thu (có thu một phần). Khoản thu gắn mã đợt (`TK:n`, `TC:n`) trong trường `cat`;
  khoản thu cũ chưa gắn đợt tính vào thi công. Thẻ công trình ở màn hình chính hiện "Đã thu / Còn phải thu".
- **Thông tin công ty** thêm MST, email, website, người đại diện, chức vụ, ngân hàng, số tài khoản (MST, email, website cũng in ở đầu PDF báo giá).
  **Công trình** thêm CCCD/MST, ngày và nơi cấp, địa chỉ thường trú, email, loại công trình, quy mô, số giấy phép.
- **Bảo hành** mặc định: kết cấu 60 tháng, chống thấm và hoàn thiện 12 tháng. Thời gian thiết kế 35 ngày, thi công 150 ngày. Sửa được ở "Nội dung PDF".
- Điều khoản căn cứ pháp lý và điều khoản chung (phạt vi phạm, tranh chấp) nằm trong "Nội dung PDF", mỗi dòng một mục, sửa được.
  Nên nhờ luật sư rà soát trước khi dùng cho hợp đồng thật.
- Dữ liệu: ghi thêm `meta.json` (`schema` = 3). Dữ liệu v2.x đọc bình thường, các trường mới để trống.
- Logic hợp đồng nằm trong `lib/contract.dart` (không phụ thuộc giao diện), có test ở `test/v30_test.dart`.

### v2.9.0
- **Icon/logo mới**: bộ icon launcher (`android_res/mipmap-*`) tạo lại từ `branding/logo_1024.png` (nền cam, ngôi nhà và dấu tích).
  Icon thích ứng (Android 8+) gồm lớp nền `ic_launcher_background.png` và lớp hình `ic_launcher_foreground.png`; bản cũ màu xanh bị thay hết.
- **Sắp xếp hạng mục diện tích**: nhấn giữ một dòng rồi kéo lên/xuống (cả báo giá thiết kế và thi công). Thứ tự được lưu và dùng cho PDF, Excel.
- **PDF báo giá thiết kế**: gộp hai cột Đơn vị và Số lượng thành một cột "Diện tích (m²)".
- **PDF không bị cắt giữa trang**: mục Diện tích, Chi phí, So sánh gói và khối cuối (Đợt thanh toán, ghi chú, hiệu lực, chữ ký) được giữ nguyên khối;
  không đủ chỗ thì cả khối sang trang mới. Phần ký tên luôn có khoảng trống để ký và đóng dấu. Nếu thư viện không dựng được kiểu này thì tự dùng cách cũ.
- **Chữ ký**: thêm "(Ký và ghi rõ họ tên)" dưới KHÁCH HÀNG và "(Ký, ghi rõ họ tên & đóng dấu)" dưới ĐẠI DIỆN CÔNG TY.
- **Tên file chia sẻ Zalo**: khi chọn Chia sẻ, tên file không dấu, chỉ gồm chữ, số, gạch dưới (ví dụ `Bao_gia_thiet_ke_Nha_pho_Mr_Hung.pdf`)
  để Zalo không thêm chuỗi mã vào đầu tên. "Lưu file vào máy" vẫn giữ tên có dấu.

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
