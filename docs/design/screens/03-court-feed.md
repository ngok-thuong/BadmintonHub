# 03 — Sân cầu & Bảng tin CLB

Nguồn: Google Stitch, project `3821463572234138015`. Nhóm gồm 5 màn: Khám phá/Bản đồ sân, Chi tiết sân & Đặt lịch, Bảng tin CLB, Tạo bài viết, Chi tiết bài viết.
Stack đích: Flutter (Riverpod, go_router, dio, freezed) + FastAPI / PostgreSQL / PostGIS.

> Quy ước thuật ngữ đề xuất (UI đang dùng "sân" cho cả hai nghĩa):
> - **Venue** = cơ sở/cụm sân (VD: "Sân Cầu Lông Tân Phong", có địa chỉ, toạ độ, tiện ích, đánh giá).
> - **Court** = sân con đánh số trong venue (VD: "Sân 3"), là đơn vị đặt lịch.

---

### Khám phá & Bản đồ sân cầu (`2b22423088fa4c46acaa74756b279b79`)

- **Mục đích & người dùng**
  - Người chơi (member/khách) tìm sân gần vị trí hiện tại, so sánh giá, tình trạng trống, tiện ích rồi vào đặt sân.
  - Shell `mobile_tab` (có bottom nav). Đối tượng chính: mọi người dùng đã đăng nhập; có thể mở cho khách chưa đăng nhập (chỉ xem).
- **Bố cục**
  1. Header cố định: logo SmashClub + tiêu đề "Khám Phá & Bản Đồ Sân Cầu", nút tìm kiếm, chuông thông báo (chấm xanh), avatar.
  2. Ô tìm kiếm "Tìm sân cầu lông, địa chỉ, quận huyện..." + nút bộ lọc chuyên sâu (`tune`).
  3. Dải chip lọc cuộn ngang: "Gần tôi < 5km" (đang chọn), "Đang còn sân trống", "Thảm chuẩn BWF", "Đỗ xe ô tô", "Giá < 100k/h".
  4. Thanh khu vực "Khu vực TP. Hồ Chí Minh" + badge "42 sân" + toggle Bản đồ / Danh sách.
  5. Bản đồ (h-56): vị trí GPS người dùng (chấm xanh nhấp nháy), 3 pin sân có nhãn giá/trạng thái ("80k • 3 sân" đang chọn, "90k • 1 trống", "Hết sân"), badge "Quét bán kính 8km", nút `my_location`.
  6. "Sân nổi bật gần bạn" — hero card: ảnh, pill "Còn 3 sân trống tối nay", rating 4.8 (128), banner "SÂN ĐỐI TÁC SMASHPAY · -10% Trừ Ví", tên, địa chỉ + khoảng cách 2.4 km, giá "80k - 110k /giờ", tag (8 Sân tiêu chuẩn, Thảm PVC Yonex, Bãi đỗ ô tô, Tắm nóng lạnh), nút chỉ đường + "Xem chi tiết & Đặt sân".
  7. "Sân cầu lông lân cận" (Sắp xếp: Gần nhất): danh sách card ngang (thumbnail + badge khoảng cách, badge trống/hết, rating, tên, địa chỉ, "6 sân • Trần 11m", giá/h, nút "Đặt sân"/"Đặt mai", dải tiện ích + chevron).
  8. Bottom nav 5 tab.
- **Component tái sử dụng**
  - `AppTopBar` (biến thể có logo + eyebrow "SmashClub"), `NotificationBellButton`, `UserAvatarButton`.
  - `VenueSearchField` (có trailing `FilterButton`), `FilterChipBar` / `AppFilterChip` (leading icon hoặc dot).
  - `ViewModeToggle` (segmented Map/List), `RegionHeader` + `CountBadge`.
  - `VenueMapView` (wrapper map), `VenuePriceMarker` (nhãn giá + trạng thái: selected / available / sold_out), `UserLocationMarker`, `MapRadiusBadge`, `RecenterButton`.
  - `FeaturedVenueCard`, `VenueListTile` (`VenueCompactCard`), `AvailabilityBadge`, `RatingBadge`, `DistanceBadge`, `AmenityTag` / `AmenityStrip`, `SmashPayPartnerBanner`, `PriceRangeText`.
  - `SectionHeader` (icon + title + trailing action).
- **Dữ liệu hiển thị → entity/field**
  - `Venue`: `id: uuid`, `name: String` ("Sân Cầu Lông Tân Phong"), `address_line: String`, `ward: String`, `district: String` ("Quận 7"), `city: String`, `location: geography(Point)` → `lat/lng: double`, `cover_image_url: String`, `court_count: int` (8), `ceiling_height_m: double` (11), `mat_type/brand: String` ("PVC Yonex", "Victor"), `is_bwf_certified: bool`, `price_min/price_max: int` (VND/giờ, 80.000–110.000), `rating_avg: double` (4.8), `rating_count: int` (128), `is_smashpay_partner: bool`, `wallet_discount_pct: int` (10), `amenities: List<AmenityCode>` (parking_car, hot_shower, anti_glare_light, stringing, canteen, air_con, shuttle_machine, shuttle_retail).
  - Trường tính toán (response DTO, không lưu): `distance_km: double` (2.4), `available_courts_tonight: int` (3 / 1 / 0), `availability_status: enum {available, few_left, sold_out}`, `next_available_date: date?` (để hiển thị "Đặt mai").
  - `RegionSummary`: `region_name: String`, `venue_count: int` (42).
  - `VenueFilter` (client state, freezed): `radius_km`, `only_available: bool`, `bwf_only: bool`, `has_car_parking: bool`, `max_price_per_hour: int`, `sort: enum {distance, rating, price}`, `q: String`, `bbox?`.
- **Hành động & điều hướng**
  - Gõ tìm kiếm → `GET /api/v1/venues?q=&lat=&lng=&radius_km=&...` (debounce 300ms); có thể thêm `GET /api/v1/venues/suggest?q=` cho autocomplete địa chỉ/quận.
  - Chip lọc / bottom sheet "Bộ lọc chuyên sâu" → cập nhật `VenueFilter` → refetch.
  - Kéo/zoom bản đồ → `GET /api/v1/venues/map?bbox=minLng,minLat,maxLng,maxLat&date=` (trả marker nhẹ: id, lat, lng, price_min, available_count).
  - Tap pin → highlight + hiện preview card (bottom sheet) → `/venues/:venueId`.
  - `my_location` → xin quyền vị trí (geolocator) và recenter.
  - Toggle Bản đồ/Danh sách → state local (ẩn map).
  - "Chỉ đường" → mở Google Maps/Apple Maps qua `url_launcher` (deep link `geo:` / `comgooglemaps://`).
  - "Xem chi tiết & Đặt sân", tap card, "Đặt sân" → `context.push('/venues/:venueId')`; "Đặt mai" → `/venues/:venueId?date=<tomorrow>`.
  - Chuông → `/notifications`; avatar → `/profile`.
- **Quy tắc nghiệp vụ suy ra**
  - Tìm theo bán kính từ vị trí người dùng (mặc định 5km; badge nói 8km), sắp xếp mặc định theo khoảng cách.
  - "Còn sân trống" tính theo khung "tối nay" (giờ cao điểm hiện tại → cuối ngày), = số court còn ít nhất một slot trống.
  - Sân hết slot hôm nay → CTA đổi thành "Đặt mai" (gợi ý ngày gần nhất còn trống).
  - Venue có thể là đối tác SmashPay → giảm 10% khi thanh toán bằng ví (ưu đãi gắn với venue, không phải toàn hệ thống).
  - Giá theo giờ, dạng khoảng (min–max) do giá thay đổi theo khung giờ (giờ thường/giờ vàng).
  - "Sân nổi bật / Được yêu thích nhất" → có tiêu chí xếp hạng (rating × lượt đặt) hoặc vị trí quảng cáo/đối tác.
- **Trạng thái còn thiếu**
  - Chưa cấp/bị từ chối quyền vị trí (fallback: chọn khu vực thủ công, sort theo rating).
  - Loading map tiles / skeleton list; không có kết quả theo bộ lọc (empty + nút xoá bộ lọc); lỗi mạng/retry.
  - Preview khi tap pin (bottom sheet) chưa được thiết kế; cluster marker khi zoom out.
  - Màn kết quả tìm kiếm & bottom sheet bộ lọc chuyên sâu chưa có.
  - Trạng thái tab đang active ở bottom nav không được tô.
- **Vấn đề / điểm chưa nhất quán**
  - Bottom nav: tab "Cộng đồng" dùng icon `explore` và `data-path="kham-pha-ban-do-san-cau"` → màn khám phá sân bị gán vào tab Cộng đồng, trong khi màn Bảng tin cũng là "Cộng đồng" (`groups`, `cong-dong`). Cần quyết định: bản đồ sân nằm ở đâu (tab riêng, hay sub-tab trong Cộng đồng, hay vào từ Trang chủ). Icon tab cũng khác giữa các màn (`grid_view` vs `home`).
  - Chip "Gần tôi < 5km" nhưng badge "Quét bán kính 8km", và danh sách có sân 5.8 km, 7.5 km.
  - "42 sân" không rõ là 42 venue hay 42 court.
  - Dữ liệu Tân Phong lệch với màn chi tiết: địa chỉ "Nguyễn Thị Thập, P. Tân Phong" vs "Số 12 Tân Phú, P. Tân Phú"; giá "80k - 110k" vs "80.000₫ - 120.000₫"; rating 4.8 (128) vs 4.8 (142 lượt); ưu đãi "-10% Trừ Ví" vs "Hoàn 5k/h vào ví" (+ -10% ở CTA).
  - Format giá trộn "80k", "90.000đ", "₫" — cần một `formatVnd()` thống nhất.
  - Header có nút search trùng với ô search trong trang.
  - Pin map không khớp vị trí/khoảng cách với danh sách (Kỳ Hoà Q10 5.8km nằm gần user hơn pin Tân Phong 2.4km) — chỉ là mock tĩnh.

---

### Chi tiết sân cầu & Đặt lịch (`1e20ee12b0664633b9d1b7abb757ca33`)

- **Mục đích & người dùng**
  - Người chơi xem thông tin venue, chọn ngày → court → khung giờ và đặt sân, thanh toán bằng ví SmashPay; hoặc tham gia/tạo kèo giao lưu tại sân.
  - Trưởng nhóm/Ban liên lạc CLB dùng để giữ chỗ cho CLB ("CLB Smashers Q7 đang giữ chỗ") và tạo giao lưu.
  - Shell `mobile_stack` (không có bottom nav, có back).
- **Bố cục**
  1. Header: back, tiêu đề, bookmark (lưu địa điểm), share, more.
  2. Hero gallery h-72: ảnh (1/5 ảnh), pill "Đang hoạt động (6/8 sân)", badge "BWF Grade 1", badge "Đối tác SmashPay Instant", rating "4.8 (142 lượt)".
  3. Card hồ sơ venue: tên, địa chỉ, "Cách bạn 2.4 km • ~8 phút di chuyển bằng xe máy", nút "Chỉ đường Maps" + "Gọi quản lý sân", banner giá niêm yết "80.000₫ - 120.000₫ /giờ" + pill "Hoàn 5k/h vào ví".
  4. "Tiện ích tiêu chuẩn thi đấu" (8 dịch vụ): lưới 2 cột (8 Sân PVC 4.5mm, Trần cao 10m, Đèn LED chống lóa, Đỗ ô tô & xe máy miễn phí, Căng vợt Yonex 15p, Tắm nóng lạnh).
  5. "Lưới đặt sân trực tiếp" + "Cập nhật tức thì": dải chọn ngày (Hôm nay T4,25 "Còn 4 slot"; Ngày mai T5,26 "Còn 12 slot"; 27/10 "Còn 9 slot"; 28/10 "Hết giờ vàng"; 29/10 "Còn 15 slot").
  6. Tab chọn court: Sân 1, 2, 3 (đang chọn), 4, "Sân 5-8" + ghi chú "Sân 3 là sân yêu thích của CLB Smashers Q7 (Ánh sáng thuận tay)".
  7. Danh sách slot: 17:00–18:00 (đã đặt, khoá), 18:00–19:30 (đã đặt), 19:30–21:30 (CLB giữ chỗ, nút "Ghé giao lưu"), 21:30–23:00 (ĐANG CHỌN, "Khung giờ vàng muộn • 80.000₫/h (Tổng: 120.000₫)", 120k).
  8. "Kèo giao lưu tại sân này" + "Xem tất cả": card kèo (host avatar, "Kèo Giao Lưu Smashers Q7", "Trình độ B- / C", "Sân 3 • Hôm nay, 19:30 - 21:30", "Chỉ còn 1 slot", avatar stack +4, "7/8 tay vợt", "~45.000₫ / người", CTA "Tham gia giao lưu ngay (Ví SmashPay giữ chỗ)").
  9. "Đánh giá từ cộng đồng cầu thủ" (4.8/5.0): 2 review (tên + CLB, "Đã chơi 14 trận tại đây"/"Thành viên năng nổ", sao, nội dung).
  10. Sticky bottom bar: tóm tắt "Sân 3 • 21:30 - 23:00 (1.5h)", giá gạch 120.000₫ → 108.000₫; nút "Tạo giao lưu" (4/12) + "Đặt sân & SmashPay (-10%)" (8/12).
- **Component tái sử dụng**
  - `StackAppBar` (back + actions), `ImageGalleryHeader` (PageView + counter "1/5"), `LiveStatusPill`, `CertificationBadge`, `SmashPayPartnerBadge`, `RatingBadge`.
  - `VenueProfileCard`, `ActionButtonPair` (`DirectionsButton`, `CallButton`), `PriceBanner` + `CashbackPill`.
  - `AmenityGrid` / `AmenityTile` (icon, title, subtitle).
  - `DateStripPicker` / `DateChip` (label, ngày, `remaining_slots` hoặc cảnh báo), `CourtSegmentedTabs`, `CourtNoteText`.
  - `TimeSlotTile` với biến thể `booked`, `clubHold`, `available`, `selected` (+ `peak` tag).
  - `OpenMatchCard` (dùng chung với Bảng tin), `AvatarStack`, `SlotCountBadge`, `CostSplitText`.
  - `ReviewCard`, `StarRating`, `InitialsAvatar`.
  - `BookingSummaryBar` (sticky bottom), `PrimaryWalletButton`.
- **Dữ liệu hiển thị → entity/field**
  - `Venue` (chi tiết): thêm `images: List<String>` (5), `phone: String`, `is_open_now: bool`, `active_courts: int` (6) / `court_count: int` (8), `certification: String?` ("BWF Grade 1"), `cashback_per_hour: int` (5.000), `wallet_discount_pct: int` (10), `amenities: List<VenueAmenity{code, title, subtitle}>`, `is_bookmarked: bool` (theo user).
  - `TravelEstimate` (tính): `distance_km: double`, `eta_minutes: int` (8), `mode: motorbike`.
  - `Court`: `id`, `venue_id`, `name/number: String` ("Sân 3"), `mat_spec: String` ("PVC 4.5mm"), `note: String?` ("Ánh sáng thuận tay"), `is_active: bool`.
  - `DayAvailability`: `date: date`, `remaining_slots: int`, `peak_sold_out: bool` ("Hết giờ vàng").
  - `TimeSlot` (response): `court_id`, `start_at/end_at: DateTime`, `duration_min: int` (60/90/120), `status: enum {available, booked, club_hold, blocked}`, `price_per_hour: int` (80.000), `total_price: int` (120.000), `price_tier: enum {normal, peak, late_peak}`, `held_by_club: ClubRef?` (Smashers Q7), `open_match_id: uuid?`.
  - `Booking`: `id`, `user_id`, `court_id`, `club_id?`, `time_range: tstzrange`, `subtotal: int` (120.000), `discount: int` (12.000), `total: int` (108.000), `cashback: int` (7.500 = 5k × 1.5h), `payment_method: enum {smashpay_wallet, ...}`, `status: enum {pending_payment, confirmed, cancelled, completed}`, `hold_expires_at`.
  - `OpenMatch` (kèo giao lưu): `id`, `host_club_id`/`host_user_id`, `title`, `venue_id`, `court_ids: List`, `start_at/end_at`, `skill_min/skill_max: String` ("B-"/"C"), `capacity: int` (8), `joined_count: int` (7), `participants: List<UserBrief>`, `estimated_fee_per_person: int` (45.000), `status: enum {open, full, closed, cancelled}`.
  - `VenueReview`: `id`, `venue_id`, `user: UserBrief{name, club_name, initials/avatar}`, `rating: double` (5 / 4.5), `content: String`, `matches_played_here: int` (14), `user_badge: String?` ("Thành viên năng nổ"), `created_at`.
- **Hành động & điều hướng**
  - Bookmark → `POST/DELETE /api/v1/venues/{id}/bookmark`; Share → `share_plus` với deep link `https://.../venues/{id}`; More → báo cáo sai thông tin.
  - "Chỉ đường Maps" → `url_launcher`; "Gọi quản lý sân" → `tel:`.
  - Mở màn: `GET /api/v1/venues/{id}`; `GET /api/v1/venues/{id}/availability?from=&days=5` (dải ngày); `GET /api/v1/venues/{id}/slots?date=2023-10-25&court_id=` (lưới slot).
  - Realtime "Cập nhật tức thì" → `WS /api/v1/ws/venues/{id}/slots?date=` (hoặc SSE) push thay đổi trạng thái slot.
  - Chọn slot → state local (có thể nhiều slot liền kề) → tính giá: `POST /api/v1/bookings/quote` {court_id, start_at, end_at, payment_method} → subtotal/discount/cashback.
  - "Đặt sân & SmashPay (-10%)" → `POST /api/v1/bookings` (tạo hold `pending_payment`) → `POST /api/v1/bookings/{id}/pay` (trừ ví, Idempotency-Key) → `/bookings/:id` (xác nhận) hoặc bottom sheet xác nhận PIN ví.
  - "Tạo giao lưu" → `/open-matches/new?venue_id=&court_id=&start=&end=` → `POST /api/v1/open-matches` (kèm đặt sân).
  - "Ghé giao lưu" (slot CLB giữ) → `/open-matches/:id`.
  - "Tham gia giao lưu ngay" → `POST /api/v1/open-matches/{id}/join` (giữ tiền ví: hold/escrow) ; "Xem tất cả" → `GET /api/v1/venues/{id}/open-matches`.
  - Reviews: `GET /api/v1/venues/{id}/reviews?cursor=`; viết review `POST /api/v1/venues/{id}/reviews` (chưa có UI).
- **Quy tắc nghiệp vụ suy ra**
  - Slot có độ dài thay đổi (1h, 1.5h, 2h), không phải lưới cố định 60 phút → backend cần mô hình booking theo `tstzrange` với bước 30 phút; mô hình "slot" chỉ là view hiển thị khoảng trống/đã đặt.
  - Không cho chồng lịch trên cùng court (exclusion constraint). Hold tạm trong N phút khi chờ thanh toán.
  - Giá theo khung giờ (normal/peak/"giờ vàng muộn"), tổng = đơn giá × số giờ (80.000 × 1.5 = 120.000).
  - Thanh toán ví SmashPay ở venue đối tác: giảm 10% (120.000 → 108.000) và/hoặc hoàn 5.000₫/giờ vào ví — cần chốt có cộng dồn không.
  - CLB có thể giữ chỗ (club_hold) một khung giờ định kỳ; slot đó mở cho người ngoài "ghé giao lưu" qua OpenMatch.
  - OpenMatch: giới hạn số người (8), lọc trình độ, chi phí chia đều ước tính; tham gia phải giữ tiền trong ví trước.
  - Review gắn với lịch sử chơi tại sân ("Đã chơi 14 trận tại đây") → chỉ người đã có booking/check-in completed mới được đánh giá.
  - Ngày "Hết giờ vàng" = hết slot peak nhưng còn slot ngoài giờ.
- **Trạng thái còn thiếu**
  - Loading/skeleton slot khi đổi ngày/court; ngày không còn slot (empty); venue tạm đóng cửa; court bảo trì (`blocked`).
  - Slot vừa bị người khác đặt (conflict 409) khi đang chọn; hết hạn hold; số dư ví không đủ (→ nạp ví); thanh toán thất bại; màn xác nhận đặt sân thành công.
  - Chưa chọn slot → bottom bar disabled/hint. Chọn nhiều slot / slot vượt giờ đóng cửa.
  - Chính sách huỷ/hoàn tiền không hiển thị. Không có nút viết đánh giá, "xem tất cả đánh giá".
  - Người chưa đăng nhập / chưa kích hoạt ví.
  - Gallery full-screen viewer.
- **Vấn đề / điểm chưa nhất quán**
  - "Khung giờ vàng muộn" nhưng giá 80.000₫/h = giá thấp nhất trong khoảng 80–120k → mâu thuẫn định nghĩa giờ vàng.
  - Dải ngày "Hôm nay: Còn 4 slot" nhưng Sân 3 chỉ còn 1 slot (cần ghi rõ tổng tất cả court). Format ngày trộn "T4, 25" và "27/10".
  - Tab "Sân 5-8" gộp 4 court — không rõ cách chọn court cụ thể; nên dùng chip cuộn ngang.
  - "Tiện ích (8 dịch vụ)" nhưng chỉ hiển thị 6 ô, không có "xem thêm". "Trần cao 10m" nhưng màn trước BK là 11m (khác venue, ok) — còn Tân Phong ở màn trước không có thông số trần.
  - Kèo giao lưu: trình độ "B- / C" ở đây vs "Bạc I - Vàng III" ở Bảng tin cho cùng buổi 19:30–21:30 Smashers Q7; phí "~45.000₫/người" vs "65.000₫/người"; "Sân 3" vs "Sân 3 & 4". Hai hệ thống trình độ (chữ cái A/B/C vs hạng Elo Bạc/Vàng/Bạch Kim) cần thống nhất.
  - Ưu đãi chồng chéo: "Hoàn 5k/h vào ví" + "-10%" + màn trước "-10% Trừ Ví".
  - Lưới đặt sân thực chất là list theo court, khó nhìn tổng quan nhiều court cùng lúc (cân nhắc ma trận court × giờ).
  - Tên tiêu đề "Lưới đặt sân" nhưng không có slot "available" chưa chọn để biết trạng thái mặc định trông thế nào.

---

### Bảng tin CLB & Chia sẻ khoảnh khắc (`7836af91e146466cae66955e17621430`)

- **Mục đích & người dùng**
  - Thành viên CLB xem/tương tác bài đăng trong CLB (highlight video, kết quả trận Elo, kèo giao lưu, thông báo ban liên lạc, review đồ), xem Story 24h, đăng nhanh.
  - Vai trò: Thành viên (đăng/bình luận), Ban liên lạc (badge riêng, tạo kèo, thông báo), Trưởng nhóm (badge 👑). Tab "Cộng đồng" (`mobile_tab`).
- **Bố cục**
  1. Header: icon logo + "SmashClub / Cộng Đồng", tìm kiếm, chuông (chấm đỏ), avatar.
  2. Bộ chọn CLB: dropdown "CLB Smashers Q7 (24 tv)" + badge "Nhóm chính" + nút "Tất cả" (`public`, xem feed toàn cộng đồng).
  3. Pill danh mục: Tất cả, 🔥 Khoảnh khắc đẹp, ⚡ Chiến tích & Elo, 🏸 Kèo giao lưu, 📢 Ban liên lạc.
  4. Hộp đăng nhanh: avatar + "Chia sẻ pha đập cầu, video hay kèo mới..." + 3 shortcut (Ảnh/Video, Trận đấu Elo, Check-in sân).
  5. Thanh Story 24h: "Tạo Story" + các story (viền gradient = chưa xem, viền xám = đã xem).
  6. Bài 1 (highlight + Elo): header tác giả (avatar + 👑, "Hoàng Nam", hạng "Bạch Kim I", "CLB Smashers Q7 • 45 phút trước", more), caption, video card ("Pha cầu của ngày", 0:45, play, "Tốc độ đập: 312 km/h", "Sân 3 Tân Phong"), thẻ kết quả trận ("Trận Chung Kết Đôi Nam", "Đã xác nhận Elo", Nam & Quân +14 Elo (1,650) – 2-1 (21-18, 19-21, 21-19) – Đức & Kiệt -12 Elo (1,588), nút "Chi tiết trận", "Thách đấu phục thù"), reaction 🏸24 🔥14 + add_reaction, "12 bình luận • 5 chia sẻ".
  7. Bài 2 (kèo mở): tác giả "Bích Phương" badge "Ban liên lạc", pill "Kèo Mở", caption, thẻ kèo navy ("Lịch thi đấu hôm nay", 19:30–21:30 (2 Giờ), "Sân Cầu Lông Tân Phong (Sân 3 & 4), Q.7", trình độ "Bạc I - Vàng III", "Đã đăng ký 7/8 người", progress 87.5%, "Còn 1 chỗ cuối!", avatar +3, "Chi phí minh bạch 65.000 ₫/người", CTA "Đăng ký tham gia ngay (Giữ chỗ 65k)"), top comment, "🔥 Quan tâm (18)", "7 bình luận", share.
  8. Bài 3 (review đồ): "Minh Quân" hạng "Bạc II", caption căng cước, lưới 2 ảnh, ❤️22 🏸16, "8 thảo luận cước • 1 chia sẻ", ô trả lời nhanh "Thêm bình luận cho Quân...".
  9. Loading cuối danh sách "Đang cập nhật khoảnh khắc mới nhất..." (infinite scroll).
  10. FAB `edit_square` (bottom-20, phải) → tạo bài.
  11. Bottom nav.
- **Component tái sử dụng**
  - `ClubSwitcherButton` (+ `ClubSwitcherSheet`), `PrimaryClubBadge`, `FeedScopeToggle` (CLB / Tất cả).
  - `CategoryPillBar` (dùng chung với Tạo bài), `QuickComposerCard`, `ComposerShortcutButton`.
  - `StoryBar`, `StoryAvatar` (seen/unseen ring), `AddStoryAvatar`.
  - `PostCard` (khung chung) + `PostAuthorHeader` (`UserAvatar` + `RoleBadge` + `RankBadge` + meta), `PostCaption` (expandable), `PostMediaVideoCard` (`VideoThumbnailOverlay`: tag, duration, play, speed metric, court tag), `PostImageGrid`, `MatchResultCard` (embed), `OpenMatchCard` (biến thể dark), `ParticipantProgressBar`, `AvatarStack`, `TopCommentPreview`, `ReactionChipRow` / `ReactionChip`, `PostStatsText`, `InlineReplyField`.
  - `InfiniteListFooterLoader`, `ComposeFab`.
- **Dữ liệu hiển thị → entity/field**
  - `Club`: `id`, `name` ("CLB Smashers Q7"), `member_count: int` (24), `is_primary_for_me: bool` ("Nhóm chính").
  - `ClubMembership`: `user_id`, `club_id`, `role: enum {owner, coordinator ("Ban liên lạc"), member}`, `is_primary: bool`.
  - `Post`: `id`, `author: UserBrief`, `club_id: uuid?`, `visibility: enum {club, public}`, `category: enum {highlight, elo_achievement, open_match, announcement, gear}`, `caption: String`, `hashtags: List<String>`, `media: List<PostMedia>`, `match_id: uuid?`, `open_match_id: uuid?`, `venue_id/court_id: uuid?` (check-in), `tagged_user_ids: List`, `reaction_summary: Map<ReactionType,int>` (🏸24, 🔥14), `my_reaction: ReactionType?`, `comment_count: int` (12), `share_count: int` (5), `top_comment: Comment?`, `created_at: DateTime` ("45 phút trước"), `is_featured: bool` ("Pha cầu của ngày").
  - `PostMedia`: `type: enum {image, video}`, `url`, `hls_url?`, `thumbnail_url`, `duration_sec: int` (45), `width/height`, `ai_smash_speed_kmh: int?` (312), `status: enum {processing, ready, failed}`.
  - `UserBrief`: `id`, `display_name`, `avatar_url`, `rank_tier: String` ("Bạch Kim I", "Bạc II"), `elo: int?`, `club_role_badge: String?`.
  - `Match` (embed): `id`, `title/stage` ("Chung Kết Đôi Nam"), `format: enum {MS, WS, MD, WD, XD}`, `team_a/team_b: {players: List<UserBrief>, elo_after: int (1,650), elo_delta: int (+14)}`, `sets: List<{a:int, b:int}>` (21-18, 19-21, 21-19), `sets_won_a/b` (2-1), `elo_status: enum {pending, confirmed, disputed}`.
  - `OpenMatch` (embed): như màn chi tiết sân + `skill_range` ("Bạc I - Vàng III"), `fee_per_person: int` (65.000), `fill_ratio` (7/8).
  - `Story`: `id`, `author: UserBrief`, `media`, `expires_at` (+24h), `seen_by_me: bool`.
- **Hành động & điều hướng**
  - Mở feed: `GET /api/v1/clubs/{club_id}/feed?category=&cursor=&limit=20`; chế độ "Tất cả": `GET /api/v1/feed?scope=public&cursor=`.
  - Đổi CLB → `GET /api/v1/me/clubs` (bottom sheet) → refetch feed. Đặt nhóm chính → `PATCH /api/v1/me/clubs/{id}` {is_primary}.
  - Pill danh mục → query `category`.
  - Hộp đăng nhanh / FAB / shortcut → `context.push('/posts/new?club_id=&preset=media|match|checkin')`.
  - Stories: `GET /api/v1/clubs/{id}/stories`; xem → `/stories/:id` + `POST /api/v1/stories/{id}/views`; "Tạo Story" → `/stories/new`.
  - Reaction → `PUT /api/v1/posts/{id}/reaction` {type} / `DELETE`. Optimistic update.
  - Tap bài / "12 bình luận" → `/posts/:postId`; ô trả lời nhanh → `POST /api/v1/posts/{id}/comments`.
  - Share → `POST /api/v1/posts/{id}/shares` + `share_plus`.
  - More → bottom sheet (lưu, ẩn, báo cáo `POST /api/v1/posts/{id}/reports`, xoá/sửa nếu là tác giả/admin).
  - "Chi tiết trận" → `/matches/:matchId`; "Thách đấu phục thù" → `POST /api/v1/matches/{id}/rematch-challenges` (hoặc `/challenges/new?from_match=`).
  - "Đăng ký tham gia ngay (Giữ chỗ 65k)" → `POST /api/v1/open-matches/{id}/join` (giữ tiền ví) → xác nhận.
  - Tap tên/avatar → `/users/:userId`; "Sân 3 Tân Phong" → `/venues/:venueId`.
- **Quy tắc nghiệp vụ suy ra**
  - Feed mặc định theo CLB "nhóm chính"; user có thể thuộc nhiều CLB.
  - Danh mục "Ban liên lạc" = bài của người có role coordinator (thông báo); chỉ role này (và owner) được tạo bài loại announcement, có thể ghim.
  - Bài "Chiến tích & Elo" chỉ gắn được trận đã xác nhận Elo ("Đã xác nhận Elo") và người đăng phải là người tham gia trận.
  - Elo đôi: mỗi đội có điểm (1,650 / 1,588) và delta không đối xứng (+14/-12) → hệ Elo cần định nghĩa (team avg, K-factor theo người).
  - Hạng (Bạc/Vàng/Bạch Kim + I/II/III) suy ra từ Elo.
  - Kèo mở: giữ chỗ trừ tiền ví (65k) khi đăng ký; khi đủ người → trạng thái full; "Còn 1 chỗ cuối!" khi còn 1.
  - "Pha cầu của ngày" → cơ chế chọn bài nổi bật (admin chọn hoặc theo tương tác).
  - Story hết hạn sau 24h.
- **Trạng thái còn thiếu**
  - User chưa tham gia CLB nào (empty + CTA tìm/tham gia CLB); CLB chưa có bài; danh mục rỗng.
  - Skeleton feed lần đầu; pull-to-refresh; lỗi tải; hết dữ liệu ("Bạn đã xem hết").
  - Video đang xử lý (processing) / lỗi transcode trong feed; bài bị ẩn/xoá; bài chờ duyệt (nếu CLB bật kiểm duyệt).
  - Kèo đã đầy / đã đóng / user đã đăng ký (CTA đổi trạng thái); số dư ví không đủ.
  - Không có Story nào. Autoplay video khi cuộn (muted) chưa thể hiện.
- **Vấn đề / điểm chưa nhất quán**
  - Bộ reaction không thống nhất: 🏸, 🔥, ❤️, "Quan tâm", "Đập cầu" (màn chi tiết), `favorite`, thumb_up trên comment. Cần chốt enum `ReactionType`.
  - Số liệu lệch với màn chi tiết bài cùng nội dung: video 0:45 vs 00:38; 12 vs 18 bình luận; 5 vs 6 chia sẻ; tổng reaction 38 vs "97 tương tác"/"Đập cầu (48)".
  - Kèo Bích Phương lệch với màn chi tiết sân (trình độ, phí, court) — xem mục trên. Caption nói "1 slot đôi nam nữ" nhưng card không có ràng buộc giới tính.
  - Danh mục feed (có "Ban liên lạc") khác danh mục ở Tạo bài (có "Góc Vợt & Giày", không có "Ban liên lạc") → bài review vợt (Bài 3) không thuộc pill nào trong feed.
  - Chấm thông báo màu đỏ (`bg-error`) ở đây, xanh ở màn Khám phá. Logo header khác nhau (icon vs ảnh).
  - "8 thảo luận cước" thay cho "8 bình luận" — copy không nhất quán.
  - Ô trả lời nhanh chỉ có ở bài 3, không đồng nhất giữa các PostCard.
  - Dùng emoji làm icon danh mục và badge 👑 — cân nhắc đổi sang Material Symbols để thống nhất.
  - "Tất cả" vừa là toggle scope (public) vừa là pill danh mục → dễ nhầm.

---

### Tạo bài viết & Đăng video pha cầu (`11d5c68c8ee24fe48ce7b851c06d5393`)

- **Mục đích & người dùng**
  - Thành viên CLB soạn bài: text + video highlight (cắt, chọn bìa, đo tốc độ AI), gắn trận Elo, check-in sân, tag bạn, ghi trang bị vợt; tuỳ chọn đăng kèm Story 24h.
  - Shell `mobile_stack` (modal toàn màn, nút đóng X).
- **Bố cục**
  1. Header: X đóng, "Tạo Bài Viết", nút "Đăng bài", avatar.
  2. Tác giả: avatar + hạng "Vàng II", "Tuấn Kiệt", badge CLB "Smashers Q7" (verified); chip chọn đối tượng "CLB Smashers Q7 ▾" và "Công khai ▾"; trạng thái "Tự lưu nháp".
  3. Chọn danh mục: 🔥 Pha Cầu Đẹp / Highlight (chọn), ⚡ Chiến tích Elo, 🏸 Mời Kèo Giao Lưu, 💡 Góc Vợt & Giày.
  4. Textarea "Chia sẻ cảm nghĩ, khoảnh khắc trận đấu hoặc chiến thuật hôm nay..." + hashtag gợi ý (#PhaCauCuaNgay, #Smash300kmh, #KèoPhụcThù, #YonexAstrox).
  5. Card video: preview 16:9, tag "4K 60FPS", "00:38", nút xoá, play, pill "AI Shot Tracking ⚡ 312 km/h", "Clip: Pha ghi điểm set 3", thanh scrubber; chip "Cắt đoạn (00:15 - 00:38)", "Đo lại tốc độ AI", "Chọn ảnh bìa"; toggle "Chia sẻ lên Smash Story 24h" (Tự động thêm hiệu ứng vệt cầu 3D) — ON.
  6. Card trận Elo: "+14 Elo", "Trận Đôi Nam Hạng B", "Kiệt & Nam vs Đức & Minh (2 - 1)", "Hôm nay, 19:30 • Giải Tuần Sân 3", nút đổi trận (`sync_alt`).
  7. Card check-in: "CLB Sân Cầu Lông Tân Phong • 2.4 km", "Sân số 3 (Thảm Yonex tiêu chuẩn) • Quận 7, TP.HCM", nút X.
  8. Card tag bạn: "Bạn chơi cùng (3 người)" chip @Hoàng Nam, @Minh Quân, @Văn Đức (xoá được) + nút "+".
  9. Pill trang bị: "Trang bị trong clip: Yonex Astrox 88D Pro • Căng 11.5 kg (BG80)", "Đổi vợt ›".
  10. Sticky bottom: toolbar (video, gắn trận Elo, check-in, tag bạn, emoji, mic) + nút "Đăng bài viết ngay".
- **Component tái sử dụng**
  - `ModalAppBar` (close + primary action), `AuthorAudienceHeader`, `AudienceSelectorChip` (club / visibility), `DraftStatusIndicator`.
  - `CategoryPillBar` (chung), `PostTextEditor` (mention/hashtag highlighting), `HashtagSuggestionChips`.
  - `VideoUploadPreviewCard` (`VideoPreviewPlayer`, `UploadProgressOverlay`, `AiSpeedPill`, `VideoEditActionChips`: trim/cover/re-measure), `VideoTrimmerSheet`, `CoverPickerSheet`.
  - `SettingToggleRow` (Story 24h), `AttachedMatchCard` (dùng lại `MatchResultCard` compact), `CheckinVenueCard`, `TaggedUsersRow` + `UserMentionChip`, `GearPill` + `RacketPickerSheet`.
  - `ComposerToolbar` (`ComposerToolButton`), `PrimaryBottomButton`.
- **Dữ liệu hiển thị → entity/field**
  - `PostDraft` (freezed, lưu local + server): `id?`, `club_id`, `visibility: enum {club, public}`, `category`, `caption: String`, `hashtags: List<String>`, `media_upload_ids: List<uuid>`, `match_id?`, `checkin: {venue_id, court_id}?`, `tagged_user_ids: List<uuid>`, `gear: {racket_id, string_name ("BG80"), tension_kg: double (11.5)}?`, `cross_post_story: bool`, `updated_at`.
  - `MediaUpload`: `id`, `kind: video|image`, `original_width/height` (3840×2160), `fps: int` (60), `duration_sec` (38), `trim_start/trim_end_sec` (15 / 38), `cover_time_sec` hoặc `cover_image_id`, `title: String?` ("Pha ghi điểm set 3"), `status: enum {uploading, uploaded, processing, ready, failed}`, `progress: double`, `ai_analysis: {smash_speed_kmh: int (312), status}`.
  - `Match` (compact): `elo_delta_for_me: int` (+14), `category_label` ("Đôi Nam Hạng B"), team names, score, `played_at`, `event_name` ("Giải Tuần Sân 3").
  - `Venue/Court` cho check-in: `venue.name`, `distance_km`, `court.name` ("Sân số 3"), `court.mat_spec`, `district`.
  - `Racket` (trang bị người dùng — entity mới): `id`, `user_id`, `brand` (Yonex), `model` ("Astrox 88D Pro"), `string_name` ("BG80"), `tension_kg: double` (11.5), `is_default: bool`.
  - `HashtagSuggestion`: `tag`, `usage_count`.
- **Hành động & điều hướng**
  - X → nếu có nội dung: dialog "Lưu nháp / Bỏ"; `context.pop()`.
  - Tự lưu nháp → debounce local (Hive/Isar/shared_prefs) và/hoặc `PUT /api/v1/me/post-drafts/{id}`.
  - Chọn CLB / visibility → bottom sheet từ `GET /api/v1/me/clubs`.
  - Gợi ý hashtag → `GET /api/v1/hashtags/suggest?q=&category=`; @mention → `GET /api/v1/clubs/{id}/members?q=`.
  - Chọn video (`videocam`) → `image_picker`/`file_picker` → nén/kiểm tra → `POST /api/v1/media/uploads` {kind, size, mime, duration} → nhận presigned URL (multipart) → upload thẳng lên object storage → `POST /api/v1/media/uploads/{id}/complete` → backend transcode + AI.
  - "Cắt đoạn" → `VideoTrimmerSheet` (trim metadata gửi server, transcode cắt server-side hoặc cắt client trước khi upload). "Chọn ảnh bìa" → chọn frame. "Đo lại tốc độ AI" → `POST /api/v1/media/{id}/analyze`.
  - Gắn trận Elo (`military_tech`/`sync_alt`) → `GET /api/v1/me/matches?elo_status=confirmed&limit=20` → chọn.
  - Check-in (`add_location_alt`) → `GET /api/v1/venues/nearby?lat=&lng=&radius_m=300` → chọn venue + court.
  - Tag bạn (`person_add`/"+") → picker thành viên CLB / bạn bè.
  - "Đổi vợt" → `GET /api/v1/me/rackets`.
  - Emoji → emoji picker; Mic → (chưa rõ: ghi âm voice-note hay speech-to-text).
  - "Đăng bài" / "Đăng bài viết ngay" → `POST /api/v1/posts` (kèm `cross_post_story`) → về feed, chèn bài trạng thái "Đang xử lý video".
- **Quy tắc nghiệp vụ suy ra**
  - Bài phải thuộc một CLB mà user là thành viên (hoặc đăng ra cộng đồng); visibility `club` hoặc `public`.
  - Danh mục "Mời Kèo Giao Lưu" nên chuyển sang form tạo OpenMatch (cần court, giờ, số người, phí) thay vì chỉ text; danh mục "Chiến tích Elo" yêu cầu gắn trận đã xác nhận mà user tham gia.
  - Video: giới hạn thời lượng (đề xuất ≤ 60s cho highlight), dung lượng (đề xuất ≤ 200MB sau nén client), định dạng mp4/mov; 4K60 được chấp nhận đầu vào nhưng phân phối ở 1080p/720p.
  - Trim: 00:15–00:38 → clip 23s.
  - Check-in chỉ hợp lệ khi gần venue (geofence ~300m) hoặc có booking tại venue trong khung giờ đó.
  - Người được tag nhận thông báo; người tag phải là thành viên/bạn bè (chống spam), có thể gỡ tag.
  - Cross-post Story: tạo `Story` hết hạn 24h từ cùng media.
  - Tự lưu nháp: 1 nháp / user / CLB (hoặc nhiều nháp).
- **Trạng thái còn thiếu**
  - Trạng thái rỗng (chưa có media/đính kèm) — màn chỉ thể hiện trạng thái đã điền đủ.
  - Tiến trình upload (%, tạm dừng/tiếp tục, thất bại + retry), mất mạng giữa chừng, video quá dài/quá nặng, định dạng không hỗ trợ.
  - AI đang phân tích / không phát hiện cú smash; quyền camera/thư viện ảnh/micro/vị trí bị từ chối.
  - Validate: nút Đăng disable khi trống; giới hạn ký tự; số ảnh tối đa; chưa chọn CLB.
  - Chọn nhiều ảnh (feed có bài 2 ảnh nhưng composer không thể hiện image grid).
  - Đang đăng (loading) / đăng thành công / bài chờ duyệt.
- **Vấn đề / điểm chưa nhất quán**
  - Hai nút đăng (header "Đăng bài" + bottom "Đăng bài viết ngay") → giữ một.
  - Chọn CLB + "Công khai" đồng thời: ngữ nghĩa mơ hồ (bài CLB hiển thị công khai?) → cần mô hình `club_id` + `visibility` rõ.
  - "Cắt đoạn (00:15 - 00:38)" nhưng badge thời lượng vẫn "00:38".
  - Dữ liệu trận mâu thuẫn với Bảng tin: ở feed Kiệt thuộc đội thua (Đức & Kiệt, -12), ở đây "Kiệt & Nam vs Đức & Minh (2-1) +14". Hạng "Đôi Nam Hạng B" lại là một hệ trình độ khác.
  - "CLB Sân Cầu Lông Tân Phong" — gọi venue là "CLB" gây nhầm với Club.
  - "AI Shot Tracking 312 km/h" và "hiệu ứng vệt cầu 3D": đo tốc độ cầu từ video điện thoại là bài toán CV khó, độ tin cậy thấp → nên đánh dấu tính năng giai đoạn sau / "ước tính".
  - Nút mic không rõ mục đích. Avatar ở header thừa (đã có author block).
  - Danh mục khác với feed (xem mục Bảng tin).

---

### Chi tiết bài viết & Bình luận (`0fc85bd8da2c44658d257e78dce034d7`)

- **Mục đích & người dùng**
  - Thành viên xem đầy đủ một bài (video, kết quả trận), thả cảm xúc, bình luận/trả lời theo thread, theo dõi tác giả, thách đấu phục thù.
  - Shell `mobile_stack`; người xem có thể là thành viên CLB hoặc người ngoài (nếu bài public).
- **Bố cục**
  1. Header: back, "Chi Tiết Bài Viết", share, bookmark, more, avatar.
  2. Card bài: tác giả (avatar + huy hiệu `military_tech`, "Hoàng Nam", "BẠCH KIM I", "CLB Smashers Q7 • 45 phút trước", nút "Theo dõi"/"Đang theo dõi", more), caption.
  3. Video player 16:10: "Pha cầu của ngày", "4K 60FPS" (chấm đỏ nhấp nháy), play, panel "312 km/h • Tốc độ đập • Sân 3 Tân Phong", "00:38".
  4. Thẻ kết quả trận (navy): "Chung Kết Đôi Nam", "Đã xác nhận Elo", Nam & Quân +14 (1,650) – 2-1 "3 SETS" – Đức & Kiệt -12 (1,588), dải set "Set 1: 21-18 • Set 2: 19-21 • Set 3: 21-19", nút "Xem chi tiết trận" + "Thách đấu phục thù".
  5. Thanh tổng tương tác: stack 🏸🔥👏 "97 tương tác", "18 bình luận • 6 chia sẻ".
  6. Action bar 3 nút: "Đập cầu (48)" (toggle → "Đã đập"), "Bình luận", "Chia sẻ".
  7. Card bình luận: tiêu đề "Bình luận" + badge 18 + sắp xếp "Phù hợp nhất ▾"; thread 1 (Tuấn Kiệt "Vàng II" → reply Hoàng Nam badge "Tác giả"), thread 2 (Văn Đức "Vàng I" → reply Minh Quân "Bạc II"), thread 3 (Bích Phương "Ban Liên Lạc"); mỗi comment có thời gian, like count, "Trả lời".
  8. Khung nhập trong trang: "Cảm xúc nhanh:" 🏸 +1, 🔥, 👏, ⚡, 💪 + ô "Bình luận với tư cách Tuấn Kiệt..." (emoji, camera) + nút gửi.
  9. Footer cố định h-20: nút `favorite`, `add_reaction`, ô "Viết bình luận cho buổi cầu..." + gửi.
- **Component tái sử dụng**
  - `StackAppBar`, `PostAuthorHeader` (+ `FollowButton`), `PostCaption`, `PostVideoPlayer` (dùng lại overlay của `PostMediaVideoCard`), `MatchResultCard` (biến thể expanded có `SetScoreStrip`).
  - `ReactionSummaryBar` (`ReactionEmojiStack`), `PostActionBar` (`ReactionToggleButton`), `ReactionPickerSheet`.
  - `CommentSection`, `CommentSortDropdown`, `CommentThread` (`CommentTile` + replies, giới hạn 2 cấp), `CommentBubble` (`RoleBadge`: Tác giả / Ban Liên Lạc, `RankBadge`), `CommentActions` (like, reply), `LoadMoreRepliesButton`.
  - `CommentComposer` (`QuickEmojiRow`, attach ảnh, reply-to banner), `StickyCommentBar`.
- **Dữ liệu hiển thị → entity/field**
  - `Post` (chi tiết): như feed + `reaction_total: int` (97), `reaction_breakdown: Map` (🏸 48, …), `my_reaction`, `comment_count: int` (18), `share_count: int` (6), `is_bookmarked: bool`, `author.is_followed_by_me: bool`.
  - `PostMedia` video: `hls_url`, `quality_label` ("4K 60FPS"), `duration_sec` (38), `ai_smash_speed_kmh` (312), `court_label` ("Sân 3 Tân Phong").
  - `Match` (expanded): `stage` ("Chung Kết"), `format` (MD), `sets: List<SetScore{a, b}>`, `set_count` (3), `elo_status: confirmed`, teams + `elo_after`, `elo_delta`.
  - `Comment`: `id`, `post_id`, `parent_id: uuid?` (thread), `author: UserBrief{display_name, avatar_url, rank_tier}`, `author_badges: List<enum {post_author, coordinator, owner}>`, `content: String`, `attachments: List<Image>?`, `like_count: int` (12, 6, 8, 4, 9), `liked_by_me: bool`, `reply_count: int`, `created_at`.
  - `CommentSort`: `relevant` ("Phù hợp nhất") | `newest` | `oldest`.
- **Hành động & điều hướng**
  - Mở: `GET /api/v1/posts/{id}`; `GET /api/v1/posts/{id}/comments?sort=relevant&cursor=&limit=20` (kèm 1–2 reply đầu mỗi thread); `GET /api/v1/comments/{id}/replies?cursor=`.
  - Theo dõi → `POST/DELETE /api/v1/users/{id}/follow`.
  - Bookmark → `POST/DELETE /api/v1/posts/{id}/bookmark`; Share → `share_plus` + `POST /api/v1/posts/{id}/shares`.
  - Đập cầu / reaction → `PUT /api/v1/posts/{id}/reaction` {type: "smash"} / `DELETE`.
  - "Bình luận" → focus composer; "Trả lời" → set `parent_id` + hiển thị "Đang trả lời X".
  - Gửi → `POST /api/v1/posts/{id}/comments` {content, parent_id?, attachment_ids?}; ảnh qua `POST /api/v1/media/uploads`.
  - Like comment → `PUT/DELETE /api/v1/comments/{id}/like`. More comment → sửa/xoá (`PATCH/DELETE /api/v1/comments/{id}`), báo cáo.
  - More bài → sửa/xoá (tác giả), ghim/ẩn (ban liên lạc), báo cáo.
  - "Xem chi tiết trận" → `/matches/:id`; "Thách đấu phục thù" → `POST /api/v1/matches/{id}/rematch-challenges` → thông báo đến đội thắng.
  - Realtime comment (tuỳ chọn): `WS /api/v1/ws/posts/{id}`.
- **Quy tắc nghiệp vụ suy ra**
  - Thread tối đa 2 cấp (comment → reply); reply sâu hơn gắn @mention vào cấp 2.
  - Badge "Tác giả" khi comment của chủ bài; badge vai trò CLB (Ban Liên Lạc) hiển thị theo club của bài.
  - Mỗi user 1 reaction / bài (toggle, đổi loại được); like comment 1 lần.
  - "Thách đấu phục thù" chỉ dành cho người thuộc đội thua của trận đó (Đức/Kiệt); tạo lời mời tới đội thắng.
  - Chỉ thành viên CLB được bình luận bài visibility `club`; bài public → mọi user đăng nhập.
  - Sắp xếp "Phù hợp nhất" = điểm (like, reply, tác giả/role trả lời, độ mới).
- **Trạng thái còn thiếu**
  - Chưa có bình luận (empty + mời bình luận đầu tiên); loading skeleton; "Xem thêm bình luận" (đang hiện 5/18) và "Xem thêm N trả lời".
  - Bài đã bị xoá/không có quyền xem (403/404); tác giả là chính mình (ẩn nút Theo dõi, hiện Sửa/Xoá).
  - Gửi bình luận thất bại/đang gửi (pending); comment bị ẩn do vi phạm; người dùng bị chặn bình luận.
  - Trạng thái video: buffering, lỗi phát, đang xử lý.
  - Banner "Đang trả lời ..." khi bấm Trả lời.
- **Vấn đề / điểm chưa nhất quán**
  - Hai ô nhập bình luận (khung trong trang + footer cố định) và hai cụm reaction (`favorite` + `add_reaction` ở footer, "Đập cầu" ở action bar, "Cảm xúc nhanh" chèn emoji vào text) → gộp lại một `StickyCommentBar`.
  - Reaction chính lúc là "Đập cầu" (🏸), lúc là tim (`favorite`) — xung đột với feed.
  - Số liệu lệch với feed (thời lượng video, số bình luận/chia sẻ, tổng tương tác).
  - Badge "4K 60FPS" có chấm đỏ nhấp nháy giống chỉ báo LIVE — gây hiểu nhầm.
  - Nút "Theo dõi" (follow cá nhân) — cần quyết định có social graph follow ngoài CLB không.
  - Comment của Ban liên lạc nhắc "Fanpage", "nhóm Zalo" để tải 4K → gợi ý nhu cầu tải video gốc nhưng app không hỗ trợ; cân nhắc quyền download.
  - Avatar ở header thừa; bookmark icon hiển thị filled-style (`bookmark`) dù chưa rõ trạng thái đã lưu.

---

## Ghi chú kỹ thuật

### Bản đồ
- **Lựa chọn thư viện**
  - `google_maps_flutter`: native, mượt, có Places/Directions cùng hệ sinh thái, nhưng tốn phí API key (Maps SDK mobile miễn phí lượt load nhưng Places/Geocoding tính phí), marker tuỳ biến phải render widget → `BitmapDescriptor` (dùng `widget_to_marker` hoặc tự `RepaintBoundary.toImage`).
  - `flutter_map` (+ tile OSM/MapTiler/Mapbox): marker là widget Flutter thật (dễ làm nhãn "80k • 3 sân" + animation), clustering qua `flutter_map_marker_cluster`, chi phí thấp; nhược điểm: tile OSM công cộng không dùng cho production (cần nhà cung cấp tile), hiệu năng kém hơn khi nhiều marker.
  - Đề xuất: `flutter_map` + tile MapTiler/Stadia cho MVP (marker nhãn giá là trọng tâm thiết kế), chỉ đường bằng deep link sang Google Maps. Chuyển `google_maps_flutter` nếu cần Street View/Places.
- Vị trí: `geolocator` + `permission_handler`; cache vị trí cuối; fallback chọn tỉnh/quận.
- Marker: nhóm trạng thái (selected/available/sold_out); cluster khi zoom < 13; debounce `onPositionChanged` 400ms trước khi gọi `/venues/map?bbox=`.
- ETA "~8 phút xe máy": MVP ước tính từ khoảng cách (≈ 18–20 km/h nội đô); chính xác hơn dùng Directions API/OSRM (tính phí/tự host).

### Tìm kiếm theo vị trí (PostGIS)
- Cột `venues.location geography(Point, 4326)` + `CREATE INDEX ... USING GIST (location)`.
- Bán kính: `WHERE ST_DWithin(location, ST_MakePoint(:lng,:lat)::geography, :radius_m)` + `ORDER BY location <-> ST_MakePoint(:lng,:lat)::geography` (KNN) + `ST_Distance(...)/1000 AS distance_km`.
- Viewport bản đồ: `WHERE location && ST_MakeEnvelope(:minLng,:minLat,:maxLng,:maxLat,4326)::geography` (giới hạn ~200 marker, hoặc cluster server-side bằng `ST_ClusterKMeans`/grid `ST_SnapToGrid` khi zoom xa).
- Text search tên/địa chỉ có dấu: `unaccent` + `pg_trgm` (GIN index trên `unaccent(name || ' ' || address)`).
- "Còn sân trống tối nay": tính từ bảng booking (khoảng trống trong giờ mở cửa) — nặng nếu tính realtime cho mọi venue; cache Redis theo `(venue_id, date)` và invalidate khi có booking thay đổi, hoặc materialized `venue_daily_availability`.
- Backend: SQLAlchemy 2 + GeoAlchemy2; trả `lat/lng` dạng số (không trả WKB).
- Chống double-booking: `bookings.time_range tstzrange` + `CREATE EXTENSION btree_gist` + `EXCLUDE USING gist (court_id WITH =, time_range WITH &&) WHERE (status IN ('pending_payment','confirmed'))`; hold `pending_payment` có `expires_at` (VD 10 phút) và job huỷ hold hết hạn.

### Upload video
- Luồng: client chọn file → kiểm tra thời lượng/kích thước → (tuỳ chọn) nén client (`video_compress` hoặc `light_compressor`; lưu ý `ffmpeg_kit_flutter` đã ngừng phát triển, cần fork hoặc tránh phụ thuộc) → `POST /api/v1/media/uploads` nhận presigned multipart URL → upload trực tiếp lên object storage (S3 / Cloudflare R2 / GCS), không đi qua FastAPI → `complete` → enqueue job.
- Resumable: S3 multipart (part 5–10MB, retry từng part) hoặc giao thức tus; hiển thị % và cho phép tiếp tục khi mất mạng (upload chạy nền: `background_downloader` hỗ trợ upload).
- Transcode: worker (Celery/arq/Dramatiq + ffmpeg) tạo HLS 720p/1080p (H.264/AAC, có thể thêm 480p), thumbnail + sprite, áp trim (`trim_start/end`) và ảnh bìa; hoặc dùng dịch vụ managed (Cloudflare Stream, Mux, AWS MediaConvert) để giảm vận hành. Webhook/poll cập nhật `media.status` → push notification "Video đã sẵn sàng".
- Giới hạn đề xuất: highlight ≤ 60s; file gốc ≤ 200MB (sau nén client) / ≤ 500MB tuyệt đối; mp4/mov (H.264/HEVC); đầu vào 4K60 chấp nhận nhưng phân phối tối đa 1080p60; Story ≤ 30s; ảnh ≤ 10MB, tối đa 10 ảnh/bài.
- Phát: `video_player` + `chewie` (hoặc `media_kit`) với HLS; autoplay muted khi ≥ 60% hiển thị (`visibility_detector`); preload thumbnail.
- Story 24h: `expires_at`, ẩn bằng query + job dọn media hết hạn (lifecycle rule trên bucket).
- AI đo tốc độ cú đập (312 km/h): cần pipeline CV (tracking cầu, hiệu chỉnh khung hình theo kích thước sân, fps cao) — độ chính xác thấp với video điện thoại; đề xuất để ngoài MVP hoặc gắn nhãn "ước tính", trường `ai_analysis` nullable.
- Kiểm duyệt: quét nội dung (moderation) trước khi `ready` cho bài public; báo cáo vi phạm.

---

## Tổng hợp nhóm

### Entity & quan hệ

| Entity | Field chính | Quan hệ |
|---|---|---|
| `Venue` | name, address, district, city, location (geography), phone, images[], court_count, ceiling_height_m, mat_type, certification, price_min/max, rating_avg/count, is_smashpay_partner, wallet_discount_pct, cashback_per_hour, opening_hours | 1–N `Court`, 1–N `VenueAmenity`, 1–N `PricingRule`, 1–N `VenueReview`, N–N `User` (bookmark) |
| `Court` | venue_id, name/number, mat_spec, note, is_active | N–1 `Venue`, 1–N `Booking` |
| `VenueAmenity` | venue_id, code, title, subtitle | N–1 `Venue` |
| `PricingRule` | venue_id, court_id?, day_of_week, start_time, end_time, price_per_hour, tier (normal/peak/late_peak) | N–1 `Venue` |
| `Booking` | user_id, court_id, club_id?, open_match_id?, time_range (tstzrange), subtotal, discount, cashback, total, payment_method, status, hold_expires_at | N–1 `Court`, N–1 `User`, N–1 `Club`?, 1–1 `WalletTransaction` |
| `ClubCourtHold` (hoặc Booking type=club_recurring) | club_id, court_id, recurrence (RRULE), time_range | N–1 `Club`, N–1 `Court` |
| `OpenMatch` (kèo giao lưu) | host_user_id, host_club_id?, booking_id, venue_id, court_ids[], start/end, skill_min/max, capacity, fee_per_person, status | 1–N `OpenMatchParticipant`, N–1 `Booking` |
| `OpenMatchParticipant` | open_match_id, user_id, wallet_hold_id, status (held/confirmed/refunded) | N–1 `OpenMatch`, N–1 `User` |
| `VenueReview` | venue_id, user_id, rating, content, matches_played_here (tính) | N–1 `Venue`, N–1 `User` |
| `Club` | name, member_count | 1–N `ClubMembership`, 1–N `Post`, 1–N `Story` |
| `ClubMembership` | user_id, club_id, role (owner/coordinator/member), is_primary | N–1 `User`, N–1 `Club` |
| `Post` | author_id, club_id?, visibility, category, caption, hashtags[], match_id?, open_match_id?, venue_id?, court_id?, gear (racket_id, string, tension), is_featured, comment_count, share_count, reaction_counts (denormalized) | 1–N `PostMedia`, 1–N `Comment`, 1–N `PostReaction`, N–N `User` (tag, bookmark), N–1 `Match`? |
| `PostMedia` / `MediaAsset` | owner_id, kind, storage_key, hls_url, thumbnail_url, duration, width/height/fps, trim, cover, status, ai_smash_speed_kmh | N–1 `Post` / `Story` / `Comment` |
| `PostReaction` | post_id, user_id, type (smash/fire/clap/heart/...) — unique(post,user) | |
| `Comment` | post_id, parent_id?, author_id, content, like_count, reply_count, status | self-ref 2 cấp, 1–N `CommentLike` |
| `Story` | author_id, club_id, media_id, expires_at | 1–N `StoryView` |
| `Follow` | follower_id, followee_id | User–User |
| `Hashtag` / `PostHashtag` | tag, usage_count | N–N `Post` |
| `Racket` (trang bị) | user_id, brand, model, string_name, tension_kg, is_default | N–1 `User` |
| `Match` (thuộc nhóm Elo/Lịch đấu) | format, stage, teams, sets[], elo_status, elo_delta, played_at, event | tham chiếu từ `Post`, `RematchChallenge` |
| `RematchChallenge` | match_id, challenger_team, challenged_team, proposed_time, status | N–1 `Match` |

Liên kết sang nhóm khác: `WalletTransaction`/`WalletHold` (Ví quỹ – trừ tiền đặt sân, giữ chỗ kèo, hoàn cashback), `Match`/`EloRating`/`RankTier` (Lịch đấu/Elo), `Notification` (tag, comment, reaction, kèo đầy, video sẵn sàng).

### Danh sách endpoint (REST `/api/v1`)

Venue & đặt sân
- `GET /venues?q=&lat=&lng=&radius_km=&only_available=&bwf=&parking_car=&max_price=&sort=&cursor=`
- `GET /venues/map?bbox=&date=`
- `GET /venues/nearby?lat=&lng=&radius_m=` (check-in)
- `GET /venues/suggest?q=`
- `GET /venues/{id}`
- `POST|DELETE /venues/{id}/bookmark`
- `GET /venues/{id}/availability?from=&days=`
- `GET /venues/{id}/slots?date=&court_id=`
- `WS /ws/venues/{id}/slots?date=`
- `GET /venues/{id}/reviews?cursor=` · `POST /venues/{id}/reviews`
- `GET /venues/{id}/open-matches`
- `POST /bookings/quote` · `POST /bookings` · `POST /bookings/{id}/pay` · `GET /bookings/{id}` · `POST /bookings/{id}/cancel`

Kèo giao lưu
- `POST /open-matches` · `GET /open-matches/{id}` · `POST /open-matches/{id}/join` · `POST /open-matches/{id}/leave`

CLB & Feed
- `GET /me/clubs` · `PATCH /me/clubs/{id}` (is_primary)
- `GET /clubs/{id}/feed?category=&cursor=` · `GET /feed?scope=public&cursor=`
- `GET /clubs/{id}/members?q=`
- `GET /clubs/{id}/stories` · `POST /stories` · `POST /stories/{id}/views`

Bài viết & bình luận
- `POST /posts` · `GET /posts/{id}` · `PATCH /posts/{id}` · `DELETE /posts/{id}`
- `PUT|DELETE /posts/{id}/reaction`
- `POST|DELETE /posts/{id}/bookmark` · `POST /posts/{id}/shares` · `POST /posts/{id}/reports`
- `GET /posts/{id}/comments?sort=&cursor=` · `POST /posts/{id}/comments`
- `GET /comments/{id}/replies?cursor=` · `PATCH|DELETE /comments/{id}` · `PUT|DELETE /comments/{id}/like`
- `PUT /me/post-drafts/{id}` · `GET /me/post-drafts`
- `GET /hashtags/suggest?q=&category=`

Media
- `POST /media/uploads` (presigned multipart) · `POST /media/uploads/{id}/complete` · `GET /media/{id}` (status) · `POST /media/{id}/analyze`

Khác (giao nhóm khác)
- `GET /me/matches?elo_status=confirmed` · `POST /matches/{id}/rematch-challenges`
- `GET /me/rackets` · `POST /me/rackets`
- `POST|DELETE /users/{id}/follow`

### Component dùng chung (Flutter)

| Component | Dùng ở |
|---|---|
| `AppTopBar` / `StackAppBar` / `ModalAppBar` | tất cả |
| `UserAvatar`, `AvatarStack`, `RankBadge`, `RoleBadge` | Feed, Tạo bài, Chi tiết bài, Chi tiết sân (kèo, review) |
| `RatingBadge`, `DistanceBadge`, `AvailabilityBadge`, `AmenityTag` | Khám phá, Chi tiết sân |
| `VenueListTile`, `FeaturedVenueCard`, `CheckinVenueCard` | Khám phá, Tạo bài |
| `OpenMatchCard` (light/dark) | Chi tiết sân, Feed |
| `MatchResultCard` (compact/expanded) | Feed, Tạo bài, Chi tiết bài |
| `PostCard`, `PostAuthorHeader`, `PostMediaVideoCard`, `PostImageGrid` | Feed, Chi tiết bài |
| `ReactionChipRow`, `ReactionToggleButton`, `ReactionPickerSheet` | Feed, Chi tiết bài |
| `CategoryPillBar` / `AppFilterChip` | Khám phá, Feed, Tạo bài |
| `CommentTile` / `CommentThread` / `CommentComposer` | Feed (top comment, reply nhanh), Chi tiết bài |
| `SectionHeader` | tất cả |
| `PrimaryWalletButton`, `BookingSummaryBar` | Chi tiết sân, kèo trong Feed |
| `formatVnd()`, `formatRelativeTime()` (vi), `formatDuration()` | tất cả |

### Vấn đề lớn cần chốt với thiết kế/PO
1. Vị trí màn Khám phá sân trong điều hướng (đang chiếm tab "Cộng đồng" trùng với Bảng tin).
2. Hệ trình độ: chữ cái (B-/C, "Hạng B") vs hạng Elo (Bạc/Vàng/Bạch Kim I–III) — cần một nguồn sự thật.
3. Chính sách ưu đãi SmashPay: -10% trừ ví và/hoặc hoàn 5k/h — có cộng dồn không, ai chịu chi phí (venue hay nền tảng).
4. Mô hình đặt sân: slot độ dài linh hoạt, giờ vàng/giá theo khung, CLB giữ chỗ định kỳ, hold khi thanh toán, chính sách huỷ.
5. Bộ reaction và danh mục bài viết thống nhất giữa feed/tạo bài/chi tiết.
6. Phạm vi AI (đo tốc độ smash, vệt cầu 3D) — đề xuất ngoài MVP.
7. Dữ liệu mẫu lệch giữa các màn (địa chỉ, giá, rating, số liệu bài, kết quả trận) — cần bộ fixture chuẩn khi dựng mock API.
