# 01 — Trang chủ

Nguồn: Stitch project `3821463572234138015` — "Badminton Community Mobile App".

### Trang chủ SmashClub (`e25a7f835d0f467bb415cb2bde571c33`)

- **Mục đích & người dùng:** Màn đầu tiên sau đăng nhập cho mọi thành viên. Gom thông tin quan trọng nhất trong ngày: buổi giao lưu sắp tới, ví quỹ, phong độ, CLB, trận gần nhất.
- **Bố cục (trên → dưới):**
  1. App bar cố định: logo + nhãn "SmashClub" + tiêu đề trang, nút Tìm kiếm, Thông báo (chấm badge), avatar.
  2. Lời chào + avatar (chấm online) + hạng ("Hạng Vàng II") + Elo ("1,420 Elo"), nút quét QR.
  3. Pill ví quỹ CLB chính ("Ví quỹ Smashers Q7 — 3.450.000 ₫") + nút "Nạp quỹ".
  4. Hero card "Buổi giao lưu hôm nay": tên buổi, sân, giờ, đếm ngược ("Còn 2 tiếng"), số người (7/8), chi phí dự kiến/người, avatar stack + slot trống, loại cầu, CTA "Xem chi tiết & Điểm danh" + Chia sẻ.
  5. Hành động nhanh (lưới 4): Tạo buổi đấu, Nạp quỹ ví, Ghi điểm, Tìm sân cầu.
  6. Phong độ tháng này: Tỷ lệ thắng, Chuỗi thắng, Tổng trận.
  7. Câu lạc bộ của tôi (carousel ngang): tên, trưởng nhóm, badge (Chính/Cuối tuần), quỹ nhóm, tần suất/lịch cố định, số thành viên, "Vào phòng"; thẻ "Gia nhập nhóm mới".
  8. Kết quả trận vừa qua: loại trận (Đôi nam • Xếp hạng), sân, ±Elo, tỉ số set (2-1) và điểm từng set.
  9. Bottom nav 5 tab: Trang chủ · Cộng đồng · Lịch đấu · Ví quỹ (badge) · Cá nhân.
- **Component tái sử dụng:** `AppTopBar`, `AppBottomNav`, `PlayerGreetingHeader`, `RankTierChip`, `EloDeltaChip`, `WalletSummaryPill`, `UpcomingSessionHeroCard`, `AvatarStack`, `QuickActionGrid` / `QuickActionTile`, `StatTile`, `ClubCard`, `JoinClubCard`, `MatchResultCard` / `SetScoreRow`, `SectionHeader` (icon + tiêu đề + link).
- **Dữ liệu → entity/field:**
  - `Player`: `display_name`, `avatar_url`, `is_online`, `elo_rating:int`, `rank_tier` (enum: Đồng/Bạc/Vàng… + bậc I/II/III).
  - `PlayerStats` (theo kỳ): `win_rate:float`, `win_streak:int`, `total_matches:int`, `period`.
  - `Club`: `name`, `leader (Player)`, `member_count`, `wallet_balance:int VND`, `schedule` (tần suất "4 buổi/tuần" hoặc lịch cố định "Thứ 7 08:00"), `tag`; `ClubMember.is_primary_club:bool`.
  - `Session`: `title`, `court` + `court_numbers` ("Sân 3 & 4"), `start_at`, `end_at`, `capacity:int`, `participants[]`, `estimated_cost_per_person:int`, `shuttlecock_type`.
  - `Match`: `type` (đơn/đôi nam/nữ/hỗn hợp), `is_ranked:bool`, `court`, `played_at`, `teams[2]`, `sets[] {team1_score, team2_score}`, `winner_team`, `elo_delta` cho từng người.
  - `Notification.unread_count`.
- **Hành động & điều hướng (gợi ý API):**
  - Tải trang: `GET /api/v1/me/home` (aggregate) hoặc gọi song song `GET /me`, `GET /me/stats?period=month`, `GET /me/clubs`, `GET /me/sessions/upcoming?limit=1`, `GET /me/matches?limit=1`, `GET /me/notifications/unread-count`.
  - "Nạp quỹ" → màn Nạp quỹ VietQR. "Xem chi tiết & Điểm danh" → Chi tiết buổi giao lưu. Chia sẻ → share sheet (deep link). Quét QR → điểm danh / nạp quỹ (cần làm rõ).
  - Quick actions → Tạo buổi giao lưu, Nạp quỹ, Ghi điểm trực tiếp, Khám phá sân. "Vào phòng" → trang CLB. "Gia nhập nhóm mới" → tìm/nhập mã CLB.
- **Quy tắc nghiệp vụ suy ra:**
  - Một user thuộc nhiều CLB, có một CLB **chính**, dùng cho pill ví ở đầu trang.
  - Chi phí dự kiến/người = tổng chi phí buổi (sân + cầu) ÷ số người tham gia, cập nhật khi số người thay đổi.
  - Trận "Xếp hạng" mới tính Elo; Elo thay đổi theo từng người.
  - Trận đấu thể thức best-of-3, set 21 điểm (19-21 là hợp lệ khi có deuce).
  - Hạng (tier) được suy ra từ khoảng Elo.
- **Trạng thái còn thiếu:** chưa có CLB (onboarding: tạo/gia nhập), không có buổi hôm nay (hero card thay bằng buổi sắp tới gần nhất hoặc CTA tạo buổi), chưa có trận nào, skeleton loading, lỗi mạng, pull-to-refresh.
- **Vấn đề / chưa nhất quán:**
  - Tiêu đề app bar ghi "Trang Chu", thiếu dấu (phải là "Trang chủ").
  - Tên thương hiệu "SmashClub" khác tên repo "BadmintonHub".
  - Hero card dùng nền tối (`primary-container`) nhưng chữ là `on-secondary-container`, cần kiểm tra độ tương phản trong Flutter theme.
  - Đặt "Ví quỹ" cả ở pill, quick action lẫn bottom nav là thừa. "Nạp quỹ" trên pill và "Nạp quỹ ví" ở quick action bị trùng.
  - Nút QR không có nhãn rõ chức năng (aria-label là "Xem ví quỹ cá nhân" nhưng icon là quét QR).
  - "Tất cả tiện ích" chưa có màn đích.
