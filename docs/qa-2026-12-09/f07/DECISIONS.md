# F07 Sân & đặt sân: các quyết định khi spec chưa rõ (09/12/2026)

Nhánh `f07-booking-2026-12-09`. Mỗi mục ghi chỗ spec (docs/spec/features/F07-venues-booking.md, API-CATALOG) để ngỏ hoặc mâu thuẫn, và lựa chọn đã làm.

## Dữ liệu và giá

1. **Giờ cao điểm Tân Phong là 17–22h** (theo CANON), ba sân còn lại là 17–21h, mở cửa 05–23h. Vì vậy ví dụ "19:30–21:30 = 202.500 ₫" trong spec không khớp CANON: 19:30–21:30 ở Tân Phong có giá 240.000 ₫/sân. Ví dụ 202.500 ₫ được tái hiện bằng khung 20:30–22:30 (test `test_bookings_api`).
2. **Sân đối tác**: Tân Phong, Thần Sơn, Rạch Miễu là `is_partner = true`. Kỳ Hòa không phải đối tác, nên màn chi tiết hiện thẻ "Sân chưa nhận đặt trong app" kèm số điện thoại.
3. Cột `bookings.period` là cột sinh (`tstzrange(start_at, end_at, '[)')`). Ràng buộc EXCLUDE (btree_gist) chỉ áp dụng khi `status IN ('held','confirmed')`, nên đơn đã huỷ hoặc hết hạn không chặn khung giờ.
4. **Điểm đánh giá**: `venues.rating_base` lưu phân bố sao nhập từ nguồn ngoài (CANON 313 lượt…). Điểm hiển thị gộp phân bố này với đánh giá trong app.
5. "Dưới 100k" (`max_price`) so với **giá giờ thường**. `available=tonight` được lọc trên từng trang kết quả.
6. Availability **không cache Redis**, vì mỗi ô có cờ `mine` riêng cho từng người xem. Màn hình được làm mới qua WS `venue:{id}:availability:{date}`.

## Giữ chỗ và xác nhận

7. Một lần `POST /bookings` có thể gồm nhiều sân và tạo một `group_id`. Xác nhận hoặc huỷ áp dụng cho cả nhóm. **Giới hạn 3 lượt giữ chỗ đang mở** tính theo số nhóm, không theo số sân.
8. Spec có nhắc `quote_id`; thay bằng `expected_total` gửi kèm `POST /bookings`. Nếu giá đã đổi, server trả 409 `PRICE_CHANGED` với giá mới, và sheet giữ chỗ cập nhật giá cho người dùng bấm lại.
9. Hết hạn giữ chỗ được xử lý hai lớp: lazy (mỗi lần đọc hoặc ghi) và cron `booking_hold_expire` mỗi phút ở giây 55. Đếm ngược ở FE tính theo `server_now` để không lệch đồng hồ máy.
10. Đặt cho CLB cần `booking.create`. Riêng khung cao điểm cần thêm `booking.peak_hold`. Đơn của CLB không có bước "xác nhận" ở màn giữ chỗ: người đặt bấm "Tạo buổi ngay" để gắn đơn vào buổi (POST /clubs/{id}/sessions với `booking_ids`).
11. Huỷ buổi: các đơn do buổi tự đặt sẽ bị huỷ. Đơn sinh từ giữ sân cố định chỉ được gỡ liên kết (khung giờ vẫn là của CLB). Không hỗ trợ tạo buổi lặp (rrule) từ đơn đặt sân. Sửa giờ buổi đã gắn đơn (UC-07-04 A3) chưa làm.
12. `booking_confirmed` không gửi cho các lượt sinh tự động từ giữ sân cố định (`source = court_hold`) để tránh 8 thông báo cùng lúc.

## Giữ sân cố định cho CLB

13. Tạo và kết thúc giữ sân cần quyền `venue.hold.manage` (chỉ Chủ nhiệm) và **step-up L1** theo ma trận F04, với purpose `court_hold.manage:{club_id}`.
14. Thời hạn tối thiểu 28 ngày (`HOLD_TOO_SHORT`). Lịch được sinh trước **8 tuần** và job `court_hold_extend` chạy hằng ngày để gia hạn. Gặp tuần trùng thì trả 409 `COURT_UNAVAILABLE` kèm danh sách ngày, và FE cho chọn "Bỏ qua các tuần trùng" (`skip_conflicts`). Job gia hạn **lặng lẽ bỏ qua** tuần đã bị người khác đặt, không có thông báo `court_hold_conflict`.
15. Kết thúc giữ sân: `valid_to = from − 1 ngày` (mặc định là hôm nay). Các lượt tương lai chưa gắn buổi bị huỷ, các lượt đã gắn buổi được giữ nguyên.

## Đánh giá, lưu sân, kèo mở

16. Chỉ người đã **check-in tại sân trong 180 ngày** mới viết được đánh giá (`REVIEW_NOT_ELIGIBLE` 403). `PUT` thay toàn bộ nội dung, kể cả tags, và trả 201 khi tạo mới, 200 khi sửa. Mỗi người có một đánh giá cho mỗi sân.
17. Endpoint GET "công khai" (`/venues`, availability, reviews, open-sessions) vẫn cần đăng nhập và đã onboard, cho nhất quán với `/venues` hiện có.
18. `GET /explore/open-sessions` và `/venues/{id}/open-sessions` dùng cursor dạng offset, sắp xếp theo giờ bắt đầu rồi khoảng cách. Có `radius_m` mà thiếu vị trí thì trả `LOCATION_REQUIRED`.
19. Thêm ngoài catalog: `GET /bookings/{id}`, `GET /me/venue-bookmarks`, và `POST/DELETE /venues/{id}/bookmark` (D-07-05), vì FE cần chúng.

## Quản trị nền tảng

20. `platform.venue.manage` dùng biến môi trường `PLATFORM_ADMIN_EMAILS` (danh sách email). Dấu vết thao tác là log structlog. Chỉ làm `POST /admin/venues/import` (CSV, `dry_run`). Các API POST/PATCH `/admin/venues…` khác chưa làm vì không nằm trong 17 dòng của catalog F07.

## FE

21. Lưới chọn giờ: tối đa 6 ô (3 giờ) liền nhau trên một sân. Chạm vào ô kề bên để kéo dài, chạm vào ô ở mép để thu ngắn. Tổng tiền tạm tính trên thanh dưới cộng giá từng ô; giá thật lấy từ `POST /bookings/quote` trong sheet giữ chỗ.
22. "Đặt cho" trong sheet liệt kê các CLB tôi quản lý buổi (`managedClubsProvider`). Nếu không có quyền đặt cho CLB thì server trả lỗi và lỗi hiện ngay trong sheet.
23. Trên màn hình nhỏ, nhãn nút xác nhận rút còn "Xác nhận" và nút tạo buổi còn "Tạo buổi ngay" để không bị cắt chữ.

## Screenshots (390×844, Asia/Ho_Chi_Minh, QA stack bh_qa · :8130 · :8194)

| # | Màn |
|---|---|
| 01–03 | Chi tiết sân Tân Phong: lưới trống theo sân × 30', chọn Sân 2 19:00–20:00 |
| 04 | Sheet giữ chỗ (giá server, đặt cho tôi hoặc CLB) |
| 05, 05b | Màn giữ chỗ đếm ngược 10', sheet huỷ giữ chỗ |
| 06–07 | Đã xác nhận, "Đơn đặt sân" |
| 08–10, 18–19 | Đánh giá: tổng hợp, "chỉ người đã check-in", tất cả đánh giá, sheet viết và kết quả đã lưu (Minh Hoàng) |
| 11 | Sân đã lưu |
| 12 | Sân không phải đối tác (Kỳ Hòa): thẻ gọi sân |
| 13 | Hồ sơ: lối vào "Đơn đặt sân" và "Sân đã lưu" |
| 14–17 | Giữ sân cố định (Chủ nhiệm Smashers Q7): danh sách trống, form, step-up OTP, danh sách có lượt giữ −10% |
