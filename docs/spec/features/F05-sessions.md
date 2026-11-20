# F05 · Buổi giao lưu

> **Ưu tiên:** P0 (MVP). **Liên kết:** [README](../README.md) · [USE-CASES §F05](../USE-CASES.md#f05--buổi-giao-lưu) · [ERD §6 Buổi giao lưu](../ERD.md#6-buổi-giao-lưu) · [ERD §12 Số liệu dẫn xuất](../ERD.md#12-số-liệu-dẫn-xuất-không-lưu-hoặc-chỉ-lưu-cache)
> Liên quan: [F06 Trận & xếp hạng](F06-matches-ranking.md) · [F07 Sân & đặt sân](F07-venues-booking.md) · F08 Quỹ · F10 Mời & QR · F11 Thông báo.
> Dữ liệu ví dụ lấy từ [CANON](../../design/CANON.md): buổi **Giao lưu thường kỳ Thứ 5**, hôm nay Thứ Năm 19/11/2026, 19:30 – 21:30, Sân Tân Phong sân 3 & 4.

---

## 1. Mục tiêu & phạm vi
**Mục tiêu:** thay nhóm Zalo và file Excel trong việc lên lịch, giữ slot, điểm danh và chia tiền một buổi chơi. Mọi con số tiền phải khớp sổ quỹ (F08).

**Trong phạm vi:**
- Lịch buổi theo tuần, tháng và danh sách; có bộ lọc.
- Tạo buổi một lần hoặc lặp lại (`session_series.rrule`), sửa và huỷ buổi (một buổi hoặc cả chuỗi).
- Đăng ký slot, hàng chờ FIFO tối đa 4 người, tự đôn lên khi có người huỷ.
- Huỷ đăng ký: miễn phí nếu huỷ trước 4 giờ.
- Check-in bằng QR, bằng vị trí, hoặc do Ban chuyên môn điểm danh hộ.
- Nhập chi phí, chia tiền theo người đã check-in, tất toán ra `charges`.
- Tạm giữ quỹ (`fund_holds`) cho chi phí dự kiến của buổi.
- Nhắc lịch.

**Ngoài phạm vi:**
- Ghép cặp và ghi điểm: thuộc F06.
- Đặt sân và giữ sân cố định: thuộc F07.
- Tạo mã QR mời: thuộc F10. F05 chỉ định nghĩa việc mã mời dẫn tới UC-05-05 và UC-05-06.
- Thu tiền thật: app **không giữ tiền hộ**. F05 chỉ tạo khoản phải thu; việc nạp tiền và đối soát thuộc F08.
- Kèo tự do (`sessions.club_id IS NULL`) chỉ được hỗ trợ ở mức hiển thị và đăng ký. Kèo tự do không có quỹ nên không tạo `fund_holds` và `charges` (BR-05-27).

## 2. Actor & quyền
Quyền tính theo CLB của buổi. Khoá quyền (permission key) dùng chung với F04. Các khoá mới đánh dấu *(mới)* cần F04 bổ sung vào ma trận.

| Actor | Permission key | Ghi chú |
|---|---|---|
| Thành viên | `session.view` *(mới)*, `session.register` | Thành viên `standing = 'restricted'` mất `session.register` (BR-05-12) |
| Khách vãng lai | `session.register` qua mã mời (F10) | Phải nằm trong khoảng Elo của buổi; có thể phải chờ duyệt |
| Ban chuyên môn | `session.create`, `session.update`, `session.cancel`, `session.roster.manage`, `session.checkin.manage`, `session.cost.edit` *(mới)* | Người tạo buổi có `session.update` và `session.cancel` trên buổi của mình |
| Thủ quỹ | `session.cost.edit`, `session.settle` *(mới)* | Tất toán là bước duyệt chi phí buổi (BR-05-24) |
| Chủ nhiệm | Toàn bộ các khoá trên | Kế thừa mọi quyền |
| Hệ thống | — | Sinh buổi lặp, đóng đăng ký, đôn hàng chờ, đánh `no_show`, nhắc lịch, tự tất toán |

## 3. Use case chi tiết

### UC-05-01 · Xem lịch buổi (tuần / tháng / danh sách, lọc) — P0
- **Mô tả:** xem các buổi của CLB mình và kèo mở. Có 3 chế độ xem: Theo tuần, Theo tháng, Danh sách.
- **Actor:** Thành viên. **Tiền điều kiện:** đã đăng nhập. **Kích hoạt:** bấm tab "Lịch đấu".
- **Luồng chính:**
  1. App gọi `GET /api/v1/me/sessions?from=2026-11-16&to=2026-11-22`, mặc định tuần hiện tại (16 – 22/11/2026).
  2. Server trả về các buổi thuộc CLB mà user là thành viên `active`, cộng các buổi `audience <> 'club_members'` hợp Elo của user. Mỗi buổi có `registered_count`, `waitlist_count`, `my_registration`, `est_fee_per_head`.
  3. Dải tuần hiển thị chấm màu cho mỗi ngày: "Bạn đã giữ chỗ", "CLB của bạn", "Kèo mở · CLB khác", "Đã qua".
  4. User chọn bộ lọc: `Tất cả`, `CLB Smashers Q7`, `Đã giữ chỗ`, `Còn slot`.
  5. User chạm một thẻ buổi để mở UC-05-04.
- **Thay thế / ngoại lệ:**
  - A1. Chế độ tháng: chạm một ngày để chuyển sang tuần chứa ngày đó.
  - A2. Offline: hiển thị lịch từ cache (NFR-03) kèm nhãn "Cập nhật lúc …". Ẩn các nút ghi dữ liệu.
  - E1. `from`/`to` cách nhau quá 62 ngày → `400 RANGE_TOO_LARGE`.
- **Hậu điều kiện:** không thay đổi dữ liệu.
- **Quy tắc:** BR-05-01, BR-05-02.
- **Màn hình:** `pages/sessions/calendar.html` (`/sessions`).
- **API:** `GET /me/sessions`, `GET /clubs/{id}/sessions`.

### UC-05-02 · Tạo buổi (một lần / lặp lại) — P0
- **Mô tả:** Ban chuyên môn hoặc Chủ nhiệm tạo buổi. Form có 6 phần: đơn vị tổ chức, thông tin, thời gian và địa điểm, người chơi, dự toán chi phí, quy định.
- **Actor:** Ban chuyên môn, Chủ nhiệm. **Tiền điều kiện:** có `session.create` tại CLB đã chọn. **Kích hoạt:** nút "Tạo buổi" ở Lịch, hoặc "Tạo buổi tại khung giờ này" từ F07 (UC-07-04).
- **Luồng chính:**
  1. Chọn đơn vị tổ chức (CLB có quyền). App hiển thị **Quỹ khả dụng** = 2.780.000 ₫.
  2. Nhập tên (≤ 60 ký tự), hạng khuyến nghị và công tắc "Tính Elo cho các trận".
  3. Chọn ngày, khung giờ, sân (venue) và các sân con (court). Nếu bật "Lặp lại hằng tuần", app sinh `rrule`, ví dụ `FREQ=WEEKLY;BYDAY=TH`.
  4. Nhập số slot (mặc định 8; tối thiểu 2 × số sân; tối đa 24), bật hàng chờ (`waitlist_max` = 4), chọn mốc huỷ miễn phí (2/4/12/24 giờ, mặc định 4).
  5. Nhập dự toán chi phí (`session_expenses`). App tự tính tiền sân từ giá của F07: sân 2 × 2 giờ × 120.000 = 480.000, cầu 150.000, nước 40.000, **tổng 670.000**. Nhập quỹ bù `fund_subsidy` = 150.000.
  6. App hiển thị phí dự kiến mỗi người = ⌈(670.000 − 150.000) / 8 / 1.000⌉ × 1.000 = **65.000 ₫**. Nếu không có quỹ bù thì là 83.750 ₫.
  7. Bấm "Tạo buổi giao lưu". App gửi `POST /clubs/{id}/sessions` kèm `Idempotency-Key`.
  8. Trong một transaction, server làm các việc sau:
     - Tạo `sessions` với `status = 'open'` và `registration_closes_at = start_at − 1h` (mặc định).
     - Tạo `session_courts`. Nếu sân là đối tác thì gắn `booking_id` (F07).
     - Tạo `session_expenses`.
     - Tạo `fund_holds` với `amount = Σ session_expenses = 670.000` và `status = 'active'` (BR-05-20).
     - Tạo mã mời buổi (F10), ví dụ `8QXK2M`.
  9. Hệ thống gửi thông báo tới 24 thành viên CLB và điều hướng tới `session-detail`.
- **Thay thế / ngoại lệ:**
  - A1. "Lưu nháp": tạo `status = 'draft'`. Bản nháp không gửi thông báo và **không tạo hold**.
  - A2. Lặp lại: tạo `session_series` với `rrule` và `template`, rồi sinh sẵn các buổi trong 4 tuần tới (BR-05-04). Mỗi buổi con có `fund_holds` riêng **chỉ khi buổi đó được mở đăng ký**.
  - A3. Người tạo đổi CLB: dữ liệu quỹ khả dụng đổi theo, ví dụ Hội Cầu Lông IT SG có 1.200.000 ₫.
  - E1. Khả dụng < Σ chi phí → `409 FUND_INSUFFICIENT`, `details: { available: 2780000, required: … }`. User có thể giảm quỹ bù hoặc lưu nháp.
  - E2. Sân con đã có người đặt trong khung giờ → `409 COURT_UNAVAILABLE` (F07, I-03).
  - E3. `end_at ≤ start_at`, hoặc buổi dài quá 6 giờ → `422 INVALID_TIME_RANGE`.
  - E4. `rrule` không hợp lệ hoặc dùng `FREQ` khác `WEEKLY` → `422 RRULE_INVALID`.
  - E5. Thiếu quyền → `403 PERMISSION_DENIED`.
- **Hậu điều kiện:** buổi `open`; tạm giữ tăng 670.000; khả dụng giảm tương ứng.
- **Quy tắc:** BR-05-03 … BR-05-06, BR-05-20, BR-05-21.
- **Màn hình:** `pages/sessions/session-create.html` (`/sessions/new`).
- **API:** `POST /clubs/{id}/sessions`.

### UC-05-03 · Sửa / huỷ buổi — P0
- **Actor:** Người tạo, Ban chuyên môn. **Tiền điều kiện:** buổi chưa `ongoing`. Với huỷ, buổi chưa `finished`.
- **Luồng chính (sửa):**
  1. Mở menu ⋮ → "Sửa buổi". Với buổi thuộc chuỗi, chọn phạm vi: `this`, hoặc `this_and_following`.
  2. `PATCH /sessions/{id}?scope=…`. Server kiểm tra các ràng buộc (E1, E2).
  3. Nếu đổi giờ hoặc sân, gửi thông báo cho mọi người đã đăng ký. Người đã đăng ký được **huỷ miễn phí trong 24 giờ** sau thông báo, bất kể mốc 4 giờ (BR-05-15).
  4. Nếu đổi chi phí, cập nhật `fund_holds` (BR-05-21).
- **Luồng chính (huỷ):**
  1. "Huỷ buổi" → nhập `cancel_reason` (bắt buộc) → xác nhận.
  2. Server làm các việc sau:
     - Đặt `status = 'cancelled'`.
     - Đặt mọi registration chưa huỷ thành `cancelled`, với `cancel_fee_waived = true`.
     - Đặt `fund_holds.status = 'released'`.
     - Huỷ `bookings` liên quan (F07).
     - Thu hồi mã mời.
  3. Gửi push "Buổi … đã huỷ: <lý do>".
- **Thay thế / ngoại lệ:**
  - A1. `scope = this_and_following`: cập nhật `session_series.template`. Các buổi tương lai chưa có người đăng ký thì sinh lại; buổi đã có người đăng ký thì cập nhật từng buổi.
  - E1. Giảm `capacity` xuống dưới số người đã giữ slot → `409 CAPACITY_BELOW_REGISTERED`.
  - E2. Sửa hoặc huỷ khi buổi đã `ongoing`/`finished`/`settled` → `409 SESSION_LOCKED`.
- **Hậu điều kiện:** buổi bị huỷ không phát sinh `charges`; tạm giữ giảm 670.000.
- **Quy tắc:** BR-05-04, BR-05-15, BR-05-21, BR-05-22.
- **Màn hình:** `pages/sessions/session-detail.html`. **API:** `PATCH /sessions/{id}`, `POST /sessions/{id}/cancel`.

### UC-05-04 · Xem chi tiết buổi — P0
- **Actor:** Thành viên; Khách (qua mã mời). **Kích hoạt:** chạm thẻ buổi, mở link `/s/8QXK2M`, hoặc mở từ thông báo.
- **Luồng chính:**
  1. `GET /sessions/{id}` trả về:
     - Thông tin buổi và sân (`venues`).
     - Lưới slot: 7/8, trong đó 1 người đã check-in (MH).
     - Tab "Đã đăng ký 7/8", tab "Hàng chờ 0".
     - Bảng "Minh bạch chi phí": 480.000 + 150.000 + 40.000 = 670.000; quỹ bù −150.000; mỗi người 520.000 / 8 = 65.000 ₫.
     - Mốc huỷ miễn phí: **trước 15:30 hôm nay** (19:30 − 4 giờ).
  2. Dock dưới hiển thị trạng thái của user ("Đã giữ slot #4") cùng các nút "Huỷ vé" và "Check-in".
  3. Ban chuyên môn thấy thêm các lối tắt: "Ghép cặp & tạo trận" (F06), "Mời bằng QR" (F10), điểm danh hộ, nhập chi phí, tất toán.
- **Thay thế / ngoại lệ:**
  - A1. Khách chưa vào CLB chỉ thấy bản rút gọn: avatar viết tắt, Elo và hạng, **không thấy SĐT**.
  - A2. Kết nối realtime `session:{id}` để cập nhật slot (§7.2).
  - E1. Buổi `audience = 'club_members'` và user không phải thành viên, đồng thời không có mã mời hợp lệ → `403 SESSION_MEMBERS_ONLY`.
  - E2. Buổi không tồn tại hoặc là `draft` của người khác → `404 SESSION_NOT_FOUND`.
- **Quy tắc:** BR-05-02, BR-05-14. **Màn hình:** `pages/sessions/session-detail.html` (`/sessions/:id`), `pages/sessions/session-join.html` (`/s/:code`). **API:** `GET /sessions/{id}`, `GET /sessions/{id}/registrations`.

### UC-05-05 · Đăng ký slot — P0
- **Actor:** Thành viên; Khách vãng lai. **Tiền điều kiện:** buổi `open`, `now < registration_closes_at`, user có `session.register`. **Kích hoạt:** "Đăng ký" ở chi tiết buổi, hoặc "Giữ slot" ở trang đích mã mời.
- **Luồng chính:**
  1. App gửi `POST /sessions/{id}/registrations` kèm `Idempotency-Key` (và `invite_code` nếu vào qua QR).
  2. Server mở transaction và `SELECT … FROM sessions WHERE id = … FOR UPDATE` (I-04).
  3. Server kiểm tra điều kiện theo thứ tự trong BR-05-10: trạng thái, hạn đăng ký, đối tượng, Elo, nợ, trùng đăng ký.
  4. Nếu còn slot: cấp `slot_no` nhỏ nhất còn trống, `status = 'registered'`, `source = 'manual' | 'invite' | 'search'`.
  5. Nếu số slot đã đăng ký bằng `capacity`, server đặt `sessions.status = 'full'` (BR-05-07).
  6. Commit. Server phát sự kiện `session.slot_changed` qua WebSocket, kèm `invite_redemptions.result = 'registered'` nếu đến từ mã mời.
  7. App hiển thị "Đã giữ slot #8 · Giao lưu thường kỳ Thứ 5". **Không trừ tiền khi giữ slot** (BR-05-13).
- **Thay thế / ngoại lệ:**
  - A1. Hết slot và `allow_waitlist = true` → chuyển sang UC-05-06.
  - A2. Khách khi `guests_need_approval = true`: tạo `status = 'pending_approval'`, chưa cấp slot. Chủ nhiệm hoặc Ban chuyên môn duyệt:
    - Còn slot thì → `registered`.
    - Hết slot thì → `waitlisted`.
    - Từ chối thì → `cancelled`.
  - A3. Buổi lặp: trang đích cho chọn "Tối nay 19/11 · còn 1/8" hoặc "Buổi sau Thứ 7 22/11 · còn 5/8" (`invites.occurrence_date`).
  - E1. Hết slot và hàng chờ tắt → `409 SESSION_FULL`.
  - E2. Quá `registration_closes_at` (18:30) → `409 REGISTRATION_CLOSED`.
  - E3. Khách có Elo ngoài khoảng 1.250 – 1.650, ví dụ 1.180 (thấp hơn 70 điểm) → `403 ELO_OUT_OF_RANGE`, `details: { rating: 1180, min: 1250, max: 1650 }`.
  - E4. Thành viên bị hạn chế vì nợ, ví dụ Lê Quốc Anh nợ 350.000 > `restrict_debt_over` 300.000 → `403 MEMBER_RESTRICTED`. App hiện nút "Thanh toán 350.000 ₫" và "Xin gia hạn" (F08).
  - E5. Đã có đăng ký chưa huỷ → `409 ALREADY_REGISTERED` (I-04 `UNIQUE (session_id, user_id) WHERE status <> 'cancelled'`).
  - E6. `audience = 'club_members'` và người đăng ký là khách → `403 SESSION_MEMBERS_ONLY`.
  - E7. Mã mời hết hạn hoặc bị thu hồi → `410 INVITE_EXPIRED` (F10).
  - E8. Buổi `draft`, `closed`, `cancelled`… → `409 SESSION_NOT_OPEN`.
- **Hậu điều kiện:** có `session_registrations` với `slot_no` duy nhất trong buổi.
- **Quy tắc:** BR-05-07 … BR-05-14. **Màn hình:** `session-detail`, `session-join`. **API:** `POST /sessions/{id}/registrations`, `POST /invites/{code}/accept` (F10 gọi vào cùng service).

### UC-05-06 · Vào hàng chờ / tự đôn khi có người huỷ — P0
- **Actor:** Thành viên (vào hàng chờ); Hệ thống (đôn lên).
- **Luồng chính (vào hàng chờ):**
  1. Buổi đủ 8/8 → CTA "Vào hàng chờ (vị trí #1)".
  2. Server xử lý trong cùng transaction khoá `sessions`:
     - Kiểm tra `COUNT(waitlisted) < waitlist_max` (4).
     - Tạo `status = 'waitlisted'`, `waitlist_pos = max + 1`.
  3. Toast "Đã vào hàng chờ vị trí #1 · sẽ báo khi có slot". Người trong hàng chờ có thể rời bất cứ lúc nào, không mất phí.
- **Luồng chính (tự đôn):**
  1. Một slot được giải phóng (UC-05-07, UC-05-12, hoặc từ chối khách). Cùng transaction đó, server lấy người có `waitlist_pos` nhỏ nhất **đủ điều kiện** (BR-05-10, kiểm tra lại nợ và Elo).
  2. Server làm các việc sau:
     - Đặt `status = 'registered'` và cấp `slot_no` vừa trống.
     - Đặt `waitlist_pos = NULL`.
     - Dồn vị trí những người còn lại: #2 → #1, …
  3. Nếu buổi hết hàng chờ và còn slot, đặt `status = 'open'`.
  4. Gửi push "Bạn đã có slot #4 · Giao lưu thường kỳ Thứ 5 tối nay 19:30" và phát `session.slot_changed`.
- **Thay thế / ngoại lệ:**
  - A1. Người đầu hàng chờ không còn đủ điều kiện (ví dụ vừa bị `restricted`): server bỏ qua người đó, đặt `cancelled` và thông báo lý do, rồi xét người kế tiếp.
  - A2. Được đôn lên khi còn chưa tới 4 giờ trước giờ chơi: người đó được **huỷ miễn phí trong 30 phút** kể từ lúc được đôn (BR-05-17).
  - A3. Từ `start_at − 30 phút` hệ thống ngừng tự đôn. Slot trống sau mốc này chỉ được lấp bằng UC-05-12.
  - E1. Hàng chờ đã đủ 4/4 → `409 WAITLIST_FULL`.
  - E2. Buổi tắt hàng chờ → `409 SESSION_FULL`.
- **Quy tắc:** BR-05-08, BR-05-09, BR-05-16, BR-05-17. **Màn hình:** `session-join` (state `full`), `session-detail` (tab Hàng chờ), `calendar`. **API:** `POST /sessions/{id}/registrations` (server tự xếp vào hàng chờ), `DELETE /sessions/{id}/registrations/me`.

### UC-05-07 · Huỷ đăng ký — P0
- **Actor:** Thành viên. **Tiền điều kiện:** có registration `registered`, `waitlisted` hoặc `pending_approval`; `now < start_at`.
- **Luồng chính:**
  1. Bấm "Huỷ vé". Sheet hiển thị "Hủy giữ slot #4?" kèm thông tin phí:
     - Trước mốc 15:30: "không mất phí".
     - Sau mốc: "có thể bị tính phí 65.000 ₫ nếu không có người thế chỗ".
  2. `DELETE /sessions/{id}/registrations/me`. Server khoá `sessions` và đặt các trường:
     - `status = 'cancelled'`, `cancelled_at = now()`.
     - `cancel_fee_waived = (now ≤ start_at − cancel_free_hours)`.
  3. Nếu slot được giải phóng thì chạy phần "tự đôn" của UC-05-06 trong cùng transaction.
  4. Nếu huỷ muộn nhưng có người hàng chờ thế chỗ thì `cancel_fee_waived = true` (BR-05-16).
- **Thay thế / ngoại lệ:**
  - A1. Huỷ khi đang ở hàng chờ hoặc chờ duyệt: luôn miễn phí và chỉ dồn lại `waitlist_pos`.
  - E1. `now ≥ start_at` → `409 CANCEL_TOO_LATE`. Lúc này chỉ Ban chuyên môn mới xử lý được (UC-05-12).
  - E2. Không có đăng ký → `404 NOT_REGISTERED`.
- **Hậu điều kiện:** huỷ muộn mà không có người thế chỗ thì khi tất toán sẽ sinh khoản phạt (BR-05-18).
- **Quy tắc:** BR-05-15 … BR-05-18. **Màn hình:** `session-detail`, `session-join` (`?state=registered`), `calendar` (menu thẻ). **API:** `DELETE /sessions/{id}/registrations/me`.

### UC-05-08 · Check-in tại sân (QR hoặc vị trí) — P0
- **Actor:** Thành viên (có slot). **Tiền điều kiện:** registration `registered`; `start_at − 60′ ≤ now ≤ end_at`.
- **Luồng chính (vị trí):**
  1. Bấm "Check-in". App xin quyền vị trí và lấy toạ độ một lần.
  2. `POST /sessions/{id}/check-in { method: "geo", lat, lng, accuracy_m }`.
  3. Server kiểm tra `ST_DWithin(venues.location, ST_MakePoint(lng,lat)::geography, 200)` và `accuracy_m ≤ 100`.
  4. Server đặt `status = 'checked_in'`, `checked_in_at`, `check_in_method = 'geo'`. **Không lưu toạ độ** (NFR-06).
  5. Toast "Check-in thành công · cách sân 18 m". Phát `session.checkin`.
- **Luồng chính (QR):** Ban chuyên môn mở "QR check-in" trên máy mình. Mã chứa `token = HMAC(session_id, floor(now/30s))` và đổi sau mỗi 30 giây. Người chơi quét mã → `POST … { method: "qr", token }`. Server chấp nhận token của khung hiện tại và khung liền trước.
- **Thay thế / ngoại lệ:**
  - A1. Điểm danh hộ: Ban chuyên môn chạm người trong danh sách → `POST /sessions/{id}/registrations/{rid}/check-in`, `method = 'manual'`, có ghi audit.
  - A2. Khách vãng lai không có app vẫn được điểm danh hộ.
  - E1. Quá sớm (trước 18:30) → `409 CHECKIN_TOO_EARLY`. Sau `end_at` → `409 CHECKIN_CLOSED`.
  - E2. Ngoài bán kính 200 m → `422 CHECKIN_OUT_OF_RANGE`, `details: { distance_m: 1240 }`. App gợi ý dùng QR.
  - E3. Token QR sai hoặc hết hạn → `422 CHECKIN_QR_INVALID`.
  - E4. Chưa cấp quyền vị trí → app chuyển sang QR (xử lý ở client).
  - E5. Đã check-in rồi → `200` idempotent, toast "Bạn đã check-in lúc 19:12 rồi".
- **Hậu điều kiện:** người này đủ điều kiện để ghép cặp (F06) và **được tính phí** (BR-05-19).
- **Quy tắc:** BR-05-19, BR-05-25. **Màn hình:** `session-detail` (dock "Check-in"). **API:** `POST /sessions/{id}/check-in`, `GET /sessions/{id}/check-in-qr`.

### UC-05-09 · Nhập chi phí buổi và chia tiền — P0
- **Actor:** Ban chuyên môn, Thủ quỹ (`session.cost.edit`). **Tiền điều kiện:** buổi chưa `settled`.
- **Luồng chính:**
  1. Mở "Minh bạch chi phí" → "Sửa chi phí". Thêm, sửa hoặc xoá dòng `session_expenses` (`category ∈ court|shuttle|water|other`, `label`, `amount > 0`).
  2. Nhập hoặc đổi `fund_subsidy` (0 ≤ subsidy ≤ Σ chi phí). Chọn `cost_split` (mặc định `equal_checked_in`).
  3. `PUT /sessions/{id}/expenses` (thay cả danh sách, có `version` để chống ghi đè).
  4. Server tính lại hold (BR-05-21) và trả `preview`:
     - `total`, `subsidy`, `net`.
     - `chargeable_count`: số người đã check-in; trước buổi thì dùng `capacity` để ước tính.
     - `per_head`, `remainder_to_fund`.
- **Ví dụ số (CANON):**

| Tình huống | Σ chi phí | Quỹ bù | Cần chia | Số người tính phí | Thương | Làm tròn lên 1.000 | Thu thực tế | Dư vào quỹ | Quỹ gánh thực |
|---|---|---|---|---|---|---|---|---|---|
| Dự toán (8 slot) | 670.000 | 150.000 | 520.000 | 8 | 65.000 | **65.000** | 520.000 | 0 | 150.000 |
| 8 người check-in | 670.000 | 150.000 | 520.000 | 8 | 65.000 | **65.000** | 520.000 | 0 | 150.000 |
| **7 người check-in** | 670.000 | 150.000 | 520.000 | 7 | 74.285,71 | **75.000** | 525.000 | **5.000** | 145.000 |
| 6 người check-in | 670.000 | 150.000 | 520.000 | 6 | 86.666,67 | **87.000** | 522.000 | 2.000 | 148.000 |
| Không quỹ bù, 8 người | 670.000 | 0 | 670.000 | 8 | 83.750 | **84.000** | 672.000 | 2.000 | −2.000 |

  Hiện CANON mới có **7/8 người đăng ký**. Nếu cả 7 người check-in và không ai vào slot 8, mỗi người trả **75.000 ₫**, không phải 65.000 ₫. App phải ghi rõ con số 65.000 ₫ là **ước tính theo 8 slot** (BR-05-23).
- **Thay thế / ngoại lệ:**
  - A1. `cost_split = 'fixed'`: mỗi người trả `fixed_fee`, không làm tròn. Phần chênh với chi phí thực do quỹ chịu hoặc nhận.
  - A2. `cost_split = 'equal_registered'`: số người tính phí là số đăng ký cuối cùng (`checked_in` + `no_show`).
  - A3. Quỹ bù lớn hơn hoặc bằng tổng chi phí → `per_head = 0`, không sinh `charges`.
  - E1. `fund_subsidy > Σ chi phí`, hoặc số tiền âm → `422 INVALID_AMOUNT`.
  - E2. Tăng chi phí làm hold vượt khả dụng → `409 FUND_INSUFFICIENT`.
  - E3. Ghi đè phiên bản cũ → `409 VERSION_CONFLICT`.
- **Quy tắc:** BR-05-20 … BR-05-24. **Màn hình:** `session-create` (phần 5), `session-detail` (thẻ chi phí). **API:** `PUT /sessions/{id}/expenses`, `GET /sessions/{id}/settlement/preview`.

### UC-05-10 · Tất toán buổi (tạo khoản phải thu theo người đã check-in) — P0
- **Actor:** Thủ quỹ (`session.settle`); Hệ thống (tự tất toán). **Tiền điều kiện:** buổi `finished`, chưa `settled`, có ít nhất 1 dòng chi phí.
- **Luồng chính:**
  1. Thủ quỹ mở "Tất toán" → xem preview (UC-05-09). Ví dụ 7 người check-in, mỗi người 75.000 ₫.
  2. Xác nhận. Nếu Σ chi phí ≥ `dual_approval_threshold` (2.000.000), cần thêm Chủ nhiệm duyệt và step-up (BR-05-24).
  3. `POST /sessions/{id}/settle` kèm `Idempotency-Key`. Trong một transaction, server làm các việc sau:
     1. Ghi `journal_entries` với `kind = 'expense_payout'`, `ref_type = 'session'`, số tiền 670.000:
        - Nợ `expense` (theo `category`).
        - Có `bank`.
     2. Với mỗi người `checked_in`:
        - Tạo `charges` với `kind = 'session_fee'`, `session_id`, `amount = 75.000`, `period = '2026-11'`, `due_date = settle_date + 3 ngày`.
        - Ghi `journal_entries` với `kind = 'session_charge'`: Nợ `member_receivable` (user) 75.000, Có `income_session` 75.000.
     3. Bù trừ tự động: nếu tài khoản `member_credit` của người đó có số dư thì trừ vào khoản phải thu. Charge chuyển `paid` hoặc `partially_paid`.
     4. Với người `no_show`, hoặc huỷ muộn mà `cancel_fee_waived = false`: tạo charge phạt (BR-05-18).
     5. Đặt `fund_holds.status = 'consumed'` và `sessions.status = 'settled'`.
  4. Gửi push từng người: "Phí buổi 19/11: 75.000 ₫ · đã trừ số dư" hoặc "… · Thanh toán VietQR".
- **Thay thế / ngoại lệ:**
  - A1. **Tự tất toán:** job chạy lúc `end_at + 12h`. Job chỉ chạy khi chi phí đã được xác nhận (`expenses_confirmed_at`, xem đề xuất ERD) và tổng chi phí dưới ngưỡng 2 cấp duyệt. Nếu không đủ điều kiện, job chỉ nhắc Thủ quỹ.
  - A2. Không ai check-in: chỉ ghi `expense_payout`, không có `charges`. Toàn bộ chi phí do quỹ chịu, phải có xác nhận của Chủ nhiệm.
  - E1. Gọi lần hai → `409 SESSION_ALREADY_SETTLED` (idempotent theo key thì trả lại kết quả cũ).
  - E2. Buổi chưa `finished` → `409 SESSION_NOT_FINISHED`.
  - E3. Người tạo chi phí tự tất toán khi `creator_cannot_approve = true` → `403 SELF_APPROVAL_FORBIDDEN`.
- **Hậu điều kiện:** mọi bút toán cân bằng (I-05). Nợ của mỗi người tăng theo charge còn mở. `standing` được tính lại (ERD §12).
- **Quy tắc:** BR-05-18 … BR-05-26. **Màn hình:** `session-detail` (Thủ quỹ). **API:** `POST /sessions/{id}/settle`.

### UC-05-11 · Nhắc lịch trước giờ đấu — P0
- **Actor:** Hệ thống. **Kích hoạt:** job chạy mỗi phút, chọn các buổi `open|full|closed` có `start_at − remind_before_min` rơi vào phút hiện tại.
- **Luồng chính:**
  1. Lấy `user_settings.notify.remind_before_min` của từng người đã đăng ký. Mặc định là 120 phút, tức lúc 17:30 cho buổi 19:30.
  2. Tạo `notifications` với `category = 'session'`, `type = 'session_reminder'`, `data` chứa deep link `/sessions/:id` cùng hành động "Check-in" và "Huỷ vé".
  3. Gửi push (F11). Mỗi cặp (user, buổi) chỉ được nhắc một lần nhờ khoá idempotent `reminder:{session_id}:{user_id}`.
- **Thay thế:**
  - A1. Nhắc mốc huỷ miễn phí lúc 15:00: "Còn 30 phút để huỷ miễn phí". Tắt được trong cài đặt.
  - A2. Nhắc Ban chuyên môn khi còn slot lúc `start_at − 3h`: "Tối nay 19:30, còn 1 slot" (thông báo #1 của CANON).
  - A3. User tắt nhóm thông báo `session` thì không gửi push, nhưng vẫn ghi vào trung tâm thông báo.
- **Quy tắc:** BR-05-28. **Màn hình:** thông báo hệ điều hành, `system/notifications`.

### UC-05-12 · Thêm / bớt thành viên vào buổi bằng tay — P0
- **Actor:** Ban chuyên môn (`session.roster.manage`). **Tiền điều kiện:** buổi chưa `settled`.
- **Luồng chính:**
  1. Ở danh sách, bấm "Thêm người" → tìm thành viên CLB hoặc nhập tên khách (khách không cần tài khoản).
  2. `POST /sessions/{id}/registrations { user_id | guest_name, source: "admin", override_reason? }`.
  3. Server dùng cùng khoá và cùng kiểm tra slot như UC-05-05, nhưng **được bỏ qua** hạn đăng ký và khoảng Elo. Việc bỏ qua chặn nợ phải kèm `override_reason` và ghi audit.
  4. Bớt người: `DELETE /sessions/{id}/registrations/{rid} { reason }`. Server đặt `cancelled` với `cancel_fee_waived = true` (do BCM chủ động), rồi chạy phần tự đôn.
- **Thay thế / ngoại lệ:**
  - A1. Thêm khi buổi đã `ongoing` (người đến muộn hoặc đến thế): cho phép, và có thể check-in ngay (`method = 'manual'`).
  - A2. Đánh dấu `no_show` hoặc khôi phục `checked_in` cho tới khi tất toán.
  - E1. Buổi đủ slot → `409 SESSION_FULL`. BCM cần tăng `capacity` trước (UC-05-03).
  - E2. Người đã có trong buổi → `409 ALREADY_REGISTERED`.
- **Quy tắc:** BR-05-07, BR-05-12, BR-05-29. **Màn hình:** `session-detail` (vai trò BCM). **API:** `POST/DELETE /sessions/{id}/registrations[/{rid}]`, `PATCH /sessions/{id}/registrations/{rid}`.

## 4. Quy tắc nghiệp vụ
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-05-01 | Lịch chỉ hiện buổi của CLB mà user là thành viên `active`, cộng kèo mở (`audience <> 'club_members'`) có khoảng Elo chứa Elo của user | Giảm nhiễu; cũng là cách lọc kèo mở của F07 |
| BR-05-02 | Giờ hiển thị theo Asia/Ho_Chi_Minh; lưu `timestamptz` | README §6 |
| BR-05-03 | Buổi phải có ít nhất 1 sân con; `capacity` nằm trong [2 × số sân, 24]; mặc định 8 = 4 người/sân | Prototype `session-create`: tối thiểu 2 người/sân |
| BR-05-04 | Buổi lặp chỉ hỗ trợ `FREQ=WEEKLY` (có `BYDAY`, `UNTIL` hoặc `COUNT`). Hệ thống sinh trước 4 tuần; job hằng ngày sinh thêm | Lịch CLB cố định theo thứ (T3, T5, T7, CN) |
| BR-05-05 | `registration_closes_at` mặc định là `start_at − 1h` (18:30 cho buổi 19:30), tối đa bằng `start_at` | Mã `8QXK2M` đóng lúc 18:30 (CANON) |
| BR-05-06 | `status` chuyển như sau. `open ⇄ full` do slot tự suy ra. `closed` khi tới `registration_closes_at`. `ongoing` khi tới `start_at`. `finished` khi tới `end_at`, hoặc BCM bấm "Kết thúc buổi" | ERD §10 `session_status` |
| BR-05-07 | Tổng `registered + checked_in` không được vượt `capacity`. Đăng ký phải nằm trong transaction có `SELECT … FOR UPDATE` trên `sessions`; `slot_no` là số nhỏ nhất còn trống | I-04, NFR-08 |
| BR-05-08 | Hàng chờ FIFO theo `waitlist_pos`; tối đa `waitlist_max` = 4. Sau khi một người rời hoặc được đôn, các vị trí được dồn lại liên tục từ 1 | README §5 |
| BR-05-09 | Đôn tự động, không cần người chờ xác nhận. Ngừng đôn từ `start_at − 30′` | Prototype: "tự được đôn lên, không cần thao tác" |
| BR-05-10 | Thứ tự kiểm tra khi đăng ký: (1) trạng thái buổi → (2) hạn đăng ký → (3) đối tượng → (4) khoảng Elo (chỉ áp cho khách) → (5) `standing` → (6) trùng đăng ký → (7) slot hoặc hàng chờ | Thông báo lỗi nhất quán, kiểm thử được |
| BR-05-11 | `elo_min` và `elo_max` chỉ chặn **khách** (không phải thành viên `active` của CLB). Elo lấy từ `player_ratings.rating` mùa hiện tại | CANON: "Khoảng Elo mở cho người ngoài" |
| BR-05-12 | Thành viên `standing = 'restricted'` không đăng ký được, trừ khi BCM thêm tay kèm lý do (ghi audit) | ERD §12; prototype state `debt` |
| BR-05-13 | Giữ slot không trừ tiền và không tạm giữ tiền cá nhân. Phí chỉ phát sinh khi tất toán | Prototype: "Chưa trừ tiền khi giữ slot"; app không giữ tiền hộ |
| BR-05-14 | Khách chưa vào CLB không thấy SĐT và họ tên đầy đủ của người khác, chỉ thấy tên hiển thị và Elo | NFR-06 |
| BR-05-15 | Huỷ miễn phí khi `cancelled_at ≤ start_at − cancel_free_hours` (mặc định 4 giờ, lấy theo `club_finance_policies.cancel_free_hours`). Khi buổi đổi giờ hoặc sân, người đã đăng ký được huỷ miễn phí trong 24 giờ | CANON: "Hủy trước 4 tiếng thì không bị tính phí" |
| BR-05-16 | Huỷ muộn nhưng slot được người hàng chờ hoặc người BCM thêm thế chỗ thì `cancel_fee_waived = true` | Công bằng: CLB không mất tiền |
| BR-05-17 | Người được đôn lên khi còn dưới 4 giờ trước giờ chơi được huỷ miễn phí trong 30 phút kể từ lúc được đôn | Tránh phạt người chưa kịp biết mình có slot |
| BR-05-18 | *(Đề xuất, cần chốt)* Huỷ muộn mà không có người thế chỗ, hoặc `no_show`, thì khi tất toán bị tính phí bằng `per_head`, ghi vào `income_session`. Khoản này **không** làm giảm phí của người check-in. Thủ quỹ có thể miễn (`cancel_fee_waived = true`) | `cancel_fee_waived` có trong ERD; chống giữ chỗ ảo |
| BR-05-19 | Chỉ người `checked_in` được tính phí (khi `cost_split = 'equal_checked_in'`) và được ghép cặp | ERD §12 |
| BR-05-20 | Mỗi buổi của CLB có nhiều nhất 1 `fund_holds` ở trạng thái `active`, với `amount = Σ session_expenses`. **Tạo** khi buổi chuyển sang `open` (không tạo ở `draft`). **Giải phóng** (`released`) khi huỷ buổi hoặc xoá hết chi phí. **Tiêu thụ** (`consumed`) khi tất toán | CANON: tạm giữ 670.000 = chi phí buổi tối nay; Khả dụng = Số dư − Tạm giữ |
| BR-05-21 | Khi đổi chi phí, hold cũ chuyển `released` và hold mới `active` với số tiền mới được tạo trong cùng transaction. Không UPDATE `amount` tại chỗ | Giữ lịch sử để đối soát |
| BR-05-22 | Tạo hoặc tăng hold chỉ được khi Khả dụng ≥ phần tăng thêm. Ví dụ 3.450.000 − 670.000 = 2.780.000 khả dụng | Không cam kết vượt quỹ |
| BR-05-23 | Phí/người = ⌈(Σ chi phí − `fund_subsidy`) / số người tính phí / 1.000⌉ × 1.000. Phần dư = phí × n − (Σ − bù), ghi vào quỹ (`income_session`). Trước buổi, số người tính phí ước tính bằng `capacity` và luôn gắn nhãn "dự kiến" | ERD §12 |
| BR-05-24 | Tất toán chính là bước duyệt chi phí buổi. Σ chi phí < 2.000.000 cần 1 người (Thủ quỹ). Từ 2.000.000 trở lên cần Thủ quỹ và Chủ nhiệm, có step-up. Người nhập chi phí không được tự tất toán | CANON quy tắc duyệt chi; I-08 |
| BR-05-25 | Check-in mở từ `start_at − 60′` tới `end_at`. Bán kính vị trí 200 m. Token QR đổi mỗi 30 giây. Không lưu toạ độ | NFR-06 |
| BR-05-26 | Lúc `end_at`, mọi `registered` chưa check-in chuyển `no_show`. BCM sửa được cho tới khi tất toán | Chốt danh sách tính phí |
| BR-05-27 | Kèo tự do (`club_id IS NULL`) không có `fund_holds` hay `charges`; `cost_split` phải là `fixed` và chỉ để hiển thị | Không có quỹ để ghi sổ |
| BR-05-28 | Nhắc lịch mặc định trước 120 phút; mỗi người chỉ nhận 1 lần cho mỗi buổi | Chống spam |
| BR-05-29 | Mọi thao tác của BCM lên danh sách (thêm, bớt, điểm danh hộ, đổi `no_show`) đều ghi `audit_logs` | Minh bạch tiền |

## 5. Trạng thái & luồng

### 5.1 Trạng thái buổi (`sessions.status`)
```mermaid
stateDiagram-v2
  [*] --> draft: Lưu nháp
  [*] --> open: Tạo và mở đăng ký
  draft --> open: Mở đăng ký, tạo fund_hold
  open --> full: Đủ capacity
  full --> open: Có người huỷ, hàng chờ trống
  open --> closed: Tới registration_closes_at
  full --> closed: Tới registration_closes_at
  closed --> ongoing: Tới start_at
  ongoing --> finished: Tới end_at hoặc BCM kết thúc
  finished --> settled: Tất toán, hold consumed
  draft --> cancelled: Huỷ
  open --> cancelled: Huỷ, hold released
  full --> cancelled: Huỷ, hold released
  closed --> cancelled: Huỷ, hold released
  settled --> [*]
  cancelled --> [*]
```

### 5.2 Trạng thái đăng ký (`session_registrations.status`)
```mermaid
stateDiagram-v2
  [*] --> registered: Còn slot
  [*] --> waitlisted: Hết slot, hàng chờ dưới 4
  [*] --> pending_approval: Khách, cần duyệt
  pending_approval --> registered: Duyệt, còn slot
  pending_approval --> waitlisted: Duyệt, hết slot
  pending_approval --> cancelled: Từ chối hoặc rút
  waitlisted --> registered: Tự đôn FIFO
  waitlisted --> cancelled: Rời hàng chờ
  registered --> checked_in: QR, vị trí hoặc điểm danh hộ
  registered --> cancelled: Huỷ trước start_at
  registered --> no_show: Tới end_at chưa check-in
  no_show --> checked_in: BCM sửa trước tất toán
  checked_in --> [*]
  no_show --> [*]
  cancelled --> [*]
```

### 5.3 Đăng ký đồng thời và tự đôn
```mermaid
sequenceDiagram
  autonumber
  actor GB as Gia Bảo
  actor TK as Tuấn Kiệt
  participant API
  participant DB as PostgreSQL
  participant WS as Realtime
  GB->>API: POST registrations, Idempotency-Key k1
  API->>DB: BEGIN, SELECT sessions FOR UPDATE
  DB-->>API: capacity 8, đã giữ 7
  API->>DB: INSERT registered slot_no 8, status full
  API->>DB: COMMIT
  API-->>GB: 201 registered slot 8
  API->>WS: session.slot_changed 8 trên 8
  Note over API,DB: Yêu cầu thứ hai chờ khoá rồi thấy 8 trên 8
  TK->>API: DELETE registrations me lúc 14:00
  API->>DB: BEGIN, FOR UPDATE, set cancelled, fee_waived true
  API->>DB: Lấy waitlist_pos nhỏ nhất, set registered slot 4
  API->>DB: COMMIT
  API->>WS: session.slot_changed và waitlist.promoted
```

### 5.4 Tất toán
```mermaid
sequenceDiagram
  autonumber
  actor LN as Lan Ngọc, Thủ quỹ
  participant API
  participant Fund as Dịch vụ quỹ F08
  participant DB as PostgreSQL
  LN->>API: GET settlement preview
  API-->>LN: 670.000 trừ 150.000, 7 người, 75.000 mỗi người, dư 5.000
  LN->>API: POST settle, Idempotency-Key
  API->>DB: BEGIN, khoá sessions và fund_holds
  API->>Fund: journal expense_payout 670.000
  loop Mỗi người checked_in
    API->>Fund: charge session_fee 75.000 và journal session_charge
    Fund->>Fund: Bù trừ member_credit nếu có
  end
  API->>DB: fund_holds consumed, sessions settled
  API->>DB: COMMIT
  API-->>LN: 200 settled, 7 charges
```

## 6. Dữ liệu
| Bảng | Cột chính dùng trong F05 | Ghi chú |
|---|---|---|
| `sessions` | `club_id`, `series_id`, `created_by`, `title`, `venue_id`, `start_at`, `end_at`, `capacity`, `audience`, `elo_min`, `elo_max`, `allow_waitlist`, `waitlist_max`, `guests_need_approval`, `shuttle_type`, `fund_subsidy`, `cost_split`, `fixed_fee`, `registration_closes_at`, `status`, `cancel_reason` | Index `(club_id, start_at)` |
| `session_series` | `club_id`, `rrule`, `template`, `until` | `template` chứa mọi trường mặc định của buổi |
| `session_courts` | `session_id`, `court_id`, `booking_id` | Liên kết F07 |
| `session_registrations` | `status`, `slot_no`, `waitlist_pos`, `source`, `invite_id`, `is_guest`, `checked_in_at`, `check_in_method`, `cancelled_at`, `cancel_fee_waived` | I-04 |
| `session_expenses` | `category`, `label`, `amount` | Σ = số tiền của hold |
| `fund_holds` | `fund_id`, `session_id`, `amount`, `status` | ERD §12: tạm giữ |
| `charges` | `kind = 'session_fee'`, `session_id`, `amount`, `paid_amount`, `due_date`, `status` | Sinh ra khi tất toán |
| `journal_entries`, `postings` | `kind ∈ expense_payout, session_charge` | Sổ kép (F08) |
| `club_finance_policies` | `cancel_free_hours`, `dual_approval_threshold`, `creator_cannot_approve`, `restrict_debt_over` | Tham số |
| `invites`, `invite_redemptions` | `target_type = 'session'`, `occurrence_date` | F10 |

**Đề xuất bổ sung ERD (không sửa ERD; chờ chốt):**
| # | Đề xuất | Lý do |
|---|---|---|
| D-05-01 | `sessions.cancel_free_hours int` (null thì lấy theo `club_finance_policies`) | Form tạo buổi cho chọn 2/4/12/24 giờ theo từng buổi |
| D-05-02 | `sessions.ranked_default bool` | Công tắc "Tính Elo cho các trận" ở form tạo buổi; F06 dùng làm mặc định cho `matches.is_ranked` |
| D-05-03 | `sessions.notes text`, `sessions.tags text[]` | Phần "Quy định & lưu ý" của form |
| D-05-04 | `sessions.expenses_confirmed_at timestamptz`, `sessions.settled_by uuid`, `sessions.settled_at timestamptz` | Điều kiện tự tất toán; truy vết |
| D-05-05 | `session_registrations.guest_name text` (khi `user_id` null), `cancelled_by uuid`, `cancel_reason text`, `decided_by uuid`, `promoted_at timestamptz` | Khách không có tài khoản; lý do BCM bớt người; tính 30 phút miễn phí sau khi được đôn |
| D-05-06 | `session_series.exdates date[]` | Bỏ một buổi trong chuỗi (ví dụ nghỉ lễ) mà không sửa `rrule` |
| D-05-07 | Partial unique `fund_holds (session_id) WHERE status = 'active'` | Đảm bảo tối đa 1 hold hoạt động mỗi buổi (BR-05-20) |
| D-05-08 | `charges.kind` thêm giá trị `session_penalty` | Tách phí phạt huỷ muộn hoặc vắng mặt khỏi `session_fee` (BR-05-18) |

## 7. API

### 7.1 REST (`/api/v1`)
| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/me/sessions?from&to&filter` | Đăng nhập | Lịch của tôi, gồm CLB và kèo mở | `RANGE_TOO_LARGE` |
| GET | `/clubs/{id}/sessions?from&to` | `session.view` | Lịch của một CLB | `PERMISSION_DENIED` |
| POST | `/clubs/{id}/sessions` | `session.create` | Tạo buổi, hoặc tạo chuỗi nếu có `rrule` | `FUND_INSUFFICIENT`, `COURT_UNAVAILABLE`, `INVALID_TIME_RANGE`, `RRULE_INVALID` |
| GET | `/sessions/{id}` | Thành viên / có mã | Chi tiết, số đếm, chi phí, trạng thái của tôi | `SESSION_NOT_FOUND`, `SESSION_MEMBERS_ONLY` |
| PATCH | `/sessions/{id}?scope=this\|this_and_following` | `session.update` | Sửa buổi | `SESSION_LOCKED`, `CAPACITY_BELOW_REGISTERED`, `VERSION_CONFLICT` |
| POST | `/sessions/{id}/publish` | `session.update` | `draft → open`, tạo hold | `FUND_INSUFFICIENT` |
| POST | `/sessions/{id}/cancel` | `session.cancel` | Huỷ buổi, giải phóng hold | `SESSION_LOCKED` |
| POST | `/sessions/{id}/finish` | `session.update` | Kết thúc buổi sớm | `SESSION_NOT_ONGOING` |
| GET | `/sessions/{id}/registrations?status=` | Thành viên | Danh sách đăng ký và hàng chờ | — |
| POST | `/sessions/{id}/registrations` | `session.register` (BCM: `session.roster.manage`) | Đăng ký, vào hàng chờ, hoặc BCM thêm tay | `SESSION_FULL`, `WAITLIST_FULL`, `REGISTRATION_CLOSED`, `ELO_OUT_OF_RANGE`, `MEMBER_RESTRICTED`, `ALREADY_REGISTERED`, `SESSION_NOT_OPEN` |
| DELETE | `/sessions/{id}/registrations/me` | Chủ đăng ký | Huỷ hoặc rời hàng chờ | `CANCEL_TOO_LATE`, `NOT_REGISTERED` |
| POST | `/sessions/{id}/registrations/{rid}/approve` · `/reject` | `session.roster.manage` | Duyệt khách | `SESSION_FULL` (duyệt vào hàng chờ) |
| PATCH | `/sessions/{id}/registrations/{rid}` | `session.checkin.manage` | Đổi `no_show`/`checked_in`, miễn phí huỷ | `SESSION_ALREADY_SETTLED` |
| DELETE | `/sessions/{id}/registrations/{rid}` | `session.roster.manage` | Bớt người | — |
| POST | `/sessions/{id}/check-in` | Chủ đăng ký | Check-in `geo` hoặc `qr` | `CHECKIN_TOO_EARLY`, `CHECKIN_CLOSED`, `CHECKIN_OUT_OF_RANGE`, `CHECKIN_QR_INVALID` |
| POST | `/sessions/{id}/registrations/{rid}/check-in` | `session.checkin.manage` | Điểm danh hộ | — |
| GET | `/sessions/{id}/check-in-qr` | `session.checkin.manage` | Token QR xoay 30 giây | — |
| PUT | `/sessions/{id}/expenses` | `session.cost.edit` | Thay danh sách chi phí và quỹ bù | `INVALID_AMOUNT`, `FUND_INSUFFICIENT`, `VERSION_CONFLICT` |
| GET | `/sessions/{id}/settlement/preview` | Thành viên | Xem phí/người, dư, danh sách tính phí | — |
| POST | `/sessions/{id}/settle` | `session.settle` | Tất toán | `SESSION_NOT_FINISHED`, `SESSION_ALREADY_SETTLED`, `SELF_APPROVAL_FORBIDDEN`, `STEP_UP_REQUIRED` |

### 7.2 Realtime (slot buổi)
- **Kênh:** WebSocket `wss://…/ws` với lệnh `subscribe { channel: "session:{id}" }`. Dự phòng bằng SSE `GET /sessions/{id}/events`.
- **Sự kiện:**
  - `session.slot_changed { registered, capacity, waitlist, slots:[…] }`
  - `session.waitlist_promoted { user_id, slot_no }`
  - `session.checkin { user_id, at }`
  - `session.status_changed { status }`
  - `session.expenses_updated { total, per_head_est }`
- **Độ trễ:** dưới 2 giây (NFR-04). Mỗi sự kiện mang `version` tăng dần. Client bỏ sự kiện cũ hơn snapshot đang có; nếu phát hiện thiếu version thì gọi lại `GET /sessions/{id}`.

## 8. Thông báo & sự kiện
| Sự kiện | Người nhận | `notifications.type` | Nội dung mẫu |
|---|---|---|---|
| Tạo buổi | Thành viên CLB | `session_created` | "Giao lưu thường kỳ Thứ 5 · 19:30 hôm nay · còn 8 slot" |
| Có người đăng ký qua QR | BCM, người tạo | `session_registered` | "Văn Đức đăng ký slot #7 qua QR, lúc 14:05" |
| Được đôn từ hàng chờ | Người được đôn | `waitlist_promoted` | "Bạn đã có slot #4 · huỷ miễn phí trong 30 phút" |
| Khách chờ duyệt | Chủ nhiệm, BCM | `session_guest_request` | "Phúc An xin đánh vãng lai tối nay" (có nút Duyệt / Từ chối) |
| Nhắc lịch | Người có slot | `session_reminder` | "Tối nay 19:30 tại Sân Tân Phong sân 3 & 4" |
| Còn slot | BCM | `session_slot_open` | "Tối nay 19:30, còn 1 slot" |
| Đổi giờ, sân hoặc huỷ buổi | Người đã đăng ký | `session_changed` / `session_cancelled` | "Buổi 19/11 đã huỷ: sân mất điện" |
| Tất toán | Người tính phí | `session_fee_charged` | "Phí buổi 19/11: 75.000 ₫ · Thanh toán VietQR" |

Sự kiện miền (outbox) dùng cho F06, F08 và F11: `session.created`, `session.registration.changed`, `session.checked_in`, `session.finished`, `session.settled`, `session.cancelled`.

## 9. Trường hợp biên & NFR riêng
| Tình huống | Xử lý |
|---|---|
| **Hai người cùng giữ slot cuối** | `FOR UPDATE` trên `sessions` tuần tự hoá các yêu cầu. Người thứ hai nhận `SESSION_FULL` hoặc vào hàng chờ. Thêm partial unique `(session_id, slot_no)` làm chốt chặn cuối (I-04). Kiểm thử tải: 50 yêu cầu song song vào buổi còn 1 slot thì có đúng 1 `registered` |
| Bấm "Giữ slot" hai lần, hoặc mạng chập chờn gửi lại | `Idempotency-Key` lưu 24 giờ, gửi lại trả đúng kết quả cũ |
| Huỷ và đôn cùng lúc với một đăng ký mới | Cùng khoá `sessions`, nên người hàng chờ luôn được ưu tiên trước người đăng ký mới |
| Đặt trùng sân khi tạo buổi | `bookings` có EXCLUDE (I-03) trả `COURT_UNAVAILABLE`; client hiển thị lại lưới giờ trống (F07) |
| Offline khi xem lịch hoặc chi tiết | Đọc cache, hiện nhãn thời điểm. Đăng ký, huỷ và check-in **không** xếp hàng offline, vì cần kết quả từ server ngay |
| Lệch đồng hồ thiết bị | Mọi mốc (huỷ miễn phí, hạn đăng ký, cửa sổ check-in) đều tính bằng giờ server. App hiển thị đếm ngược theo `server_time` lấy từ header `Date` |
| GPS kém trong nhà thi đấu | Chấp nhận `accuracy_m ≤ 100`; nếu không đạt thì chuyển sang QR hoặc điểm danh hộ |
| Đổi `fund_subsidy` sau khi đã có người check-in | Cho phép tới khi tất toán. Preview cập nhật realtime (`session.expenses_updated`) |
| Quỹ nhận tiền về làm thay đổi khả dụng | Hold không bị ảnh hưởng. Khả dụng = số dư − Σ hold `active` (ERD §12) |
| Buổi lặp và mã mời | Mỗi buổi con có `occurrence_date` riêng (F10). Mã hết hạn theo `registration_closes_at` của buổi được chọn |
| DST, múi giờ | Việt Nam không có DST. `rrule` vẫn diễn giải theo `Asia/Ho_Chi_Minh` để an toàn |

## 10. Tiêu chí chấp nhận
**UC-05-01**
- *Given* Tuấn Kiệt là thành viên Smashers Q7 và hôm nay là 19/11/2026, *When* mở Lịch theo tuần, *Then* dải 16 – 22/11 có chấm ở T3, T5, T7, CN, và ngày 19/11 có thẻ "Giao lưu thường kỳ Thứ 5" với 7/8.
- *Given* chọn bộ lọc "Đã giữ chỗ", *When* danh sách tải xong, *Then* chỉ còn các buổi mà Tuấn Kiệt có registration `registered|checked_in|waitlisted`.

**UC-05-02**
- *Given* quỹ có khả dụng 2.780.000, *When* tạo buổi với chi phí 670.000 và quỹ bù 150.000, *Then* buổi ở trạng thái `open`, có `fund_holds` 670.000 `active`, khả dụng còn 2.110.000, và màn hiển thị phí dự kiến 65.000 ₫.
- *Given* bật "Lặp lại hằng tuần vào Thứ Năm", *When* tạo buổi, *Then* có `session_series.rrule = 'FREQ=WEEKLY;BYDAY=TH'` và 4 buổi con vào các ngày 19/11, 26/11, 03/12, 10/12.
- *Given* chọn sân 1 đã có người đặt, *When* tạo buổi, *Then* nhận `409 COURT_UNAVAILABLE` và không có bản ghi nào được tạo.

**UC-05-03**
- *Given* buổi `open` có 7 người đăng ký, *When* BCM huỷ với lý do "sân mất điện", *Then* buổi `cancelled`, 7 registration `cancelled` với `cancel_fee_waived = true`, hold `released`, và 7 thông báo được gửi.
- *Given* 7 người đã giữ slot, *When* sửa `capacity` thành 6, *Then* nhận `409 CAPACITY_BELOW_REGISTERED`.

**UC-05-04**
- *Given* buổi tối nay, *When* mở chi tiết, *Then* thấy 7/8, "Hàng chờ 0", tổng 670.000, quỹ bù −150.000, "Mỗi người 520.000 / 8 slot = 65.000 ₫", và mốc "Hủy trước 15:30".
- *Given* Phúc An chưa vào CLB mở `/s/8QXK2M`, *When* trang tải, *Then* không thấy SĐT của ai, chỉ thấy tên hiển thị và Elo.

**UC-05-05**
- *Given* còn 1 slot, *When* Gia Bảo và Phúc An cùng gửi đăng ký trong cùng 10 ms, *Then* đúng một người nhận `registered` slot #8, người còn lại nhận `waitlisted` vị trí #1, và buổi chuyển `full`.
- *Given* khách Elo 1.180 và buổi có khoảng 1.250 – 1.650, *When* đăng ký, *Then* nhận `403 ELO_OUT_OF_RANGE` với `details.min = 1250`.
- *Given* Lê Quốc Anh nợ 350.000 (`restricted`), *When* đăng ký, *Then* nhận `403 MEMBER_RESTRICTED` và thấy nút "Thanh toán 350.000 ₫".
- *Given* lúc này là 18:31, *When* đăng ký buổi 19:30, *Then* nhận `409 REGISTRATION_CLOSED`.

**UC-05-06**
- *Given* buổi 8/8 và hàng chờ 4/4, *When* người thứ 5 vào hàng chờ, *Then* nhận `409 WAITLIST_FULL`.
- *Given* hàng chờ [A #1, B #2], *When* người giữ slot #4 huỷ, *Then* A thành `registered` slot #4, B lên #1, A nhận push trong vòng 2 giây.

**UC-05-07**
- *Given* lúc này 14:00 (trước 15:30), *When* Tuấn Kiệt huỷ slot #4, *Then* registration `cancelled` với `cancel_fee_waived = true`.
- *Given* lúc này 17:00, hàng chờ trống, *When* huỷ, *Then* `cancel_fee_waived = false`, và khi tất toán (7 người khác check-in) có thêm khoản phạt bằng phí/người.
- *Given* lúc này 17:00, hàng chờ có 1 người, *When* huỷ, *Then* người chờ được đôn và `cancel_fee_waived = true`.

**UC-05-08**
- *Given* 19:05 và đứng cách sân 18 m, *When* check-in vị trí, *Then* `checked_in`, `check_in_method = 'geo'`, và không lưu toạ độ.
- *Given* 18:00 (trước 18:30), *When* check-in, *Then* nhận `409 CHECKIN_TOO_EARLY`.
- *Given* cách sân 1,24 km, *When* check-in, *Then* nhận `422 CHECKIN_OUT_OF_RANGE` với `distance_m ≈ 1240`, và app gợi ý dùng QR.

**UC-05-09**
- *Given* chi phí 670.000, quỹ bù 150.000, 8 người check-in, *When* xem preview, *Then* `per_head = 65.000`, dư 0.
- *Given* cùng chi phí nhưng 7 người check-in, *When* xem preview, *Then* `per_head = 75.000`, thu 525.000, dư 5.000.
- *Given* thêm dòng chi phí "sân phát sinh" 3.000.000 khi khả dụng 2.110.000, *When* lưu, *Then* nhận `409 FUND_INSUFFICIENT`.

**UC-05-10**
- *Given* buổi `finished` có 7 người check-in, *When* Lan Ngọc tất toán, *Then* có 7 `charges` `session_fee` 75.000, 1 journal `expense_payout` 670.000, mọi bút toán có tổng bằng 0, hold `consumed`, buổi `settled`.
- *Given* buổi đã `settled`, *When* gọi tất toán lại với key mới, *Then* nhận `409 SESSION_ALREADY_SETTLED`.
- *Given* Minh Quân có `member_credit` 100.000, *When* tất toán, *Then* charge 75.000 của Minh Quân `paid` và credit còn 25.000.

**UC-05-11**
- *Given* `remind_before_min = 120`, *When* đồng hồ server tới 17:30, *Then* mỗi người có slot nhận đúng một `session_reminder`.
- *Given* user tắt nhóm thông báo `session`, *When* tới 17:30, *Then* không có push nhưng có bản ghi trong trung tâm thông báo.

**UC-05-12**
- *Given* buổi 7/8, *When* BCM thêm khách "Anh Tú" không có tài khoản, *Then* có registration `source = 'admin'` ở slot #8 và một bản ghi audit.
- *Given* buổi 8/8, *When* BCM thêm người, *Then* nhận `409 SESSION_FULL`.

## 11. Câu hỏi mở
1. **Mâu thuẫn dữ liệu chia tiền:** CANON ghi "mỗi người trả (670.000 − 150.000) / 8 = 65.000 ₫", nhưng mới có 7/8 người đăng ký và ERD §12 chia theo **số người đã check-in**. Đề xuất hiển thị 65.000 ₫ là "dự kiến theo 8 slot"; nếu chỉ 7 người đến thì là 75.000 ₫. Cần PO chốt.
2. **Tiền sân 480.000:** CANON tính 2 sân × 2 giờ × 120.000. Nhưng khung 21:00 – 21:30 nằm ngoài giờ cao điểm 17 – 21h (90.000 ₫/h), và Smashers đang được giảm 10% do giữ sân cố định (F07). Nếu tính theo `pricing_rules` thì tiền sân là 2 × (1,5 × 120.000 + 0,5 × 90.000) = 450.000, sau giảm 10% là 405.000. Đề xuất: `session_expenses` là số **thực trả** do người dùng nhập, còn giá F07 chỉ là gợi ý. Cần chốt con số mẫu.
3. **BR-05-18 (phạt huỷ muộn và vắng mặt):** có thu không? Thu bằng phí/người hay một mức cố định? Có đưa người này vào mẫu số chia tiền không?
4. **Không đủ khả dụng để tạm giữ (E1 của UC-05-02):** chặn hẳn, hay cho Chủ nhiệm vượt có step-up?
5. **Hạn thanh toán phí buổi:** đề xuất `due_date` = ngày tất toán + 3 ngày. F08 cần thống nhất với quy tắc nợ quá hạn.
6. **Khách vãng lai không có app** (D-05-05): có thu phí qua `charges` được không, khi `charges.user_id` bắt buộc? Hay BCM thu tiền mặt rồi ghi `topup` thủ công?
7. **Chuỗi buổi:** Chủ nhật CLB chơi 07:00 – 09:00 (calendar), trong khi `venue-detail` ghi CLB giữ sân 3 & 4 lúc 19:30 – 21:30 cả T3, T5, T7, CN; buổi T7 22/11 lại ở sân 1 & 2 lúc 07:00. Cần thống nhất lịch giữ sân với `club_schedules`.
8. **Khoá quyền mới** (`session.create`, `session.settle`, …): cần F04 đưa vào ma trận quyền.
9. **Gia Bảo:** prototype `session-join` ghi Elo 1.380 (Vàng II), nhưng `leaderboard` ghi 1.171 (Bạc II). Cần sửa một trong hai.
