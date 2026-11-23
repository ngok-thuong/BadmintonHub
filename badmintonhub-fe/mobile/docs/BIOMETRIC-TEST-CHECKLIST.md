# Checklist kiểm thử thủ công: đăng nhập sinh trắc học (F01 UC-01-09)

Máy dev không chạy được cảm biến thật, nên các bước dưới đây phải làm trên **máy thật** (và simulator iOS cho phần Face ID giả lập). Unit test và widget test (`test/features/auth/biometric_test.dart`) đã dùng `local_auth` và kho giả cho mọi nhánh logic. Checklist này kiểm tra phần nối với hệ điều hành.

Ghi kết quả: ✅ đạt · ❌ lỗi (ghi model máy, phiên bản OS, ảnh chụp) · ➖ không áp dụng.

## 0. Chuẩn bị
- [ ] Build debug trỏ tới backend dev: `flutter run --dart-define=API_BASE_URL=http://<ip>:8010/api/v1`.
- [ ] Có tài khoản đăng nhập được bằng Email OTP (`debug_code` hiện trong bản dev).
- [ ] Bản build **mặc định** (kho không gắn với sinh trắc học của hệ điều hành). Lặp lại các mục có đánh dấu **[OS-bound]** với `--dart-define=BIOMETRIC_VAULT_OS_BOUND=true`.

## 1. Android
Nên thử ít nhất 3 nhóm máy:

| Nhóm | Ví dụ | Kỳ vọng |
|---|---|---|
| A. Vân tay Class 3 | Pixel 6–8, Samsung S2x (vân tay) | Hiện công tắc "Mở khoá bằng sinh trắc học" |
| B. Khuôn mặt Class 3 | Pixel 4 (Face Unlock) | Hiện công tắc |
| C. Chỉ khuôn mặt Class 2 (camera) | nhiều máy Xiaomi / Oppo / Samsung tầm trung khi **không** đăng ký vân tay | **Không** cho bật, hiện "Cảm biến của máy chưa đủ an toàn…" |

- [ ] Máy chạy Android 8 trở xuống (nếu còn hỗ trợ): mở app và hộp thoại sinh trắc học không bị crash (đã đổi theme sang `Theme.AppCompat`).
- [ ] Máy chưa đăng ký vân tay: công tắc bị khoá, có dòng nhắc vào Cài đặt. Đăng ký vân tay, quay lại app (không khởi động lại): công tắc dùng được.
- [ ] Bật công tắc → hộp thoại hệ thống tiêu đề "Mở khoá SmashClub", nút "Huỷ", **không** có lựa chọn "Dùng mã PIN".
- [ ] Huỷ hộp thoại khi bật → công tắc vẫn tắt, không có thông báo lỗi.
- [ ] Bật thành công → toast "Đã bật mở khoá bằng sinh trắc học".
- [ ] Vuốt tắt app rồi mở lại → màn khoá tự hiện hộp thoại **một lần**. Đạt → vào Trang chủ.
- [ ] Huỷ ở màn khoá → vẫn ở màn khoá, không lỗi. Bấm "Mở khoá bằng …" → hộp thoại hiện lại.
- [ ] Dùng ngón chưa đăng ký 5 lần → khoá tạm: nút sinh trắc học ẩn, "Dùng Email OTP" thành nút chính, có thông báo.
- [ ] Sai tiếp tới khoá hẳn (Android yêu cầu mở máy bằng mật mã) → thông báo khoá hẳn, OTP dùng được.
- [ ] Đưa app xuống nền khi hộp thoại đang mở, rồi mở lại (`persistAcrossBackgrounding`) → hộp thoại hiện lại hoặc màn khoá còn nguyên, không crash.
- [ ] Gỡ hết vân tay trong Cài đặt → mở app: màn khoá **không** có nút sinh trắc học, chỉ có OTP. Đăng ký lại vân tay → mở app: nút quay lại (cờ vẫn giữ).
- [ ] **[OS-bound]** Thêm một vân tay mới → mở app: hộp thoại đạt nhưng kho không đọc được → "Phiên đã hết hạn, đăng nhập lại" → `/login`, công tắc đã tắt.
- [ ] **[OS-bound]** Nhóm máy C: thử bật → phải bị từ chối (Keystore chỉ nhận Class 3).
- [ ] Lưu ý đã biết: hộp thoại của `local_auth_android` 2.3 cho phép **cả** WEAK và STRONG. Ở máy có vân tay Class 3 **và** khuôn mặt Class 2, kiểm tra xem có mở khoá được bằng khuôn mặt Class 2 không và ghi lại. Nếu có, chỉ chế độ OS-bound mới ép được Class 3.

## 2. iOS
### 2.1 Máy thật Face ID (iPhone X trở lên)
- [ ] Lần đầu bật → iOS hỏi quyền Face ID với nội dung tiếng Việt (`NSFaceIDUsageDescription`). Từ chối → công tắc vẫn tắt, lần sau hiện "Thiết bị này không hỗ trợ…" hoặc hộp thoại báo lỗi; vào Cài đặt > SmashClub > Face ID bật lại được.
- [ ] Tên hiển thị: "Mở khoá bằng Face ID / khuôn mặt".
- [ ] Mở lại app → Face ID tự chạy một lần, đạt thì vào Trang chủ.
- [ ] Che mặt / sai 2 lần → iOS hiện "Thử lại"; huỷ → ở lại màn khoá, không lỗi.
- [ ] Sai đến khi iOS khoá Face ID (phải nhập mật mã máy) → app báo khoá, chỉ còn OTP.
- [ ] Tắt Face ID cho SmashClub trong Cài đặt → mở app: chỉ có OTP, cờ giữ nguyên.
- [ ] **[OS-bound]** Đặt lại Face ID (Cài đặt > Face ID & Mật mã > Đặt lại) rồi đăng ký lại → mở app: "Phiên đã hết hạn, đăng nhập lại".

### 2.2 Máy thật Touch ID (iPhone SE 2/3, iPhone 8)
- [ ] Tên hiển thị: "Mở khoá bằng vân tay". Các bước như 2.1.
- [ ] **[OS-bound]** Thêm vân tay mới → kho vô hiệu → đăng nhập lại.

### 2.3 Simulator
- [ ] Features > Face ID > **Enrolled** tắt: công tắc bị khoá với dòng "Chưa cài vân tay hay khuôn mặt…". Bật Enrolled rồi đưa app ra nền và mở lại: công tắc dùng được.
- [ ] Khi hộp thoại đang hiện: Features > Face ID > **Matching Face** → đạt; **Non-matching Face** → "Chưa nhận ra" sau khi hết lượt / huỷ.
- [ ] Simulator Touch ID (máy SE): Features > Touch ID > Matching / Non-matching Touch.

## 3. Phiên và tài khoản (cả hai nền tảng)
- [ ] Đang bật, để access token hết hạn (15 phút) rồi dùng app → interceptor tự refresh. Vuốt tắt app, mở lại, mở khoá → vào được (kho đã có refresh token mới; nếu kho giữ token cũ thì server sẽ báo `REFRESH_TOKEN_REUSED`).
- [ ] Thu hồi phiên từ máy khác ("Đăng xuất mọi thiết bị") → mở app, mở khoá → "Phiên đã hết hạn, đăng nhập lại", công tắc tắt.
- [ ] Bật chế độ máy bay → mở khoá → báo lỗi mạng, vẫn ở màn khoá. Tắt chế độ máy bay → thử lại vào được.
- [ ] Đăng xuất trong Cài đặt → mở lại app: không có màn khoá, công tắc tắt khi đăng nhập lại.
- [ ] Ở màn khoá chọn "Dùng Email OTP", đăng nhập **tài khoản khác** → vào bình thường, không bị khoá. Đăng xuất, đăng nhập lại tài khoản cũ → công tắc của tài khoản cũ vẫn bật.
- [ ] Gỡ app rồi cài lại (iOS giữ Keychain) → mở app: **không** có màn khoá và không vào thẳng được bằng phiên cũ; phải đăng nhập lại.
- [ ] Xoá tài khoản → cài đặt sinh trắc học bị xoá.

## 4. Giao diện (DESIGN-SYSTEM §15)
- [ ] Màn khoá: nửa trên tối giống màn Đăng nhập, không bị Dynamic Island / lỗ camera / thanh home che, chữ trên thanh trạng thái màu sáng.
- [ ] Chỉ một nút chính trên màn khoá (sinh trắc học, hoặc OTP khi sinh trắc học không dùng được).
- [ ] Phóng to chữ hệ thống 130%: màn khoá và dòng công tắc không vỡ bố cục.
- [ ] TalkBack / VoiceOver đọc được nút sinh trắc học và nút OTP.
