# F02 · Hồ sơ người chơi, Elo & cài đặt

> **Ưu tiên:** P0 (UC-02-01 … 02-05, UC-02-08), P1 (UC-02-06, 02-07, 02-09).
> Liên kết: [README](../README.md) · [USE-CASES §F02](../USE-CASES.md#f02--hồ-sơ-người-chơi-elo--cài-đặt) · [ERD §2, §3](../ERD.md#3-elo-mùa-giải--huy-hiệu) · [CANON](../../design/CANON.md) · [F06 Trận & xếp hạng](F06-matches-ranking.md)
> Phiên bản 1.0 · 19/11/2026 · Bản nháp để review.

## 1. Mục tiêu & phạm vi
**Mục tiêu.** Người chơi thấy rõ năng lực của mình (Elo, hạng, tiến độ lên hạng, thống kê), xem được đối thủ trước khi vào kèo, và kiểm soát dữ liệu cá nhân (quyền riêng tư, chặn, xoá tài khoản) đúng yêu cầu của Google Play, App Store và Nghị định 13/2023/NĐ-CP.

| Trong phạm vi | Giai đoạn |
|---|---|
| Hồ sơ của tôi: Elo, hạng, tiến độ, thống kê tháng, biểu đồ Elo 30 ngày, huy hiệu, CLB, lối tắt quản trị | P0 |
| Sửa hồ sơ (thông tin cá nhân, hồ sơ chơi cầu, liên hệ) | P0 |
| Hồ sơ người khác, đối đầu (H2H), xác suất thắng | P0 |
| Lịch sử Elo và trận | P0 |
| Cài đặt thông báo theo nhóm, giờ nhắc trước | P0 |
| Xoá tài khoản (trong app và trang web) | P0 |
| Quyền riêng tư: `elo_visibility`, `searchable`, `invite_policy`, `phone_visible_to_club` | P1 |
| Chặn / báo cáo người chơi | P1 |
| Huy hiệu thành tích | P1 |
| Xuất dữ liệu cá nhân (quyền truy cập theo NĐ 13) | P1 |

**Ngoài phạm vi:** nhắn tin trực tiếp (P2, nút "Nhắn tin" ở `profile/player` phải ẩn ở MVP); dark mode (P2, hiện "Sắp có"); thang trình độ chữ cái; chỉnh Elo tay (F06 UC-06-07); BXH CLB (F06 UC-06-08).

## 2. Actor & quyền
| Actor | Permission key | Ghi chú |
|---|---|---|
| Người chơi (chính mình) | `profile.self.read`, `profile.self.update`, `rating.self.history.read` | |
| Người chơi (chính mình) | `settings.self.update`, `privacy.self.update` | |
| Người chơi | `profile.read` | Người khác; lọc theo `elo_visibility`, `user_blocks`, `users.status` |
| Người chơi | `user.block`, `report.create` | P1 |
| Người chơi | `account.self.delete` | Bắt buộc step-up (UC-04-05, `purpose='account.delete'`) |
| Chủ nhiệm / Ban quản trị CLB chung | `members.contact.read` | Thấy SĐT thành viên dù `phone_visible_to_club=false` (F04) |
| Hệ thống | `badge.award`, `season.rollover`, `account.purge` | Job nền |
| Quản trị SmashClub (nội bộ) | `report.review` | Xử lý báo cáo |

## 3. Use case chi tiết

### UC-02-01 · Xem hồ sơ của tôi
- **Mô tả:** Màn Cá nhân tổng hợp Elo, hạng, tiến độ, thống kê tháng, biểu đồ Elo, huy hiệu, CLB và lối tắt.
- **Actor:** Người chơi. **Ưu tiên:** P0.
- **Tiền điều kiện:** Đã onboarded.
- **Kích hoạt:** Tab "Cá nhân" (`/me`).

**Luồng chính**
1. App gọi `GET /me` và `GET /me/stats?period=month` song song (có cache, NFR-03).
2. Hero: avatar, vòng tiến độ, hạng và Elo: **Vàng II · 1.420**, "Còn **14 Elo** lên Vàng I" (1.434 − 1.420), vòng **79%** (BR-02-08). Dòng phụ: vai trò ở CLB chính "Ban chuyên môn · Smashers Q7", "Tham gia 03/2024".
3. Ba ô số: **16** trận T11 · **69%** tỷ lệ thắng · **4** chuỗi thắng.
4. Biểu đồ "Elo 30 ngày": +82 Elo từ 1.338, đường kẻ mốc hạng kế tiếp (Vàng I · 1.434), link "BXH CLB".
5. "Thống kê tháng 11": Thắng/Thua **11/5**, Elo đổi/trận **+5,1** (cao nhất +18 ngày 18/11), Đồng đội ăn ý **Minh Quân** (thắng 5/6), Sân hay chơi **Tân Phong** (12 buổi).
6. Huy hiệu: lưới thẻ lật, "5/6", huy hiệu khoá hiện điều kiện ("Đạt 1.500 Elo để mở khoá. Bạn còn 80 Elo nữa").
7. "CLB của tôi" (tối đa 3, CLB chính có nhãn), "Quản trị CLB" (chỉ hiện khi có vai trò khác `member`), "Cài đặt" rút gọn (Thông báo, Ngôn ngữ, Quyền riêng tư), "Đăng xuất".

**Luồng thay thế / ngoại lệ**
- **A1 · Elo tạm** (`provisional_left > 0`): chip "Tạm · còn N trận", ẩn hạng trên BXH (ERD §12).
- **A2 · Chưa có trận nào:** thay thống kê bằng trạng thái rỗng "Chơi trận xếp hạng đầu tiên để có thống kê".
- **A3 · Chưa vào CLB:** mục CLB hiện CTA "Tìm CLB" / "Quét QR".
- **A4 · Hạng Kim Cương:** không có vòng tiến độ, hiện "Elo cao nhất mùa".
- **E1 · Lỗi mạng:** hiện dữ liệu cache kèm nhãn "Cập nhật lúc …".

- **Hậu điều kiện:** không thay đổi dữ liệu.
- **Quy tắc:** BR-02-01 … BR-02-10.
- **Màn hình:** `profile/profile.html` (`/me`).
- **API:** `GET /me`, `GET /me/stats`, `GET /me/badges`, `GET /me/clubs`.

### UC-02-02 · Sửa hồ sơ
- **Mô tả:** Sửa ảnh, thông tin cá nhân, hồ sơ chơi cầu và liên hệ. Elo chỉ đọc.
- **Actor:** Người chơi. **Ưu tiên:** P0.
- **Tiền điều kiện:** Đã đăng nhập.
- **Kích hoạt:** "Sửa hồ sơ" ở `/me` hoặc `/me/settings`.

**Luồng chính**
1. Màn `profile-edit` nạp dữ liệu hiện tại.
2. **Ảnh đại diện:** chọn ảnh → cắt vuông → app gọi `POST /me/avatar:upload-url` (URL ký sẵn, 10 phút) → upload JPEG/PNG/HEIC ≤ 5 MB → server tạo bản 512×512 WebP, gỡ EXIF (có GPS) → cập nhật `avatar_key`.
3. **Thông tin cá nhân:** Họ và tên* (2–50), Tên hiển thị (≤ 20, đếm "10/20"), Giới thiệu (≤ 150), Ngày sinh, Giới tính (`male`/`female`/`other`).
4. **Hồ sơ chơi cầu:** Elo "chỉ đọc" (1.420 · Vàng II · +18 hôm qua, ghi chú "Elo chỉ tự cập nhật sau trận xếp hạng"), Tay thuận, Nội dung thi đấu, Khu vực chơi, Vợt chính (≤ 40).
5. **Liên hệ & quyền riêng tư:** SĐT (đã xác thực, đổi qua UC-01-07), Email liên lạc + "Xác minh", công tắc "Hiện SĐT cho thành viên CLB" (`phone_visible_to_club`, mặc định tắt: chỉ ban quản trị CLB thấy).
6. Bấm "Lưu" → `PATCH /me/profile` (chỉ gửi trường thay đổi, kèm `If-Match` = `updated_at`).
7. Toast "Đã lưu hồ sơ"; quay lại `/me`.

**Luồng thay thế / ngoại lệ**
- **A1 · Rời màn khi chưa lưu:** hỏi "Bỏ thay đổi?".
- **A2 · Đổi trình độ tự đánh giá:** chỉ hiện khi `player_ratings.games_played=0` mùa hiện tại (BR-02-05).
- **E1 · Họ tên không hợp lệ:** `VALIDATION_ERROR` (`field="full_name"`), icon đỏ cạnh ô.
- **E2 · Tên hiển thị chứa từ cấm / mạo danh "SmashClub", "Admin":** `DISPLAY_NAME_NOT_ALLOWED` (422).
- **E3 · Ảnh quá 5 MB / sai định dạng:** `MEDIA_TOO_LARGE` / `MEDIA_TYPE_UNSUPPORTED`.
- **E4 · Ngày sinh tương lai hoặc dưới 13 tuổi:** `VALIDATION_ERROR` (`field="birth_date"`) (BR-02-29).
- **E5 · Sửa đồng thời trên máy khác:** `PRECONDITION_FAILED` (412); app tải lại và giữ bản nháp.

- **Hậu điều kiện:** `player_profiles`, `user_settings.phone_visible_to_club` cập nhật; tìm kiếm (F11) cập nhật chỉ mục ≤ 5 giây.
- **Quy tắc:** BR-02-05, BR-02-11, BR-02-12, BR-02-29.
- **Màn hình:** `profile/profile-edit.html` (`/me/edit`).
- **API:** `PATCH /me/profile`, `POST /me/avatar:upload-url`, `POST /me/email:verify`.

### UC-02-03 · Xem hồ sơ người chơi khác, đối đầu với tôi
- **Mô tả:** Xem hồ sơ công khai của người chơi khác, kèm thống kê đối đầu và xác suất thắng.
- **Actor:** Người chơi. **Ưu tiên:** P0.
- **Tiền điều kiện:** Người xem đã đăng nhập; người được xem `status='active'`; không có chặn hai chiều.
- **Kích hoạt:** Chạm avatar/tên ở `members`, `leaderboard`, `search`, `match-live`, `feed` → `/players/:id`.

**Luồng chính**
1. App gọi `GET /players/{id}` và `GET /players/{id}/head-to-head`.
2. Header: avatar, tên **Hải Nam**, hạng **Bạch Kim III**, "#2 CLB" (thứ hạng trong CLB chung có thứ hạng cao nhất), Elo **1.548**, "72% đường lên Bạch Kim II", dòng "CLB Smashers Q7 · Thành viên · Tân Bình", thẻ (Tay phải · Đôi nam).
3. Nút "Mời vào kèo" → `/sessions/:id/invite` của buổi sắp tới do tôi quản lý (hoặc chọn buổi); ẩn nếu người kia `searchable=false` và không chung CLB.
4. Ô số năm 2026: **142** trận (87 thắng · 55 thua), **61%**, Elo cao nhất **1.571**.
5. "Đối đầu với bạn": 8 lần chạm trán, **Tuấn Kiệt 3 : 5 Hải Nam**; xác suất thắng trận đơn theo Elo **32% / 68%** = `1 / (1 + 10^((1.548 − 1.420)/400))`; dòng trận gần nhất 18/11.
6. Biểu đồ "Biến động Elo · 90 ngày" (1.480 → 1.548, +68), "Trận gần đây" (4 trận, link BXH), "Huy hiệu" (4).
7. Menu `⋯`: Sao chép liên kết hồ sơ, Chặn, Báo cáo.

**Luồng thay thế / ngoại lệ**
- **A1 · Elo bị ẩn** (BR-02-15): thay Elo, hạng, vòng tiến độ, xác suất thắng bằng "Elo được ẩn"; H2H vẫn hiện thắng/thua.
- **A2 · Xem chính mình:** chuyển tới `/me`.
- **A3 · Chưa từng gặp:** khối đối đầu hiện "Chưa chạm trán" và chỉ còn xác suất thắng.
- **E1 · Bị chặn (bất kỳ chiều nào) hoặc không tồn tại:** `PLAYER_NOT_FOUND` (404), cùng một thông điệp để không lộ việc bị chặn.
- **E2 · Đã xoá tài khoản:** `PLAYER_NOT_FOUND`; nơi tham chiếu hiện "Người chơi đã xoá" (BR-02-24).

- **Quy tắc:** BR-02-06, BR-02-07, BR-02-13 … BR-02-16.
- **Màn hình:** `profile/player.html?p=HN` (`/players/:id`).
- **API:** `GET /players/{id}`, `GET /players/{id}/head-to-head`, `GET /players/{id}/rating-events`, `GET /players/{id}/matches`.

### UC-02-04 · Xem lịch sử Elo và trận
- **Mô tả:** Danh sách biến động Elo (theo trận, chỉnh tay, đầu mùa) và lịch sử trận.
- **Actor:** Người chơi. **Ưu tiên:** P0.
- **Tiền điều kiện:** Có quyền xem Elo của người đó (BR-02-15).
- **Kích hoạt:** Chạm biểu đồ Elo ở `/me` hoặc `/players/:id`; chọn khoảng 30 ngày / 90 ngày / mùa.

**Luồng chính**
1. `GET /me/rating-events?season_id=&cursor=&limit=20` (sắp xếp `created_at DESC`).
2. Mỗi dòng: ngày, `delta` (+18 xanh / −18 đỏ), `rating_before → rating_after`, lý do:
   - `match`: tỉ số và đối thủ ("Cùng Minh Quân thắng Văn Đức & Hải Nam · 21–18, 19–21, 21–15 · Sân Thần Sơn"), chạm mở trận.
   - `manual_adjust`: "Ban chuyên môn chỉnh tay", người chỉnh `adjusted_by`, biên bản `note`.
   - `season_reset`: "Bắt đầu Mùa 2027".
3. Biểu đồ vẽ từ `rating_after` theo ngày (điểm cuối mỗi ngày), có vạch mốc hạng.
4. Tab "Trận": `GET /me/matches?cursor=` (trận `confirmed`, mới nhất trước), có nhãn "Xếp hạng" / "Giao hữu".

**Luồng thay thế / ngoại lệ**
- **A1 · Đổi mùa:** chọn mùa cũ (`seasons.is_current=false`) xem dữ liệu mùa đó, chỉ đọc.
- **A2 · Trận bị huỷ kết quả (`void`):** dòng gốc gạch ngang, có dòng đảo (F06 UC-06-05).
- **E1 · Elo bị ẩn:** `ELO_HIDDEN` (403).

- **Quy tắc:** BR-02-01 … BR-02-04, BR-02-15.
- **Màn hình:** `profile/profile.html`, `profile/player.html`.
- **API:** `GET /me/rating-events`, `GET /players/{id}/rating-events`, `GET /me/matches`, `GET /seasons`.

### UC-02-05 · Cài đặt thông báo
- **Mô tả:** Bật/tắt push theo nhóm, chọn giờ nhắc trước buổi, giờ yên lặng.
- **Actor:** Người chơi. **Ưu tiên:** P0.
- **Tiền điều kiện:** Đã đăng nhập.
- **Kích hoạt:** Mục "Thông báo" ở `/me/settings` hoặc công tắc ở `/me`.

**Luồng chính**
1. Màn hiện "Đã bật N/3" và 3 công tắc nhóm (ánh xạ sang `notifications.category`, BR-02-17):
   - **Buổi & trận đấu** (`session`, `match`): slot trống, ghép cặp, kết quả & Elo.
   - **Quỹ & thanh toán** (`fund`): nhắc đóng quỹ, phiếu chi được duyệt.
   - **Bảng tin CLB** (`social`): bài mới, nhắc tên, bình luận.
2. "Nhắc trước giờ đấu": sheet 30 phút · 1 giờ · **2 giờ** (mặc định) · 4 giờ ("trùng hạn huỷ miễn phí").
3. Mỗi thay đổi gọi `PATCH /me/settings {notify:{…}}` ngay (optimistic), toast "Đã bật thông báo" / "Đã tắt thông báo".
4. Nếu quyền thông báo của hệ điều hành bị tắt: banner "Thông báo đang bị tắt trong Cài đặt hệ thống" + nút mở cài đặt (iOS `openSettingsURLString`, Android `ACTION_APP_NOTIFICATION_SETTINGS`).

**Luồng thay thế / ngoại lệ**
- **A1 · Tắt toàn bộ ở `/me`:** cả 3 nhóm tắt; dòng phụ "Đã tắt · vẫn nhận thông báo bảo mật" (BR-02-18).
- **A2 · Offline:** lưu cục bộ, đồng bộ khi có mạng; giá trị server thắng nếu `updated_at` mới hơn.
- **E1 · Giá trị nhắc trước không hợp lệ:** `VALIDATION_ERROR` (`field="notify.remind_before_min"`).

- **Hậu điều kiện:** `user_settings.notify` cập nhật; áp dụng cho các push phát sinh sau đó (đã xếp hàng thì kiểm tra lại lúc gửi).
- **Quy tắc:** BR-02-17 … BR-02-19; F11 BR-11-06 … BR-11-09.
- **Màn hình:** `profile/settings.html` (`/me/settings`).
- **API:** `GET /me/settings`, `PATCH /me/settings`.

### UC-02-06 · Cài đặt quyền riêng tư
- **Mô tả:** Ai xem được Elo, có hiện trong tìm kiếm không, ai được mời tôi vào CLB, danh sách chặn.
- **Actor:** Người chơi. **Ưu tiên:** P1.
- **Kích hoạt:** Mục "Quyền riêng tư" ở `/me/settings`.

**Luồng chính**
1. **Ai xem được Elo của tôi** (`elo_visibility`): Mọi người `public` · **Thành viên CLB** `club_members` (mặc định) · Chỉ mình tôi `private`. Ghi chú: "BXH trong CLB luôn hiện Elo của thành viên".
2. **Hiện tôi trong tìm kiếm** (`searchable`, mặc định bật): "Cho người khác tìm & mời vào kèo".
3. **Cho phép mời vào CLB** (`invite_policy`): Mọi người `anyone` (mặc định) · Thành viên CLB chung `club_members` · Không ai `nobody`.
4. **Danh sách chặn:** "0 người" → danh sách, nút "Bỏ chặn".
5. Mỗi thay đổi `PATCH /me/settings`, toast ("Bạn đã ẩn khỏi tìm kiếm").

**Luồng thay thế / ngoại lệ**
- **E1 · Giá trị enum sai:** `VALIDATION_ERROR`.
- **A1 · Đổi sang `searchable=false`:** người dùng biến mất khỏi kết quả tìm kiếm ≤ 60 giây (F11 BR-11-35); lời mời đã gửi trước đó vẫn giữ.

- **Quy tắc:** BR-02-13 … BR-02-16.
- **Màn hình:** `profile/settings.html`.
- **API:** `PATCH /me/settings`, `GET /me/blocks`.

### UC-02-07 · Chặn / báo cáo người chơi
- **Mô tả:** Chặn để không thấy nhau trong tìm kiếm và kèo; báo cáo vi phạm tới ban quản trị CLB và SmashClub.
- **Actor:** Người chơi. **Ưu tiên:** P1.
- **Kích hoạt:** Menu `⋯` hoặc dòng "Báo cáo hoặc chặn người chơi này" ở `/players/:id`.

**Luồng chính (chặn)**
1. Sheet "Chặn Hải Nam?": "Hai bạn vẫn ở chung CLB, nhưng sẽ không được ghép cặp chung và không thấy tin nhắn của nhau."
2. `PUT /me/blocks/{user_id}` → tạo `user_blocks(blocker_id, blocked_id)`.
3. Hiệu lực theo BR-02-20. Người bị chặn **không** nhận thông báo.

**Luồng chính (báo cáo)**
1. Sheet "Báo cáo Hải Nam": "Chọn lý do. Báo cáo được giữ kín danh tính."
2. Lý do (một): Gian lận tỉ số `score_cheating` · Thiếu fair-play `unsportsmanlike` · Ngôn từ xúc phạm `abusive_language` · Bỏ kèo không báo `no_show` · Tài khoản giả `fake_account` · Khác `other` (bắt buộc mô tả ≥ 10 ký tự). Có thể đính kèm trận liên quan.
3. `POST /reports {target_type:"user", target_id, reason, note?, match_id?}` → `reports(status='open')`.
4. Toast "Đã gửi báo cáo". Tuỳ chọn "Chặn luôn người này".

**Luồng thay thế / ngoại lệ**
- **E1 · Tự chặn / tự báo cáo:** `CANNOT_TARGET_SELF` (422).
- **E2 · Đã có báo cáo `open` cùng người trong 24 giờ:** `REPORT_DUPLICATE` (409).
- **E3 · Vượt 500 người bị chặn:** `BLOCK_LIMIT_REACHED` (422).

- **Hậu điều kiện:** `user_blocks` hoặc `reports` mới; ban quản trị CLB chung và đội vận hành nhận `report_submitted` (F11).
- **Quy tắc:** BR-02-20 … BR-02-22.
- **Màn hình:** `profile/player.html`, `profile/settings.html` (danh sách chặn).
- **API:** `PUT/DELETE /me/blocks/{user_id}`, `GET /me/blocks`, `POST /reports`.

### UC-02-08 · Xoá tài khoản
- **Mô tả:** Người chơi tự xoá tài khoản ngay trong app (App Store Guideline 5.1.1(v)) hoặc qua trang web (Google Play User Data policy). Dữ liệu cá nhân bị xoá hoặc ẩn danh; dữ liệu tài chính CLB được giữ ở dạng ẩn danh.
- **Actor:** Người chơi. **Ưu tiên:** P0.
- **Tiền điều kiện:** Đã đăng nhập (trong app) hoặc xác thực OTP (trên web).
- **Kích hoạt:** "Xoá tài khoản · Xoá vĩnh viễn hồ sơ, lịch sử trận và Elo" ở `/me/settings`.

**Luồng chính**
1. App gọi `GET /me/deletion-check` → trả các điều kiện chặn và cảnh báo.
2. Sheet "Không thể hoàn tác · Xoá tài khoản Tuấn Kiệt":
   - **Chặn:** "Bạn đang giữ vai trò quản trị ở **2 CLB**. Hãy chuyển giao trước khi xoá": *CLB Smashers Q7* (Ban chuyên môn · 24 TV) và *Cầu Lông Sáng Phú Mỹ Hưng* (Chủ nhiệm · 12 TV), mỗi dòng có nút "Chuyển giao" → `/clubs/:id/members/:mid/access` (BR-02-23).
   - **Sẽ xảy ra:** "Xoá hồ sơ, Elo 1.420 và lịch sử 16 trận tháng 11" · "Rời mọi CLB, huỷ slot buổi tối nay".
   - **Giữ lại:** "Sổ quỹ CLB vẫn giữ các giao dịch của bạn để đối soát".
   - **Cảnh báo (nếu có):** nợ quỹ còn mở, số dư tín dụng trong quỹ, gói Pro đang tự gia hạn trên store của mình (BR-02-27).
3. Khi hết điều kiện chặn: ô "Gõ **XOÁ** để xác nhận" (so sánh sau chuẩn hoá NFC, không phân biệt hoa thường); nút "Xoá vĩnh viễn" bật.
4. Step-up: sinh trắc học hoặc OTP (UC-04-05, `purpose='account.delete'`).
5. `DELETE /me {confirm:"XOÁ", step_up_id}` → `202 Accepted`.
6. **Ngay lập tức (T0, trong transaction):** `users.status='deleted'`, `deleted_at=now()`, `phone_e164=NULL`, `email=NULL`; thu hồi mọi `auth_sessions`; xoá `devices`; rời CLB; huỷ đăng ký buổi tương lai; huỷ yêu cầu/lời mời đang chờ; ẩn khỏi tìm kiếm, BXH.
7. **Job ẩn danh (≤ 72 giờ):** xử lý theo bảng §6.3; thu hồi token Apple; xoá ảnh trên object storage.
8. App xoá dữ liệu cục bộ, về `/splash` với thông báo "Tài khoản đã được xoá". Gửi SMS/email xác nhận nếu còn kênh liên lạc trước khi xoá.

**Luồng thay thế / ngoại lệ**
- **A1 · Chủ nhiệm của CLB chỉ còn mình:** thay "Chuyển giao" bằng "Giải tán CLB" (`club.dissolve`, F03/F04); quỹ còn số dư ≠ 0 thì phải tất toán trước.
- **A2 · Xoá qua web** `https://smashclub.app/delete-account` (placeholder): nhập SĐT → OTP → cùng kiểm tra như bước 1–2; điều kiện chặn hiển thị danh sách và hướng dẫn chuyển giao trong app.
- **A3 · Đăng nhập lại bằng cùng SĐT sau khi xoá:** tạo tài khoản **mới**, không khôi phục dữ liệu cũ.
- **E1 · Còn vai trò quản trị:** `ROLE_TRANSFER_REQUIRED` (409, `details.clubs[]` gồm `club_id`, `role`).
- **E2 · Sai chuỗi xác nhận:** `CONFIRMATION_MISMATCH` (422).
- **E3 · Thiếu / hết hạn step-up:** `STEP_UP_REQUIRED` (403).
- **E4 · Đang xử lý:** `DELETION_IN_PROGRESS` (409).
- **E5 · Đang là người ghi điểm của trận `live`:** `ACTIVE_MATCH_IN_PROGRESS` (409), xoá sau khi trận kết thúc.

- **Hậu điều kiện:** không còn dữ liệu nhận dạng cá nhân trong DB chính sau 72 giờ; bản sao lưu hết sau tối đa 35 ngày.
- **Quy tắc:** BR-02-23 … BR-02-28.
- **Màn hình:** `profile/settings.html` (sheet xoá), `admin/member-access.html` (chuyển giao), trang web xoá tài khoản.
- **API:** `GET /me/deletion-check`, `DELETE /me`, `POST /public/account-deletion/*` (web).

### UC-02-09 · Nhận huy hiệu thành tích
- **Mô tả:** Hệ thống trao huy hiệu khi người chơi đạt điều kiện.
- **Actor:** Hệ thống. **Ưu tiên:** P1.
- **Kích hoạt:** Event `match.confirmed`, `rating.updated`, `role.granted`, `session.checked_in`; job hằng đêm 02:00.

**Luồng chính**
1. Worker nhận event, chạy các luật huy hiệu liên quan (bảng §6.2).
2. Đạt điều kiện và chưa có → `INSERT user_badges ON CONFLICT DO NOTHING` (`earned_at=now()`).
3. Phát `badge.earned` → thông báo `badge_earned` (F11), hiệu ứng lật thẻ khi mở `/me`.

**Luồng thay thế / ngoại lệ**
- **A1 · Trận bị huỷ kết quả sau đó:** huy hiệu đã trao **không** bị thu hồi (BR-02-10).
- **A2 · Tài khoản Elo tạm:** huy hiệu hạng chỉ xét khi `provisional_left=0`.

- **Quy tắc:** BR-02-09, BR-02-10.
- **Màn hình:** `profile/profile.html` (mục Huy hiệu), `profile/player.html`.
- **API:** `GET /me/badges`, `GET /players/{id}/badges`, `GET /badges`.

## 4. Quy tắc nghiệp vụ
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-02-01 | **Công thức Elo** (trận `is_ranked` và `status='confirmed'`): `E_A = 1 / (1 + 10^((R̄_B − R̄_A)/400))`, `R̄` = trung bình Elo đội (đơn: Elo cá nhân); mỗi người: `Δ = round(K × (S − E_đội))`, **K = 32**, S ∈ {1, 0}, làm tròn nửa xa 0. Đội thua nhận `−Δ` | ERD §12, CANON. Ví dụ 18/11: E_A ≈ 0,43 → Δ = round(32 × 0,57) = **+18** cho TK và MQ, **−18** cho VĐ và HN |
| BR-02-02 | Không tính chênh lệch tỉ số, không K riêng cho trận tạm. Elo không thấp hơn **100** | Đơn giản, dễ giải thích cho người chơi phong trào |
| BR-02-03 | **Elo tạm:** 5 trận xếp hạng đầu tiên (`provisional_left` 5 → 0, giảm 1 mỗi trận) hiện nhãn "tạm", không hiện trên BXH, không xét huy hiệu hạng | ERD §12 |
| BR-02-04 | **Mùa giải** theo năm dương lịch (`Mùa 2026`: 01/01–31/12), đúng 1 mùa `is_current`. Chuyển mùa lúc 00:00 01/01 (Asia/Ho_Chi_Minh): tạo `player_ratings` mùa mới với `R_mới = R_cũ − round((R_cũ − 1.300) × 0,25)` (nén 25% về 1.300), `peak_rating=R_mới`, `games_played=0`, `wins=0`, `provisional_left` giữ nguyên; ghi `rating_events(reason='season_reset')`. Ví dụ: TK 1.420 → 1.390; HN 1.548 → 1.486 | Mùa mới có cơ hội leo hạng nhưng vẫn giữ thứ tự (cần PO chốt hệ số, §11) |
| BR-02-05 | Được đổi `self_assessed_rating` khi `games_played=0` trong mùa hiện tại; khi đổi, `player_ratings.rating` cập nhật theo. Sau trận xếp hạng đầu tiên thì khoá | Tránh tự nâng Elo sau khi đã thi đấu |
| BR-02-06 | **Hạng** tra `tier_definitions` theo `rating`: `bronze` Đồng (< 1.100) · `silver_3/2/1` Bạc III/II/I (1.100–1.166 / 1.167–1.233 / 1.234–1.299) · `gold_3/2/1` (1.300–1.366 / 1.367–1.433 / 1.434–1.499) · `platinum_3/2/1` (1.500–1.566 / 1.567–1.633 / 1.634–1.699) · `diamond` Kim Cương (≥ 1.700) | CANON |
| BR-02-07 | **Thống kê** (tháng, năm, mùa) chỉ tính trận `confirmed`; tỷ lệ thắng = thắng / tổng (làm tròn số nguyên: 11/16 = 69%); chuỗi thắng = số trận xếp hạng thắng liên tiếp gần nhất; Elo đổi/trận = Σ`delta` / số trận xếp hạng (82/16 = +5,1); đồng đội ăn ý = đồng đội có ≥ 3 trận chung và tỷ lệ thắng cao nhất; sân hay chơi = venue có nhiều buổi `checked_in` nhất | Số liệu khớp CANON, kiểm thử được |
| BR-02-08 | **Tiến độ lên bậc** = `(R − min_rating) / (max_rating + 1 − min_rating)`, làm tròn %: TK (1.420 − 1.367)/67 = **79%**; HN (1.548 − 1.500)/67 = **72%**. Đồng và Kim Cương không có vòng tiến độ, chỉ hiện "Còn X Elo lên Bạc III" (Đồng) | Khớp prototype |
| BR-02-09 | Huy hiệu trao **một lần** cho mỗi `badge_code` (PK `user_id, badge_code`); luật trao ở §6.2 | ERD |
| BR-02-10 | Huy hiệu không bị thu hồi khi trận bị huỷ kết quả hoặc Elo giảm; chỉ quản trị SmashClub thu hồi khi gian lận được xác nhận | Trải nghiệm tích cực |
| BR-02-11 | `display_name` ≤ 20 ký tự, `full_name` 2–50, `bio` ≤ 150, `racket` ≤ 40; lọc từ cấm và tên dành riêng (`SmashClub`, `Admin`, `Chủ nhiệm`) | Chống mạo danh |
| BR-02-12 | Ảnh đại diện ≤ 5 MB, JPEG/PNG/HEIC, server gỡ toàn bộ EXIF và tạo bản 512 px; ảnh cũ xoá sau 24 giờ | NĐ 13: không giữ vị trí trong ảnh |
| BR-02-13 | `searchable=false` → không xuất hiện trong tìm kiếm người chơi (F11) và gợi ý mời; vẫn hiện trong danh sách thành viên, BXH các CLB mình tham gia | Riêng tư ngoài CLB, minh bạch trong CLB |
| BR-02-14 | `invite_policy` áp dụng cho `club_invitations`: `anyone` mọi người; `club_members` chỉ người chung ít nhất 1 CLB đang `active`; `nobody` không ai (lỗi `INVITE_NOT_ALLOWED` cho người mời, F03). Mã QR/mã mời công khai không bị ảnh hưởng | Chống spam lời mời |
| BR-02-15 | `elo_visibility`: `public` ai cũng thấy; `club_members` (mặc định) chỉ người chung CLB `active`; `private` chỉ mình tôi trên hồ sơ, tìm kiếm, H2H. **Ngoại lệ:** BXH CLB, màn ghép cặp và sheet kết quả trận trong CLB luôn hiện Elo cho thành viên CLB đó | Ghép cặp công bằng cần Elo |
| BR-02-16 | `phone_visible_to_club` mặc định `false`; SĐT không bao giờ hiện cho người ngoài CLB, không có trong tìm kiếm | NĐ 13: thu thập, chia sẻ tối thiểu |
| BR-02-17 | `user_settings.notify` lưu cờ push theo `category`; UI gom 3 nhóm: *Buổi & trận* = `session` + `match`; *Quỹ & thanh toán* = `fund`; *Bảng tin* = `social`. `club` và `system` không tắt được ở MVP | Prototype có 3 công tắc |
| BR-02-18 | Tắt nhóm chỉ tắt **push**; thông báo vẫn vào trung tâm thông báo. Thông báo bảo mật (`security_*`) và thông báo bắt buộc hành động về tiền của chính mình (`grace_expiring`) luôn push | Không bỏ lỡ việc quan trọng |
| BR-02-19 | `notify.remind_before_min` ∈ {30, 60, 120, 240}, mặc định 120 | CANON "nhắc trước 2 giờ" |
| BR-02-20 | **Chặn** (hai chiều về hiển thị): không thấy nhau trong tìm kiếm, kèo mở, gợi ý; hồ sơ trả 404; bài viết, bình luận của người bị chặn bị ẩn với người chặn; không @nhắc được nhau; không nhận thông báo do người kia gây ra; ghép cặp tự động không xếp hai người vào **cùng trận**; vẫn ở chung CLB, sổ quỹ và BXH không đổi | Prototype; không ảnh hưởng nghĩa vụ CLB |
| BR-02-21 | Ghép cặp thủ công có cặp bị chặn: hiện cảnh báo trung tính "Có xung đột ghép cặp, nên đổi người" mà không nói ai chặn ai | Không lộ việc chặn |
| BR-02-22 | Báo cáo giữ kín danh tính người báo cáo với người bị báo cáo và ban quản trị CLB; đội vận hành phản hồi trong **24 giờ** (App Store Guideline 1.2); `reports.status`: `open` → `reviewed` → `actioned` hoặc `dismissed` | Yêu cầu nội dung do người dùng tạo |
| BR-02-23 | Xoá tài khoản bị **chặn** khi còn bất kỳ vai trò `chairman`, `treasurer`, `pro_committee` chưa thu hồi. `chairman`: phải chuyển giao (UC-03-12) hoặc giải tán CLB nếu là thành viên duy nhất. `treasurer`, `pro_committee`: chuyển giao hoặc tự từ bỏ; riêng Thủ quỹ chính chỉ được từ bỏ khi CLB còn Thủ quỹ khác | ERD I-01; CANON (TK phải chuyển giao ở 2 CLB) |
| BR-02-24 | Dữ liệu dùng chung với người khác (trận, đăng ký buổi đã qua, sổ quỹ, audit) **giữ lại và gắn với bản ghi `users` đã ẩn danh**, hiển thị "Người chơi đã xoá"; Elo của đối thủ không bị tính lại | Toàn vẹn Elo, sổ kép (NFR-07) |
| BR-02-25 | Sổ quỹ (`journal_entries`, `postings`, `charges`, `payment_intents`, `expense_requests`, `expense_approvals`, `grace_periods`) giữ nguyên, hiển thị "Thành viên đã xoá #<4 ký tự cuối id>"; khoản nợ đang mở **không tự xoá**, Thủ quỹ xử lý (miễn giảm UC-08-11) | Nghĩa vụ tài chính của CLB; append-only |
| BR-02-26 | Thời hạn: vô hiệu hoá **ngay**; xoá/ẩn danh dữ liệu cá nhân trong DB chính **≤ 72 giờ**; bản sao lưu xoay vòng hết **≤ 35 ngày**; log bảo mật giữ 12 tháng ở dạng chỉ còn `user_id` | NĐ 13 (xoá trong 72 giờ khi có yêu cầu); Google Play |
| BR-02-27 | Gói Pro mua bằng Apple ID / Google account của người xoá **không tự huỷ**; sheet phải nhắc "Huỷ gia hạn trong App Store / Google Play" và báo Chủ nhiệm mới | App Store yêu cầu thông báo về subscription khi xoá |
| BR-02-28 | Có trang web xoá tài khoản (không cần cài app) và link trong Data safety của Google Play | Google Play Account deletion policy |
| BR-02-29 | Tuổi tối thiểu **13**; người dùng 13–15 tuổi (theo `birth_date`) phải xác nhận có đồng ý của cha mẹ/người giám hộ; không bắt buộc nhập ngày sinh | NĐ 13 về dữ liệu trẻ em (chờ pháp chế, §11) |
| BR-02-30 | Dữ liệu vị trí (check-in bằng vị trí, "gần tôi") là dữ liệu nhạy cảm: xin đồng ý riêng, chỉ dùng tại thời điểm, **không lưu toạ độ** (chỉ lưu `check_in_method='geo'`) | NĐ 13; README ngoài phạm vi |

## 5. Trạng thái & luồng
### 5.1 Vòng đời tài khoản
```mermaid
stateDiagram-v2
  [*] --> active: Đăng ký
  active --> suspended: Vận hành đình chỉ do vi phạm
  suspended --> active: Gỡ đình chỉ
  active --> blocked_by_roles: Yêu cầu xoá khi còn vai trò quản trị
  blocked_by_roles --> active: Chưa chuyển giao
  active --> deleted: Xác nhận XOÁ và step up
  suspended --> deleted: Xoá theo yêu cầu
  deleted --> anonymized: Job ẩn danh trong 72 giờ
  anonymized --> [*]
```
`blocked_by_roles` và `anonymized` là trạng thái logic (suy ra từ `club_member_roles` và tiến độ job), không phải giá trị `users.status`.

### 5.2 Cập nhật Elo sau trận xếp hạng
```mermaid
sequenceDiagram
  participant F06 as F06 Trận
  participant W as Worker Elo
  participant DB
  participant N as F11 Thông báo
  F06->>W: match.confirmed is_ranked
  W->>DB: Khoá player_ratings của 4 người
  W->>W: E_A = 1/(1+10^((1443-1396)/400)) ≈ 0,43
  W->>W: Δ = round(32 × (1 - 0,43)) = 18
  W->>DB: rating_events, match_participants.delta
  W->>DB: player_ratings rating, peak, games, wins, provisional_left
  W-->>N: match_rating_updated +18 Elo
  W-->>N: tier_promoted nếu đổi hạng
  W-->>W: badge.evaluate
```

### 5.3 Xoá tài khoản
```mermaid
sequenceDiagram
  actor U as Người chơi
  participant App
  participant API
  participant J as Job ẩn danh
  U->>App: Xoá tài khoản
  App->>API: GET /me/deletion-check
  API-->>App: blockers 2 CLB, warnings
  U->>App: Chuyển giao vai trò ở 2 CLB
  U->>App: Gõ XOÁ, xác thực sinh trắc học
  App->>API: DELETE /me
  API->>API: status deleted, xoá SĐT và email, thu hồi phiên
  API-->>App: 202 Accepted
  API->>J: account.deletion_requested
  J->>J: Ẩn danh hồ sơ, xoá ảnh, thu hồi Apple token
  J-->>API: Hoàn tất dưới 72 giờ
```

## 6. Dữ liệu
### 6.1 Bảng sử dụng
| Bảng (ERD) | Field quan trọng | Ghi chú |
|---|---|---|
| `player_profiles` | `full_name`, `display_name`, `avatar_key`, `bio`, `birth_date`, `gender`, `handedness`, `racket`, `events`, `areas`, `time_slots`, `self_assessed_rating`, `onboarded_at` | 1–1 với `users` |
| `user_settings` | `notify` (jsonb), `elo_visibility`, `searchable`, `invite_policy`, `language` (`vi`), `theme` (`light`/`system`), `phone_visible_to_club` | Mặc định: `club_members`, `true`, `anyone`, `vi`, `light`, `false` |
| `seasons` | `name`, `starts_on`, `ends_on`, `is_current` | |
| `player_ratings` | `rating`, `peak_rating`, `games_played`, `wins`, `provisional_left` | UNIQUE `(user_id, season_id)` (I-13) |
| `rating_events` | `match_id`, `rating_before`, `rating_after`, `delta`, `reason` (`match`/`manual_adjust`/`season_reset`), `adjusted_by`, `note` | Index `(user_id, created_at DESC)` |
| `tier_definitions` | `code`, `name`, `min_rating`, `max_rating`, `sort_order` | 11 dòng theo BR-02-06; Đồng `min_rating=0`, Kim Cương `max_rating=NULL` |
| `badges`, `user_badges` | `code`, `name`, `description`; `earned_at` | |
| `user_blocks`, `reports` | `blocker_id`, `blocked_id`; `target_type`, `reason`, `status` | |
| `matches`, `match_participants` | `status`, `is_ranked`, `team`, `delta` | H2H, thống kê |
| `club_members`, `club_member_roles` | `status`, `is_primary`, `role`, `revoked_at` | Kiểm tra chuyển giao trước khi xoá |

**Cấu trúc `user_settings.notify`** (theo chú thích ERD "per category on/off, remind_before_min"):
```json
{ "session": true, "match": true, "fund": true, "social": false,
  "club": true, "system": true, "remind_before_min": 120 }
```

**Số liệu dẫn xuất**
| Số liệu | Công thức |
|---|---|
| Hạng, tiến độ | BR-02-06, BR-02-08 |
| "#2 CLB" | Thứ hạng `rating` mùa hiện tại trong CLB chung với người xem (bỏ Elo tạm); nhiều CLB chung → lấy CLB chính của người xem |
| H2H | Đếm trận `confirmed` có cả hai người ở **hai đội khác nhau**; thắng = đội của mình là `winner_team` (8 lần: TK 3 – HN 5) |
| Xác suất thắng trận đơn | `1 / (1 + 10^((R_đối thủ − R_tôi)/400))`: 1.420 vs 1.548 → **32%** |
| Elo cao nhất | `player_ratings.peak_rating` mùa đang xem (HN 1.571) |
| Biểu đồ 30/90 ngày | `rating_after` cuối mỗi ngày từ `rating_events` |

### 6.2 Danh mục huy hiệu (seed `badges`)
| `code` | Tên | Điều kiện | Event |
|---|---|---|---|
| `streak_3`, `streak_4`, `streak_5`, `streak_7`, `streak_10` | Chuỗi N trận | Thắng N trận xếp hạng liên tiếp (TK đang giữ `streak_4`) | `rating.updated` |
| `tier_silver`, `tier_gold`, `tier_platinum`, `tier_diamond` | Lên hạng … | Lần đầu `rating ≥ min_rating` của hạng, `provisional_left=0` (TK: Lên hạng Vàng 08/2026) | `rating.updated` |
| `matches_month_16` | 16 trận/tháng | ≥ 16 trận `confirmed` trong một tháng dương lịch | job đêm |
| `matches_100` | 100 trận | ≥ 100 trận `confirmed` trong một mùa | `match.confirmed` |
| `first_ranked_win` | Chiến thắng đầu tiên | Thắng trận xếp hạng đầu tiên (thay "Smash đầu tiên", §11) | `rating.updated` |
| `club_referee` | Trọng tài CLB | Được gán `pro_committee` ở một CLB, hoặc ghi điểm ≥ 10 trận | `role.granted`, `match.confirmed` |
| `club_pillar` | Cột trụ CLB | Thành viên `active` ≥ 12 tháng và ≥ 50 buổi `checked_in` ở cùng CLB | job đêm |

### 6.3 Xử lý dữ liệu khi xoá tài khoản
| Dữ liệu | Xử lý | Khi nào | Lý do |
|---|---|---|---|
| `users` | Giữ dòng làm "bia mộ": `status='deleted'`, `deleted_at`, `phone_e164=NULL`, `email=NULL` | T0 | Khoá ngoại của trận, sổ quỹ; giải phóng SĐT |
| `user_identities`, `auth_sessions`, `devices`, `otp_challenges` (theo SĐT), `step_up_challenges` | Xoá cứng; thu hồi token Apple | T0 | Không còn đăng nhập, không còn push |
| `player_profiles` | `full_name`, `display_name` → "Người chơi đã xoá"; `avatar_key`, `bio`, `birth_date`, `gender`, `racket`, `events`, `areas`, `time_slots` → NULL; xoá file ảnh | ≤ 72 giờ | Dữ liệu cá nhân |
| `user_settings`, `user_blocks` (cả hai chiều), `user_badges`, `reactions` | Xoá cứng | ≤ 72 giờ | |
| `player_ratings`, `rating_events` của chính user | Xoá cứng; ẩn khỏi BXH ngay T0 | ≤ 72 giờ | Prototype "Xoá Elo"; delta của đối thủ không đổi |
| `match_participants`, `match_games`, `score_events.recorded_by`, `match_confirmations` | Giữ, trỏ tới user ẩn danh | — | Toàn vẹn trận và Elo người khác |
| `club_members` | `status='left'`, `left_at`, `is_primary=false`; vai trò đã được chuyển giao trước | T0 | |
| `club_join_requests` pending → `withdrawn`; `club_invitations` pending → `declined` | | T0 | |
| `session_registrations` của buổi chưa bắt đầu | `status='cancelled'`, `cancel_fee_waived=true`; đôn hàng chờ (F05) | T0 | "Huỷ slot buổi tối nay" |
| `session_registrations` đã qua | Giữ, ẩn danh | — | Căn cứ tất toán, chia tiền |
| `sessions.created_by` | Giữ; kèo tự do (`club_id IS NULL`) chưa diễn ra → `cancelled`, báo người đăng ký | T0 | |
| `invites` của user còn hiệu lực | `revoked_at=now()` | T0 | Không để mã mời "mồ côi" |
| `bookings` cá nhân `held`/`confirmed` tương lai | `cancelled` | T0 | |
| Sổ quỹ: `charges`, `payment_intents`, `ledger_accounts` (`member_receivable`, `member_credit`), `journal_entries`, `postings`, `grace_periods`, `expense_requests` (`beneficiary`), `expense_approvals`, `bank_transactions` | **Giữ nguyên** dạng ẩn danh; `payment_intents` `pending` → `cancelled` | — | Nghĩa vụ tài chính của CLB, sổ append-only (NFR-07) |
| `posts`, `comments` | `deleted_at`, `status='deleted'`, nội dung xoá; `post_media` xoá file; `post_tags` có user → xoá | ≤ 72 giờ | Nội dung cá nhân |
| `venue_reviews` | Xoá, cập nhật cache `rating_avg`, `review_count` | ≤ 72 giờ | |
| `notifications` của user | Xoá cứng | T0 | |
| `reports` | User là người báo cáo: giữ, `reporter_id` trỏ user ẩn danh; bị báo cáo: giữ tới khi đóng | — | Bằng chứng kiểm duyệt |
| `audit_logs` | Giữ (append-only, chuỗi hash), `actor_id` trỏ user ẩn danh | — | Không thể sửa; lợi ích hợp pháp, an ninh |
| `subscriptions.purchaser_id` | Giữ; báo Chủ nhiệm | — | Đối soát store |

### 6.4 Đề xuất bổ sung ERD
| Bảng | Đề xuất | Lý do |
|---|---|---|
| `users` | `deletion_requested_at`, `anonymized_at` | Theo dõi hạn 72 giờ (BR-02-26) |
| `user_settings.notify` | Khoá `quiet_hours {enabled, start:"22:00", end:"06:00"}` | Giờ yên lặng F11 |
| `user_badges` | Thêm `period text NULL` vào PK, hoặc cho phép trao lặp | "16 trận/tháng" là huy hiệu theo tháng (CANON "tháng 11") |
| `seasons` | Partial unique `WHERE is_current` | Đúng 1 mùa hiện tại |
| `rating_events.reason` | Thêm `match_void` | Đảo Elo khi trận bị huỷ kết quả (F06) |
| `reports` | `note text`, `match_id uuid NULL`, `handled_by`, `handled_at` | Mô tả "Khác", đính kèm trận, SLA 24 giờ |
| `tier_definitions` | `max_rating` cho phép NULL | Kim Cương không có trần |
| *(mới)* | Yêu cầu xuất dữ liệu cá nhân: `user_id`, `status`, `file_key`, `expires_at` | Quyền truy cập dữ liệu NĐ 13 (P1) |

## 7. API
| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/me` | Người chơi | Hồ sơ + rating mùa hiện tại + hạng + tiến độ | — |
| GET | `/me/stats?period=month\|season\|year` | Người chơi | Thống kê BR-02-07 | `VALIDATION_ERROR` |
| PATCH | `/me/profile` | Người chơi | Sửa hồ sơ (`If-Match`) | `VALIDATION_ERROR`, `DISPLAY_NAME_NOT_ALLOWED`, `PRECONDITION_FAILED`, `SELF_RATING_LOCKED` |
| POST | `/me/avatar:upload-url` | Người chơi | URL ký sẵn upload ảnh | `MEDIA_TYPE_UNSUPPORTED` |
| POST | `/me/email:verify` | Người chơi | Gửi link xác minh email | `EMAIL_RATE_LIMITED` |
| GET | `/players/{id}` | Người chơi | Hồ sơ công khai đã lọc quyền riêng tư | `PLAYER_NOT_FOUND` |
| GET | `/players/{id}/head-to-head` | Người chơi | Đối đầu với tôi + xác suất thắng | `PLAYER_NOT_FOUND` |
| GET | `/me/rating-events`, `/players/{id}/rating-events?season_id=&cursor=` | Người chơi | Lịch sử Elo | `ELO_HIDDEN`, `PLAYER_NOT_FOUND` |
| GET | `/me/matches`, `/players/{id}/matches?cursor=` | Người chơi | Lịch sử trận | `PLAYER_NOT_FOUND` |
| GET | `/seasons`, `/tiers`, `/badges` | Người chơi | Danh mục | — |
| GET | `/me/badges`, `/players/{id}/badges` | Người chơi | Huy hiệu đã có và khoá | — |
| GET / PATCH | `/me/settings` | Người chơi | Thông báo, quyền riêng tư, ngôn ngữ, giao diện | `VALIDATION_ERROR` |
| GET | `/me/blocks?cursor=` | Người chơi | Danh sách chặn | — |
| PUT / DELETE | `/me/blocks/{user_id}` | Người chơi | Chặn / bỏ chặn (idempotent) | `CANNOT_TARGET_SELF`, `BLOCK_LIMIT_REACHED` |
| POST | `/reports` | Người chơi | Báo cáo người chơi / nội dung | `CANNOT_TARGET_SELF`, `REPORT_DUPLICATE` |
| GET | `/me/deletion-check` | Người chơi | Điều kiện chặn, cảnh báo | — |
| DELETE | `/me` | Người chơi + step-up | Xoá tài khoản (202) | `ROLE_TRANSFER_REQUIRED`, `CONFIRMATION_MISMATCH`, `STEP_UP_REQUIRED`, `DELETION_IN_PROGRESS`, `ACTIVE_MATCH_IN_PROGRESS` |
| POST | `/public/account-deletion/request` · `/verify` | Khách (OTP) | Xoá qua web | `OTP_INVALID`, `ROLE_TRANSFER_REQUIRED` |
| POST | `/me/data-export` | Người chơi | Xuất dữ liệu cá nhân JSON (P1, ≤ 72 giờ) | `EXPORT_RATE_LIMITED` |

Ví dụ `GET /players/{id}` khi Elo bị ẩn:
```json
{ "id": "0193…", "display_name": "Hải Nam", "elo": null, "tier": null,
  "elo_hidden": true, "clubs": [{ "name": "CLB Smashers Q7", "role": "member" }],
  "stats_2026": { "matches": 142, "wins": 87 } }
```

## 8. Thông báo & sự kiện
| `type` | `category` | Người nhận | Khi nào |
|---|---|---|---|
| `match_rating_updated` | `match` | 2 hoặc 4 người trong trận | Sau khi tính Elo (+18 Elo · Thắng 2–1) |
| `tier_promoted` / `tier_demoted` | `match` | Chính người chơi | Đổi bậc (demoted chỉ in-app) |
| `badge_earned` | `match` | Chính người chơi | UC-02-09 |
| `season_started` | `system` | Người có `player_ratings` mùa trước | 00:00 01/01 |
| `report_resolved` | `system` | Người báo cáo | `reports.status` → `actioned`/`dismissed` |
| `report_submitted` | `club` | Chủ nhiệm CLB chung (không kèm tên người báo cáo) | UC-02-07 |
| `account_deleted` | — (SMS/email) | Người vừa xoá | Sau T0 |

**Event nội bộ:** `profile.updated`, `settings.updated`, `rating.updated {user_id, delta, tier_from, tier_to}`, `season.rolled_over`, `badge.earned`, `user.blocked`, `user.unblocked`, `report.created`, `account.deletion_requested`, `account.anonymized`. F11 nghe `profile.updated`, `settings.updated`, `user.blocked` để cập nhật chỉ mục tìm kiếm.

## 9. Trường hợp biên & NFR riêng
| Chủ đề | Xử lý |
|---|---|
| **Đồng thời Elo** | Worker xử lý tuần tự theo người chơi (khoá `SELECT … FOR UPDATE` trên `player_ratings` theo thứ tự `user_id` để tránh deadlock); idempotent theo `match_id` (không tạo 2 `rating_events` cho cùng `(user_id, match_id)`) |
| **Trận vắt qua giao thừa** | Tính vào mùa của `matches.ended_at` |
| **Offline** | `/me` và `/players/:id` đọc cache; sửa hồ sơ cần mạng (giữ bản nháp) |
| **Quyền riêng tư** | Lọc quyền ở server, không chỉ ẩn ở UI; ảnh qua URL ký sẵn ngắn hạn; SĐT che |
| **Chặn và BXH** | BXH vẫn hiện người bị chặn (dữ liệu CLB), nhưng chạm vào thì 404 |
| **Xoá giữa buổi** | Đang check-in buổi tối nay: slot huỷ, vẫn là người tính phí nếu đã `checked_in` (khoản phải thu gắn user ẩn danh) |
| **iOS** | Nút xoá tài khoản phải dễ tìm trong app (5.1.1(v)); thu hồi Sign in with Apple; Face ID cho step-up |
| **Android** | Trang web xoá tài khoản khai báo trong Play Console (Data safety) |
| **Hiệu năng** | `/me` p95 ≤ 300 ms (thống kê tháng cache 5 phút, xoá cache khi `rating.updated`) |

### Tuân thủ Nghị định 13/2023/NĐ-CP
| Yêu cầu | Cách đáp ứng |
|---|---|
| Thông báo xử lý dữ liệu, sự đồng ý rõ ràng | Màn login có điều khoản và chính sách; ghi nhận phiên bản đồng ý (F01 BR-01-30); đồng ý **riêng** cho vị trí và thông báo tiếp thị; không mặc định chọn sẵn |
| Dữ liệu nhạy cảm | Vị trí: BR-02-30. Không thu thập dữ liệu sức khoẻ, sinh trắc học (Face ID xử lý trên máy, server không nhận) |
| Quyền truy cập, chỉnh sửa | Xem/sửa hồ sơ (UC-02-01, 02-02); xuất dữ liệu (P1) trong 72 giờ |
| Quyền rút lại đồng ý, phản đối, hạn chế | Tắt `searchable`, đặt `elo_visibility='private'`, tắt thông báo, thu hồi quyền vị trí |
| Quyền xoá | UC-02-08, ≤ 72 giờ (BR-02-26), có ngoại lệ dữ liệu tài chính và audit theo luật |
| Dữ liệu trẻ em | BR-02-29 |
| Hồ sơ đánh giá tác động | Lập và nộp Cục A05 (Bộ Công an) trong 60 ngày kể từ khi xử lý; thông báo vi phạm trong 72 giờ |
| Tối thiểu hoá | Không bắt buộc ngày sinh, giới tính; không lưu GPS; gỡ EXIF ảnh |

## 10. Tiêu chí chấp nhận
**UC-02-01**
- *Given* Tuấn Kiệt có `rating=1420`, *When* mở `/me`, *Then* hiện "Vàng II", "1.420", "Còn 14 Elo lên Vàng I" và vòng tiến độ 79%.
- *Given* tháng 11 có 16 trận `confirmed`, thắng 11, tổng delta +82, *When* xem thống kê, *Then* hiện 16 trận, 69%, Thắng/Thua 11/5, Elo đổi/trận +5,1.
- *Given* người chơi mới có `provisional_left=3`, *When* mở `/me`, *Then* hiện chip "Tạm · còn 3 trận".

**UC-02-02**
- *Given* đang sửa hồ sơ, *When* xoá họ tên còn 1 ký tự và bấm Lưu, *Then* trả `VALIDATION_ERROR` field `full_name` và dữ liệu không đổi.
- *Given* ảnh JPEG 3 MB có EXIF GPS, *When* upload làm avatar, *Then* ảnh lưu trữ là 512×512, không còn EXIF.
- *Given* `games_played=2`, *When* gửi `self_assessed_rating=1500`, *Then* trả `SELF_RATING_LOCKED`.

**UC-02-03**
- *Given* TK (1.420) xem HN (1.548), *When* mở `/players/HN`, *Then* H2H "3 : 5", xác suất 32% / 68%.
- *Given* HN đặt `elo_visibility='club_members'` và Phúc An không chung CLB, *When* Phúc An mở hồ sơ HN, *Then* `elo=null`, `elo_hidden=true`, không có xác suất thắng.
- *Given* HN đã chặn TK, *When* TK mở `/players/HN`, *Then* trả `PLAYER_NOT_FOUND` (404).

**UC-02-04**
- *Given* trận 18/11 xếp hạng A thắng, E_A = 0,43, *When* trận `confirmed`, *Then* TK và MQ có `rating_events.delta=+18`, VĐ và HN có `−18`, `rating_after` TK = 1.420.
- *Given* Ban chuyên môn chỉnh tay Elo, *When* mở lịch sử, *Then* dòng có `reason='manual_adjust'`, tên người chỉnh và biên bản.

**UC-02-05**
- *Given* tắt "Quỹ & thanh toán", *When* phát sinh `dues_reminder`, *Then* không có push nhưng thông báo vẫn có ở `/notifications`.
- *Given* chọn "Nhắc trước 4 giờ", *When* buổi bắt đầu 19:30, *Then* `session_reminder` gửi lúc 15:30.
- *Given* tắt toàn bộ thông báo, *When* đăng nhập trên thiết bị mới, *Then* vẫn nhận push `security_new_login`.

**UC-02-08**
- *Given* TK là Ban chuyên môn ở Smashers Q7 và Chủ nhiệm ở Phú Mỹ Hưng, *When* gọi `DELETE /me`, *Then* trả `ROLE_TRANSFER_REQUIRED` với 2 CLB.
- *Given* đã chuyển giao hết vai trò, gõ "xoá" (chữ thường) và qua step-up, *When* xác nhận, *Then* trả 202, mọi phiên bị thu hồi, `phone_e164=NULL`, và người dùng biến mất khỏi BXH, tìm kiếm ngay.
- *Given* tài khoản đã xoá có `charges` 150.000 ₫ `open`, *When* Thủ quỹ xem sổ quỹ, *Then* khoản vẫn còn, tên hiển thị "Thành viên đã xoá #…".
- *Given* 72 giờ sau khi xoá, *When* truy vấn `player_profiles` của user, *Then* không còn `birth_date`, `bio`, `avatar_key`, và `full_name='Người chơi đã xoá'`.
- *Given* đăng nhập lại bằng `+84912345386` sau khi xoá, *When* OTP đúng, *Then* tạo user mới với `is_new_user=true`.

## 11. Câu hỏi mở
1. **Nén Elo đầu mùa:** hệ số 25% về 1.300 (BR-02-04) hay giữ nguyên Elo? Mùa theo năm hay theo quý?
2. **`elo_visibility='private'` và BXH CLB:** prototype ghi "BXH trong CLB luôn hiện Elo của thành viên", nên `private` chỉ ẩn ngoài CLB. Có cần thêm tuỳ chọn ẩn khỏi BXH không?
3. **`profile/profile.html` ghi "Quyền riêng tư · Hồ sơ: chỉ thành viên CLB"**, nhưng ERD không có thiết lập ai xem hồ sơ (chỉ có `elo_visibility`). Bỏ dòng này hay thêm cột `profile_visibility`?
4. **Nút "Nhắn tin"** ở `profile/player.html` và câu "không thấy tin nhắn của nhau" trong sheet chặn mâu thuẫn với README (chat là P2). Đề xuất ẩn ở MVP.
5. **Huy hiệu "Smash đầu tiên":** `score_events` không ghi loại cú đánh nên không suy ra được. Đề xuất thay bằng `first_ranked_win`.
6. **Thống kê có tính trận giao hữu (không xếp hạng) không?** Đặc tả: số trận, tỷ lệ thắng tính mọi trận `confirmed`; Elo đổi/trận, chuỗi thắng chỉ tính trận xếp hạng.
7. **Nhóm thông báo `club` và `system`** không có công tắc trên `settings.html`. Giữ luôn bật (BR-02-17)?
8. **Giờ yên lặng** chưa có UI ở `settings.html`, chưa có chỗ lưu trong ERD (đề xuất khoá trong `notify`).
9. **Xoá tài khoản khi còn nợ hoặc còn số dư tín dụng trong quỹ:** chỉ cảnh báo (đề xuất) hay chặn tới khi tất toán? Hoàn số dư tín dụng thế nào?
10. **Có cho khôi phục trong N ngày không?** Prototype ghi "Không thể hoàn tác"; đặc tả theo đó, không có thời gian ân hạn.
11. **Thời hạn lưu sổ quỹ ẩn danh:** đề xuất giữ tới khi CLB bị xoá + 5 năm; cần pháp chế xác nhận.
12. **Tuổi tối thiểu 13 và đồng ý của người giám hộ (BR-02-29):** cần pháp chế xác nhận, đồng thời rà theo Luật Bảo vệ dữ liệu cá nhân 2025 (hiệu lực 01/01/2026), vì luật này thay thế một phần Nghị định 13.
13. **"Đồng đội ăn ý" ngưỡng ≥ 3 trận chung**, và cách chọn "#N CLB" khi chung nhiều CLB: PO xác nhận.
