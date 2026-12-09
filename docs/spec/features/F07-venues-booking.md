# F07 · Sân & đặt sân

> **Ưu tiên:** P1 (sau MVP). **Liên kết:** [README](../README.md) · [USE-CASES §F07](../USE-CASES.md#f07--sân--đặt-sân) · [ERD §5 Sân & đặt sân](../ERD.md#5-sân--đặt-sân) · [ERD §11 I-03](../ERD.md#11-ràng-buộc-index-và-bất-biến)
> **Liên quan:** [F05 Buổi giao lưu](F05-sessions.md) (`session_courts.booking_id`, kèo mở) · F08 Quỹ (tiền sân ghi sổ qua `session_expenses`) · F11 Tìm kiếm.
> **Dữ liệu ví dụ:** bảng Venue trong [CANON](../../design/CANON.md#sân-venue). Vị trí người dùng: gần 12 Nguyễn Thị Thập, Q7.

---

## 1. Mục tiêu & phạm vi
**Mục tiêu:** giúp người chơi và CLB tìm sân gần, so sánh giá theo khung giờ, xem giờ trống, giữ chỗ không bị trùng, rồi tạo buổi giao lưu ngay từ khung giờ đã chọn.

**Thuật ngữ:**
- **Venue** là cơ sở hay cụm sân, ví dụ "Sân Cầu Lông Tân Phong".
- **Court** là sân con đánh số, ví dụ "Sân 3". Court là đơn vị để đặt.

**Trong phạm vi:**
- Khám phá sân trên bản đồ và danh sách bằng PostGIS `ST_DWithin`, có bộ lọc.
- Chi tiết sân, giá theo khung giờ (cao điểm 17–21h), tiện ích, đánh giá.
- Lưới giờ trống với ô 30 phút. Giữ chỗ (`bookings.status = 'held'`) có hạn, và chuyển sang `confirmed` khi tạo buổi.
- CLB giữ sân cố định hằng tuần, được giảm 10%.
- Kèo mở: buổi công khai còn slot, có lọc theo Elo.
- Đánh giá sân; dữ liệu sân do quản trị hệ thống nhập.

**Ngoài phạm vi:**
- **Thanh toán tiền sân qua app** (P2). App **không thu tiền sân**: CLB trả trực tiếp cho sân và ghi chi phí vào quỹ (F05 UC-05-09, F08).
- Web cho chủ sân (P2).
- Chỉ đường: app mở Google Maps hoặc Apple Maps.

## 2. Actor & quyền
| Actor | Permission key | Ghi chú |
|---|---|---|
| Khách | — | Chỉ xem danh sách và chi tiết sân (không cần đăng nhập); không giữ chỗ |
| Người chơi | `venue.view`, `booking.create`, `venue.review.create` *(mới)* | Đặt sân cá nhân (`club_id` để trống); chỉ đánh giá sân mình đã từng check-in |
| Ban chuyên môn | `booking.create` thay mặt CLB, `session.create` | Đặt sân cho CLB rồi tạo buổi (UC-07-04) |
| Thành viên CLB | `booking.peak_hold` | Bắt buộc khi đặt **giờ cao điểm thay mặt CLB**. Thành viên nợ > 300.000 ₫ bị mất quyền này (F04) |
| Chủ nhiệm | `venue.hold.manage` *(mới)* | Tạo và huỷ lịch giữ sân cố định (UC-07-05) |
| Quản trị hệ thống | `platform.venue.manage` *(mới, cấp nền tảng)* | Nhập và sửa venue, court, `pricing_rules` (UC-07-08) |
| Hệ thống | — | Hết hạn giữ chỗ, sinh booking cho lịch giữ cố định, tính lại điểm đánh giá |

## 3. Use case chi tiết

### UC-07-01 · Khám phá sân trên bản đồ / danh sách, lọc — P1
- **Actor:** Người chơi (Khách chỉ xem). **Kích hoạt:** tab "Khám phá", phân đoạn "Sân".
- **Luồng chính:**
  1. App xin quyền vị trí và lấy toạ độ một lần, không lưu lên server (NFR-06).
  2. App gọi `GET /venues?lat=10.7380&lng=106.7215&radius_m=10000&sort=distance`.
  3. Server truy vấn:
     ```sql
     SELECT v.*, ST_Distance(v.location, :pt) AS distance_m
     FROM venues v
     WHERE ST_DWithin(v.location, :pt, :radius_m)   -- dùng index GiST venues(location)
     ORDER BY distance_m
     LIMIT 20;
     ```
     Trong đó `:pt = ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography`.
  4. Mỗi venue trả về các trường: `name`, `address`, `courts_count`, `price_normal_min`, `price_peak_min`, `rating_avg`, `review_count`, `distance_m`, `free_courts_tonight`, `is_partner`, `club_hold_badge` (ví dụ "Sân quen Smashers Q7").
  5. Bản đồ hiển thị pin ghi giá cao điểm; carousel thẻ đồng bộ với pin. Chạm pin thì cuộn tới thẻ, cuộn thẻ thì đổi pin đang chọn.
  6. Bộ lọc gồm:
     - "Gần tôi" (bán kính 1–50 km, mặc định 10 km).
     - "Còn trống tối nay".
     - "Dưới 100.000 ₫".
     - "Đỗ ô tô".
     - "Từ 4,5 sao".
     - Khung giờ (Tối nay / Sáng mai / Cuối tuần), tiện ích.
- **Ví dụ số theo bán kính (CANON):**

| Bán kính | Kết quả theo khoảng cách |
|---|---|
| 5 km | Tân Phong (1,2 km) |
| 8 km | Tân Phong (1,2) · Kỳ Hòa (6,4) · Rạch Miễu (7,1) |
| 10 km | Tân Phong (1,2) · Kỳ Hòa (6,4) · Rạch Miễu (7,1) · Thần Sơn (9,8) |
| 10 km + "Dưới 100.000 ₫" (so với giá thường) | Tân Phong (90.000) · Kỳ Hòa (80.000) |
| 10 km + "Từ 4,5" | Tân Phong (4,7) · Rạch Miễu (4,6) · Thần Sơn (4,5) |

- **Thay thế / ngoại lệ:**
  - A1. Người dùng từ chối quyền vị trí → lọc theo quận đã khai báo (`player_profiles.areas`) hoặc từ khoá `q` (tìm mờ `pg_trgm` + `unaccent`), sắp theo `rating_avg`.
  - A2. Chuyển sang chế độ Danh sách: cùng API, phân trang theo cursor (NFR-02).
  - E1. `radius_m` > 50.000 → `422 RADIUS_TOO_LARGE`.
  - E2. Có `sort=distance` nhưng thiếu `lat`/`lng` → `422 LOCATION_REQUIRED`.
- **Quy tắc:** BR-07-01 … BR-07-03. **Màn hình:** `pages/explore/explore.html` (`/explore`). **API:** `GET /venues`.

### UC-07-02 · Xem chi tiết sân, giá theo khung giờ, đánh giá — P1
- **Actor:** Người chơi. **Kích hoạt:** chạm thẻ sân, hoặc link `/venues/:id`.
- **Luồng chính:**
  1. `GET /venues/{id}` trả về:
     - Giờ mở cửa: "Đang mở · 05:00 – 23:00".
     - Đánh giá 4,7 (312 lượt) và tiện ích (6).
     - Bảng giá suy từ `pricing_rules` áp dụng hôm nay: giờ thường 90.000 ₫/h (05:00–17:00, 22:00–23:00) và cao điểm 120.000 ₫/h (17:00–22:00, riêng Tân Phong).
     - Băng ưu đãi "CLB giữ sân cố định giảm 10%", kèm lịch giữ đang có: "Smashers Q7 giữ sân 3 & 4, 19:30–21:30".
  2. Mục "Kèo tại sân này" liệt kê các buổi mở tại venue (UC-07-07), ví dụ "Giao lưu thường kỳ Thứ 5 · 7/8 · 65.000 ₫".
  3. Mục "Đánh giá" hiện phân bố sao, thẻ nổi bật và 2 đánh giá mới nhất. Có nút "Viết đánh giá" (UC-07-06).
  4. Các nút: "Chỉ đường", "Gọi sân" (`venues.phone`), "Lưu sân".
- **Ngoại lệ:**
  - E1. Venue không tồn tại hoặc đã ngừng hoạt động → `404 VENUE_NOT_FOUND`.
  - A1. Venue có `is_partner = false`: ẩn lưới đặt chỗ, chỉ hiện "Gọi sân" và "Tạo buổi tại sân này" (không có booking).
- **Quy tắc:** BR-07-04, BR-07-05. **Màn hình:** `pages/explore/venue-detail.html` (`/venues/:id`). **API:** `GET /venues/{id}`, `GET /venues/{id}/reviews`.

### UC-07-03 · Xem khung giờ trống và giữ chỗ (đặt sân) — P1
- **Actor:** Người chơi, Ban chuyên môn. **Tiền điều kiện:** venue `is_partner = true`, đã đăng nhập. **Kích hoạt:** chọn ngày trên dải 7 ngày của `venue-detail`.
- **Luồng chính:**
  1. App gọi `GET /venues/{id}/availability?date=2026-11-19`. Server trả lưới ô 30 phút cho từng court. Mỗi ô có `status ∈ free|booked|club_hold|past`, `is_peak` và `price` (bằng `price_per_hour / 2`).
  2. Người dùng chạm một ô trống, rồi chạm các ô liền kề **trên cùng sân** để kéo dài. Mỗi lần chọn tối thiểu 30 phút, tối đa 3 giờ (6 ô).
  3. App hiển thị tạm tính theo từng ô, ví dụ "Sân 2 · 20:00 – 21:00 · Hôm nay 19/11 · 1 giờ · 60 phút cao điểm" = 2 × 60.000 = **120.000 ₫**.
  4. Bấm "Giữ chỗ" (hoặc "Tạo buổi tại khung giờ này", xem UC-07-04) → `POST /bookings` kèm `Idempotency-Key`. Body là danh sách `items: [{court_id, start_at, end_at}]`, tối đa 4 court, xử lý **tất cả hoặc không gì**.
  5. Trong transaction, server làm các việc sau:
     - Chuyển các hold đã quá hạn trên các court đó sang `expired` (hết hạn lười, BR-07-09).
     - Tính giá (BR-07-05). Nếu có `club_id` thì kiểm tra `booking.peak_hold` cho ô cao điểm.
     - `INSERT bookings(status = 'held', period = tstzrange(start, end, '[)'), price_total, hold_expires_at = now() + 10 phút)`.
  6. Ràng buộc EXCLUDE (I-03) bảo đảm không có hai booking `held|confirmed` chồng nhau trên một court. Commit xong, server phát `venue.availability_changed`.
  7. App đếm ngược 10:00 theo giờ server. Người dùng xác nhận (`POST /bookings/{id}/confirm`) hoặc tạo buổi (UC-07-04) để chuyển `confirmed`.
- **Ví dụ giá (Tân Phong, ô thường 45.000, ô cao điểm 60.000):**

| Lựa chọn | Phân rã | Tạm tính |
|---|---|---|
| Sân 2 · 20:00–21:00 | 2 ô cao điểm × 60.000 | **120.000** |
| Sân 2 · 20:00–22:00 | 2 × 60.000 + 2 × 45.000 | **210.000** |
| Sân 5 · 16:00–17:00 | 2 ô thường × 45.000 | **90.000** |
| 1 sân · 19:30–21:30 | 3 × 60.000 + 1 × 45.000 | **225.000** |
| Sân 3 & 4 · 19:30–21:30 | 2 × 225.000 | **450.000** |

- **Thay thế / ngoại lệ:**
  - A1. Huỷ giữ chỗ: `DELETE /bookings/{id}` → `cancelled`. Ô trống lại ngay.
  - A2. Để hết hạn: job (mỗi phút) hoặc lần đặt kế tiếp chuyển booking sang `expired`.
  - E1. Ô đã có người đặt hoặc giữ → `409 COURT_UNAVAILABLE`, `details: { court_id, conflicts:[{start_at,end_at}] }`. App tải lại lưới.
  - E2. Ô lệch mốc 30 phút, nằm ngoài giờ mở cửa, hoặc dài quá 3 giờ → `422 INVALID_SLOT` / `SLOT_OUTSIDE_OPEN_HOURS` / `BOOKING_TOO_LONG`.
  - E3. Khung giờ đã qua → `422 BOOKING_IN_PAST`.
  - E4. Đã có 3 hold `held` đang hiệu lực → `429 HOLD_LIMIT_REACHED`.
  - E5. Venue không phải đối tác → `409 VENUE_NOT_BOOKABLE`.
  - E6. Đặt giờ cao điểm cho CLB khi đang nợ quá ngưỡng → `403 MEMBER_RESTRICTED`.
  - E7. Xác nhận khi hold đã hết hạn → `410 BOOKING_EXPIRED`.
- **Hậu điều kiện:** `bookings` ở trạng thái `held` có `hold_expires_at`; người khác thấy ô đó là `booked`.
- **Quy tắc:** BR-07-05 … BR-07-12. **Màn hình:** `venue-detail` (lưới "Chọn khung giờ · mỗi ô 30 phút"). **API:** `GET /venues/{id}/availability`, `POST /bookings/quote`, `POST /bookings`, `POST /bookings/{id}/confirm`, `DELETE /bookings/{id}`.

### UC-07-04 · Tạo buổi từ khung giờ đã chọn — P1
- **Actor:** Ban chuyên môn. **Tiền điều kiện:** có `session.create` ở ít nhất một CLB. **Kích hoạt:** "Tạo buổi tại khung giờ này".
- **Luồng chính:**
  1. App giữ chỗ như UC-07-03 với `club_id` của CLB đang chọn, nhận `booking_ids`.
  2. App mở `session-create`, điền sẵn `venue`, `court`, `date`, `from`, `to`, ví dụ `?venue=tan-phong&court=2&date=2026-11-19&from=20:00&to=21:00`, cùng `booking_ids`. Đồng hồ đếm ngược của hold hiện ở đầu form.
  3. App gợi ý dòng chi phí "Tiền sân" trong `session_expenses` bằng `Σ bookings.price_total` (120.000). Người dùng sửa được dòng này (F05, câu hỏi mở 2).
  4. Bấm "Tạo buổi giao lưu" → `POST /clubs/{id}/sessions { booking_ids, … }`. Trong một transaction (F05 UC-05-02), server làm các việc sau:
     - Kiểm tra từng booking còn `held`, chưa hết hạn, `booked_by` là người gọi.
     - Tạo `sessions` và `session_courts(session_id, court_id, booking_id)`.
     - Đặt `bookings.status = 'confirmed'`, `session_id`, `hold_expires_at = NULL`.
     - Tạo `fund_holds` (F05 BR-05-20).
  5. Server gửi thông báo cho sân đối tác (email hoặc webhook, xem UC-07-08) và điều hướng tới `session-detail`.
- **Thay thế / ngoại lệ:**
  - A1. Venue không phải đối tác: không có booking; `session_courts.booking_id = NULL`. App nhắc "Hãy gọi sân để đặt trước".
  - A2. Huỷ buổi (F05 UC-05-03) → các booking liên quan chuyển `cancelled`.
  - A3. Sửa giờ buổi (F05): server huỷ booking cũ và giữ booking mới trong cùng transaction. Không làm được thì trả `COURT_UNAVAILABLE` và giữ nguyên buổi.
  - E1. Hold đã hết hạn trước khi bấm tạo → `410 BOOKING_EXPIRED`. App đề nghị giữ lại; nếu ô đã bị người khác lấy thì trả `409 COURT_UNAVAILABLE`.
  - E2. Booking của người khác → `403 PERMISSION_DENIED`.
- **Quy tắc:** BR-07-09, BR-07-13, BR-07-14. **Màn hình:** `venue-detail` → `pages/sessions/session-create.html`. **API:** `POST /bookings`, `POST /clubs/{id}/sessions` (F05).

### UC-07-05 · CLB giữ sân cố định (giảm 10%) — P1
- **Actor:** Chủ nhiệm (`venue.hold.manage`). **Tiền điều kiện:** venue là đối tác; CLB đang `active`.
- **Luồng chính:**
  1. Ở `venue-detail` chọn "Giữ sân cố định": chọn court (nhiều sân), thứ trong tuần, giờ và hiệu lực (`valid_from`, `valid_to`, tối thiểu 4 tuần).
  2. `POST /clubs/{id}/court-holds`, ví dụ `{ court_ids: [Sân 3, Sân 4], weekday: 4, start_time: "19:30", end_time: "21:30", valid_from: "2026-11-19", valid_to: "2027-02-25" }`.
  3. Server tạo một `club_court_holds` cho mỗi court, với `discount_pct = 10`.
  4. Server sinh `bookings` cho từng lần trong **8 tuần tới**: `status = 'confirmed'`, `club_id`, `price_total` đã giảm. Một job hằng ngày sinh tiếp cho các tuần sau.
  5. Nếu có buổi lặp của CLB trùng giờ (F05 `session_series`), các buổi con tự gắn `session_courts.booking_id` với booking tương ứng.
- **Ví dụ số:** Smashers Q7 giữ sân 3 & 4, Thứ Năm 19:30–21:30 tại Tân Phong.

| Hạng mục | Một sân | Hai sân |
|---|---|---|
| Giá gốc: 1,5 h × 120.000 + 0,5 h × 90.000 | 225.000 | 450.000 |
| Giảm 10% | −22.500 | −45.000 |
| **Giá mỗi buổi** | **202.500** | **405.000** |
| 4 buổi trong tháng | 810.000 | 1.620.000 |

- **Thay thế / ngoại lệ:**
  - A1. Xung đột ở một số tuần → `409 COURT_UNAVAILABLE`, `details.conflicts: ["2026-12-24", …]`. Chủ nhiệm có thể gửi lại kèm `skip_conflicts: true` để bỏ qua các tuần đó.
  - A2. Kết thúc giữ sân: `DELETE /clubs/{id}/court-holds/{hid}?from=2027-01-01`. Server đặt `valid_to`, rồi huỷ các booking tương lai **chưa gắn buổi** từ ngày đó; booking đã gắn buổi giữ nguyên.
  - A3. Trong lưới giờ, ô thuộc lịch giữ hiện "Smashers Q7 · giữ cố định" (`club_hold`). Người ngoài không đặt được, nhưng có thể "Ghé giao lưu" nếu buổi đó mở cho khách (UC-07-07).
  - E1. Thiếu quyền, hoặc người tạo không phải Chủ nhiệm → `403 PERMISSION_DENIED`.
  - E2. `valid_to − valid_from` dưới 28 ngày → `422 HOLD_TOO_SHORT`.
- **Quy tắc:** BR-07-15 … BR-07-17. **Màn hình:** `venue-detail` (băng ưu đãi), `explore` (thẻ "CLB giữ sân cố định: giảm 10%"). **API:** `POST/GET/DELETE /clubs/{id}/court-holds`.

### UC-07-06 · Đánh giá sân — P1
- **Actor:** Người chơi đã từng chơi ở sân. **Tiền điều kiện:** có `session_registrations.status = 'checked_in'` ở một buổi có `sessions.venue_id` là venue này, trong vòng 180 ngày.
- **Luồng chính:**
  1. Bấm "Viết đánh giá" → chọn 1–5 sao, nhập nội dung (tối đa 1.000 ký tự), chọn thẻ ("Thảm êm", "Đèn không chói", …).
  2. `PUT /venues/{id}/reviews/me`. Mỗi người có 1 đánh giá cho mỗi venue; gửi lại là sửa đánh giá cũ.
  3. Server tính lại `venues.rating_avg` và `review_count` trong cùng transaction.
  4. Thẻ đánh giá hiện hạng Elo và dòng "Đã check-in 46 buổi tại đây".
- **Ví dụ tính điểm:** phân bố 5★ 231 · 4★ 62 · 3★ 12 · 2★ 5 · 1★ 2 = 312 lượt. Tổng điểm 231×5 + 62×4 + 12×3 + 5×2 + 2×1 = 1.451. Điểm trung bình 1.451 / 312 = 4,65, hiển thị **4,7**.
- **Ngoại lệ:**
  - E1. Chưa từng check-in tại sân → `403 REVIEW_NOT_ELIGIBLE`. Toast "Chỉ người đã check-in tại sân mới viết được đánh giá".
  - E2. `stars` ngoài khoảng 1..5 → `422 INVALID_STARS`.
  - A1. Xoá đánh giá: `DELETE /venues/{id}/reviews/me`, rồi tính lại điểm.
  - A2. Báo cáo đánh giá vi phạm: dùng `reports` (F09/F02).
- **Quy tắc:** BR-07-18, BR-07-19. **Màn hình:** `venue-detail` (mục Đánh giá). **API:** `GET /venues/{id}/reviews`, `PUT/DELETE /venues/{id}/reviews/me`.

### UC-07-07 · Tìm kèo mở (buổi công khai còn slot) — P1
- **Actor:** Người chơi. **Kích hoạt:** `explore?ex=open` (phân đoạn "Kèo mở"), hoặc "Kèo tại sân này".
- **Luồng chính:**
  1. `GET /explore/open-sessions?lat&lng&radius_m=10000&when=tonight|weekend&fits_my_elo=true`.
  2. Server lọc các buổi thoả mãn:
     - `sessions.audience IN ('members_and_guests','public')`, `status = 'open'`, `start_at > now()`.
     - Còn slot (`registered < capacity`), hoặc đầy nhưng còn chỗ trong hàng chờ.
     - Venue nằm trong bán kính (`ST_DWithin`).
     - Nếu `fits_my_elo`: Elo của tôi nằm trong `[elo_min, elo_max]` (null nghĩa là không giới hạn).
     - Truy vấn dùng index `sessions (status, start_at) WHERE audience <> 'club_members'`.
  3. Mỗi thẻ gồm: thời gian, CLB hoặc người tổ chức, sân, khoảng Elo, avatar, số slot `7/8`, phí dự kiến/người (F05 BR-05-23), nút "Xem & giữ slot cuối".
  4. Chạm thẻ → `session-join` (F05 UC-05-05, có kiểm tra Elo theo BR-05-11).
- **Ví dụ (Tuấn Kiệt, Elo 1.420, bật "Hợp Elo của tôi"):**

| Kèo | Khoảng Elo | Slot | Phí | Hợp? |
|---|---|---|---|---|
| Giao lưu thường kỳ Thứ 5 · Tân Phong · T5 19:30 | 1.250 – 1.650 | 7/8 | 65.000 | ✓ |
| Giao lưu tối Thứ Sáu · Rạch Miễu · T6 19:00 | 1.350 – 1.700 | 10/12 | 90.000 | ✓ |
| Hội Cầu Lông IT SG · Thần Sơn · T7 08:00 | 1.200 – 1.500 | 6/8 | 65.000 | ✓ |
| (giả định) kèo 1.500 – 1.800 | 1.500 – 1.800 | — | — | ✗ (thiếu 80) |

- **Thay thế / ngoại lệ:**
  - A1. Không có kèo phù hợp → hiện CTA "Tạo buổi mới và mở slot cho người ngoài CLB" (đi tới `session-create` với `audience = 'members_and_guests'`).
  - A2. Lọc theo nội dung (Đôi nam / Đôi nam nữ): cần thêm trường nội dung cho `sessions` (đề xuất D-07-04).
  - A3. Buổi `audience = 'members_and_guests'` chỉ hiện cho người chưa vào CLB khi CLB có `listed = true`.
  - E1. Thiếu vị trí → sắp theo `start_at`, bỏ lọc bán kính.
- **Quy tắc:** BR-07-20, BR-07-21 (và F05 BR-05-01, BR-05-11). **Màn hình:** `explore` (phân đoạn Kèo mở), `venue-detail`. **API:** `GET /explore/open-sessions`, `GET /venues/{id}/open-sessions`.

### UC-07-08 · Quản lý dữ liệu sân (nhập, cập nhật giá) — P1
- **Actor:** Quản trị hệ thống (`platform.venue.manage`). **Màn hình:** admin nội bộ (không thuộc app mobile).
- **Luồng chính:**
  1. Tạo hoặc sửa `venues`: tên, địa chỉ, `district_code`, toạ độ (`location` Point 4326), `open_hours`, `amenities`, `phone`, `is_partner`. Thêm `courts` (`name`, `surface`, `active`).
  2. Khai báo `pricing_rules` theo `weekday_mask` (bit 1..7 ứng với T2..CN), `start_time`, `end_time`, `price_per_hour`, `is_peak`, `valid_from`, `valid_to`.
  3. Nhập hàng loạt từ CSV qua `POST /admin/venues/import`: chế độ chạy thử (dry-run) trả báo cáo lỗi theo từng dòng, sau đó mới ghi.
  4. Đổi giá: tạo rule mới với `valid_from` trong tương lai và đóng rule cũ bằng `valid_to`. **Không sửa giá của booking đã có**, vì `price_total` là snapshot (BR-07-06).
- **Ví dụ `pricing_rules` của Tân Phong:**

| weekday_mask | start – end | price_per_hour | is_peak |
|---|---|---|---|
| 127 (T2–CN) | 05:00 – 17:00 | 90.000 | false |
| 127 | 17:00 – 22:00 | 120.000 | true |
| 127 | 22:00 – 23:00 | 90.000 | false |

- **Ngoại lệ:**
  - E1. Hai rule chồng giờ trong cùng ngày và cùng hiệu lực → `422 PRICING_RULES_OVERLAP`.
  - E2. Giờ mở cửa có khoảng chưa được rule nào phủ → `422 PRICING_GAP`.
  - E3. Giá cao điểm ≤ giá thường cùng ngày → `422 PEAK_NOT_HIGHER` (CANON).
  - E4. Vô hiệu hoá court còn booking tương lai → `409 COURT_HAS_BOOKINGS`.
- **Quy tắc:** BR-07-04 … BR-07-06, BR-07-22. **API:** `/admin/venues…`.

## 4. Quy tắc nghiệp vụ
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-07-01 | Tìm theo vị trí dùng `ST_DWithin(location, :pt, :radius_m)` trên `geography` (đơn vị mét), sắp xếp theo `ST_Distance`. Bán kính từ 1 đến 50 km, mặc định 10 km | Index GiST trên `venues(location)` |
| BR-07-02 | Toạ độ người dùng chỉ dùng trong request và không lưu. Khoảng cách hiển thị làm tròn tới 0,1 km | NFR-06, CANON "không lưu GPS lâu dài" |
| BR-07-03 | "Còn trống tối nay" nghĩa là tồn tại ít nhất 60 phút liên tục chưa có booking `held/confirmed` trên một court `active`, trong khoảng 17:00–23:00 hôm nay | Định nghĩa kiểm thử được |
| BR-07-04 | Mỗi phút trong giờ mở cửa của mỗi ngày phải được phủ bởi **đúng một** `pricing_rule` đang hiệu lực | Giá luôn xác định |
| BR-07-05 | Giá một booking = Σ giá theo ô 30 phút, với giá ô = `price_per_hour / 2` của rule phủ ô đó. Cao điểm mặc định là 17:00–21:00 (mỗi venue có thể khác, ví dụ Tân Phong 17:00–22:00), và giá cao điểm luôn cao hơn giá thường | CANON, prototype `venue-detail` |
| BR-07-06 | `bookings.price_total` được chốt lúc tạo hold. Đổi giá sau đó không ảnh hưởng booking đã có | Minh bạch |
| BR-07-07 | Booking dùng `tstzrange(start_at, end_at, '[)')` (nửa mở). Các mốc phải là bội số của 30 phút; độ dài 30 phút – 3 giờ cho mỗi court; tối đa 4 court mỗi lần đặt | Prototype: "Tối đa 3 giờ"; nửa mở để 19:30–21:30 và 21:30–23:00 không chồng nhau |
| BR-07-08 | Không đặt trùng sân: `EXCLUDE USING gist (court_id WITH =, period WITH &&) WHERE status IN ('held','confirmed')` | I-03, NFR-08 |
| BR-07-09 | Giữ chỗ hết hạn sau **10 phút**. Ngay trong transaction đặt sân, server chuyển các hold quá hạn của court liên quan sang `expired` trước khi INSERT (hết hạn lười), và có thêm job chạy mỗi phút | Ràng buộc EXCLUDE không tự biết thời gian |
| BR-07-10 | Mỗi user có tối đa 3 hold `held` cùng lúc | Chống giữ chỗ ảo |
| BR-07-11 | Đặt ô giờ cao điểm **thay mặt CLB** yêu cầu `booking.peak_hold`; thành viên nợ > `restrict_debt_over` (300.000) bị chặn | Ma trận quyền F04 |
| BR-07-12 | Chỉ venue `is_partner = true` mới có lưới đặt chỗ; venue khác chỉ có thông tin và "Gọi sân" | README: đặt sân có thanh toán trước là P2 |
| BR-07-13 | App **không thu tiền sân**. Chi phí sân của buổi đi vào `session_expenses` và quỹ CLB (F05, F08); `bookings.price_total` chỉ là số tham khảo | CANON: app không giữ tiền hộ |
| BR-07-14 | Booking `held` chỉ chuyển sang `confirmed` khi người giữ xác nhận hoặc khi một buổi được tạo từ nó. Huỷ buổi thì huỷ booking của buổi đó | Liên kết một – một với `session_courts.booking_id` |
| BR-07-15 | Giữ sân cố định: cùng court, cùng thứ, cùng khung giờ hằng tuần, tối thiểu 4 tuần. Giảm `discount_pct` = 10% trên giá gốc; làm tròn xuống tới đồng | CANON: "Ưu đãi duy nhất: CLB giữ sân cố định được giảm 10%" |
| BR-07-16 | Hệ thống sinh trước booking của lịch giữ cho 8 tuần tới, với `status = 'confirmed'` và `club_id`. Tuần bị xung đột thì báo lỗi, hoặc bỏ qua khi có `skip_conflicts` | Ràng buộc EXCLUDE vẫn áp dụng |
| BR-07-17 | Ô thuộc lịch giữ hiện `club_hold` với người ngoài; người ngoài chỉ vào được qua kèo mở của buổi đó | Prototype "CLB giữ" |
| BR-07-18 | Chỉ người đã check-in ở một buổi tại venue trong 180 ngày mới được đánh giá; mỗi người tối đa 1 đánh giá mỗi venue | Chống đánh giá ảo |
| BR-07-19 | `rating_avg` = AVG(`stars`), hiển thị 1 chữ số thập phân; `review_count` = COUNT. Cả hai được tính lại trong transaction ghi đánh giá | Cache trong ERD |
| BR-07-20 | Kèo mở là `audience <> 'club_members'`, `status = 'open'`, `start_at > now()`, còn slot hoặc còn chỗ hàng chờ. "Hợp Elo của tôi" lọc theo `[elo_min, elo_max]` | Thống nhất với F05 BR-05-01, BR-05-11 |
| BR-07-21 | Thứ tự kèo mở: thời gian bắt đầu tăng dần, rồi khoảng cách tăng dần | Prototype "Tối nay" lên đầu |
| BR-07-22 | Mọi thay đổi `venues`, `pricing_rules` đều ghi nhật ký quản trị nền tảng (không phải `audit_logs` của CLB) | Truy vết giá |

## 5. Trạng thái & luồng

### 5.1 Trạng thái đặt sân (`bookings.status`)
```mermaid
stateDiagram-v2
  [*] --> held: Giữ chỗ, hạn 10 phút
  [*] --> confirmed: Sinh từ lịch giữ cố định
  held --> confirmed: Xác nhận hoặc tạo buổi
  held --> expired: Quá hold_expires_at
  held --> cancelled: Người giữ huỷ
  confirmed --> cancelled: Huỷ buổi hoặc kết thúc lịch giữ
  confirmed --> [*]
  expired --> [*]
  cancelled --> [*]
```

### 5.2 Giữ chỗ đồng thời và tạo buổi
```mermaid
sequenceDiagram
  autonumber
  actor TK as Tuấn Kiệt, BCM
  actor X as Người chơi khác
  participant App
  participant API
  participant DB as PostgreSQL
  TK->>App: Chọn Sân 2, 20:00 đến 21:00
  App->>API: POST bookings, club Smashers Q7
  API->>DB: BEGIN, expire hold quá hạn của Sân 2
  API->>DB: INSERT held, giá 120.000, hạn 10 phút
  DB-->>API: OK
  API-->>App: 201 booking held
  X->>API: POST bookings Sân 2, 20:30 đến 21:30
  API->>DB: INSERT held
  DB-->>API: Vi phạm EXCLUDE
  API-->>X: 409 COURT_UNAVAILABLE
  TK->>App: Điền form và bấm Tạo buổi
  App->>API: POST clubs sessions với booking_ids
  API->>DB: BEGIN, kiểm tra held và chưa hết hạn
  API->>DB: INSERT sessions, session_courts, fund_holds
  API->>DB: UPDATE booking confirmed, session_id
  API->>DB: COMMIT
  API-->>App: 201 session open
```

### 5.3 Sinh booking cho lịch giữ cố định
```mermaid
flowchart TD
  A[Chủ nhiệm gửi lịch giữ: Sân 3 và 4, T5 19:30 đến 21:30] --> B{Kiểm tra 8 tuần tới}
  B -->|Không xung đột| C[Tạo club_court_holds, discount 10]
  B -->|Có tuần xung đột| D{skip_conflicts?}
  D -->|Không| E[409 COURT_UNAVAILABLE kèm danh sách ngày]
  D -->|Có| C
  C --> F[Sinh bookings confirmed, 202.500 mỗi sân mỗi buổi]
  F --> G[Gắn vào buổi lặp của CLB nếu trùng giờ]
  G --> H[Job hằng ngày sinh thêm tuần mới]
```

## 6. Dữ liệu
| Bảng | Cột chính | Ghi chú |
|---|---|---|
| `venues` | `name`, `address`, `district_code`, `location` (geography Point 4326), `open_hours`, `amenities`, `phone`, `rating_avg`, `review_count`, `is_partner` | Index GiST `location`; `pg_trgm` trên `name` |
| `courts` | `venue_id`, `name`, `surface` (`pvc\|wood`), `active` | Đơn vị đặt |
| `pricing_rules` | `weekday_mask`, `start_time`, `end_time`, `price_per_hour`, `is_peak`, `valid_from`, `valid_to` | BR-07-04 |
| `bookings` | `court_id`, `period` (tstzrange), `booked_by`, `club_id`, `session_id`, `status`, `price_total`, `hold_expires_at` | I-03 |
| `club_court_holds` | `club_id`, `court_id`, `weekday`, `start_time`, `end_time`, `discount_pct`, `valid_from`, `valid_to` | UC-07-05 |
| `venue_reviews` | `venue_id`, `user_id`, `stars`, `body` | UC-07-06 |
| `session_courts` | `session_id`, `court_id`, `booking_id` | Liên kết với F05 |
| `sessions` | `venue_id`, `audience`, `elo_min`, `elo_max`, `status`, `start_at`, `capacity` | Kèo mở (UC-07-07) |

**Đề xuất bổ sung ERD:**
| # | Đề xuất | Lý do |
|---|---|---|
| D-07-01 | `bookings.club_court_hold_id uuid`, `bookings.price_base bigint`, `bookings.discount_amount bigint` | Truy vết booking sinh từ lịch giữ; hiển thị 225.000 − 22.500 |
| D-07-02 | `club_court_holds.status text` (`requested\|active\|ended`), `created_by uuid` | Sân đối tác có thể cần duyệt lịch giữ; người tạo |
| D-07-03 | `venue_reviews.tags text[]` và `UNIQUE (venue_id, user_id)` | Thẻ "Thảm êm · 86"; BR-07-18 |
| D-07-04 | `sessions.event_types text[]` | Lọc kèo mở "Đôi nam / Đôi nam nữ" (prototype `explore`) |
| D-07-05 | Bảng `venue_bookmarks (user_id, venue_id)` | Nút "Lưu sân" |
| D-07-06 | `reports.target_type` thêm giá trị `venue_review` | Báo cáo đánh giá vi phạm |
| D-07-07 | `venues.status text` (`active\|closed`) và `venues.photos jsonb` | Venue ngừng hoạt động; nút "Xem ảnh" |
| D-07-08 | Index `bookings (booked_by, status) WHERE status = 'held'` | Đếm hold cho BR-07-10 |

## 7. API

### 7.1 REST (`/api/v1`)
| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/venues?lat&lng&radius_m&q&amenities&max_price&min_rating&available=tonight&cursor` | Công khai | Tìm sân | `RADIUS_TOO_LARGE`, `LOCATION_REQUIRED` |
| GET | `/venues/{id}` | Công khai | Chi tiết, bảng giá hôm nay, lịch giữ của CLB | `VENUE_NOT_FOUND` |
| GET | `/venues/{id}/availability?date&days=1..7` | `venue.view` | Lưới ô 30 phút cho từng court | `VENUE_NOT_BOOKABLE` |
| POST | `/bookings/quote` | `booking.create` | Tạm tính giá cho `items` | `INVALID_SLOT`, `SLOT_OUTSIDE_OPEN_HOURS` |
| POST | `/bookings` | `booking.create` (+ `booking.peak_hold` khi có `club_id` và đặt giờ cao điểm) | Giữ chỗ, có `Idempotency-Key` | `COURT_UNAVAILABLE`, `INVALID_SLOT`, `BOOKING_TOO_LONG`, `BOOKING_IN_PAST`, `HOLD_LIMIT_REACHED`, `VENUE_NOT_BOOKABLE`, `MEMBER_RESTRICTED` |
| GET | `/bookings/{id}` | Người giữ hoặc BCM của CLB | Xem một lần giữ (cả nhóm) | `BOOKING_NOT_FOUND` |
| POST | `/bookings/{id}/confirm` | Người giữ | `held → confirmed` | `BOOKING_EXPIRED` |
| DELETE | `/bookings/{id}` | Người giữ hoặc BCM của CLB | Huỷ | `BOOKING_LINKED_TO_SESSION` (phải huỷ buổi trước) |
| GET | `/me/bookings?status=` | Đăng nhập | Booking của tôi | — |
| POST | `/clubs/{id}/court-holds` | `venue.hold.manage` | Tạo lịch giữ cố định | `COURT_UNAVAILABLE`, `HOLD_TOO_SHORT`, `VENUE_NOT_BOOKABLE` |
| GET | `/clubs/{id}/court-holds` | Thành viên | Danh sách lịch giữ | — |
| DELETE | `/clubs/{id}/court-holds/{hid}?from=` | `venue.hold.manage` | Kết thúc lịch giữ từ một ngày | — |
| GET | `/venues/{id}/reviews?cursor` | Công khai | Danh sách đánh giá, phân bố sao | — |
| PUT | `/venues/{id}/reviews/me` | `venue.review.create` | Tạo hoặc sửa đánh giá | `REVIEW_NOT_ELIGIBLE`, `INVALID_STARS` |
| DELETE | `/venues/{id}/reviews/me` | Tác giả | Xoá đánh giá | — |
| GET | `/explore/open-sessions?lat&lng&radius_m&when&fits_my_elo&cursor` | Đăng nhập | Kèo mở | `LOCATION_REQUIRED` |
| GET | `/venues/{id}/open-sessions` | Đăng nhập | Kèo mở tại một sân | — |
| POST | `/venues/{id}/bookmark` · DELETE | Đăng nhập | Lưu sân (phụ thuộc D-07-05) | — |
| GET | `/me/venue-bookmarks` | Đăng nhập | Sân đã lưu | — |
| POST/PATCH | `/admin/venues`, `/admin/venues/{id}/courts`, `/admin/venues/{id}/pricing-rules` | `platform.venue.manage` | Quản trị dữ liệu sân | `PRICING_RULES_OVERLAP`, `PRICING_GAP`, `PEAK_NOT_HIGHER`, `COURT_HAS_BOOKINGS` |
| POST | `/admin/venues/import?dry_run=true` | `platform.venue.manage` | Nhập CSV | `IMPORT_INVALID` |

Ví dụ lỗi trùng sân:
```json
{ "code": "COURT_UNAVAILABLE", "message": "Sân 2 đã có người giữ trong khung giờ này",
  "details": { "court_id": "…", "conflicts": [{ "start_at": "2026-11-19T20:00:00+07:00", "end_at": "2026-11-19T21:00:00+07:00" }] } }
```

### 7.2 Realtime (giờ trống của sân)
- **Kênh:** WebSocket `venue:{id}:availability:{date}`. Dự phòng: SSE `GET /venues/{id}/availability/stream?date=`.
- **Sự kiện:** `availability.changed { court_id, start_at, end_at, status }`, phát khi booking được giữ, xác nhận, huỷ hoặc hết hạn. Độ trễ dưới 2 giây (NFR-04).
- **Kèo mở:** kênh slot của buổi là `session:{id}` (F05 §7.2).

## 8. Thông báo & sự kiện
| Sự kiện | Người nhận | `notifications.type` | Nội dung mẫu |
|---|---|---|---|
| Hold sắp hết hạn (còn 2 phút) | Người giữ | `booking_hold_expiring` | "Sân 2 · 20:00 còn 2 phút giữ chỗ" |
| Hold hết hạn | Người giữ | `booking_hold_expired` | "Đã hết giữ chỗ Sân 2 · 20:00" |
| Booking được xác nhận | Người giữ; sân đối tác (email/webhook) | `booking_confirmed` | "Đã đặt Sân 3 & 4 · 19:30–21:30 · 19/11" |
| Lịch giữ có tuần xung đột | Chủ nhiệm | `court_hold_conflict` | "Tuần 24/12 Sân 3 đã có người đặt" |
| Kèo mới hợp Elo gần bạn | Người chơi bật thông báo kèo | `open_session_nearby` | "Kèo tối nay 19:30 Tân Phong · Elo 1.250 – 1.650 · còn 1 slot" |

Sự kiện miền: `booking.held`, `booking.confirmed`, `booking.cancelled`, `booking.expired`, `court_hold.created`, `venue.review.changed`.

## 9. Trường hợp biên & NFR riêng
| Tình huống | Xử lý |
|---|---|
| **Hai người cùng giữ một ô** | Ràng buộc EXCLUDE (I-03): đúng một INSERT thành công, người kia nhận `409 COURT_UNAVAILABLE`. Kiểm thử tải: 20 yêu cầu song song vào cùng ô thì có đúng 1 `held` |
| **Đặt chồng một phần** (20:00–21:00 so với 20:30–21:30) | `&&` trên `tstzrange` bắt được mọi phần giao. Khung chạm mép (21:00 nối 21:00) không bị coi là trùng vì dùng `'[)'` |
| **Hold quá hạn nhưng job chưa chạy** | Hết hạn lười trong transaction đặt sân (BR-07-09), nên ô không bị khoá oan |
| **Đặt nhiều sân cho một buổi** (sân 3 & 4) | Một transaction cho mọi `items`; chỉ cần một sân trùng là rollback toàn bộ |
| **Gửi lại vì mạng chập chờn** | `Idempotency-Key` lưu 24 giờ |
| **Lệch đồng hồ thiết bị** | Đếm ngược hold tính theo `hold_expires_at` của server trừ `server_now` (header `Date`). Cột "đã qua" trong lưới cũng tính theo giờ server |
| **Mất mạng khi đang chọn ô** | Không cho giữ chỗ offline; lưới hiện từ cache kèm nhãn "có thể đã thay đổi" |
| **Đổi giá giữa chừng** | Báo giá có `quote_id` hiệu lực 10 phút. Nếu giá lúc INSERT khác báo giá thì trả `409 PRICE_CHANGED` kèm giá mới |
| **Venue đổi giờ mở cửa** | Booking ngoài giờ mới vẫn giữ nguyên; quản trị nhận cảnh báo danh sách booking bị ảnh hưởng |
| **Múi giờ** | Mốc giờ cao điểm (mặc định 17–21h, Tân Phong 17–22h) diễn giải theo `Asia/Ho_Chi_Minh`; `period` lưu `timestamptz` |
| **Hiệu năng** | `GET /venues` p95 dưới 300 ms với 5.000 venue; availability của một venue (6 sân × 36 ô) dưới 100 ms, cache Redis 30 giây và xoá cache khi có sự kiện booking |

## 10. Tiêu chí chấp nhận
F07 là P1, không có UC P0. Các kịch bản dưới đây dùng cho kiểm thử P1, mỗi UC 2 kịch bản.

**UC-07-01**
- *Given* vị trí gần 12 Nguyễn Thị Thập và bán kính 5 km, *When* tìm sân, *Then* chỉ có Sân Cầu Lông Tân Phong (1,2 km).
- *Given* bán kính 10 km và lọc "Dưới 100.000 ₫", *When* tìm, *Then* kết quả là Tân Phong (90.000) và Kỳ Hòa (80.000), sắp theo khoảng cách.

**UC-07-02**
- *Given* mở chi tiết Tân Phong, *When* trang tải, *Then* thấy giá thường 90.000 ₫/h (05:00–17:00 · 22:00–23:00), cao điểm 120.000 ₫/h (17:00–22:00), và điểm 4,7 (312).
- *Given* một venue không phải đối tác, *When* mở chi tiết, *Then* không có lưới đặt chỗ, chỉ có "Gọi sân".

**UC-07-03**
- *Given* Sân 2 trống 20:00–21:00, *When* giữ chỗ, *Then* có booking `held` với `price_total = 120.000` và `hold_expires_at = now + 10 phút`.
- *Given* booking đó còn hiệu lực, *When* người khác giữ Sân 2 20:30–21:30, *Then* nhận `409 COURT_UNAVAILABLE`.
- *Given* booking `held` đã quá hạn 1 phút và job chưa chạy, *When* người khác giữ đúng ô đó, *Then* thành công, và booking cũ chuyển `expired`.

**UC-07-04**
- *Given* hold Sân 2 20:00–21:00 còn hiệu lực, *When* tạo buổi từ hold đó, *Then* booking `confirmed` với `session_id`, có `session_courts.booking_id`, và dòng tiền sân gợi ý là 120.000.
- *Given* hold đã hết hạn, *When* bấm tạo buổi, *Then* nhận `410 BOOKING_EXPIRED`, và không có `sessions` nào được tạo.

**UC-07-05**
- *Given* Smashers Q7 giữ sân 3 & 4, Thứ Năm 19:30–21:30 trong 8 tuần, *When* tạo lịch giữ, *Then* có 16 booking `confirmed`, mỗi booking 202.500 (225.000 − 10%).
- *Given* ngày 24/12 Sân 3 đã có người đặt, *When* tạo lịch giữ không có `skip_conflicts`, *Then* nhận `409 COURT_UNAVAILABLE` với `conflicts` chứa `2026-12-24`, và không tạo bản ghi nào.

**UC-07-06**
- *Given* Bích Phương từng check-in tại Tân Phong, *When* gửi 5 sao, *Then* `review_count` tăng 1 và `rating_avg` được tính lại.
- *Given* một người chưa từng check-in tại sân, *When* gửi đánh giá, *Then* nhận `403 REVIEW_NOT_ELIGIBLE`.

**UC-07-07**
- *Given* Tuấn Kiệt (1.420) bật "Hợp Elo của tôi", *When* mở Kèo mở, *Then* thấy 3 kèo (Tân Phong 7/8, Rạch Miễu 10/12, Thần Sơn 6/8), và kèo tối nay lên đầu.
- *Given* một kèo có khoảng Elo 1.500 – 1.800, *When* lọc theo Elo của Tuấn Kiệt, *Then* kèo đó không xuất hiện; tắt bộ lọc thì kèo xuất hiện.

**UC-07-08**
- *Given* rule 17:00–21:00 đã tồn tại, *When* thêm rule 20:00–22:00 cùng ngày và cùng hiệu lực, *Then* nhận `422 PRICING_RULES_OVERLAP`.
- *Given* tạo rule giá mới từ 01/12, *When* lưu, *Then* booking đã có trước 01/12 giữ nguyên `price_total`.

## 11. Câu hỏi mở
1. **Mâu thuẫn tiền sân buổi tối nay:**
   - CANON tính 2 sân × 2 giờ × 120.000 = 480.000.
   - Theo `pricing_rules`, khung 19:30–21:30 cho 2 sân là 450.000, vì ô 21:00–21:30 là giờ thường.
   - Nếu áp ưu đãi giữ cố định mà CANON nói Smashers đang hưởng, con số là 405.000.
   - Cần chốt số mẫu, và F05 cũng ghi nhận vấn đề này (câu hỏi mở 2).
2. **Lịch giữ của Smashers:** `venue-detail` ghi sân 3 & 4, 19:30–21:30, các tối T3 · T5 · T7 · CN. Nhưng CANON có buổi Thứ 7 22/11 lúc 07:00–09:00 ở sân 1 & 2, và calendar có Chủ nhật 07:00. Cần thống nhất.
3. **"Dưới 100.000 ₫":** so với giá thường hay giá của khung giờ đang lọc? Nếu theo giờ cao điểm tối nay thì không sân nào trong CANON đạt.
4. **Thời hạn giữ chỗ** (10 phút) và **số hold tối đa** (3): cần PO chốt. Chính sách huỷ booking `confirmed` sát giờ là của sân, app hiện chỉ cảnh báo.
5. **Sân đối tác có cần duyệt lịch giữ cố định không** (D-07-02)? Nếu cần thì kênh duyệt là gì khi web cho chủ sân mới ở P2?
6. **Đặt sân cá nhân** (không có `club_id`): có kiểm tra nợ ở bất kỳ CLB nào không? Đề xuất là không.
7. **Dữ liệu prototype lệch:**
   - Phí kèo IT SG là 60.000 ở `calendar` nhưng 65.000 ở `explore`.
   - Kèo "Bạc – Vàng" ở Kỳ Hòa 17:30 tối nay có trong `calendar` (khoảng Elo hợp với Tuấn Kiệt) nhưng không có trong danh sách 3 kèo ở `explore`.
8. **Khoá quyền mới** `venue.review.create`, `venue.hold.manage`, `platform.venue.manage`: cần F04 xác nhận. Cần phân biệt với `booking.peak_hold` hiện có.
