# F11 · Thông báo & tìm kiếm

> **Ưu tiên:** P0 (UC-11-01 … UC-11-03, thông báo), P1 (UC-11-04, UC-11-05, tìm kiếm).
> Liên kết: [README](../README.md) · [USE-CASES §F11](../USE-CASES.md#f11--thông-báo--tìm-kiếm) · [ERD §9, §11](../ERD.md#9-cộng-đồng-mời-thông-báo-gói-pro-kiểm-toán) · [IA](../../design/IA.md) · [CANON §Thông báo](../../design/CANON.md#thông-báo-hôm-nay-1911) · [F02 cài đặt](F02-profile-rating.md)
> Phiên bản 1.0 · 19/11/2026 · Bản nháp để review.

## 1. Mục tiêu & phạm vi
**Mục tiêu.** Mọi việc cần người dùng biết hoặc xử lý (slot trống, nhắc lịch, duyệt chi, yêu cầu vào CLB, xác nhận trận) đến **đúng người, đúng lúc, không làm phiền**, và mở thẳng đúng màn hình. Tìm được sân, kèo, người chơi, CLB bằng tiếng Việt gõ có dấu hoặc không dấu.

| Trong phạm vi | Giai đoạn |
|---|---|
| Push qua FCM HTTP v1 (Android trực tiếp, iOS qua APNs của FCM), 3 mức ưu tiên, gom nhóm, collapse | P0 |
| Giờ yên lặng, giới hạn tần suất, tôn trọng `user_settings.notify` và chặn | P0 |
| Trung tâm thông báo: nhóm theo ngày, lọc, đánh dấu đã đọc, vuốt xoá, badge chưa đọc | P0 |
| Hành động ngay trong thông báo (duyệt / từ chối yêu cầu, chấp nhận lời mời, xác nhận trận, xem) | P0 |
| Deep link vào route Flutter (go_router) từ push và từ thẻ thông báo | P0 |
| Tìm kiếm chung sân, kèo mở, người chơi, CLB, mã mời (`pg_trgm` + `unaccent`) | P1 |
| Lịch sử tìm kiếm trên thiết bị | P1 |
| Ảnh đại diện trong push (iOS Notification Service Extension, Android `BigPicture`) | P1 |
| Email / Zalo ZNS làm kênh phụ cho thông báo tài chính | P2 |

**Ngoài phạm vi:** chat; thông báo tiếp thị hàng loạt; tìm kiếm toàn văn nội dung bài viết (F09, P2); tìm theo giọng nói.

## 2. Actor & quyền
| Actor | Permission key | Ghi chú |
|---|---|---|
| Người chơi | `notification.self.read`, `notification.self.update`, `notification.self.delete` | Chỉ thông báo của mình |
| Người chơi | `notification.action.execute` | Server kiểm tra **thêm** quyền nghiệp vụ của hành động, ví dụ `members.approve` (duyệt vào CLB), quyền xác nhận trận của đại diện đội |
| Người chơi | `device.register` | Đăng ký push token (F01) |
| Người chơi | `search.query` | Kết quả đã lọc theo `searchable`, `listed`, `audience`, chặn |
| Khách | — | Không có trung tâm thông báo, không tìm kiếm (chỉ xem trước mã mời qua F10) |
| Hệ thống | `notification.dispatch`, `notification.purge` | Worker ARQ, scheduler |

## 3. Use case chi tiết

### UC-11-01 · Nhận push notification
- **Mô tả:** Khi một sự kiện nghiệp vụ phát sinh, hệ thống tạo thông báo trong app và (nếu được phép) gửi push tới các thiết bị của người nhận.
- **Actor:** Người chơi (nhận), Hệ thống (gửi). **Ưu tiên:** P0.
- **Tiền điều kiện:** Người nhận có `devices.push_token` (đã đăng nhập, đã cấp quyền thông báo của hệ điều hành).
- **Kích hoạt:** Event nội bộ từ các module (bảng §8.1), hoặc job scheduler (nhắc lịch, nhắc nợ).

**Luồng chính**
1. Module nguồn ghi event vào outbox trong cùng transaction nghiệp vụ, ví dụ `expense.approved {expense_request_id, approver_id}`.
2. Notification worker đọc event, xác định người nhận theo bảng §8.1, bỏ actor (BR-11-11) và người có chặn với actor (BR-11-10).
3. Với mỗi người nhận: tạo `notifications` (`category`, `type`, `title`, `body` theo ngôn ngữ `user_settings.language`, `data` theo §6.2). Bước này idempotent theo khoá chống trùng (BR-11-12).
4. Quyết định push: kiểm tra `user_settings.notify[category]` (F02 BR-02-17, 02-18), giờ yên lặng (BR-11-06), giới hạn tần suất (BR-11-08). Không push thì dừng ở bước 3 (thông báo vẫn có trong app).
5. Gửi FCM HTTP v1 tới mọi thiết bị của người nhận với độ ưu tiên, kênh, collapse, thread theo BR-11-02 … BR-11-05; đặt `notifications.pushed_at`.
6. Thiết bị hiển thị: Android theo notification channel của `category`; iOS theo `thread-id`, badge = số chưa đọc.
7. Người dùng chạm push → app mở `data.route` (BR-11-26, BR-11-27) và gọi `POST /me/notifications/{id}:read`.

**Luồng thay thế / ngoại lệ**
- **A1 · App đang mở (foreground):** không hiện push của hệ điều hành; hiện banner trong app 4 giây, cập nhật chấm đỏ ở chuông qua WebSocket `notification.created` (BR-11-15).
- **A2 · Trong giờ yên lặng:** push `normal`/`low` được hoãn tới hết giờ yên lặng và gom thành 1 push tóm tắt mỗi nhóm; `high` gửi ngay (BR-11-06).
- **A3 · Hành động bấm từ khay hệ điều hành** (nút Duyệt, Chấp nhận, Xác nhận): xem UC-11-03.
- **A4 · Lần đầu xin quyền:** app hiện sheet giải thích trước khi gọi hộp thoại hệ thống, **sau** onboarding hoặc lần đăng ký buổi đầu tiên, không hỏi ở splash. Android 13+ xin `POST_NOTIFICATIONS`; iOS `requestAuthorization(alert, badge, sound)`.
- **E1 · Token không còn hợp lệ** (FCM `UNREGISTERED`, `INVALID_ARGUMENT`, 404): xoá `devices.push_token`, không thử lại (BR-11-14).
- **E2 · FCM lỗi 429/5xx:** thử lại 3 lần sau 1 s, 4 s, 16 s (tôn trọng `Retry-After`); vẫn lỗi thì ghi log, thông báo trong app vẫn còn.
- **E3 · Người nhận đã xoá tài khoản / rời CLB trước khi gửi:** bỏ qua, không tạo thông báo.

- **Hậu điều kiện:** có bản ghi `notifications`; `pushed_at` có giá trị nếu đã push.
- **Quy tắc:** BR-11-01 … BR-11-16, BR-11-26, BR-11-27.
- **Màn hình:** khay thông báo hệ điều hành; banner trong app; route đích.
- **API:** `PUT /api/v1/me/devices/{installation_id}` (F01), `POST /api/v1/me/notifications/{id}:read`; kênh realtime: **WebSocket** `wss://…/api/v1/ws`, kênh `user:{id}` (API-CONVENTIONS §6); SSE `GET /api/v1/me/stream` chỉ là fallback.

### UC-11-02 · Xem trung tâm thông báo, lọc, đánh dấu đã đọc
- **Mô tả:** Hộp thư thông báo của người dùng, gom theo ngày, lọc theo nhóm, đọc / xoá.
- **Actor:** Người chơi. **Ưu tiên:** P0.
- **Tiền điều kiện:** Đã đăng nhập.
- **Kích hoạt:** Chạm chuông ở header (Trang chủ, Lịch đấu, Khám phá, CLB) → `/notifications`.

**Luồng chính**
1. App gọi `GET /me/notifications?filter=all&limit=20` và `GET /me/notifications/unread-count`.
2. Thẻ tóm tắt: "Bạn có **4 thông báo mới** hôm nay", nút "Đánh dấu đã đọc", gợi ý "Vuốt để xoá".
3. Thanh lọc với số chưa đọc: **Tất cả 4 · Buổi & trận 2 · Quỹ 1 · CLB 1** (BR-11-19).
4. Danh sách nhóm theo ngày (BR-11-18). Dữ liệu CANON 19/11:
   - *Hôm nay:* 17:40 "Giao lưu thường kỳ Thứ 5 còn 1 slot cuối" (7/8, 65.000 ₫/người, nút **Xem buổi**) · 16:52 "Thủ quỹ đã duyệt chi" #EXP-1041 120.000 ₫ · 14:05 "Mã mời buổi 8QXK2M · Văn Đức đã đăng ký slot #7 qua QR" (3 lượt quét · 1 lượt đăng ký) · 08:40 "Lê Mai Trang xin vào CLB Smashers Q7" (nút **Từ chối** / **Duyệt vào CLB**).
   - *Hôm qua 18/11:* 21:15 "+18 Elo · Thắng 2–1" (Elo mới 1.420 · Vàng II) · 16:40 "Bích Phương đã nhắc đến bạn trong một bài viết".
   - *Tuần này:* "Nhắc đóng quỹ · Quỹ tháng 11 150.000 ₫, hạn 25/11, còn 6 ngày" (nút **Đóng ngay**) · "Khánh Linh mời bạn vào CLB Smash Đêm Bình Thạnh" (nút **Bỏ qua** / **Chấp nhận**).
5. Chạm thẻ: đánh dấu đã đọc (`POST …/{id}:read`) và mở `data.route`.
6. "Đánh dấu đã đọc": `POST /me/notifications:read-all {filter}` theo tab đang chọn; chấm chưa đọc mờ dần; toast "Đã đánh dấu 4 thông báo là đã đọc".
7. Vuốt trái → "Xoá" → `DELETE /me/notifications/{id}` (BR-11-21).
8. Cuộn tới cuối: tải trang kế bằng `next_cursor`; hết dữ liệu hiện "Bạn đã xem hết thông báo 7 ngày qua" khi chưa tải trang cũ hơn.

**Luồng thay thế / ngoại lệ**
- **A1 · Tab rỗng:** "Không có thông báo nào · Mục này đã trống. Thông báo mới sẽ hiện ở đây."
- **A2 · Không còn chưa đọc khi bấm "Đánh dấu đã đọc":** toast "Không còn thông báo chưa đọc".
- **A3 · Offline:** hiện bản cache gần nhất (tối đa 50 thông báo), đọc/xoá được xếp hàng và đồng bộ sau.
- **A4 · Thông báo mới tới khi đang mở màn:** chèn lên đầu với hiệu ứng, cập nhật số đếm.
- **E1 · Thông báo đã bị xoá ở thiết bị khác:** `NOTIFICATION_NOT_FOUND` (404), app gỡ khỏi danh sách.

- **Hậu điều kiện:** `read_at` cập nhật; badge icon app (iOS) và chấm chuông cập nhật.
- **Quy tắc:** BR-11-16 … BR-11-21.
- **Màn hình:** `system/notifications.html` (`/notifications`).
- **API:** `GET /me/notifications`, `GET /me/notifications/unread-count`, `POST /me/notifications/{id}:read`, `POST /me/notifications:read-all`, `DELETE /me/notifications/{id}`.

### UC-11-03 · Thực hiện hành động ngay trong thông báo
- **Mô tả:** Xử lý việc ngay trên thẻ thông báo hoặc nút trên push mà không cần mở màn đích.
- **Actor:** Người chơi (có quyền nghiệp vụ tương ứng). **Ưu tiên:** P0.
- **Tiền điều kiện:** Thông báo có `data.actions`; `data.action_state` còn trống.
- **Kích hoạt:** Bấm nút hành động trên thẻ ở `/notifications` hoặc nút trên push (Android action / iOS notification category).

**Luồng chính** (ví dụ duyệt Lê Mai Trang)
1. Minh Hoàng bấm "Duyệt vào CLB".
2. App gọi `POST /me/notifications/{id}/actions/approve`.
3. Server kiểm tra: thông báo của chính user; hành động có trong `data.actions`; user còn quyền `members.approve` ở CLB; `club_join_requests.status='pending'` (BR-11-22).
4. Server gọi service nghiệp vụ của module nguồn (F03 `POST /clubs/{id}/join-requests/{rid}:approve`), trong cùng request.
5. Server ghi `data.action_state='approved'` (kèm `handled_by`, `handled_at`) vào thông báo này **và mọi thông báo cùng thực thể** của các người nhận khác (BR-11-28), đặt `read_at`.
6. App đổi thẻ thành chip "Đã duyệt · CLB có 25 thành viên" + nút "Thành viên"; toast "Đã duyệt Lê Mai Trang vào CLB Smashers Q7".
7. Module nguồn phát thông báo hệ quả (`join_request_approved` tới Lê Mai Trang) và audit (F04).

**Danh sách hành động**
| Thông báo | Hành động | Gọi tới | Trên khay OS |
|---|---|---|---|
| `join_request` | `approve` "Duyệt vào CLB", `reject` "Từ chối" | F03 UC-03-05 | Có (iOS `authenticationRequired`) |
| `club_invitation` | `accept` "Chấp nhận", `decline` "Bỏ qua" | F03 UC-03-06 | Có |
| `guest_registration_pending` | `approve`, `reject` | F05 | Có (`authenticationRequired`) |
| `match_confirm_request` | `confirm` "Xác nhận"; "Khiếu nại" chỉ mở màn | F06 UC-06-04 | Chỉ `confirm` |
| `session_last_slot`, `session_reminder`, `waitlist_promoted` | "Xem buổi" (điều hướng) | — | Không |
| `dues_reminder`, `debt_overdue` | "Đóng ngay" → `/clubs/:id/fund/topup` | — | Không |
| `expense_approval_request` | "Xem & duyệt" → `/clubs/:id/fund/approvals` + step-up | F08 UC-08-06 | Không (BR-11-23) |

**Luồng thay thế / ngoại lệ**
- **A1 · Từ chối có hoàn tác:** thẻ đổi thành "Đã từ chối yêu cầu" + "Hoàn tác" trong **5 giây**; app chỉ gửi API sau 5 giây nếu không hoàn tác (BR-11-25).
- **A2 · Chấp nhận lời mời CLB:** hiệu ứng confetti, chip "Đã vào Smash Đêm Bình Thạnh" + link vào CLB.
- **A3 · Bấm từ khay hệ điều hành khi app đóng:** Android chạy action qua `BroadcastReceiver`/background isolate, iOS qua `UNNotificationAction` (có thể yêu cầu mở khoá máy); kết quả hiện bằng push cục bộ "Đã duyệt Lê Mai Trang". Access token hết hạn thì refresh trước.
- **E1 · Đã được người khác xử lý:** `ACTION_ALREADY_HANDLED` (409, `details.action_state`, `details.handled_by_name`) → thẻ hiện "Đã duyệt bởi Lan Ngọc".
- **E2 · Mất quyền:** `PERMISSION_DENIED` (403) → thẻ hiện "Bạn không còn quyền xử lý", gỡ nút.
- **E3 · Thực thể hết hạn** (yêu cầu quá 14 ngày, lời mời hết hạn): `ACTION_EXPIRED` (410).
- **E4 · Lỗi nghiệp vụ của module nguồn** (ví dụ CLB gói Miễn phí đã đủ 20 thành viên): trả nguyên mã lỗi module, ví dụ `PLAN_MEMBER_LIMIT` (F12), thẻ hiện lý do và link "Nâng cấp".
- **E5 · Hành động không có trong `data.actions`:** `ACTION_NOT_ALLOWED` (422).

- **Hậu điều kiện:** trạng thái thực thể nguồn đổi; mọi thông báo liên quan hiện cùng `action_state`.
- **Quy tắc:** BR-11-22 … BR-11-25, BR-11-28.
- **Màn hình:** `system/notifications.html`; khay thông báo hệ điều hành.
- **API:** `POST /api/v1/me/notifications/{id}/actions/{action}`.

### UC-11-04 · Tìm kiếm chung (sân, người chơi, CLB, kèo)
- **Mô tả:** Một ô tìm kiếm trả kết quả nhóm theo loại, không phân biệt hoa thường và dấu, có tra mã mời.
- **Actor:** Người chơi. **Ưu tiên:** P1.
- **Tiền điều kiện:** Đã đăng nhập; có mạng.
- **Kích hoạt:** Chạm kính lúp ở header → `/search`.

**Luồng chính**
1. Ô tìm kiếm tự focus, bàn phím mở; bên dưới là "Tìm kiếm gần đây" (UC-11-05).
2. Người dùng gõ; sau **300 ms** không gõ, app gọi `GET /search?q=&type=all` (huỷ request trước đó).
3. Server chuẩn hoá truy vấn (BR-11-30); nếu khớp mẫu mã mời thì tra `invites` trước (BR-11-31).
4. Server tìm song song 4 nhóm theo BR-11-32 … BR-11-38, chấm điểm BR-11-33, trả tối đa 5 kết quả mỗi nhóm.
5. App hiện chip loại với số đếm: **Tất cả · Sân · Kèo mở · Người chơi · CLB**, và các nhóm theo thứ tự cố định *Sân cầu lông → Kèo giao lưu đang mở → Người chơi → Câu lạc bộ*, mỗi nhóm có link "Khám phá", "Lịch đấu", "BXH", "Tìm CLB". Đoạn khớp được tô sáng.
   - Ví dụ `q="tan phong"`: Sân Cầu Lông Tân Phong (4,7 · 312 · 1,2 km · từ 90.000 ₫/giờ · "Còn sân tối nay"), Giao lưu thường kỳ Thứ 5 (Còn 1 slot · 7/8 · Elo 1.250 – 1.650), Buổi sáng Thứ 7 (3/8), Minh Hoàng (Chủ nhiệm · sân Tân Phong), CLB Smashers Q7.
6. Chọn chip loại → `GET /search?q=&type=player&cursor=` (20 kết quả/trang).
7. Chạm kết quả → điều hướng: sân `/venues/:id`, kèo `/s/:code` hoặc `/sessions/:id`, người chơi `/players/:id` (chính mình → `/me`), CLB `/clubs/:id` (thành viên) hoặc `/c/:code` (`club-join`). Truy vấn được lưu vào lịch sử.

**Luồng thay thế / ngoại lệ**
- **A1 · Mã mời** `Q7SMSH`: kết quả đầu "Mã mời CLB Smashers Q7" → `/c/Q7SMSH`.
- **A2 · Không có kết quả:** "Không tìm thấy “…”. Thử tên sân, tên thành viên, mã CLB (ví dụ Q7SMSH) hoặc quét mã QR." + nút "Khám phá sân", "Quét QR".
- **A3 · Nút QR trong ô tìm kiếm** → `/scan`.
- **A4 · Không có quyền vị trí:** sân không hiện khoảng cách, xếp theo điểm khớp và đánh giá.
- **E1 · Truy vấn < 2 ký tự:** không gọi API.
- **E2 · Truy vấn > 64 ký tự:** `VALIDATION_ERROR` (422), app cắt bớt.
- **E3 · Tra mã quá 10 lần/phút/IP:** `INVITE_LOOKUP_RATE_LIMITED` (429); vẫn trả kết quả tên, bỏ phần mã.
- **E4 · Tìm quá 60 lần/phút/user:** `SEARCH_RATE_LIMITED` (429).
- **E5 · Offline:** "Cần kết nối mạng để tìm kiếm", lịch sử vẫn hiện.

- **Quy tắc:** BR-11-30 … BR-11-40.
- **Màn hình:** `system/search.html` (`/search`).
- **API:** `GET /api/v1/search`.

### UC-11-05 · Lịch sử tìm kiếm
- **Mô tả:** Hiện và quản lý các truy vấn gần đây.
- **Actor:** Người chơi. **Ưu tiên:** P1.
- **Kích hoạt:** Mở `/search` khi ô trống.

**Luồng chính**
1. App đọc lịch sử từ bộ nhớ thiết bị: ví dụ "Sân Kỳ Hòa", "Hải Nam", "Smashers Q7", "Q7SMSH".
2. Chạm một mục → điền vào ô, chạy tìm kiếm, cuộn lên đầu.
3. Bấm `×` cạnh mục → xoá mục đó; "Xoá" ở tiêu đề → xoá tất cả, toast "Đã xoá lịch sử tìm kiếm".
4. Truy vấn được thêm khi bấm Enter hoặc chạm một kết quả (BR-11-41).

**Luồng thay thế / ngoại lệ**
- **A1 · Chưa có lịch sử:** "Chưa có tìm kiếm gần đây."; ẩn nút "Xoá".
- **A2 · Đăng xuất / xoá tài khoản:** lịch sử bị xoá khỏi thiết bị.

- **Quy tắc:** BR-11-41, BR-11-42.
- **Màn hình:** `system/search.html`.
- **API:** không có (lưu cục bộ). Đề xuất đồng bộ đa thiết bị ở §6.4.

## 4. Quy tắc nghiệp vụ
### 4.1 Gửi push
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-11-01 | Push gửi bằng **FCM HTTP v1** cho cả hai nền tảng; iOS dùng APNs token đã ánh xạ qua Firebase SDK. Mỗi `devices` một token; một user nhận trên **mọi** thiết bị đang đăng nhập | Một pipeline cho 2 nền tảng (CLAUDE.md) |
| BR-11-02 | **3 mức ưu tiên:** `high` → FCM `android.priority=HIGH`, APNs `apns-priority: 10`, `interruption-level: time-sensitive`; `normal` → FCM `NORMAL` (Android có thể trễ khi Doze), APNs `10`, `active`; `low` → không push, chỉ trong app và badge | Đánh thức máy chỉ khi thật cần |
| BR-11-03 | Android có 6 notification channel theo `category`: `session` "Buổi giao lưu" (cao), `match` "Trận & Elo" (cao), `fund` "Quỹ CLB" (mặc định), `club` "CLB" (mặc định), `social` "Bảng tin" (thấp), `system` "Bảo mật & hệ thống" (cao). Tạo khi mở app lần đầu | Android 8+ (NFR-01) bắt buộc channel; người dùng tắt được từng channel |
| BR-11-04 | **Collapse:** mỗi type có `collapse_key` theo thực thể (bảng §8.1), ví dụ `session:<id>:slots`. Push mới cùng khoá **thay thế** push cũ trên khay: Android `tag` + `collapse_key`, iOS `apns-collapse-id` (≤ 64 byte). Trong DB, thông báo mới cùng khoá chưa đọc **cập nhật** bản ghi cũ thay vì tạo thêm | "Còn 2 slot" rồi "Còn 1 slot" chỉ còn 1 thông báo |
| BR-11-05 | **Gom nhóm:** iOS `thread-id` và Android `group` = `club:<club_id>` (hoặc `user` cho thông báo cá nhân); ≥ 3 thông báo cùng nhóm thì Android hiện summary "3 thông báo từ Smashers Q7" | Khay gọn |
| BR-11-06 | **Giờ yên lặng** mặc định **22:00–06:00** theo múi giờ thiết bị (mặc định Asia/Ho_Chi_Minh). Trong khoảng này `normal` được hoãn tới 06:00 và gom thành tối đa 1 push tóm tắt mỗi `category`; `high` đi ngay | Không làm phiền ban đêm |
| BR-11-07 | `session_reminder` có thời điểm gửi rơi vào giờ yên lặng (buổi sáng sớm, ví dụ 06:00 nhắc trước 2 giờ = 04:00) được gửi lúc **21:00 tối hôm trước** | Phù hợp khung giờ `early` 05:30–07:30 |
| BR-11-08 | **Giới hạn tần suất:** ≤ 1 push mỗi `collapse_key` trong 10 phút; ≤ 20 push `normal` mỗi user mỗi ngày (vượt thì chỉ còn trong app); `high` không bị giới hạn ngày | Chống "bão" thông báo |
| BR-11-09 | Kiểm tra `user_settings.notify[category]` **tại thời điểm gửi** (kể cả push đã hoãn). Tắt nhóm chỉ tắt push; thông báo vẫn vào trung tâm. `security_*` luôn push (F02 BR-02-17, 02-18) | Thay đổi cài đặt có hiệu lực ngay |
| BR-11-10 | Không tạo thông báo cho người nhận nếu actor nằm trong `user_blocks` với người nhận (bất kỳ chiều nào); ngoại lệ: thông báo tài chính và vai trò (người chặn vẫn là Thủ quỹ duyệt chi) | F02 BR-02-20; nghĩa vụ CLB không bị chặn |
| BR-11-11 | Không thông báo cho chính người thực hiện hành động | Tránh nhiễu |
| BR-11-12 | Chống trùng theo `(event_id, user_id, type)`; worker xử lý lại event không sinh bản ghi thứ hai | Outbox có thể gửi lặp |
| BR-11-13 | Payload ≤ 4 KB; không chứa OTP, số tài khoản đầy đủ, SĐT; tiền ghi định dạng vi-VN `120.000 ₫`. iOS dùng `mutable-content` để tải avatar (P1) | Giới hạn FCM/APNs; màn khoá ai cũng thấy |
| BR-11-14 | FCM trả `UNREGISTERED`/`INVALID_ARGUMENT`/404 → xoá `devices.push_token`; 429/5xx → thử lại 3 lần (1 s, 4 s, 16 s) | Giữ danh sách token sạch |
| BR-11-15 | App foreground: không hiện push hệ điều hành, hiện banner trong app; số chưa đọc cập nhật qua **WebSocket** kênh `user:{id}` (≤ 2 s, NFR-04); SSE chỉ là fallback | Không bị trùng |
| BR-11-16 | Badge icon iOS = số chưa đọc (tối đa "99+"), gửi kèm mỗi push và cập nhật khi đọc (silent push `content-available`, ưu tiên 5) | Đồng bộ với chấm chuông |

### 4.2 Trung tâm thông báo & hành động
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-11-17 | Giữ thông báo **90 ngày**, sau đó xoá cứng; thông báo có hành động chưa xử lý giữ tới khi thực thể hết hạn | Gọn DB; NĐ 13 tối thiểu lưu trữ |
| BR-11-18 | Nhóm ngày theo Asia/Ho_Chi_Minh: *Hôm nay* · *Hôm qua* · *Tuần này* (từ Thứ Hai) · *Cũ hơn* (theo tháng) | Khớp prototype |
| BR-11-19 | Tab lọc: *Tất cả* · *Buổi & trận* = `session` + `match` · *Quỹ* = `fund` · *CLB* = `club` + `social`. `system` chỉ ở *Tất cả*. Số trên tab = số chưa đọc | Prototype có 4 tab |
| BR-11-20 | Chạm thẻ → `read_at=now()`; "Đánh dấu đã đọc" chỉ áp cho tab đang lọc và các thông báo tạo trước thời điểm bấm | Không đánh dấu nhầm thông báo vừa đến |
| BR-11-21 | Vuốt xoá là xoá cứng, không hoàn tác; hành động của thông báo bị xoá vẫn làm được ở màn nghiệp vụ gốc | ERD: `notifications` không có xoá mềm |
| BR-11-22 | Hành động kiểm tra lại **quyền và trạng thái thực thể ở server** lúc bấm; không tin `data.actions` cũ | Quyền có thể bị thu hồi sau khi gửi |
| BR-11-23 | Hành động liên quan tiền (duyệt chi, xác nhận đã nhận tiền, gia hạn nợ) **không** làm từ thông báo: chỉ điều hướng tới màn gốc, nơi có step-up (UC-04-05) | NFR-05 |
| BR-11-24 | Nút trên khay hệ điều hành chỉ cho: `join_request`, `guest_registration_pending` (iOS `authenticationRequired`), `club_invitation`, `match_confirm_request` (chỉ `confirm`) | Hành động đảo ngược được, rủi ro thấp |
| BR-11-25 | "Từ chối" có hoàn tác trong 5 giây (gửi API trễ 5 giây); "Duyệt" và "Chấp nhận" gửi ngay | Prototype có "Hoàn tác" |
| BR-11-26 | `data.route` phải thuộc danh sách route cho phép của go_router (§6.3), tham số là UUID hoặc mã mời hợp lệ; route lạ → mở `/notifications` | Chống deep link độc hại |
| BR-11-27 | Mở từ push khi app tắt: chờ khôi phục phiên rồi điều hướng, ngăn xếp = tab gốc + màn đích (nút quay lại về tab). Chưa đăng nhập → lưu route, đi sau khi đăng nhập. Không còn quyền (rời CLB) → màn `system/states` "Bạn không còn quyền xem nội dung này" | Không đưa người dùng vào ngõ cụt |
| BR-11-28 | Thông báo gửi tới nhiều người cùng một thực thể (yêu cầu vào CLB tới mọi người có `members.approve`, phiếu chi tới các người duyệt) được cập nhật `action_state` cho **tất cả** khi một người xử lý | Không để hai người cùng duyệt |
| BR-11-29 | Nội dung `title`/`body` render ở server theo `user_settings.language` lúc tạo, không dịch lại về sau | i18n (NFR-09) |

### 4.3 Tìm kiếm
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-11-30 | Chuẩn hoá: NFC → `lower` → `unaccent` (đ → d) → bỏ ký tự điều khiển → gộp khoảng trắng; độ dài 2–64 ký tự | "tan phong" khớp "Tân Phong" |
| BR-11-31 | Truy vấn khớp `^[A-HJ-NP-Z2-9]{6}$` (sau khi viết hoa) → tra `invites.code` còn hiệu lực trước, trả nhóm "Mã mời" ở đầu; rate-limit 10 lần/phút/IP (ERD I-10) | Nhập mã ngay ở ô tìm kiếm |
| BR-11-32 | Khớp khi `f_unaccent(field) ILIKE q_norm` kèm ký tự đại diện `%` ở cuối (tiền tố của từ) **hoặc** `word_similarity(q_norm, f_unaccent(field)) ≥ 0,3` với chỉ mục GIN `gin_trgm_ops`. Trường tìm: sân `venues.name`, `venues.address`; kèo `sessions.title`, tên sân; người chơi `player_profiles.display_name`, `full_name`; CLB `clubs.name`, `clubs.slug`, `clubs.monogram` | Gõ sai chính tả nhẹ vẫn ra |
| BR-11-33 | **Điểm xếp hạng** = 0,55 × độ giống (word_similarity) + 0,15 × khớp tiền tố + 0,10 × khớp đúng dấu (khi truy vấn có dấu) + 0,15 × liên quan (CLB của tôi, người chung CLB, kèo CLB tôi; sân gần ≤ 5 km) + 0,05 × phổ biến (log số thành viên / `review_count`). Hoà điểm → `id` | Ưu tiên thứ của mình, kết quả ổn định cho cursor |
| BR-11-34 | Không tìm theo SĐT hoặc email ở tìm kiếm chung | NĐ 13; chống dò người dùng |
| BR-11-35 | Người chơi chỉ hiện khi `users.status='active'`, đã onboarded, `user_settings.searchable=true`, không có chặn hai chiều. Thay đổi `searchable` hoặc chặn có hiệu lực ≤ 60 giây. Elo, hạng hiện theo `elo_visibility` (F02 BR-02-15) | F02 BR-02-13 |
| BR-11-36 | CLB hiện khi `deleted_at IS NULL` và (`listed=true` và `join_mode <> 'invite_only'`) **hoặc** người tìm là thành viên `active` (nhãn "CLB của bạn", "Chủ nhiệm", "Đã tham gia", "Chờ duyệt") | F10 §4.3 |
| BR-11-37 | Kèo mở: `sessions.status IN ('open','full')`, `start_at > now()`, `registration_closes_at > now()` (nếu có), và (`audience <> 'club_members'` **hoặc** người tìm là thành viên CLB); bỏ buổi do người bị chặn tạo; hiện "Còn N slot", khoảng Elo | Chỉ kèo còn đăng ký được |
| BR-11-38 | Khoảng cách sân chỉ tính khi có quyền vị trí, toạ độ gửi theo request và **không lưu** (F02 BR-02-30) | Quyền riêng tư |
| BR-11-39 | Tab *Tất cả*: tối đa 5 kết quả mỗi nhóm, thứ tự nhóm cố định Sân → Kèo → Người chơi → CLB; tab riêng: 20/trang, cursor `(score, id)` | Khớp prototype |
| BR-11-40 | Debounce 300 ms, huỷ request cũ; p95 server ≤ 300 ms (NFR-02); rate-limit 60 truy vấn/phút/user | Hiệu năng |
| BR-11-41 | Lịch sử lưu **trên thiết bị** (secure storage, theo user), tối đa **6** mục, mới nhất trước, trùng (không phân biệt hoa thường) thì đưa lên đầu; lưu khi Enter hoặc chạm kết quả; xoá khi đăng xuất / xoá tài khoản | Prototype; không cần bảng server |
| BR-11-42 | Log truy vấn cho phân tích chỉ giữ dạng đã chuẩn hoá, không gắn `user_id`, tối đa 30 ngày | Tối thiểu hoá dữ liệu |

## 5. Trạng thái & luồng
### 5.1 Pipeline thông báo
```mermaid
sequenceDiagram
  participant M as Module nguồn
  participant O as Outbox
  participant W as Notification worker
  participant DB as notifications
  participant F as FCM
  participant D as Thiết bị
  M->>O: event expense.approved
  O->>W: Đọc event
  W->>W: Người nhận, bỏ actor, bỏ chặn
  W->>DB: Tạo thông báo, chống trùng
  W->>W: Kiểm tra notify, giờ yên lặng, tần suất
  alt Được push
    W->>F: messages.send ưu tiên, collapse, thread
    F->>D: Android trực tiếp, iOS qua APNs
    W->>DB: pushed_at
  else Hoãn hoặc tắt
    W->>W: Lên lịch lúc 06:00 hoặc chỉ trong app
  end
  D->>D: Chạm, mở data.route
```

### 5.2 Vòng đời một thông báo
```mermaid
stateDiagram-v2
  [*] --> created: Tạo từ event
  created --> deferred: Giờ yên lặng
  deferred --> pushed: Hết giờ yên lặng, gửi tóm tắt
  created --> pushed: Gửi FCM
  created --> inapp: Tắt nhóm hoặc mức low
  pushed --> read: Chạm hoặc đánh dấu
  inapp --> read: Mở trung tâm và chạm
  read --> handled: Thực hiện hành động
  pushed --> handled: Bấm nút trên khay
  read --> deleted: Vuốt xoá
  handled --> deleted: Vuốt xoá hoặc quá 90 ngày
  read --> deleted: Quá 90 ngày
  deleted --> [*]
```
`created`/`pushed` suy ra từ `pushed_at`; `read` từ `read_at`; `handled` từ `data.action_state`; `deferred`, `inapp` là trạng thái của job gửi.

### 5.3 Hành động trên thông báo
```mermaid
sequenceDiagram
  actor CN as Chủ nhiệm
  participant App
  participant API
  participant F03 as F03 CLB
  CN->>App: Duyệt vào CLB
  App->>API: POST notifications/id/actions/approve
  API->>API: Kiểm tra members.approve, yêu cầu còn pending
  alt Hợp lệ
    API->>F03: approve join request
    F03-->>API: CLB có 25 thành viên
    API->>API: action_state approved cho mọi người nhận
    API-->>App: 200 approved
  else Đã có người xử lý
    API-->>App: 409 ACTION_ALREADY_HANDLED
  end
```

### 5.4 Tìm kiếm
```mermaid
flowchart LR
  Q[Gõ truy vấn] --> D{Ít nhất 2 ký tự}
  D -- Không --> H[Hiện lịch sử]
  D -- Có --> N[Chuẩn hoá unaccent]
  N --> C{Dạng mã 6 ký tự}
  C -- Có --> I[Tra invites]
  C -- Không --> P[Tìm 4 nhóm song song]
  I --> P
  P --> F[Lọc searchable, listed, audience, chặn]
  F --> S[Chấm điểm và xếp hạng]
  S --> R[Trả 5 kết quả mỗi nhóm]
```

## 6. Dữ liệu
### 6.1 Bảng sử dụng
| Bảng (ERD) | Field quan trọng | Ghi chú |
|---|---|---|
| `notifications` | `user_id`, `category` (`session`/`match`/`fund`/`club`/`social`/`system`), `type`, `title`, `body`, `data` (jsonb), `read_at`, `pushed_at`, `created_at` | Index `(user_id, read_at, created_at DESC)` |
| `devices` | `platform`, `push_token`, `app_version`, `last_active_at` | Đăng ký ở F01 |
| `user_settings` | `notify`, `language`, `searchable`, `elo_visibility` | F02 |
| `user_blocks` | `blocker_id`, `blocked_id` | Lọc người nhận và kết quả tìm |
| `venues` | `name`, `address`, `district_code`, `location`, `rating_avg`, `review_count` | GIN trgm `name`; GiST `location` |
| `sessions` | `title`, `venue_id`, `start_at`, `capacity`, `audience`, `status`, `elo_min`, `elo_max`, `registration_closes_at` | Index `(status, start_at) WHERE audience <> 'club_members'` |
| `player_profiles`, `player_ratings`, `tier_definitions` | `display_name`, `full_name`; `rating` | GIN trgm `display_name` |
| `clubs`, `club_members` | `name`, `slug`, `monogram`, `listed`, `join_mode`, `deleted_at`; `status` | GIN trgm `name` |
| `invites` | `code`, `target_type`, `expires_at`, `revoked_at` | UNIQUE `code` |

**Số liệu dẫn xuất:** số chưa đọc = `COUNT(*) WHERE user_id=? AND read_at IS NULL` (cache Redis, xoá khi đọc/tạo); số chưa đọc mỗi tab theo BR-11-19.

### 6.2 Cấu trúc `notifications.data`
```json
{
  "route": "/clubs/0193…/members",
  "query": { "tab": "requests", "focus": "0193…rid" },
  "entity": { "type": "club_join_request", "id": "0193…rid" },
  "club_id": "0193…sq7",
  "actor_id": "0193…mt",
  "priority": "normal",
  "collapse_key": "join_request:0193…rid",
  "actions": [
    { "id": "reject", "label": "Từ chối", "style": "ghost" },
    { "id": "approve", "label": "Duyệt vào CLB", "style": "primary" }
  ],
  "action_state": null,
  "handled_by": null,
  "meta": { "elo": null, "via": "link mời của Bích Phương" }
}
```
Payload FCM (rút gọn): `notification {title, body}`, `data {notification_id, type, route}`, `android {priority, collapse_key, notification {channel_id, tag}}`, `apns {headers {apns-priority, apns-collapse-id}, payload {aps {thread-id, badge, category, interruption-level}}}`.

### 6.3 Route deep link cho phép (go_router, theo IA)
`/home` · `/sessions/:id` · `/s/:code` · `/sessions/:id/invite` · `/matches/:id/live` (tham số `sheet=confirm`) · `/clubs` · `/clubs/:id` · `/clubs/:id/members` · `/clubs/:id/feed` · `/posts/:id` (tham số `comment`) · `/clubs/:id/leaderboard` · `/clubs/:id/fund` · `/clubs/:id/fund/topup` · `/clubs/:id/fund/approvals` · `/clubs/:id/members/:mid/grace` · `/clubs/:id/audit/:aid` · `/clubs/:id/upgrade` · `/c/:code` · `/venues/:id` · `/players/:id` · `/me` · `/me/settings` · `/notifications`.

### 6.4 Đề xuất bổ sung ERD
| Đối tượng | Đề xuất | Lý do |
|---|---|---|
| Extension | Thêm `unaccent` vào danh sách extension (ERD hiện chỉ có `postgis`, `btree_gist`, `pg_trgm`, `citext`) và hàm IMMUTABLE `f_unaccent(text)` để đánh chỉ mục | ERD §11 nhắc `unaccent` nhưng chưa cài |
| Index | GIN trgm trên `f_unaccent(sessions.title)`, `f_unaccent(player_profiles.full_name)`, `f_unaccent(venues.address)`; chỉ mục hiện có nên dùng `f_unaccent(...)` thay vì cột thô | BR-11-32 |
| `notifications` | Cột `club_id uuid NULL`, `actor_id uuid NULL`, `priority text` (`high`/`normal`/`low`), `collapse_key text`, `dedupe_key text UNIQUE`, `action_state text NULL`, `expires_at timestamptz NULL`; index `(user_id, category, created_at DESC)` và `(collapse_key) WHERE read_at IS NULL` | Lọc theo CLB, collapse, chống trùng, đồng bộ trạng thái hành động (BR-11-04, 11-12, 11-28) |
| `devices` | `timezone text` (cũng đề xuất ở F01) | Giờ yên lặng theo múi giờ thiết bị |
| `user_settings.notify` | Khoá `quiet_hours {enabled, start, end}` (cũng ở F02) | BR-11-06 |
| *(tuỳ chọn, P2)* | Bảng lịch sử tìm kiếm đồng bộ đa thiết bị | Hiện chỉ lưu cục bộ |
| *(tuỳ chọn)* | Bảng kết quả gửi theo thiết bị (`notification_id`, `device_id`, `status`, `error`) | Điều tra push không tới |

## 7. API
| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/me/notifications?filter=all\|session_match\|fund\|club&club_id=&cursor=&limit=20` | Người chơi | Danh sách, mới nhất trước, cursor `(created_at, id)` | `VALIDATION_ERROR` |
| GET | `/me/notifications/unread-count` | Người chơi | `{total, session_match, fund, club}` | — |
| GET | `/me/notifications/quiet-hours` | Người chơi | `{enabled, start, end}` (mặc định `true`, `22:00`, `06:00`, theo múi giờ thiết bị) | — |
| PUT | `/me/notifications/quiet-hours` | Người chơi | Đặt giờ yên lặng (các field gửi lên được trộn vào cài đặt hiện tại); cũng đọc/ghi được qua `PATCH /me/settings` → `notify.quiet_hours` | `VALIDATION_ERROR` |
| POST | `/me/notifications/{id}:read` | Người chơi | Đánh dấu đã đọc (idempotent) | `NOTIFICATION_NOT_FOUND` |
| POST | `/me/notifications:read-all` | Người chơi | `{filter, before}` đánh dấu đã đọc hàng loạt | — |
| DELETE | `/me/notifications/{id}` | Người chơi | Xoá cứng | `NOTIFICATION_NOT_FOUND` |
| POST | `/me/notifications/{id}/actions/{action}` | Người chơi + quyền nghiệp vụ | Thực hiện hành động | `ACTION_ALREADY_HANDLED`, `ACTION_EXPIRED`, `ACTION_NOT_ALLOWED`, `PERMISSION_DENIED`, lỗi module nguồn |
| WS | `/ws` | Người chơi | WebSocket (kênh chính), kênh `user:{id}`: `notification.created`, `notification.updated`, `unread_count` | `UNAUTHORIZED` |
| GET | `/me/stream` | Người chơi | SSE fallback, cùng sự kiện với kênh `user:{id}` | `UNAUTHORIZED` |
| PUT | `/me/devices/{installation_id}` | Người chơi | Đăng ký push token (F01) | `VALIDATION_ERROR` |
| GET | `/search?q=&type=all\|venue\|session\|player\|club&lat=&lng=&cursor=&limit=` | Người chơi | Tìm kiếm chung | `VALIDATION_ERROR`, `SEARCH_RATE_LIMITED`, `INVITE_LOOKUP_RATE_LIMITED` |

Ví dụ `GET /search?q=hai%20nam&type=all` (rút gọn):
```json
{ "groups": [
  { "type": "player", "total": 1, "items": [
    { "id": "0193…hn", "display_name": "Hải Nam", "elo": 1548, "tier": "Bạch Kim III",
      "subtitle": "Smashers Q7 · Tân Bình", "route": "/players/0193…hn", "score": 0.93 } ] } ],
  "invite": null }
```

## 8. Thông báo & sự kiện
### 8.1 Danh mục toàn bộ loại thông báo
Ưu tiên: **H** = high, **N** = normal, **L** = low (chỉ trong app). Hành động: ▶ = điều hướng, ✓ = hành động tại chỗ (UC-11-03).

**F01 · Xác thực (category `system`)**
| `type` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên · collapse |
|---|---|---|---|---|---|
| `security_new_login` | Chính user (thiết bị khác) | Đăng nhập trên installation mới | `/me/settings` | ▶ "Không phải tôi" → đăng xuất mọi thiết bị | H · `security:login` |
| `security_logout_all` | Chính user | Sau đăng xuất mọi thiết bị | `/me/settings` | — | H |
| `security_token_reuse` | Chính user | Phát hiện dùng lại refresh token | `/me/settings` | ▶ | H |
| `security_identity_linked` / `security_identity_unlinked` | Chính user | Liên kết / gỡ phương thức đăng nhập | `/me/settings` | — | H |
| `security_phone_locked` | Chính user (SMS) | Khoá SĐT do nhập OTP sai | — | — | H |

**F02 · Hồ sơ & Elo**
| `type` | `category` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên · collapse |
|---|---|---|---|---|---|---|
| `match_rating_updated` | `match` | Người trong trận | Elo đã tính (CANON: "+18 Elo · Thắng 2–1") | `/matches/:id/live` | ▶ BXH | N · `match:<id>:elo` |
| `tier_promoted` | `match` | Chính user | Lên bậc (Vàng III → Vàng II) | `/me` | ▶ | N |
| `tier_demoted` | `match` | Chính user | Xuống bậc | `/me` | — | L |
| `badge_earned` | `match` | Chính user | Có huy hiệu mới | `/me` | ▶ | N · `badge:<code>` |
| `season_started` | `system` | Người có Elo mùa trước | 00:00 01/01 | `/me` | — | N |
| `report_submitted` | `club` | Chủ nhiệm CLB chung | Có báo cáo người chơi (ẩn danh người báo) | `/clubs/:id/members` | ▶ | N |
| `report_resolved` | `system` | Người báo cáo | Báo cáo được xử lý | `/notifications` | — | L |

**F03 · CLB & thành viên (category `club`)**
| `type` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên · collapse |
|---|---|---|---|---|---|
| `join_request` | Chủ nhiệm + người có `members.approve` | Có yêu cầu vào CLB (CANON: Lê Mai Trang) | `/clubs/:id/members?tab=requests` | ✓ Duyệt / Từ chối | N · `join_request:<rid>` |
| `join_request_approved` | Người xin | Được duyệt | `/clubs/:id` | ▶ | N |
| `join_request_rejected` | Người xin | Bị từ chối | `/clubs` | — | N |
| `join_request_expired` | Người xin | Quá 14 ngày | `/clubs` | — | L |
| `club_invitation` | Người được mời | Được mời trực tiếp (CANON: Khánh Linh mời) | `/clubs` | ✓ Chấp nhận / Bỏ qua | N · `club_invite:<id>` |
| `club_invitation_accepted` | Người mời | Lời mời được chấp nhận | `/clubs/:id/members` | — | L |
| `member_joined` | Chủ nhiệm | Có người vào CLB chế độ Mở | `/clubs/:id/members` | — | L · `club:<id>:joined` |
| `member_left` | Chủ nhiệm, Thủ quỹ | Thành viên rời CLB | `/clubs/:id/members` | — | L |
| `member_removed` | Người bị mời ra | Bị mời ra khỏi CLB | `/clubs` | — | N |
| `chairman_transferred` | Chủ nhiệm cũ, mới, thành viên | Chuyển giao Chủ nhiệm | `/clubs/:id` | — | N (thành viên: L) |
| `club_schedule_changed` | Thành viên | Đổi lịch cố định / sân nhà | `/clubs/:id` | ▶ | N · `club:<id>:schedule` |

**F04 · Phân quyền & kiểm toán**
| `type` | `category` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên |
|---|---|---|---|---|---|---|
| `role_granted` / `role_revoked` | `club` | Thành viên bị đổi vai trò | Gán / thu hồi vai trò | `/clubs/:id` | — | N |
| `permission_changed` | `club` | Thành viên, Chủ nhiệm | Đổi hạn mức, ghi đè quyền | `/clubs/:id/audit/:aid` | ▶ | N |
| `audit_chain_alert` | `system` | Chủ nhiệm | Xác minh chuỗi hash thất bại | `/clubs/:id/audit` | ▶ | H |

**F05 · Buổi giao lưu (category `session`)**
| `type` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên · collapse |
|---|---|---|---|---|---|
| `session_created` | Thành viên CLB `active` | Xuất bản buổi mới | `/sessions/:id` | ▶ Đăng ký | N · `session:<id>:new` |
| `session_last_slot` | Thành viên chưa đăng ký, có `time_slots` khớp | Buổi còn 1 slot (CANON: "còn 1 slot cuối"), tối đa 1 lần/buổi | `/sessions/:id` | ▶ Xem buổi | N · `session:<id>:slots` |
| `session_updated` | Người đã đăng ký, hàng chờ | Đổi giờ, sân, chi phí | `/sessions/:id` | ▶ | H nếu < 6 giờ trước giờ đấu, ngược lại N · `session:<id>:update` |
| `session_cancelled` | Người đã đăng ký, hàng chờ | Huỷ buổi (kèm `cancel_reason`) | `/sessions/:id` | — | H |
| `session_reminder` | Người `registered` | `start_at − remind_before_min` (mặc định 2 giờ), BR-11-07 | `/sessions/:id` | ▶ Xem buổi, Check-in | H · `session:<id>:remind` |
| `waitlist_promoted` | Người được đôn | Có người huỷ, được lên slot | `/sessions/:id` | ▶ | H |
| `registration_via_invite` | Người tạo mã | Có người đăng ký qua QR (CANON: Văn Đức slot #7) | `/sessions/:id/invite` | ▶ | L · `invite:<id>:uses` |
| `guest_registration_pending` | Người tạo buổi, Ban chuyên môn | Khách xin vào buổi `guests_need_approval` | `/sessions/:id` | ✓ Duyệt / Từ chối | N · `guest:<reg_id>` |
| `guest_registration_approved` / `_rejected` | Khách | Được duyệt / từ chối | `/sessions/:id` | — | N |
| `session_member_added` / `session_member_removed` | Thành viên bị thêm / bớt | Ban chuyên môn thêm/bớt tay | `/sessions/:id` | — | N |
| `session_no_show` | Người vắng | Bị đánh dấu `no_show` | `/sessions/:id` | — | N |

**F06 · Trận & xếp hạng (category `match`)**
| `type` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên · collapse |
|---|---|---|---|---|---|
| `match_scheduled` | 2 hoặc 4 người chơi | Được ghép cặp | `/sessions/:id` | ▶ | N · `session:<id>:pairing` |
| `match_confirm_request` | Đại diện đội chưa xác nhận | Trận `finished` | `/matches/:id/live?sheet=confirm` | ✓ Xác nhận; ▶ Khiếu nại | H · `match:<id>:confirm` |
| `match_confirm_reminder` | Đội chưa xác nhận | 2 giờ sau khi trận kết thúc | như trên | ✓ | N · `match:<id>:confirm` |
| `match_disputed` | Người trong trận, Ban chuyên môn | Một đội khiếu nại | `/matches/:id/live` | ▶ | N |
| `match_voided` | Người trong trận | Huỷ kết quả, đảo Elo | `/matches/:id/live` | — | N |
| `elo_adjusted` | Người bị chỉnh | Chỉnh Elo tay kèm biên bản | `/me` | — | N |
| `leaderboard_rank_changed` | Thành viên vào/rời top 3 CLB | Sau tính Elo | `/clubs/:id/leaderboard` | ▶ | L |

**F07 · Sân & đặt sân (category `session`)**
| `type` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên |
|---|---|---|---|---|---|
| `booking_hold_expiring` | Người giữ chỗ | 2 phút trước `hold_expires_at` | `/venues/:id` | ▶ | H |
| `booking_confirmed` / `booking_cancelled` / `booking_expired` | Người đặt | Đổi trạng thái `bookings` | `/venues/:id` | — | N |
| `venue_review_request` | Người đã check-in | Sáng hôm sau buổi (category `social`) | `/venues/:id` | ▶ Đánh giá | L |

**F08 · Quỹ CLB (category `fund`)**
| `type` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên · collapse |
|---|---|---|---|---|---|
| `dues_charged` | Thành viên | Phát sinh quỹ tháng (ngày `dues_day_of_month`) | `/clubs/:id/fund` | ▶ Đóng ngay | N · `dues:<period>` |
| `dues_reminder` | Thành viên còn nợ | 7 ngày và 1 ngày trước `due_date` (CANON: 150.000 ₫, hạn 25/11) | `/clubs/:id/fund/topup` | ▶ Đóng ngay | N · `dues:<period>` |
| `session_fee_charged` | Người đã check-in | Tất toán buổi (CANON: 65.000 ₫) | `/clubs/:id/fund` | ▶ Thanh toán | N · `session:<id>:fee` |
| `debt_overdue` | Thành viên nợ quá hạn | Mỗi 7 ngày khi còn nợ quá hạn | `/clubs/:id/fund/topup` | ▶ | N · `debt:<club_id>` |
| `member_restricted` | Thành viên, Thủ quỹ | `standing` → `restricted` (CANON: Lê Quốc Anh nợ 350.000 ₫) | `/clubs/:id/fund/topup` | ▶ | N |
| `topup_received` | Người nạp | Webhook khớp `payment_intents` | `/clubs/:id/fund` | — | H · `topup:<intent_id>` |
| `topup_mismatch` | Người nạp, Thủ quỹ | Số tiền về khác yêu cầu | `/clubs/:id/fund` | ▶ | N |
| `bank_txn_unmatched` | Thủ quỹ | Tiền về không khớp mã | `/clubs/:id/fund` | ▶ Xác nhận thủ công | N · `fund:<id>:unmatched` |
| `expense_approval_request` | Người duyệt bước 1 (Thủ quỹ); bước 2 (Chủ nhiệm) khi ≥ 2.000.000 ₫ | Phiếu chi `pending` (#EXP-1043 2.400.000 ₫) | `/clubs/:id/fund/approvals` | ▶ Xem & duyệt (step-up) | N · `expense:<id>` |
| `expense_approved` | Người tạo phiếu | Đủ người duyệt (CANON: Lan Ngọc duyệt #EXP-1041) | `/clubs/:id/fund/approvals` | — | N · `expense:<id>` |
| `expense_rejected` | Người tạo phiếu | Bị từ chối (kèm lý do) | `/clubs/:id/fund/approvals` | — | N · `expense:<id>` |
| `expense_paid` | Người tạo, người thụ hưởng | Thủ quỹ ghi đã chi + biên lai | `/clubs/:id/fund` | — | N |
| `grace_granted` | Thành viên, Chủ nhiệm bảo lãnh | Gia hạn nợ 7 ngày | `/clubs/:id/fund/topup` | ▶ Trả nợ ngay | N |
| `grace_expiring` | Thành viên, người bảo lãnh | 1 ngày trước `ends_at` | `/clubs/:id/fund/topup` | ▶ | H (luôn push) |
| `grace_expired` | Người bảo lãnh, Thủ quỹ | Hết hạn, trích bảo lãnh | `/clubs/:id/fund` | — | N |
| `charge_waived` | Thành viên | Được miễn / giảm | `/clubs/:id/fund` | — | N |
| `refund_issued` | Thành viên | Hoàn tiền (huỷ buổi, chuyển nhầm) | `/clubs/:id/fund` | — | N |

**F09 · Bảng tin (category `social`, trừ khi ghi khác)**
| `type` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên · collapse |
|---|---|---|---|---|---|
| `post_mention` | Người được @nhắc / gắn thẻ (`post_tags`) | Đăng bài, bình luận có nhắc (CANON: Bích Phương nhắc bạn) | `/posts/:id` | ▶ | N |
| `post_comment` | Tác giả bài | Có bình luận mới | `/posts/:id?comment=:cid` | ▶ | N · `post:<id>:comments` |
| `comment_reply` | Tác giả bình luận cha | Có trả lời | `/posts/:id?comment=:cid` | ▶ | N · `comment:<id>:replies` |
| `post_reaction` | Tác giả | Gom theo giờ ("Minh Quân và 23 người khác thả 🔥") | `/posts/:id` | — | L · `post:<id>:reactions` |
| `announcement_pinned` | Thành viên CLB (category `club`) | Ghim thông báo CLB | `/posts/:id` | ▶ | N |
| `post_hidden` | Tác giả | Bài bị ẩn do vi phạm | `/clubs/:id/feed` | — | N |

**F10 · Mời & QR (category `club`)**
| `type` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên · collapse |
|---|---|---|---|---|---|
| `club_invite_used` | Người tạo mã CLB | Có người vào/xin vào qua mã (Q7SMSH đã dùng 5 lần) | `/clubs/:id/invite` | ▶ | L · `invite:<id>:uses` |
| `invite_expiring` | Người tạo mã CLB | 24 giờ trước `expires_at` | `/clubs/:id/invite` | ▶ Tạo mã mới | L |

**F12 · Gói Pro (category `system`)**
| `type` | Người nhận | Khi nào | Deep link | Hành động | Ưu tiên |
|---|---|---|---|---|---|
| `plan_member_limit` | Chủ nhiệm | CLB gói Miễn phí vượt 20 thành viên (Smashers Q7: 24) | `/clubs/:id/upgrade` | ▶ Nâng cấp | N |
| `trial_ending` | Chủ nhiệm, người mua | 3 ngày trước `trial_ends_at` | `/clubs/:id/upgrade` | ▶ | N |
| `subscription_activated` / `subscription_renewed` | Chủ nhiệm, người mua | Store xác nhận | `/clubs/:id` | — | N |
| `subscription_grace` | Người mua, Chủ nhiệm | Thanh toán gia hạn lỗi (`grace`/`on_hold`) | `/clubs/:id/upgrade` | ▶ Cập nhật thanh toán | H |
| `subscription_expired` | Chủ nhiệm, Thủ quỹ | Hết hạn, CLB về gói Miễn phí | `/clubs/:id/upgrade` | ▶ | N |

### 8.2 Event nội bộ của F11
`notification.created`, `notification.updated` (action_state), `notification.read`, `notification.deleted`, `push.sent`, `push.deferred`, `push.failed`, `device.token_invalidated`, `search.performed` (ẩn danh). F11 nghe các event nguồn ở §8.1 và `profile.updated`, `settings.updated`, `user.blocked`, `club.updated`, `session.updated`, `venue.updated` để làm mới cache tìm kiếm.

## 9. Trường hợp biên & NFR riêng
| Chủ đề | Xử lý |
|---|---|
| **Độ trễ** | Event → FCM p95 ≤ 5 s cho `high`; WebSocket ≤ 2 s (NFR-04). `session_reminder` do scheduler ARQ chạy mỗi phút, sai lệch ≤ 1 phút |
| **Đổi lịch sau khi đã hẹn nhắc** | Job nhắc dùng khoá `session:<id>:remind` và đọc lại `start_at`, `remind_before_min` lúc chạy; buổi huỷ thì bỏ |
| **Đồng thời hành động** | `UPDATE … SET action_state=… WHERE action_state IS NULL` + trạng thái thực thể nguồn (ví dụ `club_join_requests.status='pending'`) trong một transaction; người thứ hai nhận `ACTION_ALREADY_HANDLED` |
| **Offline** | Trung tâm thông báo đọc cache; đánh dấu đọc/xoá xếp hàng; hành động ✓ cần mạng (nút bị khoá, hiện "Cần kết nối mạng") |
| **Nhiều thiết bị** | Đọc trên một máy → silent push cập nhật badge máy khác; hành động trên máy này cập nhật thẻ máy kia qua WebSocket |
| **Bảo mật** | Màn khoá không hiện số tài khoản, OTP; iOS hành động duyệt cần mở khoá; route deep link qua whitelist (BR-11-26); không đưa token vào payload |
| **Quyền riêng tư** | Thông báo không lộ người chặn; `report_submitted` không có tên người báo cáo; lịch sử tìm kiếm chỉ ở máy |
| **iOS** | Xin quyền theo ngữ cảnh; `UNNotificationCategory` cho hành động; Notification Service Extension cho ảnh (P1); `interruption-level: time-sensitive` cần entitlement Time Sensitive Notifications; người dùng tắt quyền → banner ở `/me/settings` |
| **Android** | 6 channel (BR-11-03); Android 13+ quyền `POST_NOTIFICATIONS`; ưu tiên `HIGH` chỉ cho thông báo hiển thị (FCM có thể hạ ưu tiên nếu lạm dụng); một số hãng (Xiaomi, Oppo) chặn chạy nền: hướng dẫn tắt tối ưu pin trong trợ giúp |
| **Tìm kiếm tiếng Việt** | `unaccent` xử lý cả dấu thanh và `đ`; truy vấn có dấu ưu tiên khớp đúng dấu ("Hà" lên trước "Ha") thay vì lọc bỏ |
| **Hiệu năng tìm kiếm** | Mỗi nhóm `LIMIT 5`, `statement_timeout` 200 ms mỗi nhóm; nhóm quá giờ thì bỏ, không làm hỏng cả trang |
| **Khả năng tiếp cận** | Thẻ thông báo đọc đầy đủ "Chưa đọc. Yêu cầu gia nhập. Lê Mai Trang xin vào CLB Smashers Q7. 08:40"; hành động vuốt có nút thay thế trong menu |

## 10. Tiêu chí chấp nhận
**UC-11-01**
- *Given* TK đăng ký buổi 19:30 với nhắc trước 2 giờ, *When* tới 17:30, *Then* tạo `session_reminder` và push `high` tới mọi thiết bị của TK, chạm vào mở `/sessions/:id`.
- *Given* TK tắt nhóm "Quỹ & thanh toán", *When* phát sinh `dues_reminder`, *Then* có bản ghi trong `/notifications` nhưng `pushed_at IS NULL`.
- *Given* giờ yên lặng 22:00–06:00, *When* lúc 23:10 có `post_comment`, *Then* push được hoãn tới 06:00; *And When* lúc 23:15 có `session_cancelled` cho buổi sáng mai, *Then* push gửi ngay.
- *Given* buổi lúc 06:00 và nhắc trước 2 giờ, *When* scheduler tính giờ nhắc 04:00 nằm trong giờ yên lặng, *Then* nhắc được gửi lúc 21:00 tối hôm trước.
- *Given* "còn 2 slot" đã push chưa đọc, *When* buổi còn 1 slot, *Then* khay thông báo chỉ còn 1 push "còn 1 slot cuối" (cùng `collapse_key`), DB chỉ có 1 bản ghi chưa đọc.
- *Given* FCM trả `UNREGISTERED` cho thiết bị Android của TK, *When* gửi push, *Then* `devices.push_token` của máy đó bị xoá và không thử lại.
- *Given* HN đã chặn TK, *When* TK thả cảm xúc bài của HN, *Then* HN không nhận `post_reaction`.

**UC-11-02**
- *Given* 4 thông báo chưa đọc hôm nay (2 Buổi & trận, 1 Quỹ, 1 CLB), *When* mở `/notifications`, *Then* tab hiện "Tất cả 4 · Buổi & trận 2 · Quỹ 1 · CLB 1" và thẻ tóm tắt "4 thông báo mới".
- *Given* đang ở tab Quỹ, *When* bấm "Đánh dấu đã đọc", *Then* chỉ thông báo `fund` có `read_at`, tab "Buổi & trận" vẫn còn 2.
- *Given* một thông báo, *When* vuốt xoá, *Then* `DELETE` trả 204 và thông báo không còn ở thiết bị khác sau khi tải lại.
- *Given* thông báo 91 ngày tuổi đã đọc, *When* job dọn chạy, *Then* bản ghi bị xoá.

**UC-11-03**
- *Given* Minh Hoàng và Lan Ngọc cùng nhận `join_request` của Lê Mai Trang, *When* Minh Hoàng bấm "Duyệt vào CLB", *Then* yêu cầu `approved`, thẻ của cả hai hiện "Đã duyệt", và khi Lan Ngọc bấm "Duyệt" thì nhận `ACTION_ALREADY_HANDLED` kèm tên Minh Hoàng.
- *Given* TK nhận `club_invitation` từ Khánh Linh, *When* bấm "Chấp nhận", *Then* TK là thành viên `active` của Smash Đêm Bình Thạnh và thẻ hiện "Đã vào Smash Đêm Bình Thạnh".
- *Given* Minh Hoàng bấm "Từ chối" rồi "Hoàn tác" trong 3 giây, *When* hết 5 giây, *Then* không có API reject nào được gọi và yêu cầu vẫn `pending`.
- *Given* `expense_approval_request` cho #EXP-1043, *When* bấm thẻ, *Then* app mở `/clubs/:id/fund/approvals` và không có nút duyệt trên thẻ hay trên khay.
- *Given* người dùng đã bị thu hồi `members.approve`, *When* bấm "Duyệt" trên thông báo cũ, *Then* trả `PERMISSION_DENIED` và nút bị gỡ.

**UC-11-04 (P1)**
- *Given* `q="tan phong"`, *When* tìm, *Then* "Sân Cầu Lông Tân Phong" đứng đầu nhóm Sân và "Giao lưu thường kỳ Thứ 5" có trong nhóm Kèo.
- *Given* `q="Q7SMSH"`, *When* tìm, *Then* kết quả đầu là mã mời CLB Smashers Q7, chạm vào mở `/c/Q7SMSH`.
- *Given* HN đặt `searchable=false`, *When* Phúc An tìm "Hải Nam", *Then* không có HN trong nhóm Người chơi.
- *Given* CLB chế độ `invite_only`, *When* người ngoài tìm đúng tên, *Then* không có trong kết quả.
- *Given* `q="0912345386"`, *When* tìm, *Then* không trả người chơi nào theo SĐT.

**UC-11-05 (P1)**
- *Given* lịch sử có 6 mục, *When* tìm mục mới "Kỳ Hòa" và bấm Enter, *Then* "Kỳ Hòa" đứng đầu và mục cũ nhất bị bỏ.
- *Given* lịch sử có "Hải Nam", *When* tìm "hải nam", *Then* chỉ còn một mục, được đưa lên đầu.
- *Given* đăng xuất, *When* người khác đăng nhập trên cùng máy, *Then* lịch sử trống.

## 11. Câu hỏi mở
1. **Tab lọc:** prototype có 4 tab trong khi `notifications.category` có 6 giá trị. Đặc tả gộp `social` vào tab CLB, còn `system` chỉ hiện ở Tất cả (BR-11-19). PO xác nhận?
2. **Header "Hộp thư · CLB Smashers Q7"** trên `notifications.html` ngụ ý hộp thư theo CLB, nhưng thông báo thuộc người dùng và trải trên nhiều CLB. Đề xuất bỏ tên CLB hoặc thêm bộ lọc CLB (cần cột `club_id`, §6.4).
3. **Giờ yên lặng:** mặc định 22:00–06:00 có hợp với buổi sáng 05:30 không? Có cần UI chỉnh trong `settings.html` không (hiện chưa có)?
4. **`session_last_slot` gửi cho ai:** mọi thành viên chưa đăng ký, hay chỉ người có `time_slots` khớp (đề xuất)? Ví dụ CANON gửi cho TK dù TK đã có slot #4. Có phải đây là thông báo cho người tổ chức không?
5. **Kênh phụ Zalo ZNS / email** cho thông báo tài chính (màn `debt-grace` nhắc "thông báo Zalo"): làm ở P1 hay P2? Cần template được duyệt và sự đồng ý của người nhận.
6. **Lịch sử tìm kiếm** chỉ lưu trên máy (đề xuất) hay đồng bộ qua server?
7. **Thứ tự nhóm kết quả** cố định (Sân → Kèo → Người chơi → CLB) theo prototype, hay sắp theo điểm cao nhất của nhóm?
8. **Thông báo từ người bị chặn trong ngữ cảnh CLB** (ví dụ `session_created` do người bị chặn tạo): đặc tả vẫn gửi vì là việc của CLB (BR-11-10). PO xác nhận?
9. **Phân quyền:** USE-CASES và ERD dùng `members.approve`, `members.invite`, còn `docs/design/screens/05-member-role-audit.md` dùng `member.join.approve`, `member.invite`. F04 cần chốt một bộ tên.
