# 02 — Buổi giao lưu, Trận đấu, Ranking

Nguồn: Google Stitch project `3821463572234138015` (thiết kế ghi tên "SmashClub"). Phân tích từ HTML Tailwind của 6 màn hình. Design tokens, font, header, bottom nav dùng chung không nhắc lại ở đây.

Ký hiệu kiểu dữ liệu: `uuid`, `str`, `int`, `decimal` (tiền VND, lưu `BIGINT` hoặc `NUMERIC(12,0)`), `date`, `time`, `timestamptz`, `bool`, `enum`, `geography(Point)`.

---

### Lịch giao lưu & Calendar (`58b8b2b658164ae1a4afcabddbc7a904`)

- **Mục đích & người dùng**: tab "Lịch đấu" (shell `mobile_tab`). Member xem các buổi giao lưu theo ngày/tuần/tháng, đăng ký, vào hàng chờ. Admin/host tạo buổi mới qua nút "Tạo buổi" hoặc FAB.
- **Bố cục**:
  1. Header cố định: logo, overline "SmashClub", tiêu đề, nút tìm kiếm, thông báo (chấm xanh), avatar.
  2. Hàng tiêu đề: chấm nhấp nháy "Tuần thi đấu 43", H2 "Lịch thi đấu & Giao lưu", nút pill "Tạo buổi".
  3. Segmented control 3 chế độ: Theo tuần / Theo tháng / Danh sách.
  4. Hàng chip lọc cuộn ngang: "Tất cả (5)", "CLB Smashers Q7", "Đã giữ chỗ", "Tìm slot trống".
  5. Dải lịch tuần (7 ngày T2–CN): tháng/năm, nút tuần trước/sau, "Hôm nay"; mỗi ngày có chấm màu báo có buổi; ngày đang chọn tô navy; CN tô đỏ.
  6. Tiêu đề nhóm ngày: "Lịch đấu hôm nay (2 buổi)" + "Thứ Tư, 25 Tháng 10".
  7. Card buổi 1 (đã tham gia): badge "Đã giữ chỗ #Slot 1", badge giờ, menu ⋮, tên buổi, địa chỉ + khoảng cách, khối slot 7/8 có thanh tiến trình và cảnh báo "Chỉ còn 1 chỗ!", avatar stack +4, chi phí dự kiến 65.000₫, các nút "Chi tiết & Điểm danh", chỉ đường, chia sẻ.
  8. Card buổi 2 (mở, có thể đăng ký): "Còn 3 slot trống", giờ, khoảng Elo "1.200 - 1.450 Elo", tên, sân, trình độ, ghi chú chia tiền, phí 55.000₫, CTA "Đăng ký tham gia (55k)", nút "Xem sân".
  9. Phân cách ngày mai "Ngày mai, Thứ 5 - 26/10 · 1 buổi đấu".
  10. Card buổi 3 (hết chỗ): "Sáng sớm • 06:00 - 08:00", "Hết chỗ (8/8)", "Hàng đợi: 1 người", "Duyệt tự động theo thứ tự", nút "Vào hàng chờ".
  11. FAB "Tạo buổi đấu" (bottom-20, right-4).
  12. Toast ẩn (phản hồi khi đổi chế độ xem).
  13. Bottom nav 5 tab.
- **Component tái sử dụng**:
  - `AppTopBar` (biến thể tab: overline + title + actions)
  - `SectionTitleRow` (overline live dot + headline + trailing action)
  - `SegmentedViewSwitcher<CalendarViewMode>`
  - `FilterChipBar` / `CountFilterChip`
  - `WeekCalendarStrip` + `CalendarDayCell` (dot indicators theo trạng thái)
  - `DayGroupHeader` / `DateDivider`
  - `SessionCard` với các variant: `joined`, `open`, `full` (accent strip trái màu theo trạng thái)
  - `SessionStatusBadge` (đã giữ chỗ / còn N slot / hết chỗ / sắp diễn ra)
  - `TimeRangeChip`, `EloRangeChip`, `DistanceLabel`
  - `SlotCapacityBar` (x/y người + progress + cảnh báo sắp đầy)
  - `AvatarStack` (+N)
  - `PriceTag` (label + số tiền định dạng `vi-VN`)
  - `PrimaryActionButton`, `IconSquareButton`
  - `ExtendedFab`
  - `AppBottomNav`
- **Dữ liệu hiển thị → entity/field**:
  - `Season/Week`: `week_number: int` (43) — có thể chỉ là ISO week tính từ ngày, không cần lưu.
  - `Session`: `id: uuid`, `title: str` ("Giao lưu thường kỳ Thứ 4 - Smashers Q7"), `club_id: uuid?`, `date: date`, `start_time: time`, `end_time: time`, `capacity: int` (8), `registered_count: int` (7, tính toán), `waitlist_count: int` (1), `min_elo: int?` (1200), `max_elo: int?` (1450), `skill_level: enum` ("Trung bình khá"), `fee_per_person: decimal` (55.000 / 65.000), `fee_note: str?` ("Chia đều cầu & nước ngọt cuối buổi"), `auto_approve_waitlist: bool` ("Duyệt tự động theo thứ tự"), `status: enum` (open/full/…), `host_id: uuid`.
  - `Venue`: `name: str` ("Sân Tân Phong"), `address: str` ("12 Tân Phú, Q7"), `location: geography(Point)`; `distance_km: decimal` tính bằng PostGIS `ST_Distance` từ vị trí user.
  - `SessionCourt` / `Court`: `court_number: int` (Sân 3 & 4).
  - `SessionRegistration` (của user hiện tại): `slot_no: int` (#Slot 1), `status: enum`.
  - Danh sách người tham gia rút gọn: `user.avatar_url: str`, `user.display_name: str`, `is_host: bool` ("Minh Hoàng (Host)").
  - Bộ đếm chip "Tất cả 5": `total_sessions_in_range: int`.
  - Chấm trên lịch: map `date → [session_status]` (đã giữ chỗ / có buổi mở / có buổi khác).
  - `time_of_day_label` ("Tối nay", "Sáng sớm") — suy ra ở client từ `start_time`.
- **Hành động & điều hướng**:
  - "Tạo buổi" / FAB "Tạo buổi đấu" → `/sessions/new` (màn Tạo buổi giao lưu mới). Chỉ hiện với user có quyền tạo (admin CLB hoặc mọi người nếu buổi mở).
  - Segmented Tuần/Tháng/Danh sách → đổi query `GET /api/v1/sessions?from=&to=&view=`.
  - Chip lọc → `GET /api/v1/sessions?club_id=…`, `?registered=me`, `?has_slots=true`.
  - Tuần trước/sau, "Hôm nay", chọn ngày → đổi `from/to`; dot lịch từ `GET /api/v1/sessions/calendar?from=&to=` (trả về đếm theo ngày).
  - Tìm kiếm (header) → màn search buổi/CLB (`GET /api/v1/sessions?q=`).
  - Thông báo → `/notifications`.
  - "Chi tiết & Điểm danh" / tap card → `/sessions/:id` (Chi tiết buổi giao lưu).
  - Chỉ đường (near_me) / "Xem sân" → mở Google Maps deep link từ `venue.location`, hoặc `/venues/:id`.
  - Chia sẻ → share sheet với deep link `https://…/s/:id`.
  - "Đăng ký tham gia (55k)" → `POST /api/v1/sessions/:id/registrations` (có thể kèm trừ ví).
  - "Vào hàng chờ" → `POST /api/v1/sessions/:id/waitlist` (hoặc cùng endpoint registrations, server tự xếp waitlist khi full).
  - Menu ⋮ → bottom sheet: Hủy vé, Thêm vào lịch, Báo cáo…
  - Gợi ý query danh sách: `GET /api/v1/sessions?from=2023-10-23&to=2023-10-29&lat=&lng=&club_id=&registered=me&has_slots=true`.
- **Quy tắc nghiệp vụ suy ra**:
  - Slot: `remaining = capacity - registered_count`; khi `remaining <= 1` hiện cảnh báo "Chỉ còn 1 chỗ!"; khi `remaining == 0` → trạng thái "Hết chỗ" và chỉ cho vào hàng chờ.
  - Hàng chờ FIFO, "Duyệt tự động theo thứ tự": khi có người hủy, người đầu hàng chờ được đẩy lên tự động.
  - Buổi có thể giới hạn theo khoảng Elo (1.200–1.450) → server phải chặn đăng ký nếu Elo user ngoài khoảng (hoặc chỉ cảnh báo, cần chốt).
  - Phí hiển thị là phí dự kiến/người; có buổi được trợ giá từ quỹ CLB (65k thay vì 83.750đ, xem màn Tạo buổi).
  - Khoảng cách tính theo vị trí hiện tại của user (cần quyền location).
  - Một user có thể thấy buổi của CLB mình và buổi "phong trào" mở của cộng đồng.
- **Trạng thái còn thiếu**:
  - Empty: ngày không có buổi ("Chưa có buổi nào, tạo buổi?"), filter không có kết quả.
  - Loading: skeleton cho dải lịch và card.
  - Error: lỗi mạng, retry; lỗi khi đăng ký (hết chỗ đồng thời, không đủ số dư ví, Elo ngoài khoảng).
  - Permission: chưa cho phép vị trí → ẩn khoảng cách; user không phải admin → ẩn nút "Tạo buổi"/FAB hoặc chỉ cho tạo buổi mở.
  - Chưa có màn hình cho chế độ "Theo tháng" và "Danh sách".
  - Buổi đã qua / đã hủy / đang diễn ra (live) chưa có variant card.
  - Trạng thái đã vào hàng chờ (vị trí #n) chưa có.
- **Vấn đề / điểm chưa nhất quán**:
  - Tiêu đề header là "Trang Chu" (sai màn, thiếu dấu); phải là "Lịch đấu".
  - Năm mâu thuẫn: dải lịch ghi "Tháng 10, 2024" nhưng T2 = 23/10 và Thứ Tư = 25/10 chỉ đúng với năm 2023 (màn Chi tiết cũng ghi 25/10/2023). Màn Ranking lại ghi "Mùa giải Tháng 10/2024".
  - Chip "Tất cả 5" nhưng chỉ có 3 buổi trong danh sách (2 hôm nay + 1 ngày mai).
  - Giờ buổi 1: "19:30 - 21:30" ở đây và màn Chi tiết, nhưng màn Tạo trận ghi "19:00 - 21:30".
  - Buổi 2: khoảng "1.200 - 1.450 Elo" và tên "Bạc - Vàng" không khớp thang hạng ở màn Ranking (Bạc 1.000–1.200, Vàng 1.300–1.500). "Còn 3 slot trống" không hiển thị tổng sức chứa.
  - Buổi 2 ghi "Chia đều cầu & nước ngọt cuối buổi" nhưng lại có phí cố định 55.000₫ → không rõ là phí cố định hay chia sau.
  - Thừa nút tạo: cả nút "Tạo buổi" ở trên và FAB "Tạo buổi đấu" làm cùng việc. Tên gọi lẫn lộn giữa "buổi đấu", "buổi giao lưu" và "trận" trong toàn bộ nhóm màn.
  - Bottom nav không có tab nào ở trạng thái active (có `data-active-classes` nhưng không gán).
  - Thứ tự màu chấm trên lịch không có chú giải.
  - "Duyệt tự động theo thứ tự" đặt ở card hết chỗ khiến người dùng tưởng là trạng thái của buổi.

---

### Tạo buổi giao lưu mới (`263f85048c6e4798a75fb7672080e56b`)

- **Mục đích & người dùng**: form tạo buổi giao lưu (shell `mobile_stack`, có nút back, không có bottom nav). Người dùng: admin CLB / host. Có lựa chọn tạo "buổi giao lưu mở tự do ngoài CLB", nên member thường cũng có thể là host của buổi mở.
- **Bố cục**:
  1. Header stack: back, logo, tiêu đề, ⋮, avatar.
  2. Hàng phụ: "Biểu mẫu tổ chức" + nút "Lưu nháp".
  3. Section "Đơn vị tổ chức" (Bắt buộc): card CLB đã chọn (tên, verified, "Nhóm chính • 24 thành viên tích cực", nút đổi CLB, "Quỹ nhóm khả dụng: 3.450.000 đ") + link "Hoặc tạo buổi giao lưu mở tự do ngoài CLB".
  4. Section "Thông tin trận đấu": input tiêu đề, lưới 4 chip cấp độ khuyến nghị (Tất cả trình độ / Phong trào / Trung bình - Khá / Nâng cao) + nhãn "Tự cân bằng cặp".
  5. Section "Thời gian & Địa điểm": ô chọn ngày ("Thứ Bảy, 28/10"), ô chọn khung giờ ("18:00 - 20:00"), info "Thời lượng đặt sân: 2 tiếng trọn gói"; card sân (ảnh, "Sân quen thuộc", "Đổi sân", tên, địa chỉ, "Thảm PVC tiêu chuẩn BWF"); stepper "Số lượng sân đặt" = 2 ("Chỉ định: Sân số 3 & Sân số 4").
  6. Section "Người chơi & Đăng ký": stepper "Giới hạn thành viên" = 8 ("Khuyên dùng 4 người / sân"); toggle "Mở danh sách chờ (Waitlist)" ("Tối đa 4 người chờ khi đã đủ 8 slot chính thức"); dropdown "Hạn hủy vé miễn phí: Trước 4 tiếng khi đấu".
  7. Section "Dự toán & Quỹ trận" (badge "Tự động tính"): bảng chi phí (sân 360.000, cầu 260.000, nước 50.000), tổng 670.000 đ, hộp "Chia đều mỗi người (8 slot) ~83.750 đ / thành viên" + "Hoặc 65.000 đ nếu trích Quỹ CLB"; radio phương thức quyết toán (Trừ trực tiếp từ Quỹ CLB / Thu trực tiếp - Quét mã QR tại sân).
  8. Section "Quy định & Lưu ý" (Không bắt buộc): textarea ghi chú + chip gợi ý ("+ Có máy chụp cầu", "+ Giao lưu ăn tối sau trận", "+ Khởi động kỹ").
  9. Footer cố định: nút "Xuất bản buổi giao lưu" + dòng "Thông báo tự động gửi đến 24 thành viên trong CLB".
- **Component tái sử dụng**:
  - `AppTopBar.stack` (back + title)
  - `FormSectionCard` (icon + tiêu đề + nhãn Bắt buộc/Không bắt buộc)
  - `ClubSelectorCard` (tên, verified, số thành viên, số dư quỹ) + `ClubPickerSheet`
  - `AppTextField`
  - `SkillLevelChipGrid` / `SelectableTileChip`
  - `DatePickerTile`, `TimeRangePickerTile`
  - `InfoBanner`
  - `VenuePickerCard` + `VenueSearchSheet`, `CourtSelectorSheet`
  - `NumberStepper` (dùng cho số sân và số người)
  - `LabeledSwitchTile`
  - `DropdownTile` (hạn hủy)
  - `CostBreakdownTable` / `CostLineItem` (dùng lại ở màn Chi tiết)
  - `PerPersonCostHighlight`
  - `PaymentMethodRadioTile`
  - `NotesField` + `SuggestionTagChips`
  - `StickyBottomActionBar` + `LoadingButton` (trạng thái đang đăng / thành công)
- **Dữ liệu hiển thị → entity/field**:
  - `Club`: `id`, `name: str`, `is_verified: bool`, `active_member_count: int` (24), `is_primary_for_user: bool` ("Nhóm chính").
  - `ClubFund`/`Wallet` (nhóm Ví quỹ): `available_balance: decimal` (3.450.000).
  - `Session` (payload tạo):
    - `club_id: uuid?` (null nếu buổi mở), `visibility: enum(club, public)`
    - `title: str`
    - `skill_level: enum(all, recreational, intermediate, advanced)` — gắn với hạng (Đồng–Bạc / Vàng / Bạch Kim+); có thể sinh `min_elo/max_elo`
    - `date: date`, `start_time: time`, `end_time: time` → `duration_minutes: int` (120)
    - `venue_id: uuid`, `court_ids: uuid[]` (Sân 3, Sân 4), `court_count: int` (2)
    - `capacity: int` (8), `waitlist_enabled: bool`, `waitlist_max: int` (4)
    - `free_cancel_hours_before: int` (4)
    - `settlement_method: enum(club_fund, qr_split)`
    - `notes: str?`, `tags: str[]`
    - `status: enum(draft, published, …)` ("Lưu nháp" / "Xuất bản")
  - `Venue`: `name`, `address`, `photo_url`, `surface: str` ("Thảm PVC tiêu chuẩn BWF"), `is_favorite: bool` ("Sân quen thuộc" theo user/CLB).
  - `Court`: `number: int`, `price_per_hour: decimal` (90.000).
  - `SessionExpense` (dòng dự toán): `category: enum(court, shuttle, drinks, other)`, `description: str` ("1 ống Yonex AS40"), `quantity`, `unit_price`, `amount: decimal`.
  - Tính toán: `total_estimated: decimal` (670.000), `per_person_estimated: decimal` (83.750), `per_person_with_subsidy: decimal` (65.000), `notify_count: int` (24).
- **Hành động & điều hướng**:
  - Back → quay lại Lịch (hỏi xác nhận nếu form đã sửa).
  - "Lưu nháp" → `POST /api/v1/sessions` với `status=draft` (hoặc `PATCH /api/v1/sessions/:id` nếu đã có nháp).
  - Đổi CLB (swap_horiz) → sheet chọn CLB `GET /api/v1/me/clubs?role=admin` + `GET /api/v1/clubs/:id/fund`.
  - "Tạo buổi giao lưu mở tự do ngoài CLB" → đặt `club_id=null`, `visibility=public`, ẩn quỹ CLB và phương thức trừ quỹ.
  - Chọn ngày/giờ → DatePicker/TimeRange picker; có thể kiểm tra sân trống `GET /api/v1/venues/:id/availability?date=&start=&end=`.
  - "Đổi sân" → `GET /api/v1/venues?near=lat,lng&favorite=true`; chọn số sân → `GET /api/v1/venues/:id/courts`.
  - Stepper số sân/số người → tính lại dự toán client-side (hoặc `POST /api/v1/sessions/estimate`).
  - Chip gợi ý → nối text vào ghi chú.
  - "Xuất bản buổi giao lưu" → `POST /api/v1/sessions` (`status=published`) hoặc `POST /api/v1/sessions/:id/publish`; server gửi push cho thành viên CLB; thành công → chuyển `/sessions/:id`.
- **Quy tắc nghiệp vụ suy ra**:
  - Tiền sân = `court_count × duration_h × price_per_hour` (2 × 2 × 90k = 360k).
  - Tổng dự kiến = tiền sân + cầu + nước/phụ phí = 670.000 đ.
  - Chia đều = `total / capacity` = 83.750 đ (làm tròn; JS dùng `Math.round`). Nên làm tròn lên bội số 1.000 hoặc 5.000.
  - Trợ giá quỹ: 65.000 đ/người → quỹ CLB bù `670.000 − 8 × 65.000 = 150.000 đ`. Quy tắc bù (cố định, % hay theo hạn mức) chưa được định nghĩa.
  - Stepper (theo JS): số sân 1–6; số người 4–24; khi tăng sân, số người tự tăng lên tối thiểu `courts × 4`; khi giảm sân, nếu người > `courts × 5` thì đặt lại `courts × 4`.
  - Khuyến nghị 4 người/sân; waitlist tối đa 4 người sau khi đủ slot chính thức.
  - Hủy miễn phí trước giờ đấu N tiếng (4h); hủy muộn hơn → mất phí hoặc phạt (chưa định nghĩa).
  - Quyết toán: (a) trừ quỹ CLB, tự tất toán sau khi buổi kết thúc; (b) VietQR động chia đều cho từng thành viên **đã check-in** (chia theo số người thực đến, không phải theo slot).
  - Cấp độ chọn "Trung bình - Khá" ↔ "Hạng Vàng" → liên kết skill level với tier Elo; nhãn "Tự cân bằng cặp" ngụ ý buổi dùng ghép cặp cân bằng Elo.
  - Thông báo tự động tới toàn bộ thành viên tích cực của CLB khi xuất bản.
  - Ngày giờ phải ở tương lai; sân phải trống trong khung giờ.
- **Trạng thái còn thiếu**:
  - Validation lỗi: tiêu đề trống, chưa chọn sân, giờ kết thúc ≤ giờ bắt đầu, sân đã kín lịch, quỹ không đủ khi chọn trừ quỹ.
  - Loading khi tải danh sách sân/CLB; lỗi khi xuất bản (hiện chỉ có spinner và "Tạo thành công!").
  - User không có CLB nào (chỉ được tạo buổi mở); user không phải admin CLB.
  - Không có phần thiết lập buổi định kỳ (dù tên mẫu là "Giao lưu thường kỳ Thứ 4") và không có phần thiết lập lệ phí cố định / giới hạn Elo trực tiếp (màn Lịch có "1.200 - 1.450 Elo").
  - Thiếu UI chỉnh sửa dòng chi phí (thêm/xóa/sửa giá cầu, nước) — chỉ hiển thị.
  - Không có toggle Elo/rated cho buổi, chọn khuôn mặt sân cụ thể (Sân 3 & 4) không có UI chọn.
- **Vấn đề / điểm chưa nhất quán**:
  - Tiêu đề header là "Chi Tiet Buoi Dau" (copy nhầm từ màn Chi tiết, thiếu dấu); phải là "Tạo buổi giao lưu".
  - Tiêu đề section "Thông tin trận đấu" nhưng nội dung là buổi giao lưu (nhầm khái niệm Session và Match).
  - Mâu thuẫn số tiền: hộp highlight ghi "~83.750 đ" là chia đều, kèm "Hoặc 65.000 đ nếu trích Quỹ CLB"; trong khi radio đang chọn "Trừ trực tiếp từ Quỹ CLB… không cần thu lẻ" → nếu trừ quỹ toàn bộ thì mỗi người trả 0đ hay 65.000đ? Màn Chi tiết và Lịch dùng 65.000đ.
  - "Khuyên dùng 4 người / sân" nhưng 2 sân × 4 = 8 người thì không ai nghỉ luân phiên; màn Tạo trận lại có "8/12 đã đến" và 4 người chờ. Giao lưu thực tế thường 5–6 người/sân.
  - Ghi chú "Khởi động lúc 17:45" khớp khung 18:00 nhưng ví dụ nằm ở buổi Thứ Bảy, còn màn Chi tiết (buổi Thứ 4) ghi khởi động 19:20.
  - Ngày "Thứ Bảy, 28/10" chỉ đúng năm 2023.
  - Thiếu chọn giá cầu theo số quả (1 ống = 12 quả); 1 ống cho 8 người × 2h có thể không đủ.
  - Không phân biệt "đặt sân" (booking với chủ sân) với "tạo buổi"; "2 tiếng trọn gói" ngụ ý app đặt sân hộ nhưng không có bước thanh toán cho chủ sân.

---

### Chi tiết buổi giao lưu (`e15512158cdc4644b66c3ef97e7abb41`)

- **Mục đích & người dùng**: xem đầy đủ thông tin một buổi, minh bạch chi phí, danh sách và hàng chờ, check-in GPS, hủy vé. Người dùng: member đã đăng ký (trạng thái "Đã giữ Slot #1"); admin xem để quản lý điểm danh.
- **Bố cục**:
  1. Header stack: back, logo, tiêu đề, ⋮, avatar.
  2. Hero card navy: badge "Đang mở đăng ký", "7/8 Slot", tên buổi, người tạo "Minh Hoàng (Admin CLB)", khối thông số (ngày giờ + thời lượng; sân + mặt sân/ánh sáng).
  3. Card địa điểm: tên sân, địa chỉ đầy đủ, khoảng cách "2.4 km", ảnh bản đồ với "Khoảng 8 phút đi xe máy" + nút "Chỉ đường".
  4. Section "Minh bạch chi phí" (badge "Ví Quỹ SmashPay"): ước tính/người 65.000₫, badge "Trừ ví tự động" / "Hoặc quét QR cuối buổi"; bảng chi phí (sân 360k, cầu 260k, nước 50k), tổng 670.000₫.
  5. Section "Danh sách thành viên" ("7 Đã giữ chỗ"): tab "Đã đăng ký 7/8" / "Hàng đợi 2"; danh sách 7 người (avatar, tên, nhãn BẠN/ADMIN, hạng + Elo, trạng thái); ô trống slot 8 + nút "Mời bạn".
  6. Panel Hàng đợi (ẩn mặc định): Hoàng Long "#1 (Chờ slot hủy)" - "Chờ đợt 1"; Văn Tiến "#2" - "Chờ đợt 2".
  7. Card "Lưu ý & Quy định buổi đấu" (3 gạch đầu dòng).
  8. Dock dưới cố định: "Trạng thái của bạn: Đã giữ Slot #1", nút "Hủy vé", nút "Check-in GPS".
- **Component tái sử dụng**:
  - `SessionHeroCard`, `StatusPill` ("Đang mở đăng ký"), `SlotCountPill`
  - `HostInfoRow` (avatar chữ cái đầu + tên + vai trò)
  - `SpecRow` (icon + dòng chính + dòng phụ)
  - `VenueMapCard` (static map + ETA + nút chỉ đường)
  - `CostBreakdownTable` (chung với màn Tạo buổi), `PerPersonCostBanner`, `PaymentMethodBadge`
  - `SectionHeader` (vạch dọc + tiêu đề + trailing)
  - `SegmentedTabs` với `CountBadge`
  - `ParticipantTile` (avatar + check badge/★, tên, `RoleTag` BẠN/ADMIN, `TierEloBadge`, `AttendanceStatusChip`)
  - `EmptySlotTile` (Mời bạn)
  - `WaitlistTile` (thứ tự, đợt)
  - `RulesListCard`
  - `BottomActionDock` (trạng thái + 2 nút), `ConfirmDialog` (hủy vé)
- **Dữ liệu hiển thị → entity/field**:
  - `Session`: `status: enum` (registration_open), `title`, `capacity` (8), `registered_count` (7), `waitlist_count` (2), `date` (25/10/2023), `start_time`/`end_time` (19:30–21:30), `duration_minutes` (120), `host: {id, display_name, initials, club_role}`, `rules: str[]` hoặc `notes: str`, `warmup_time: time` (19:20, có thể nằm trong notes), `settlement_method`.
  - `Venue`: `name`, `full_address` ("Số 12 Tân Phú, P. Tân Phú, Quận 7, TP. Hồ Chí Minh"), `surface`, `lighting/amenities: str[]` ("Ánh sáng chống chói"), `location: geography(Point)`, `map_snapshot_url`.
  - Tính toán: `distance_km` (2.4), `eta_minutes` (8, theo xe máy — cần Directions API).
  - `SessionCourt[]`: `court_number` (3, 4), `is_adjacent` (chỉ hiển thị).
  - `SessionExpense[]`: `icon/category`, `label`, `amount`; `total_estimated` (670.000); `per_person_estimated` (65.000).
  - `SessionRegistration[]`: `user_id`, `display_name`, `avatar_url`, `is_me: bool`, `club_role: enum(admin, member)`, `tier_name: str` ("Vàng II"), `elo: int` (1420), `status: enum` (confirmed "Đã xác nhận", checked_in "Đã ở sân", ready "Sẵn sàng", pending "Chưa xác nhận"), `slot_no: int`.
  - `Waitlist[]`: `position: int` (#1, #2), `wave: int` ("Chờ đợt 1/2"), `user.initials`.
  - Mẫu dữ liệu: Tuấn Kiệt Vàng II 1420 (Bạn), Minh Hoàng Bạch Kim I 1650 (Admin, Đã ở sân), Anh Dũng Bạc III 1200, Bích Phương Vàng I 1380, Quốc Huy Vàng III 1490, Thanh Bình Bạc I 1150 (Chưa xác nhận), Hải Nam Vàng II 1410.
- **Hành động & điều hướng**:
  - Load: `GET /api/v1/sessions/:id` (kèm venue, expenses, counts), `GET /api/v1/sessions/:id/registrations?status=active`, `GET /api/v1/sessions/:id/waitlist`.
  - ⋮ → sheet: Chia sẻ, Thêm vào lịch, (admin) Sửa buổi `PATCH /api/v1/sessions/:id`, Hủy buổi `POST /api/v1/sessions/:id/cancel`, Tạo trận → `/sessions/:id/matches/new`.
  - "Chỉ đường" → mở app bản đồ ngoài.
  - Tap thành viên → hồ sơ `/players/:userId`.
  - "Mời bạn" → share link mời / chọn bạn `POST /api/v1/sessions/:id/invites`.
  - "Hủy vé" → dialog xác nhận → `DELETE /api/v1/sessions/:id/registrations/me` (hoặc `POST …/registrations/me/cancel`); server hoàn tiền vào ví, đẩy người hàng chờ #1 lên.
  - "Check-in GPS" → lấy vị trí → `POST /api/v1/sessions/:id/check-in` body `{lat, lng}`; server kiểm tra `ST_DWithin(venue.location, point, radius)` và thời gian.
  - Admin (chưa có UI): điểm danh hộ `PATCH /api/v1/sessions/:id/registrations/:regId {status}`.
- **Quy tắc nghiệp vụ suy ra**:
  - Vòng đời đăng ký: `pending` (chưa xác nhận) → `confirmed` → `ready`/`checked_in` (đã ở sân); `cancelled`; `waitlisted`.
  - Khi hủy vé: slot nhường tự động cho người đầu hàng chờ ("Vị trí sẽ tự động nhường cho bạn Hoàng Long"), và "Số dư sẽ hoàn về Ví Quỹ SmashPay" → phí đã bị trừ/giữ trước khi đăng ký (escrow), hoàn theo chính sách hạn hủy miễn phí (4 tiếng).
  - "Chờ đợt 1/2": hàng chờ có thể được xét theo đợt (ví dụ đợt 1 = khi có người hủy; đợt 2 = trước giờ đấu X tiếng) — cần định nghĩa.
  - Check-in theo GPS (geofence quanh sân) và trong khung thời gian quanh giờ bắt đầu.
  - Thanh toán: trừ ví tự động, hoặc quét QR cuối buổi.
  - Hiển thị Elo + hạng cho từng người → dữ liệu dùng để ghép cặp ở màn Tạo trận.
  - Mời bạn "nhận ưu đãi" → có chương trình referral/khuyến mãi (chưa định nghĩa).
  - Bốc thăm cặp đấu đầu tiên lúc khởi động (19:20) → liên kết với chức năng "Bốc thăm ngẫu nhiên" ở màn Tạo trận.
- **Trạng thái còn thiếu**:
  - Variant theo vai trò: khách chưa đăng ký (CTA "Đăng ký"), người trong hàng chờ, admin (nút quản lý, điểm danh hộ, tạo trận).
  - Variant theo trạng thái buổi: hết chỗ, đã đóng đăng ký, đang diễn ra (link tới trận live), đã kết thúc (kết quả + quyết toán), đã hủy.
  - Check-in thất bại: ngoài bán kính, quá sớm/muộn, chưa cấp quyền vị trí, GPS kém.
  - Hủy vé sau hạn miễn phí (cảnh báo mất phí), hoàn tiền thất bại.
  - Hàng đợi rỗng, loading, lỗi tải.
  - Không có UI xác nhận tham gia cho người "Chưa xác nhận".
- **Vấn đề / điểm chưa nhất quán**:
  - Tiêu đề header "Chi Tiet Buoi Dau" thiếu dấu.
  - Chi phí mâu thuẫn: "Ước tính / người (8 slot) 65.000₫" nhưng 670.000 / 8 = 83.750₫; không ghi rõ phần quỹ CLB bù 150.000₫.
  - Dòng "Nước suối khoáng & đá lạnh 50.000₫" tính vào chi phí, nhưng quy định ghi "CLB tài trợ đá lạnh".
  - Quy định ghi "bóng thi đấu chuẩn Yonex Aerosensa 40" — cầu lông dùng từ "quả cầu", không phải "bóng".
  - "7 Đã giữ chỗ" và tab "7/8" tính cả Thanh Bình "Chưa xác nhận" → định nghĩa "giữ chỗ" chưa rõ.
  - Mâu thuẫn thanh toán: hủy vé thì "hoàn về ví" (đã trừ trước), trong khi màn Tạo buổi ghi "Tự động tất toán sau khi buổi kết thúc" và ở đây có "Hoặc quét QR cuối buổi".
  - Hạng: Minh Hoàng ở đây là "Bạch Kim I (1650)", ở màn Ranking là "Bạch Kim II" 1.590; Hải Nam ở đây "Vàng II (1410)", ở Ranking "Bạc III" 1.210.
  - Danh sách người đăng ký (7 người) không khớp người chơi ở màn Tạo trận (Minh Quân, Văn Đức, Hoàng Nam không có trong danh sách đăng ký; Minh Hoàng, Thanh Bình lại không có mặt trong trận/ghế chờ).
  - "Đã ở sân" và "Sẵn sàng" là hai trạng thái khác nhau nhưng không có chú thích phân biệt; cả ★ (admin) và ✓ (bạn) trên avatar không có chú giải.
  - "Sân số 3 & Sân số 4 (2 sân liền kề)" — "liền kề" không có field dữ liệu.

---

### Tạo trận đấu & Ghép cặp (`def45e8ff48b432fa9a5f6cfb8e867e0`)

- **Mục đích & người dùng**: trong một buổi đang diễn ra, chọn loại trận, thể thức, ghép 2 đội từ những người đã đến, xem độ cân bằng Elo và dự báo biến động Elo, sau đó bắt đầu chấm điểm. Người dùng: admin/host buổi (người điều phối sân), có thể là trọng tài.
- **Bố cục**:
  1. Header stack "Tạo Trận Đấu & Ghép Cặp".
  2. Banner ngữ cảnh: "CLB Smashers Q7 • Buổi #48", "Giao lưu thường kỳ Thứ 4", badge "Sân 3 • Trống", giờ 19:00–21:30, "Sân 3 & 4 (Nhà thi đấu Q7)", "8/12 đã đến".
  3. Segmented loại trận: Đôi nam / Đôi nam nữ / Đơn nam / Đơn nữ.
  4. Bento 2 ô: "Tính chất trận: Tính điểm Elo – Xếp hạng CLB Smashers" (badge K = 24); "Thể thức set: 3 Set chạm 21 – Deuce tối đa chạm 30" (link "Thay đổi").
  5. Sân mô phỏng (navy): "Chạm slot để đổi người"; Đội A (2 thẻ người chơi: số vị trí, tên, hạng, Elo, nút đổi) + "Tổng Elo 2,670 (TB 1,335)"; dải VS với % thắng 49%/51%, thanh cân bằng, "Chênh lệch 10 Elo • Cực kỳ cân tài cân sức!"; Đội B tương tự ("Tổng Elo 2,680 (TB 1,340)").
  6. Card "Dự kiến biến động Elo" (Tối đa K=24): Nếu A thắng (Tuấn Kiệt +16, Minh Quân +19); Nếu B thắng (Văn Đức +14, Hoàng Nam +11).
  7. "Thành viên chờ đấu – 4 người đang nghỉ ngơi ngoài sân" + nút "Ghép cân bằng" và "Bốc thăm ngẫu nhiên"; lưới 4 thẻ người chờ (tên, Elo, chấm online, nút +).
  8. Footer cố định: "Lưu nháp", "Bắt đầu trận & Chấm điểm".
- **Component tái sử dụng**:
  - `SessionContextBanner` (CLB, số buổi, sân, giờ, số người đã đến)
  - `CourtStatusPill`
  - `MatchTypeSegmentedControl`
  - `MatchConfigTile` (Elo rated + K, thể thức) + `MatchFormatSheet`
  - `CourtArena` gồm `TeamSlotPanel` → `PlayerSlotCard` (số vị trí, `TierBadge`, Elo, nút swap)
  - `WinProbabilityBar` / `BalanceMeter`
  - `EloForecastCard` (dùng lại ở màn Ghi điểm)
  - `BenchPlayerChip` (tên, Elo, chấm trạng thái, nút +)
  - `PlayerPickerSheet` (khi chạm slot)
  - `StickyBottomActionBar`
- **Dữ liệu hiển thị → entity/field**:
  - `Session`: `club.name`, `sequence_no: int` (Buổi #48), `title`, `start_time`/`end_time`, `courts[]`, `checked_in_count: int` (8), `capacity: int` (12?).
  - `Court` (trong buổi): `number` (3), `live_status: enum(free, in_match)` ("Trống").
  - `Match` (payload):
    - `session_id`, `court_id`
    - `match_type: enum(MD, XD, MS, WS)` (đôi nam, đôi nam nữ, đơn nam, đơn nữ; thiếu WD đôi nữ)
    - `is_rated: bool` (tính Elo), `k_factor: int` (24), `rating_pool: club_id`
    - `best_of: int` (3), `points_per_game: int` (21), `max_points: int` (30)
    - `status: enum(draft, live, …)`
  - `MatchParticipant[]`: `user_id`, `side: enum(A, B)`, `position: int` (1, 2), snapshot `elo_before: int`, `tier_name`.
  - Tính toán: `team_elo_sum`, `team_elo_avg`, `win_probability_a/b: decimal`, `elo_diff: int`, `projected_delta[user_id][if_a_wins|if_b_wins]: int`.
  - Bench: danh sách người `checked_in` chưa ở trận nào: `user_id`, `display_name`, `avatar_url`, `elo`, `presence: enum(resting, playing)`, (nên có) `games_played_today`, `wait_minutes`.
- **Hành động & điều hướng**:
  - Load: `GET /api/v1/sessions/:id/live` (courts + trạng thái), `GET /api/v1/sessions/:id/bench` (người đã check-in, đang rảnh, kèm Elo theo category).
  - Chọn loại trận → lọc bench theo giới tính và chọn rating category tương ứng.
  - "Thay đổi" thể thức → sheet chọn (1 set/3 set, 11/15/21 điểm, deuce, cap).
  - Chạm slot / nút đổi → `PlayerPickerSheet`; nút + ở bench → thêm vào slot trống.
  - "Ghép cân bằng" → `POST /api/v1/sessions/:id/matchmaking/balance` body `{player_ids, match_type}` → trả về đề xuất đội + xác suất.
  - "Bốc thăm ngẫu nhiên" → `POST /api/v1/sessions/:id/matchmaking/random`.
  - Dự báo Elo → `POST /api/v1/ratings/preview` body `{match_type, side_a: [ids], side_b: [ids], k}` (hoặc tính client nhưng nên dùng server làm nguồn đúng).
  - "Lưu nháp" → `POST /api/v1/matches` `status=draft` (xếp hàng sân).
  - "Bắt đầu trận & Chấm điểm" → `POST /api/v1/matches` + `POST /api/v1/matches/:id/start` → điều hướng `/matches/:id/live`.
- **Quy tắc nghiệp vụ suy ra**:
  - Elo đội = trung bình Elo 2 thành viên; xác suất thắng `E_A = 1 / (1 + 10^((R_B − R_A)/400))`.
  - Biến động Elo theo cá nhân: số liệu mẫu bên A khớp mô hình "Elo cá nhân vs Elo trung bình đội đối thủ": Tuấn Kiệt 1420 vs 1515 → E≈0,37 → +15; Minh Quân 1250 vs 1515 → E≈0,18 → +20 (mẫu ghi +16/+19). Người yếu hơn được cộng nhiều hơn. Đề xuất: `Δ_i = K × (S − 1/(1+10^((R_opp_avg − R_i)/400)))`.
  - K = 24 cho trận (màn Ranking ghi K=32 cho mùa → cần quy tắc K theo mùa/số trận/loại trận).
  - Thể thức chuẩn BWF: thắng 2/3 game, game 21 điểm, phải hơn 2 điểm, chạm 30 là thắng (29–29 → điểm 30 quyết định).
  - Ghép cân bằng: thuật toán "Elo Min-Difference" (minimize |avg_A − avg_B|) trên nhóm người đang chờ; nên ưu tiên người chờ lâu/ít trận.
  - Chỉ người đã check-in và không đang ở trận khác mới được chọn; một sân chỉ có một trận live.
  - Loại trận ràng buộc giới tính (đôi nam: 4 nam; đôi nam nữ: mỗi đội 1 nam 1 nữ; đơn: 1 vs 1) → cần field `gender` trong hồ sơ.
  - Trận có thể không tính Elo (giao lưu vui) → `is_rated=false`.
- **Trạng thái còn thiếu**:
  - Thiếu người (bench < số slot cần), slot trống trong đội, cùng một người ở 2 slot.
  - Tất cả sân đang bận (không có sân "Trống") → đưa vào hàng đợi sân.
  - Chế độ đơn (chỉ 1 slot mỗi đội) chưa có layout.
  - Người chơi chưa có Elo (người mới, provisional rating).
  - Loading khi ghép tự động, lỗi API; quyền: member thường không được tạo trận tính Elo.
  - Không thấy danh sách trận đang diễn ra trên các sân khác / hàng đợi trận kế tiếp.
- **Vấn đề / điểm chưa nhất quán**:
  - **Lỗi số liệu nghiêm trọng**: Đội B = Văn Đức 1.380 + Hoàng Nam 1.650 = **3.030** (TB 1.515), nhưng UI ghi "2,680 (TB 1,340)". Chênh lệch thực là 180 Elo trung bình → xác suất ≈ 26%/74%, không phải 49%/51%, và không phải "Chênh lệch 10 Elo • Cực kỳ cân tài cân sức".
  - Dự báo bên B (+14, +11) không khớp công thức nào nhất quán với bên A; đội mạnh hơn hẳn mà thắng chỉ nên được +4 → +10. Không hiển thị điểm bị trừ khi thua.
  - Giờ buổi "19:00 - 21:30" khác "19:30 - 21:30" ở Lịch/Chi tiết; địa điểm "Nhà thi đấu Q7" khác "Sân Cầu Lông Tân Phong".
  - "8/12 đã đến" trong khi buổi có 8 slot; 4 người trên sân + 4 người chờ = 8 nhưng thiếu Minh Hoàng (admin, "Đã ở sân") và Thanh Bình.
  - Người chơi trong trận (Minh Quân, Văn Đức, Hoàng Nam) không có trong danh sách đăng ký buổi ở màn Chi tiết.
  - Bench có Bích Phương (nữ) trong khi đang chọn "Đôi nam" — cần lọc theo giới tính.
  - Thiếu loại "Đôi nữ"; màn Ranking dùng tên "Đôi phối hợp" thay vì "Đôi nam nữ" (cần thống nhất enum).
  - Màu hạng dùng class Tailwind mặc định (`amber`, `slate`, `cyan`) ngoài token design system.
  - "Tối đa K=24" ngụ ý K là trần biến động, nhưng trong Elo K là hệ số; diễn đạt dễ hiểu nhầm.

---

### Ghi điểm trận đấu trực tiếp (`b4818682860f43b2aa2cc9b39cd84ef6`)

- **Mục đích & người dùng**: bảng điểm trực tiếp cho 1 trận: cộng/hoàn tác điểm, theo dõi giao cầu/vị trí, thao tác đổi sân, nghỉ, kết thúc và xác nhận kết quả để ghi Elo. Người dùng: trọng tài/người chấm điểm (có thể là một người chơi hoặc admin); khán giả xem qua "Chia sẻ livescore".
- **Bố cục**:
  1. Header stack "Ghi Điểm Trận Đấu Trực Tiếp".
  2. Card thông tin trận: chấm đỏ "Trực tiếp • Giao lưu Thứ 4 - Sân 3", đồng hồ "32:15"; tag "Đôi Nam", "Chạm 21 • Set 3 (Quyết định)", "BXH SmashRank"; dải kết quả set trước (Set 1 21–18 A thắng, Set 2 19–21 B thắng).
  3. Bảng điểm 2 cột: Đội A (navy, pill "Giao cầu • Phải", 2 tên + Elo, điểm 18, nút undo + "+1"); Đội B (trắng, pill "Đỡ cầu", 2 tên + Elo, điểm 16, undo + "+1").
  4. Card "Sơ đồ vị trí giao nhận cầu" (badge "Ô chẵn (18đ)"): sơ đồ sân mini có lưới, 4 ô với tên người, đánh dấu GIAO/NHẬN; thanh công cụ 3 nút: Đổi sân, Đổi tay giao, Nghỉ 60s.
  5. Card "Dự kiến biến động Elo SmashRank" (Hệ số K=24): nếu A thắng / nếu B thắng; ghi chú "Kết quả cần 2 đội trưởng nhấn duyệt hoặc quét mã QR sau trận để tự động ghi điểm."
  6. Nút lớn "Kết thúc & Xác nhận kết quả"; link "Quét mã xác nhận" và "Chia sẻ livescore".
- **Component tái sử dụng**:
  - `LiveIndicator` + `MatchTimer`
  - `MatchMetaTags` (loại trận, luật, set hiện tại)
  - `SetScoreStrip` / `SetResultChip`
  - `TeamScorePanel` (biến thể `serving` / `receiving`): `ServeStatusPill`, `PlayerEloRow`, `BigScoreText` (font numeric-score/display), `ScoreIncrementButton`, `UndoButton`
  - `ServiceCourtDiagram` (vị trí chẵn/lẻ, server/receiver)
  - `MatchToolbarButton` (đổi sân, đổi giao, nghỉ)
  - `EloForecastCard` (chung với màn Tạo trận)
  - `InfoNote`
  - `PrimaryLargeButton`, `TextIconLink`
  - `TimeoutCountdownSheet` (chưa vẽ), `MatchResultConfirmSheet`, `QrConfirmScanner`
- **Dữ liệu hiển thị → entity/field**:
  - `Match`: `id`, `status: enum(live)`, `match_type` (MD), `court.number` (3), `session.title`, `started_at: timestamptz` → `elapsed` (32:15), `points_per_game` (21), `current_game_no` (3), `is_deciding_game: bool`, `k_factor` (24), `rating_scope` ("SmashRank").
  - `MatchGame[]`: `game_no: int`, `score_a: int`, `score_b: int`, `winner_side: enum(A,B)?` (21–18 A, 19–21 B, game 3: 18–16 đang chơi).
  - Trạng thái giao cầu (live state): `serving_side: A|B`, `server_user_id` (Tuấn Kiệt), `receiver_user_id` (Văn Đức), `service_court: enum(right_even, left_odd)`, vị trí từng người `positions{user_id: court_half}`, `ends_switched: bool`.
  - `MatchParticipant`: `display_name`, `elo_before` (1420, 1250, 1380, 1610), `projected_delta`.
  - `ScoreEvent` (để undo/livescore): `seq: int`, `game_no`, `side_scored`, `score_a`, `score_b`, `server_after`, `created_at`, `created_by`.
  - `MatchConfirmation`: `user_id` (đội trưởng), `side`, `method: enum(approve, qr)`, `confirmed_at`.
- **Hành động & điều hướng**:
  - Load + realtime: `GET /api/v1/matches/:id`; kênh WebSocket `/api/v1/ws/matches/:id` (hoặc SSE) để đồng bộ nhiều thiết bị và livescore.
  - "+1" đội A/B → `POST /api/v1/matches/:id/points` body `{side}` → server trả trạng thái mới (điểm, người giao, ô giao, kết thúc game?).
  - Undo → `DELETE /api/v1/matches/:id/points/last` (hoàn tác rally cuối, nên dùng một nút undo chung).
  - "Đổi sân" → `POST /api/v1/matches/:id/events` `{type: "switch_ends"}`; "Đổi tay giao" → `{type: "set_server", user_id}`; "Nghỉ 60s" → `{type: "interval", seconds: 60}`.
  - "Kết thúc & Xác nhận kết quả" → `POST /api/v1/matches/:id/finish` → `status=pending_confirmation`.
  - Duyệt của đội trưởng → `POST /api/v1/matches/:id/confirmations` `{method: "approve"}`; "Quét mã xác nhận" → mở camera, quét QR do server cấp `GET /api/v1/matches/:id/confirmation-qr` → `POST /api/v1/matches/:id/confirmations {method: "qr", token}`.
  - Khi đủ xác nhận → server ghi `RatingHistory`, cập nhật `PlayerRating`, trả về Elo mới; điều hướng sang màn kết quả trận (chưa có) hoặc về màn buổi.
  - "Chia sẻ livescore" → share link công khai `/live/:matchId` (`GET /api/v1/public/matches/:id`).
  - ⋮ → Tạm dừng, hủy trận `POST /api/v1/matches/:id/abandon`, đổi người chấm điểm.
- **Quy tắc nghiệp vụ suy ra**:
  - Luật tính điểm rally BWF: mỗi rally 1 điểm; game 21, phải hơn 2 điểm; chạm 30 thắng; thắng 2/3 game.
  - Giao cầu đánh đôi: điểm đội giao chẵn → giao từ ô phải (ô chẵn), lẻ → ô trái; chỉ đội giao thắng rally thì người giao đổi ô; đội nhận thắng rally → giành quyền giao, không đổi ô. Mẫu: A 18 điểm (chẵn) → Tuấn Kiệt giao ô phải ✓, Văn Đức nhận chéo ✓.
  - Nghỉ: 60s khi một đội chạm 11 trong game; 120s giữa các game; game quyết định đổi sân khi đội dẫn chạm 11.
  - Đổi sân sau mỗi game.
  - Kết quả chỉ được ghi Elo khi 2 đội trưởng duyệt hoặc quét QR (chống gian lận) → cần định nghĩa "đội trưởng" (ví dụ người slot 1 mỗi đội) và timeout tự xác nhận.
  - K = 24 cho trận; Elo dự kiến cố định theo snapshot `elo_before` khi bắt đầu trận.
  - Bảng xếp hạng được gọi là "SmashRank" → hệ xếp hạng có phạm vi (CLB / toàn hệ thống?).
- **Trạng thái còn thiếu**:
  - Tự phát hiện kết thúc game/trận (game point, match point, deuce 20–20, 29–29) và chuyển sang game kế tiếp — chưa có UI.
  - Màn countdown khi nghỉ; thông báo đổi sân tự động ở 11 điểm game 3.
  - Mất kết nối / offline (cần hàng đợi sự kiện cục bộ và đồng bộ lại), xung đột khi 2 thiết bị cùng chấm.
  - Trạng thái chờ xác nhận, bị từ chối/tranh chấp kết quả, hết thời gian xác nhận.
  - View chỉ đọc cho người xem (không có nút +1).
  - Trận không tính Elo (ẩn card Elo); trận đơn (1 người mỗi đội, sơ đồ khác).
  - Màn tổng kết sau trận (Elo thực nhận, thống kê).
- **Vấn đề / điểm chưa nhất quán**:
  - Elo Hoàng Nam là 1.610 ở đây nhưng 1.650 ở Tạo trận và Ranking.
  - Undo theo từng đội gây sai logic giao cầu; nên là undo rally cuối duy nhất. JS demo cho phép điểm vượt mọi giới hạn và "Kết thúc" ở bất kỳ tỷ số nào (18–16 vẫn "hoàn tất Set 3").
  - Nút "Kết thúc & Xác nhận kết quả" quá nổi bật khi trận chưa xong → dễ bấm nhầm; nên chỉ mở khi có người thắng hoặc yêu cầu xác nhận 2 bước.
  - Nút "Đổi tay giao" thủ công mâu thuẫn với việc app tự tính theo luật (chỉ nên dùng để sửa).
  - Sơ đồ sân: comment trong code ghi "Top Left Box (Left Court / Odd)" / "Bottom Left (Right Court / Even)" — cần quy ước hướng nhìn rõ ràng khi đổi sân.
  - Branding lẫn lộn: "SmashClub" (logo), "SmashRank" (BXH), "SmashPay" (ví), dự án tên "BadmintonHub".
  - Màu "đội B thắng set 2" dùng màu `error` (đỏ) — đỏ nên dành cho lỗi; nên dùng màu riêng cho đội B.
  - Khái niệm "đội trưởng" xuất hiện lần đầu, không có ở màn Tạo trận.

---

### Bảng xếp hạng Elo CLB (`b6455a31bb9048de929cc4aa1bfef162`)

- **Mục đích & người dùng**: tab xếp hạng của CLB theo mùa và theo nội dung; member xem vị trí của mình, top 3, bảng chi tiết, thang hạng và tiến trình lên hạng. Shell `mobile_tab`.
- **Bố cục**:
  1. Header tab: "SmashClub" / "Bảng Xếp Hạng Elo Clb", tìm kiếm, thông báo, avatar.
  2. Banner CLB: "Mùa giải Tháng 10/2024", "CLB Smashers Q7", "24 vận động viên • Cập nhật 15 phút trước", icon huy chương; hàng meta "Hệ số thi đấu K=32", "Còn 11 ngày".
  3. Tab nội dung (chip cuộn ngang): Đơn nam / Đôi nam / Đôi phối hợp / Tất cả.
  4. Bộ chọn thời gian "Mùa này (Tháng 10)" + nút bộ lọc nâng cao.
  5. Card "Vị trí của bạn": "+18 Elo tối qua", "🔥 Chuỗi 4 trận", avatar, tên + "Bạn", "Hạng Vàng II", "68% Thắng (17T - 8B)", "Hạng hiện tại #5", "1,420 Elo Points".
  6. "Bục Vinh Danh Top 3": #2 Minh Hoàng (Bạch Kim II, 1.590, 75%), #1 Hoàng Nam (Quán quân, Bạch Kim I, 1.650, "Bất bại 7 trận", 82% (23-5)), #3 Quốc Huy (Vàng III, 1.490, 64%).
  7. "Bảng Xếp Hạng Chi Tiết – 24 Vận động viên": hàng #4–#9 (thứ hạng, mũi tên thay đổi hạng, avatar, tên, tier, số trận T-B, Elo); hàng của bạn được tô nổi.
  8. Nút "Xem toàn bộ 24 thành viên".
  9. Card "Thang Cấp Bậc Elo" (Quy chuẩn CLB): tiến trình "lên Bạch Kim I – Cần +180 Elo" (thanh 70%, "Vàng II (1,420)" → "Mục tiêu: Bạch Kim I (1,600)"); lưới 5 bậc (Đồng <1.000, Bạc 1.000–1.2k, Vàng 1.300–1.5k, B.Kim 1.600–1.8k, K.Cương 1.900+); nút "Quy tắc Elo", "Lịch sử điểm".
  10. Bottom nav (biến thể): Trang chủ, Lịch đấu, BXH Elo, Ví quỹ, Cá nhân.
- **Component tái sử dụng**:
  - `ClubSeasonBanner` (mùa, số VĐV, cập nhật lúc, K, còn N ngày)
  - `CategoryChipTabs` (dùng chung enum loại trận)
  - `SeasonSelector` + `LeaderboardFilterSheet`
  - `MyRankCard` (delta gần nhất, streak, tier, W/L, rank, Elo)
  - `Podium` + `PodiumColumn` (rank 1/2/3)
  - `LeaderboardRow` (biến thể `isMe`) + `RankDeltaIndicator` (lên/xuống/giữ)
  - `TierBadge` / `EloBadge` (dùng ở mọi màn có tên người chơi)
  - `StreakBadge`, `WinRateChip`
  - `TierProgressCard` + `TierLadder`
  - `ExpandListButton`
- **Dữ liệu hiển thị → entity/field**:
  - `Club`: `name`, `member_count` (24).
  - `Season`: `id`, `club_id`, `name` ("Tháng 10/2024"), `starts_at`, `ends_at` → `days_left` (11), `k_factor: int` (32), `status: enum(active, closed)`.
  - `Leaderboard` meta: `updated_at: timestamptz` ("15 phút trước"), `category: enum(MS, MD, XD, all)`, `total_players: int`.
  - `PlayerRating` (theo user × club × category × season): `user_id`, `elo: int`, `rank: int`, `rank_change: int` (+2, +1, −1, 0, +3), `tier: {name, division}` (Vàng II), `matches_played: int`, `wins: int`, `losses: int`, `win_rate: decimal` (68%), `current_streak: int` (4 thắng, 7 bất bại), `last_delta: int` (+18), `last_delta_at` ("tối qua").
  - `Tier` (config theo CLB): `code`, `name` (Đồng, Bạc, Vàng, Bạch Kim, Kim Cương), `division: int` (I–III), `min_elo: int`, `max_elo: int?`, `icon`, `color`.
  - Tiến trình: `next_tier_name`, `next_tier_min_elo` (1.600), `elo_needed` (180), `progress_pct` (70).
  - Mẫu bảng: #4 Bích Phương Vàng I 1.440 (15 trận 10T-5B); #5 Tuấn Kiệt Vàng II 1.420 (25 trận 17T-8B); #6 Văn Đức Vàng I 1.380 (20 trận 12T-8B); #7 Tuấn Anh Bạc I 1.310 (18 trận 10T-8B); #8 Minh Quân Bạc III 1.250 (12 trận 7T-5B); #9 Hải Nam Bạc III 1.210 (14 trận 6T-8B).
- **Hành động & điều hướng**:
  - Load: `GET /api/v1/clubs/:clubId/leaderboard?category=MS&season_id=current&limit=20&cursor=` và `GET /api/v1/clubs/:clubId/leaderboard/me?category=&season_id=`.
  - Chip nội dung / chọn mùa → đổi query; `GET /api/v1/clubs/:clubId/seasons`.
  - Bộ lọc nâng cao (tune) → sheet (giới tính, hạng, chỉ thành viên tích cực…).
  - Tìm kiếm → tìm người chơi trong BXH `?q=`.
  - Tap hàng/podium → hồ sơ người chơi `/players/:userId` (lịch sử Elo, trận gần đây).
  - "Xem toàn bộ 24 thành viên" → phân trang/infinite scroll.
  - "Quy tắc Elo" → trang tĩnh/markdown `GET /api/v1/clubs/:clubId/rating-rules` (K, tier, cách tính).
  - "Lịch sử điểm" → `/me/rating-history` → `GET /api/v1/users/me/rating-history?club_id=&category=`.
  - Pull-to-refresh để cập nhật.
- **Quy tắc nghiệp vụ suy ra**:
  - Xếp hạng theo Elo giảm dần, tách theo nội dung (đơn nam, đôi nam, đôi phối hợp) và có tab tổng hợp "Tất cả" (cách gộp chưa rõ: Elo chung hay trung bình).
  - Xếp hạng theo mùa (tháng), có ngày kết thúc → cuối mùa cần chốt BXH, có thể reset mềm Elo (soft reset) hoặc giữ nguyên; `rank_change` so với snapshot trước (ngày/tuần).
  - K mùa = 32 (khác K = 24 ở trận) → có thể K phụ thuộc mùa, số trận (provisional), loại trận.
  - Tier theo ngưỡng Elo cấu hình bởi CLB ("Quy chuẩn CLB"); mỗi tier có các bậc I–III.
  - Win rate = wins / matches; streak = số trận thắng (hoặc bất bại) liên tiếp.
  - BXH được tính lại theo lịch/sự kiện ("Cập nhật 15 phút trước") → có thể dùng materialized view hoặc job.
- **Trạng thái còn thiếu**:
  - User chưa có trận nào trong mùa/nội dung (chưa có hạng, "cần N trận để xếp hạng").
  - CLB ít hơn 3 người (podium thiếu), mùa đã kết thúc (xem lại), chưa thuộc CLB nào.
  - User nằm trong top 3 (card "Vị trí của bạn" trùng podium), user ngoài trang hiển thị.
  - Loading skeleton, lỗi mạng, empty khi lọc.
  - Chọn CLB khi user thuộc nhiều CLB (chưa có selector CLB).
- **Vấn đề / điểm chưa nhất quán**:
  - Tiêu đề "Bảng Xếp Hạng Elo Clb" sai viết hoa ("CLB").
  - Bottom nav khác 4 màn còn lại: thay "Cộng đồng" bằng "BXH Elo" và đổi thứ tự → cần chốt cấu trúc tab chung (5 tab gốc không có BXH).
  - **Thang hạng không liên tục**: Bạc 1.000–1.2k, Vàng 1.300–1.5k, Bạch Kim 1.600–1.8k, Kim Cương 1.900+ → bỏ trống 1.200–1.300, 1.500–1.600, 1.800–1.900. Hệ quả: Minh Hoàng 1.590 "Bạch Kim II" và Minh Quân 1.250, Hải Nam 1.210 "Bạc III" nằm trong vùng trống; Tuấn Anh 1.310 ghi "Bạc I" nhưng theo thang là Vàng.
  - Thứ tự bậc La Mã mâu thuẫn: ở Vàng thì I (1.380) < II (1.420) < III (1.490) — số càng lớn càng cao; ở Bạch Kim thì I (1.650) > II (1.590). Đề xuất chuẩn hóa (vd: III < II < I như game phổ biến, hoặc ngược lại) và sinh tier tự động từ Elo, không lưu tay.
  - Tiến trình "lên Bạch Kim I – Cần +180 Elo": 1.600 − 1.420 = 180 đúng, nhưng bậc kế tiếp của Vàng II phải là Vàng III; thanh 70% không khớp công thức nào (1.420 trong khoảng 1.300–1.600 = 40%).
  - K = 32 ở đây, K = 24 ở màn Tạo trận/Ghi điểm.
  - Số liệu người chơi lệch giữa các màn: Bích Phương 1.440 (ở đây) vs 1.380 (Chi tiết, Tạo trận); Hải Nam 1.210 Bạc III vs 1.410 Vàng II; Minh Hoàng 1.590 Bạch Kim II vs 1.650 Bạch Kim I; Hoàng Nam 1.650 vs 1.610 (Ghi điểm).
  - Tab "Đơn nam" đang chọn nhưng danh sách có Bích Phương (nữ); số liệu Tuấn Kiệt (Vàng II, 1.420) giống hệt Elo đôi nam ở các màn khác → không rõ Elo tách theo nội dung hay dùng chung.
  - "Mùa giải Tháng 10/2024" lệch năm với lịch (2023).
  - Mục "Quán quân" dùng khi mùa chưa kết thúc (còn 11 ngày) → nên là "Dẫn đầu".
  - Dùng emoji (🥈🥉🔥💠💎) và màu hex cứng (`#F59E0B`, `#B45309`, `#7C3AED`) ngoài token; nên chuyển thành token màu tier + icon.
  - Class `w-13 h-13`, `w-18 h-18` không tồn tại trong Tailwind mặc định → avatar có thể không đúng kích thước (cần đặt kích thước rõ khi dựng Flutter).

---

## Tổng hợp nhóm

### Entity & quan hệ

| Entity | Field chính | Quan hệ |
|---|---|---|
| `User` / `Player` | `id`, `display_name`, `avatar_url`, `gender: enum(male, female)`, `phone` | 1-n `ClubMember`, 1-n `SessionRegistration`, 1-n `PlayerRating` |
| `Club` | `id`, `name`, `is_verified`, `active_member_count` | 1-n `ClubMember`, 1-n `Session`, 1-n `Season`, 1-1 `ClubFund` (nhóm Ví quỹ) |
| `ClubMember` | `club_id`, `user_id`, `role: enum(owner, admin, member)`, `is_primary`, `joined_at` | n-1 `Club`, n-1 `User` |
| `Venue` | `id`, `name`, `address`, `location geography(Point,4326)`, `surface`, `amenities: text[]`, `photo_url` | 1-n `Court`; `FavoriteVenue(user/club, venue)` |
| `Court` | `id`, `venue_id`, `number`, `price_per_hour` | n-1 `Venue` |
| `Session` (buổi giao lưu) | `id`, `club_id?`, `host_id`, `sequence_no`, `visibility: enum(club, public)`, `title`, `date`, `start_time`, `end_time`, `venue_id`, `capacity`, `waitlist_enabled`, `waitlist_max`, `free_cancel_hours_before`, `skill_level`, `min_elo?`, `max_elo?`, `settlement_method: enum(club_fund, qr_split, wallet)`, `fee_per_person`, `fund_subsidy_amount`, `notes`, `tags[]`, `status: enum(draft, published, registration_open, full, in_progress, finished, settled, cancelled)` | n-n `Court` qua `SessionCourt`; 1-n `SessionExpense`, `SessionRegistration`, `Match` |
| `SessionCourt` | `session_id`, `court_id`, `live_status: enum(free, in_match)` | |
| `SessionExpense` | `session_id`, `category: enum(court, shuttle, drinks, other)`, `description`, `quantity`, `unit_price`, `amount`, `is_estimate` | Liên kết với giao dịch quỹ khi quyết toán |
| `SessionRegistration` | `id`, `session_id`, `user_id`, `slot_no?`, `status: enum(pending, confirmed, waitlisted, checked_in, cancelled, no_show)`, `waitlist_position?`, `waitlist_wave?`, `fee_amount`, `payment_status`, `checked_in_at`, `checkin_location geography(Point)`, `cancelled_at` | Unique (`session_id`, `user_id`) |
| `SessionInvite` | `session_id`, `inviter_id`, `invitee_id?/token`, `status` | |
| `Season` | `id`, `club_id`, `name`, `starts_at`, `ends_at`, `k_factor`, `status` | 1-n `PlayerRating` |
| `TierDefinition` | `club_id?`, `code`, `name`, `division`, `min_elo`, `max_elo`, `color`, `icon` | Cấu hình; tier của người chơi được suy ra từ Elo |
| `Match` | `id`, `session_id`, `court_id`, `match_type: enum(MS, WS, MD, WD, XD)`, `is_rated`, `k_factor`, `season_id`, `best_of`, `points_per_game`, `max_points`, `status: enum(draft, live, pending_confirmation, confirmed, disputed, abandoned)`, `scorer_id`, `started_at`, `ended_at`, `winner_side`, live state (`serving_side`, `server_id`, `current_game_no`) | 1-n `MatchParticipant`, `MatchGame`, `ScoreEvent`, `MatchConfirmation` |
| `MatchParticipant` | `match_id`, `user_id`, `side: enum(A, B)`, `position`, `is_captain`, `elo_before`, `elo_after`, `elo_delta` | |
| `MatchGame` | `match_id`, `game_no`, `score_a`, `score_b`, `winner_side` | |
| `ScoreEvent` | `match_id`, `seq`, `game_no`, `type: enum(point, undo, switch_ends, set_server, interval)`, `side`, `score_a`, `score_b`, `created_by`, `created_at` | Event log cho undo/realtime/offline sync |
| `MatchConfirmation` | `match_id`, `user_id`, `side`, `method: enum(approve, qr)`, `confirmed_at` | |
| `PlayerRating` | `user_id`, `club_id`, `category`, `season_id`, `elo`, `matches`, `wins`, `losses`, `current_streak`, `last_delta`, `rank`, `rank_prev` | Unique (`user_id`, `club_id`, `category`, `season_id`) |
| `RatingHistory` | `user_id`, `match_id`, `category`, `elo_before`, `elo_after`, `delta`, `created_at` | n-1 `Match` |

Quan hệ chính: `Club 1-n Session 1-n Match 1-n MatchParticipant n-1 User`; `Session 1-n SessionRegistration n-1 User`; `Match (confirmed) → RatingHistory → cập nhật PlayerRating`; `Session (finished) → SessionExpense → giao dịch ClubFund/Wallet` (nhóm Ví quỹ).

### Danh sách endpoint (REST `/api/v1`)

Buổi giao lưu:
- `GET /sessions?from=&to=&club_id=&registered=me&has_slots=true&lat=&lng=&q=`
- `GET /sessions/calendar?from=&to=` (đếm/dot theo ngày)
- `POST /sessions` (draft/published) · `GET /sessions/:id` · `PATCH /sessions/:id` · `POST /sessions/:id/publish` · `POST /sessions/:id/cancel`
- `POST /sessions/estimate` (dự toán chi phí, tùy chọn)
- `GET /sessions/:id/registrations` · `POST /sessions/:id/registrations` · `DELETE /sessions/:id/registrations/me` · `PATCH /sessions/:id/registrations/:regId`
- `GET /sessions/:id/waitlist` · `POST /sessions/:id/waitlist`
- `POST /sessions/:id/check-in` `{lat, lng}`
- `POST /sessions/:id/invites`
- `GET /sessions/:id/live` · `GET /sessions/:id/bench`
- `POST /sessions/:id/settle` (quyết toán; nhóm Ví quỹ)

CLB, sân:
- `GET /me/clubs?role=admin` · `GET /clubs/:id/fund`
- `GET /venues?near=lat,lng&favorite=true` · `GET /venues/:id` · `GET /venues/:id/courts` · `GET /venues/:id/availability?date=&start=&end=`

Trận đấu:
- `POST /sessions/:id/matchmaking/balance` · `POST /sessions/:id/matchmaking/random`
- `POST /ratings/preview`
- `POST /matches` · `GET /matches/:id` · `POST /matches/:id/start`
- `POST /matches/:id/points` · `DELETE /matches/:id/points/last` · `POST /matches/:id/events`
- `POST /matches/:id/finish` · `POST /matches/:id/abandon`
- `GET /matches/:id/confirmation-qr` · `POST /matches/:id/confirmations`
- `WS /ws/matches/:id` · `GET /public/matches/:id` (livescore)

Ranking:
- `GET /clubs/:id/leaderboard?category=&season_id=&limit=&cursor=&q=` · `GET /clubs/:id/leaderboard/me`
- `GET /clubs/:id/seasons` · `GET /clubs/:id/rating-rules`
- `GET /users/me/rating-history?club_id=&category=` · `GET /players/:id` (hồ sơ)

### Component dùng chung (Flutter)

- Shell: `AppTopBar` (tab/stack), `AppBottomNav`, `StickyBottomActionBar`, `BottomActionDock`, `ExtendedFab`.
- Người chơi: `PlayerAvatar`, `AvatarStack`, `TierBadge`/`EloBadge` (tier + division + Elo, màu theo token tier), `RoleTag` (BẠN/ADMIN/HOST), `ParticipantTile`, `BenchPlayerChip`, `PlayerSlotCard`.
- Buổi: `SessionCard` (joined/open/full/live/past), `SessionStatusBadge`, `SlotCapacityBar`, `TimeRangeChip`, `DistanceLabel`, `VenuePickerCard`, `VenueMapCard`, `CostBreakdownTable`, `PerPersonCostBanner`, `PaymentMethodRadioTile`.
- Trận: `MatchTypeSegmentedControl` (enum dùng chung với `CategoryChipTabs` của BXH), `WinProbabilityBar`, `EloForecastCard`, `TeamScorePanel`, `SetScoreStrip`, `ServiceCourtDiagram`, `MatchTimer`, `LiveIndicator`.
- Ranking: `MyRankCard`, `Podium`, `LeaderboardRow`, `RankDeltaIndicator`, `StreakBadge`, `TierProgressCard`, `TierLadder`.
- Form: `FormSectionCard`, `NumberStepper`, `LabeledSwitchTile`, `DatePickerTile`, `TimeRangePickerTile`, `DropdownTile`, `SelectableTileChip`, `SuggestionTagChips`, `SegmentedViewSwitcher`, `FilterChipBar`, `InfoBanner`, `LoadingButton`.
- Logic dùng chung (Dart/Python): `EloCalculator` (xác suất, delta cá nhân vs TB đối thủ, K theo cấu hình), `TierResolver` (Elo → tier từ `TierDefinition`), `BadmintonScoringEngine` (rally point, deuce/cap 30, best-of-3, vị trí giao chẵn/lẻ, nghỉ 11 điểm, đổi sân) — engine nên đặt ở server làm nguồn đúng, client dùng bản sao để phản hồi tức thì; `CostSplitter` (tổng, chia đều, trợ giá quỹ, làm tròn); `MoneyFormatter` (`vi-VN`, "₫" hay "đ" thống nhất một kiểu).

### Vấn đề xuyên suốt cần chốt trước khi code

1. Thống nhất tên: Session = "buổi giao lưu", Match = "trận"; branding SmashClub / SmashRank / SmashPay / BadmintonHub.
2. Chốt thang tier (liên tục, thứ tự I–III) và sinh tier từ Elo; chốt K (24 hay 32) và Elo tách theo nội dung hay dùng chung.
3. Chốt mô hình thu tiền: trả trước bằng ví (escrow, hoàn khi hủy) hay quyết toán sau buổi; công thức trợ giá quỹ (65.000 vs 83.750).
4. Đồng bộ dữ liệu mẫu (năm 2023/2024, giờ buổi, Elo từng người, danh sách người đăng ký và người trong trận) để dùng làm fixture/seed.
5. Bottom nav: 5 tab gốc không có BXH; màn Ranking tự đổi nav → cần quyết định BXH nằm ở tab nào (Cộng đồng? Lịch đấu? Cá nhân?).
6. Sửa tiêu đề header thiếu dấu/sai màn ("Trang Chu", "Chi Tiet Buoi Dau" ×2, "Elo Clb").
