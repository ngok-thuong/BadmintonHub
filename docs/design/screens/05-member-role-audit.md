# 05 — Thành viên, Phân quyền & Kiểm toán

Nguồn: Google Stitch project `3821463572234138015` (thiết kế ghi tên "SmashClub", ví nội bộ "SmashPay", CLB mẫu "CLB Smashers Q7").
Phạm vi: 6 màn. Ba màn "Chỉnh sửa vai trò" (`64ba5b…`, `b5989c…`, `419968…`) là 3 biến thể của **một** bottom sheet → đề xuất gộp ở mục [Đề xuất gộp](#đề-xuất-gộp-3-màn-chỉnh-sửa-vai-trò).

Dữ liệu mẫu xuyên suốt:

| Người | Handle | Vai trò | Hạng / Elo |
|---|---|---|---|
| Hoàng Nam | @nam_captain | Chủ nhiệm (Admin) | Bạch Kim I • 1,650 |
| Bích Phương | @phuong_fin | Thủ quỹ chính | Bạc I • 1,320 |
| Quốc Huy | @huy_smash | Thủ quỹ dự phòng | Vàng II • 1,490 |
| Tuấn Kiệt | @kiet_referee | Ban chuyên môn (Referee) | Vàng II • 1,588 |
| Lê Quốc Anh | @quocanh99 / @quocanh_badminton | Thành viên (bị hạn chế, nợ) | Đồng I • 1,120 / 1,180 |

CLB: Smashers Q7, 24 thành viên, sân Victoria Court, lịch Thứ 3-5-7 (18:00–21:00), quỹ cố định 200.000₫/tháng, phí slot giao lưu 65.000₫.

---

### Quản lý thành viên & Phân quyền CLB (`4b4ff89e68d743e3ac566a10cd49d7f5`)

- **Mục đích & người dùng**
  - Danh bạ thành viên của một CLB kèm vai trò, trạng thái đóng quỹ tháng và hàng chờ duyệt gia nhập. Người dùng chính: Chủ nhiệm và Thủ quỹ (Ban quản trị). Thành viên thường có thể xem bản rút gọn (chỉ đọc).
- **Bố cục**
  1. Header h-16: back, tiêu đề "Thành viên và phân quyền CLB" + phụ đề "CLB Smashers Q7 (24 thành viên)", icon `tune` (lọc), `person_add`, avatar.
  2. Hero card navy: nhãn "Cầu Lông Bán Chuyên", tên CLB, sân + lịch cố định, ma trận đếm vai trò (1 Chủ nhiệm / 2 Thủ quỹ duyệt / 3 Chuyên môn / 18 Thành viên), 2 nút "Mời thành viên", "Quy chế quỹ".
  3. Banner "2 lời mời gia nhập chờ duyệt" (xác minh qua SĐT Zalo & Elo tự khai, badge "Mới") + danh sách ứng viên có nút "Duyệt" / ✕.
  4. Thanh tìm kiếm (tên, SĐT, biệt danh, Elo) + nút mic.
  5. Chip lọc cuộn ngang: Tất cả (24), Ban quản trị & Thủ quỹ (3), Chưa đóng quỹ T10 (3), Hạng Elo (Bạch Kim/Vàng), Chờ duyệt (2).
  6. Danh sách thẻ thành viên: avatar + badge vai trò, tên, handle, nhãn vai trò, hạng • Elo, menu `more_vert`, hàng chỉ số (Quyền hạn/Hạn mức/Tham gia + Quỹ T10).
  7. Biến thể thẻ cảnh báo: đỏ (nợ slot, nút "Nhắc phí"), vàng (chưa đóng quỹ tháng, nút "Gửi QR nạp").
  8. Chú giải "Minh bạch phân quyền SmashPay": mô tả 4 vai trò.
  9. Thanh hành động nổi: "Xuất Excel/PDF", "+ Thêm thành viên".
  10. Bottom sheet tuỳ chọn thành viên (ẩn): Cấp quyền duyệt chi quỹ / Thay đổi vai trò / Xem lịch sử đóng quỹ / Xóa khỏi CLB.
  11. Toast "Đã thực hiện thành công".
- **Component tái sử dụng**
  - `ClubHeroCard` (tên, loại CLB, venue, lịch), `RoleCountMatrix` (4 ô đếm), `PendingJoinRequestBanner` + `JoinRequestTile`, `MemberSearchBar` (có voice), `FilterChipBar<T>` (chip có count), `MemberCard` (biến thể `normal | debtAlert | unpaidFee`), `RoleBadge`, `RankEloChip`, `FeeStatusPill`, `RoleLegendCard`, `StickyActionBar`, `MemberActionsSheet`, `AppToast`.
- **Dữ liệu hiển thị → entity/field**
  - `Club`: `id: uuid`, `name: String` ("CLB Smashers Q7"), `category: String` ("Cầu Lông Bán Chuyên"), `home_venue_id → Venue.name` ("Victoria Court"), `schedule: List<{weekday:int, start:time, end:time}>`, `member_count: int` (24).
  - Thống kê vai trò: `GET` aggregate `{role_code: count}` — `club_admin:1, treasurer:2, referee:3, member:18`.
  - `ClubJoinRequest`: `id`, `user_id`, `display_name`, `avatar_url`, `self_declared_elo: int` (1,420 / 1,280), `source: enum(referral|venue_qr|invite_link)`, `referred_by_user_id` ("Giới thiệu bởi: Hoàng Nam"), `phone_verified: bool` (Zalo), `status: enum(pending|approved|rejected)`, `created_at`.
  - `ClubMember`: `user_id`, `display_name`, `handle: String` ("@nam_captain"), `avatar_url`, `role_codes: List<String>`, `role_title: String?` (nhãn tuỳ biến: "Thủ quỹ chính", "Thủ quỹ dự phòng"), `status: enum(active|restricted|suspended|left)`, `joined_at: date` ("Tháng 03/2024"), `sessions_this_month: int` (14).
  - `PlayerRating` (từ user): `tier: enum(dong|bac|vang|bach_kim)` + `division: int` (I/II/III), `elo: int`.
  - Phí: `MemberFeeStatus { period: "2024-10", amount_due: int (200000), paid: bool, paid_amount: int }`; nợ slot: `SlotDebt { session_date: date (24/10), amount: int (65000) }`.
  - Quyền tóm tắt trên thẻ: `approval_limit_per_tx: int` (5.000.000₫), `approval_channel` ("VietQR", "Napas"), `requires_co_sign_above: int` (2.000.000₫).
- **Hành động & điều hướng**
  - Back → màn CLB. `tune` → bộ lọc nâng cao. `person_add` / "Mời thành viên" / "+ Thêm thành viên" → `POST /api/v1/clubs/{club_id}/invitations` (link/QR/Zalo).
  - "Quy chế quỹ" → màn quy chế quỹ (`GET /api/v1/clubs/{club_id}/fee-policy`).
  - "Duyệt" → `POST /api/v1/clubs/{club_id}/join-requests/{id}/approve`; ✕ → `.../reject` (body `reason?`).
  - Tìm/lọc → `GET /api/v1/clubs/{club_id}/members?q=&role=&fee_status=unpaid&period=2024-10&tier=gold,platinum&page=`.
  - "Nhắc phí" → `POST /api/v1/clubs/{club_id}/members/{user_id}/payment-reminders` (kênh Zalo/push). "Gửi QR nạp" → `POST /api/v1/clubs/{club_id}/payment-requests` (trả VietQR payload).
  - `more_vert` → `MemberActionsSheet`: "Cấp quyền duyệt chi quỹ" / "Thay đổi vai trò" → `RoleEditSheet` (route `/clubs/:clubId/members/:userId/role`); "Xem lịch sử đóng quỹ" → `/clubs/:clubId/members/:userId/fees` (`GET .../members/{user_id}/transactions`); "Xóa khỏi CLB" → `DELETE /api/v1/clubs/{club_id}/members/{user_id}` (có confirm).
  - "Xuất Excel/PDF" → `POST /api/v1/clubs/{club_id}/members/export?format=xlsx|pdf` (job bất đồng bộ).
- **Quy tắc nghiệp vụ suy ra**
  - 4 vai trò: Chủ nhiệm (1 người, "Admin tối cao": cấu hình quỹ, thêm/bớt ban quản trị, giải tán/bàn giao CLB), Thủ quỹ/Approver (duyệt lệnh chi VietQR qua Napas 247, gạch nợ, xuất sao kê), Ban chuyên môn (xếp cặp cân bằng Elo, ghi tỷ số, quản trị BXH nội bộ), Thành viên (đăng ký slot, quét mã nạp quỹ tự gạch nợ, xem sao kê real-time).
  - Có nhiều Thủ quỹ phân cấp (chính/dự phòng) → cần `role_title` hoặc `approver_rank` (Approver 1 / Approver 2).
  - Thủ quỹ dự phòng có quyền "Duyệt đồng kiểm (> 2tr)" → co-signer có thể là thủ quỹ thứ hai (mâu thuẫn với màn khác, xem bên dưới).
  - Gia nhập CLB cần duyệt; xác minh SĐT qua Zalo; Elo khởi đầu là tự khai (cần cơ chế hiệu chỉnh sau trận).
  - Quỹ cố định theo tháng (200k) và nợ slot theo buổi là hai loại công nợ khác nhau.
  - Xóa thành viên = thu hồi toàn bộ quyền và "dữ liệu slot" → nên soft-delete (`status=left|removed`), không xoá lịch sử tài chính.
  - Audit log: duyệt/từ chối gia nhập, đổi vai trò, cấp hạn mức, xoá thành viên, gửi nhắc phí (tuỳ chọn), xuất báo cáo.
- **Trạng thái còn thiếu**
  - Loading skeleton danh sách; empty (CLB chưa có thành viên / không khớp bộ lọc); lỗi mạng; phân trang/infinite scroll; trạng thái "Chờ duyệt" của chip (script đang ẩn toàn bộ thẻ); confirm dialog khi xoá thành viên/từ chối; góc nhìn của thành viên thường (ẩn nút quản trị, ẩn số nợ người khác?); trạng thái sau khi "Duyệt" (đã chuyển xuống danh sách).
- **Vấn đề / điểm chưa nhất quán**
  - Tiêu đề không dấu "Thanh Vien Va Phan Quyen Clb" → "Thành viên & Phân quyền CLB".
  - Không có bottom nav 5 tab (màn con, chấp nhận được nhưng cần thống nhất quy ước).
  - Lê Quốc Anh: ở đây `@quocanh99`, Elo 1,120, nợ 65.000₫ (1 slot ngày 24/10); ở màn chỉnh sửa vai trò lại là `@quocanh_badminton`, Elo 1,180, nợ 350.000₫ (2 tháng T9, T10).
  - Chip "Chưa đóng quỹ T10 (3)" nhưng thẻ Lê Quốc Anh hiển thị "Quỹ" không rõ (chỉ có nợ slot) — gộp/tách 2 loại nợ chưa rõ.
  - Ma trận đếm "3 Chuyên môn" nhưng chú giải chỉ một vai trò; "Thủ quỹ duyệt 2" khớp (Bích Phương, Quốc Huy).
  - Bích Phương "Quyền duyệt chi VietQR", Quốc Huy "Quyền duyệt chi Napas" — VietQR chạy trên Napas 247, không phải 2 kênh khác nhau.
  - Lê Mai Trang đang "chờ duyệt" ở đây nhưng trong Nhật ký bảo mật đã được duyệt ngày 20/10/2024.
  - Nút mic tìm kiếm bằng giọng nói — tính năng phụ, nên để phase sau.

---

### Chỉnh sửa vai trò & Kiểm soát nợ phí - Lê Quốc Anh (`64ba5b10e7e542569a981b379ee69ce8`)

- **Mục đích & người dùng**
  - Bottom sheet "Phân quyền & Trạng thái hội viên" cho Ban quản trị xử lý một thành viên đang **nợ quỹ** bị hạn chế: xem nợ, nhắc nợ/miễn giảm, bật tắt các hạn chế tạm thời, gia hạn (grace period). Người dùng: Chủ nhiệm (một số thao tác chỉ BQT), Thủ quỹ.
- **Bố cục**
  1. Header (bị copy nhầm "Court Split Modal Sheet"), bottom sheet có drag handle, chấm đỏ nhấp nháy + tiêu đề "Phân quyền & Trạng thái hội viên", nút đóng.
  2. Thẻ định danh: avatar + badge `priority_high`, tên, mã `#MB-8824`, handle • CLB, chip "Hạng Đồng I • Elo 1,180", chip "Bị hạn chế".
  3. Ô "Khoản nợ quỹ tồn đọng 350.000 ₫" + chip "2 tháng: T9, T10".
  4. Hộp cảnh báo: lý do tạm khoá (nợ 2 tháng liên tiếp), 2 nút "Gửi VietQR nhắc nợ", "Miễn/Giảm nợ (BQT)".
  5. "Vai trò & Cấp bậc hội viên" + nhãn "Khóa thăng hạng": Thành viên tiêu chuẩn (Đang áp dụng), Chủ nhiệm / Thủ quỹ / Ban trọng tài & Kỹ thuật bị khoá kèm lý do.
  6. "Công tắc kiểm soát tạm thời": 4 switch (đăng ký lịch giao lưu tuần OFF, thi đấu Elo ON, tự trích nợ từ ví SmashPay ON, tạm khoá bình luận & đăng bài ON).
  7. "Chi tiết danh mục quyền hệ thống": checklist 2 quyền được, 2 quyền bị gạch.
  8. Khối bảo lãnh: checkbox "Gia hạn nộp phí thêm 7 ngày (Grace Period)" — bảo lãnh bởi Chủ nhiệm Hoàng Nam; ghi chú ghi Sổ cái kiểm toán `#AUD-2024-8824` + thông báo Zalo.
  9. Footer sticky: "Hủy bỏ", "Cập nhật hạn chế & Lưu".
- **Component tái sử dụng**
  - `RoleEditSheet` (khung chung), `MemberIdentityCard` (biến thể `restricted`), `DebtSummaryTile`, `RestrictionWarningBox` + `QuickSettlementActions`, `RoleOptionTile` (trạng thái `selected | available | locked(reason)`), `RestrictionToggleList` / `PermissionSwitchTile`, `PermissionChecklist` (`granted | revoked(reason)`), `GracePeriodGuaranteeTile`, `AuditNoticeCallout`, `SheetActionFooter`.
- **Dữ liệu hiển thị → entity/field**
  - `ClubMember.member_code: String` ("#MB-8824"), `status: restricted`, `restriction_reason: enum(fee_arrears)`, `restricted_since: datetime`.
  - `MemberDebtSummary`: `total_outstanding: int` (350000 VND), `overdue_periods: List<String>` (["2024-09","2024-10"]), `consecutive_overdue_months: int` (2).
  - `MemberRestriction` (cờ theo thành viên): `can_register_weekly_session: bool` (false), `can_play_ranked: bool` (true), `auto_debit_wallet: bool` (true), `feed_muted: bool` (true), `promotion_locked: bool` (true).
  - Quyền hiệu lực: `effective_permissions: List<{code, granted: bool, reason?: String}>` — `fund.statement.view` ✓, `schedule.notification.receive` ✓, `court.prime_time.hold` ✗ ("nợ quỹ > 300k"), `club.vote` ✗.
  - `GracePeriod`: `days: int` (7), `guarantor_user_id` (Hoàng Nam), `expires_at: datetime`.
  - `audit_ref: String` ("#AUD-2024-8824").
  - Ví: `Wallet.owner_user_id` (SmashPay cá nhân) dùng cho auto-debit.
- **Hành động & điều hướng**
  - "Gửi VietQR nhắc nợ" → `POST /api/v1/clubs/{club_id}/members/{user_id}/payment-reminders` `{amount: 350000, periods: [...], channel: "zalo"}`.
  - "Miễn/Giảm nợ (BQT)" → mở form miễn giảm → `POST /api/v1/clubs/{club_id}/members/{user_id}/debt-adjustments` `{type: waive|discount, amount, reason}` (chỉ Chủ nhiệm, có thể cần 2 chữ ký).
  - Switch + checkbox grace period → state cục bộ; "Cập nhật hạn chế & Lưu" → `PATCH /api/v1/clubs/{club_id}/members/{user_id}/restrictions` + `POST .../grace-periods` (hoặc một lệnh gộp `PUT .../members/{user_id}/access`), yêu cầu step-up auth.
  - "Hủy bỏ"/✕ → đóng sheet (confirm nếu có thay đổi chưa lưu).
- **Quy tắc nghiệp vụ suy ra**
  - Nợ quỹ ≥ 2 tháng liên tiếp → tự động `status=restricted` (một số quyền bị khoá). Khôi phục khi: thanh toán đủ, hoặc BQT bảo lãnh/gia hạn.
  - Nợ quỹ > 300.000₫ → khoá quyền đặt giữ sân giờ vàng (ngưỡng cấu hình theo CLB: `fee_policy.prime_time_block_threshold`).
  - Thành viên đang nợ **không được** gán vai trò quản trị: Chủ nhiệm ("Không khả dụng khi nợ quỹ"), Thủ quỹ ("Không thể quản lý tài chính khi có nợ"), Ban trọng tài ("Yêu cầu tất toán nợ trước khi cấp quyền"). → Rule `assert member.outstanding == 0` trước khi gán role ≠ member.
  - "Khóa thăng hạng" khi bị hạn chế.
  - Quyền "Biểu quyết giải thưởng & quy chế CLB" tồn tại → thành viên có quyền vote (bị khoá khi nợ).
  - Tự trích nợ từ ví SmashPay khi ví nhận tiền (nạp, tiền thưởng) — cần sự đồng ý của thành viên (opt-in), không chỉ do admin bật.
  - Grace period 7 ngày phải có người bảo lãnh (Chủ nhiệm) → ghi nhận trách nhiệm.
  - Mọi thay đổi ghi audit (`member.restriction.update`, `member.grace_period.grant`, `debt.waive`) + gửi Zalo cho thành viên bị tác động.
  - Không thấy bước xác thực lại trong UI → cần bổ sung (FaceID/OTP) cho miễn giảm nợ.
- **Trạng thái còn thiếu**
  - Form chi tiết Miễn/Giảm nợ; trạng thái "đã gửi nhắc" (cooldown chống spam); thành viên đã thanh toán (tự gỡ hạn chế); grace period đang hiệu lực / hết hạn; lỗi khi lưu; người xem không đủ quyền (Thủ quỹ không được miễn nợ); loading khi lưu; xác thực lại.
- **Vấn đề / điểm chưa nhất quán**
  - Header "Court Split Modal Sheet" là rác từ template (lặp ở cả 3 biến thể) — bỏ header, chỉ giữ bottom sheet.
  - Dữ liệu Lê Quốc Anh lệch với màn danh sách (handle, Elo, số nợ, loại nợ).
  - Tên vai trò lệch: "Ban trọng tài & Kỹ thuật" vs "Ban chuyên môn (Referee)"; "Chủ nhiệm (Admin CLB)" vs "Chủ nhiệm (Admin)".
  - Ngữ nghĩa switch lẫn lộn: switch 1 "ON = được phép", switch 4 "ON = bị khoá" (màu đỏ); mô tả switch 1 khó hiểu ("Đang tắt: Chặn chiếm chỗ hội viên đã hoàn thành nghĩa vụ quỹ"). Nên quy về một chiều: tất cả switch là "Cho phép …".
  - Mã audit `#AUD-2024-8824` khác format `#AUD-88219` ở màn kiểm toán; và audit ref xuất hiện **trước** khi lưu (chưa có bản ghi).
  - Thiếu danh sách quyền đầy đủ; checklist chỉ đọc nhưng không giải thích là derived.

---

### Chỉnh sửa vai trò & Thẩm quyền chuyên môn - Tuấn Kiệt (`b5989cd34831481daee02a3a5e7bdc8c`)

- **Mục đích & người dùng**
  - Bottom sheet "Phân quyền & Hạn mức chi" ở chế độ vai trò **Ban chuyên môn (Referee)**: Chủ nhiệm cấp phạm vi điều hành giải đấu và các đặc quyền trọng tài cho Tuấn Kiệt.
- **Bố cục**
  1. Nền làm mờ (danh bạ CLB: "42 thành viên • Quỹ: 18.450.000 đ", Hoàng Nam, Bích Phương) + backdrop.
  2. Sheet header: icon `admin_panel_settings`, "Phân quyền & Hạn mức chi", nút đóng.
  3. Snapshot thành viên: avatar, "Tuấn Kiệt @kiet_referee", "Hạng Vàng II • Elo 1,588", "CLB Smashers Q7", nhãn "Hiện tại: Ban chuyên môn".
  4. "Chọn vai trò CLB" (4 cấp quyền): Chủ nhiệm (mờ, tag "Cần chuyển giao"), Thủ quỹ, Ban chuyên môn (đang chọn), Thành viên tiêu chuẩn.
  5. Khối "Thẩm quyền Chuyên môn & Giải đấu" (tag Active): "Quy mô điều hành giải tối đa: Cấp CLB Mở rộng — 32 cặp đấu / 64 VĐV", slider 4 nấc (Nội bộ 8 / Mini Cup 16 / Mở rộng 32 / Vô địch 64), 2 switch: "Điều chỉnh Elo trực tiếp sau trận" (cần biên bản 2 đội), "Bốc thăm chia bảng & xếp lịch sân".
  6. "Quyền hạn chi tiết được kích hoạt": 3 quyền ✓ (xếp cặp Elo ≤100, nhập tỷ số & xác nhận biên bản, quản lý nhánh đấu & giải thưởng), 2 quyền khoá (duyệt chi VietQR – chỉ Thủ quỹ; đổi quy chế – chỉ Founder).
  7. Callout audit: ghi "Nhật ký bảo mật CLB" + thông báo nhóm Zalo/App của BQT.
  8. Footer: "Hủy bỏ", "Lưu & Cấp quyền" (loading "Đang lưu xác thực…" → "Đã cấp quyền thành công!" → back).
- **Component tái sử dụng**
  - `RoleEditSheet`, `MemberSnapshotHeader`, `RoleSelectorList` + `RoleOptionTile`, `RoleScopePanel` (khung khối có tag Active), `RefereeScopeSection` (dùng `SteppedScopeSlider` + `PermissionSwitchTile`), `PermissionChecklist`, `AuditNoticeCallout`, `SheetActionFooter` (nút có state loading/success).
- **Dữ liệu hiển thị → entity/field**
  - `ClubMemberRole`: `role_code: "referee"`, `granted_by`, `granted_at`.
  - `RefereeScope` (config theo role assignment): `max_tournament_tier: enum(internal_8|mini_cup_16|open_32|championship_64)` (open_32), `max_pairs: int` (32), `max_players: int` (64), `can_adjust_elo_post_match: bool` (true), `can_draw_and_schedule: bool` (true).
  - Quyền: `match.pairing.manage`, `match.score.record`, `match.result.confirm`, `tournament.bracket.manage`, `tournament.prize.manage`; locked: `finance.payout.approve`, `club.policy.update`.
  - Quy tắc xếp cặp: `pairing.max_elo_gap: int` (100), loại nội dung `enum(MD|WD|XD)`.
  - Nền: `Club.member_count` (42 ?), `Club.fund_balance: int` (18.450.000).
- **Hành động & điều hướng**
  - Chọn role tile → đổi section cấu hình phía dưới (client state).
  - Slider/switch → state cục bộ.
  - "Lưu & Cấp quyền" → step-up auth → `PUT /api/v1/clubs/{club_id}/members/{user_id}/roles` `{roles:["referee"], scopes:{referee:{max_tournament_tier:"open_32", can_adjust_elo:true, can_draw:true}}, permission_overrides:[]}` → 200 trả `audit_id` → toast + pop.
  - Huỷ / ✕ / kéo xuống → đóng sheet.
- **Quy tắc nghiệp vụ suy ra**
  - Chỉ có **một** Chủ nhiệm; muốn gán Chủ nhiệm phải dùng luồng **chuyển giao** (tag "Cần chuyển giao"), không chọn trực tiếp.
  - Referee không được duyệt chi; quyền đổi quy chế CLB chỉ dành cho "Chủ nhiệm sáng lập (Founder)" → có phân biệt `founder` với `club_admin`?
  - Điều chỉnh Elo thủ công yêu cầu biên bản xác nhận từ cả 2 đội (two-party confirmation).
  - Ghép cặp tự động: chênh lệch Elo ≤ 100.
  - Phạm vi giải được giới hạn theo cấp (8/16/32/64 cặp).
  - Audit: `member.role.assign`, `role_scope.update` (before/after) + thông báo BQT.
- **Trạng thái còn thiếu**
  - Xác thực lại (step-up) trước khi lưu; lỗi lưu; xung đột (người khác vừa sửa — cần `version`/ETag); khi hạ vai trò (Referee → Member) đang giữ giải đang diễn ra; xem quyền của chính mình (read-only).
- **Vấn đề / điểm chưa nhất quán**
  - Tiêu đề sheet "Phân quyền & Hạn mức chi" không đúng ngữ cảnh referee (không có hạn mức chi); comment HTML vẫn là "Expense Approval Limits".
  - Nền ghi "42 thành viên" trong khi CLB có 24.
  - "Cấp CLB Mở rộng — 32 cặp đấu / 64 VĐV" nhưng nấc "Vô địch (64)" — đơn vị nhãn slider lẫn cặp/VĐV.
  - Radio không chọn được rõ ràng (div, không phải radio group); Thủ quỹ hiển thị chọn được dù chưa kiểm tra nợ/xung đột vai trò.
  - Thiếu bước xác nhận khi hạ quyền; tên vai trò không thống nhất với màn 64ba.

---

### Chỉnh sửa vai trò & Cấp hạn mức duyệt chi (`419968502f184c5ea8888cacc03ffded`)

- **Mục đích & người dùng**
  - Cùng bottom sheet ở chế độ vai trò **Thủ quỹ (Finance Approver)** cho Bích Phương: Chủ nhiệm đặt hạn mức duyệt chi mỗi lệnh, bật đồng kiểm kép và quyền tài chính chi tiết.
- **Bố cục**
  1. Nền mờ danh bạ CLB + backdrop (giống `b5989c`).
  2. Sheet header "Phân quyền & Hạn mức chi".
  3. Snapshot: Bích Phương @phuong_fin, "Bạc I • Elo 1,320", "CLB Q7", "Hiện tại: Thủ quỹ chính".
  4. "Chọn vai trò CLB": Thủ quỹ đang chọn.
  5. Khối "Hạn mức chi SmashPay" (Active): "Tối đa cho mỗi lệnh duyệt chi VietQR 24/7", số lớn "5.000.000 đ / lượt", slider (500k / 2.5Tr / 5Tr / 10Tr / Vô hạn), chip preset (1.000.000đ, 3.000.000đ, 5.000.000đ "Gợi ý", 10.000.000đ, Không giới hạn), switch "Cơ chế đồng kiểm kép" — cần chữ ký Chủ nhiệm (Hoàng Nam) khi > 2.000.000đ.
  6. "Quyền hạn chi tiết": ✓ Phê duyệt lệnh chi tiền sân/cầu VietQR 24/7 (tài khoản nhận chỉ định của sân Q7), ✓ Gạch nợ slot & nhắc nạp quỹ (đối soát ví nhóm), ✓ Xuất báo cáo thu chi Excel/PDF hàng tháng; ✗ Thay đổi quy chế thu phí & cấu hình tài khoản nhận (chỉ Founder).
  7. Callout audit.
  8. Footer "Hủy bỏ", "Lưu & Cấp quyền".
- **Component tái sử dụng**
  - `RoleEditSheet`, `MemberSnapshotHeader`, `RoleSelectorList`, `FinanceLimitSection` (`CurrencyAmountDisplay`, `SteppedScopeSlider` dạng log-scale, `AmountPresetChips`, `PermissionSwitchTile` cho dual-approval), `PermissionChecklist`, `AuditNoticeCallout`, `SheetActionFooter`.
- **Dữ liệu hiển thị → entity/field**
  - `ApprovalLimit` (gắn với role assignment treasurer): `per_tx_limit: int?` (5000000 VND; `null` = không giới hạn), `currency: "VND"`, `channel: enum(vietqr_napas247)`, `dual_approval_enabled: bool` (true), `dual_approval_threshold: int` (2000000), `co_signer_user_id` (Hoàng Nam) hoặc `co_signer_role: "club_admin"`, `effective_from: datetime`.
  - Gợi ý: `suggested_limit: int` (5.000.000) — từ server (dựa chi tiêu trung bình?).
  - Quyền: `finance.payout.approve`, `finance.debt.settle`, `finance.reminder.send`, `finance.wallet.reconcile`, `finance.report.export`; locked: `finance.fee_policy.update`, `finance.payee_account.update`.
  - `PayeeAccount` (tài khoản nhận chỉ định của sân): `bank`, `account_no`, `account_name`, `venue_id`.
- **Hành động & điều hướng**
  - Slider/chip → cập nhật `per_tx_limit` cục bộ; switch đồng kiểm.
  - "Lưu & Cấp quyền" → step-up auth (FaceID + Zalo OTP như audit thể hiện) → `PUT /api/v1/clubs/{club_id}/members/{user_id}/roles` với `scopes.treasurer = {per_tx_limit: 5000000, dual_approval_enabled: true, dual_approval_threshold: 2000000}` → audit `#AUD-…` (bản ghi chính là `#AUD-88219`).
  - Huỷ / ✕ → đóng.
- **Quy tắc nghiệp vụ suy ra**
  - Mỗi Thủ quỹ có hạn mức duyệt **mỗi lệnh**; lệnh vượt hạn mức → không tự duyệt được (cần Chủ nhiệm hoặc bị chặn).
  - Đồng kiểm kép: lệnh > 2.000.000đ cần chữ ký thứ hai (Chủ nhiệm). Ràng buộc: `dual_approval_threshold ≤ per_tx_limit`. Lệnh mẫu 4.800.000₫ trong nhật ký có 2/2 chữ ký → khớp.
  - "Không giới hạn" rất rủi ro → chỉ nên cho phép khi bật đồng kiểm, hoặc bỏ hẳn; đề xuất trần cứng theo CLB (`club.max_treasurer_limit`).
  - Chỉ Chủ nhiệm được cấp/thay đổi hạn mức; Thủ quỹ không tự nâng hạn mức của mình (`actor_id ≠ target_id`).
  - Đổi quy chế thu phí và tài khoản nhận tiền chỉ Founder/Chủ nhiệm (màn kiểm toán lại nói "Đại hội CLB").
  - Người đang nợ quỹ không được làm Thủ quỹ (từ màn 64ba).
  - Audit: before/after `per_tx_limit` (3.000.000 → 5.000.000), `dual_approval_enabled` (false → true), danh sách quyền giữ nguyên/thêm/bớt; gửi thông báo BQT.
- **Trạng thái còn thiếu**
  - Nhập số tiền tuỳ ý (keypad) ngoài preset; validation (threshold > limit); xác thực lại; hiển thị hạn mức cũ để so sánh trước khi lưu (diff preview); hạn mức theo ngày/tháng (chỉ có per-tx); thời hạn hiệu lực của quyền.
- **Vấn đề / điểm chưa nhất quán**
  - Tên khối "Hạn mức chi SmashPay" nhưng mô tả "lệnh duyệt chi VietQR" — làm rõ: chi từ ví quỹ CLB (SmashPay) qua VietQR/Napas.
  - Slider 5 nấc không tuyến tính (500k → Vô hạn) mà thumb đặt ở 50% = 5Tr; preset 1Tr/3Tr không có trên slider.
  - Co-signer: ở đây là Chủ nhiệm, ở màn danh sách Quốc Huy (Thủ quỹ dự phòng) lại có "Duyệt đồng kiểm (> 2tr)".
  - Nhãn "CLB Q7" vs "CLB Smashers Q7"; nền "42 thành viên".

---

### Đề xuất gộp 3 màn "Chỉnh sửa vai trò"

So sánh:

| Tiêu chí | `64ba5b` Lê Quốc Anh | `b5989c` Tuấn Kiệt | `419968` Bích Phương |
|---|---|---|---|
| Tiêu đề sheet | Phân quyền & Trạng thái hội viên | Phân quyền & Hạn mức chi | Phân quyền & Hạn mức chi |
| Thẻ thành viên | Lớn, mã #MB, chip "Bị hạn chế", ô nợ | Snapshot + "Hiện tại" | Snapshot + "Hiện tại" |
| Chọn vai trò | 4 tile, 3 tile khoá vì nợ | 4 tile, Admin "Cần chuyển giao" | 4 tile, Admin "Cần chuyển giao" |
| Section riêng | Cảnh báo nợ + công tắc hạn chế + grace period | Thẩm quyền giải đấu (slider cấp giải + 2 switch) | Hạn mức chi (số + slider + preset + đồng kiểm) |
| Checklist quyền | Có (derived) | Có | Có |
| Audit callout | Có (#AUD-2024-8824 + Zalo thành viên) | Có (Zalo BQT) | Có (Zalo BQT) |
| CTA | Cập nhật hạn chế & Lưu | Lưu & Cấp quyền | Lưu & Cấp quyền |

Đề xuất 1 màn `RoleEditSheet` (route `/clubs/:clubId/members/:userId/access`, mở dạng modal bottom sheet, `DraggableScrollableSheet`):

1. `MemberSnapshotHeader` — luôn có; hiển thị chip trạng thái (`active | restricted`) và vai trò hiện tại.
2. `MemberStandingSection` — **chỉ khi** `outstanding > 0` hoặc `status=restricted`: ô nợ, cảnh báo, nhắc nợ/miễn giảm, switch hạn chế, grace period.
3. `RoleSelectorList` — 4 role; tile khoá kèm `lockReason` do server trả (`debt_outstanding`, `requires_transfer`, `insufficient_actor_permission`). Có thể cho phép đa vai trò (chọn checkbox) nếu quyết định RBAC đa role.
4. Section theo vai trò được chọn (chuyển động khi đổi):
   - `treasurer` → `FinanceLimitSection`.
   - `referee` → `RefereeScopeSection`.
   - `club_admin` → nút "Chuyển giao Chủ nhiệm" (luồng riêng, cần xác nhận của người nhận).
   - `member` → không có.
5. `PermissionChecklist` — derived từ role + override, hiển thị lý do khoá.
6. `ChangeDiffPreview` — tóm tắt before → after (tái dùng UI diff của màn chi tiết audit).
7. `AuditNoticeCallout` + `SheetActionFooter` (một CTA "Lưu thay đổi", step-up auth trước khi gọi API).

Một endpoint duy nhất: `PUT /api/v1/clubs/{club_id}/members/{user_id}/access` (roles + scopes + restrictions + grace) với `If-Match: <version>`, header `X-Step-Up-Token`. Riêng thao tác tài chính (miễn giảm nợ, nhắc nợ) giữ endpoint riêng.

---

### Nhật ký bảo mật & Lịch sử phân quyền CLB (`2ba2f3083a504273b3d038b172e466ef`)

- **Mục đích & người dùng**
  - Timeline sự kiện bảo mật/quản trị của CLB (phân quyền, duyệt chi, gia nhập, đăng nhập thiết bị mới), lọc/tìm và xuất báo cáo kiểm toán. Người dùng: Chủ nhiệm, Thủ quỹ; thành viên có thể xem bản minh bạch (theo thông điệp "minh bạch 100% cho toàn thể thành viên").
- **Bố cục**
  1. Header h-16: back, "Nhật Ký Bảo Mật & Lịch Sử Quyền", `tune`, `ios_share`, avatar.
  2. Hero card navy "Kiểm toán an ninh" + badge LIVE, "Smashers Q7 • SmashPay Ledger v4.2", tag "Bất biến"; 3 chỉ số: 48 sự kiện (30 ngày), 100% minh bạch quỹ, > 2M đồng kiểm kép; dòng "Đã liên kết: Zalo BQT & Email Chủ nhiệm — Hoàng Nam".
  3. Ô tìm kiếm "Tìm theo thủ quỹ, thành viên, mã log..." + nút xoá.
  4. Chip lọc: Tất cả 48, Phân quyền & Hạn mức 14, Lệnh duyệt chi 22, Gia nhập CLB 8, Cảnh báo 4.
  5. Nhóm theo ngày ("Hôm nay - 24/10/2024 • 2 sự kiện", "Hôm qua - 23/10/2024", "20/10/2024").
  6. Thẻ sự kiện (4 biến thể): Phân quyền (#AUD-88219, diff hạn mức, chip quyền), Lệnh chi (#EXP-202410-092, 4.800.000₫, 2/2 chữ ký, Ref VQR-99401), Cảnh báo thiết bị mới (#SEC-99021, OTP Zalo thành công), Gia nhập (#MEM-44912, quỹ kích hoạt 200.000₫, mã thẻ ảo #SMC-024).
  7. Hộp "Chuẩn kiểm toán bất biến (Immutable Audit)".
  8. Thanh dưới cố định: nút lọc nâng cao + "Xuất báo cáo kiểm toán (PDF/Excel)".
- **Component tái sử dụng**
  - `AuditHeroCard` (`MetricTriple`), `SearchField`, `FilterChipBar<AuditCategory>`, `DateGroupHeader`, `AuditEventCard` (polymorphic: `RoleChangeEventBody`, `PayoutEventBody`, `SecurityAlertEventBody`, `MembershipEventBody`), `ValueDiffRow` (cũ gạch → mới), `PermissionChipWrap`, `CoSignerAvatarStack`, `EventMetaFooter` (giờ • thiết bị • IP), `ImmutableNoticeCard`, `StickyActionBar`.
- **Dữ liệu hiển thị → entity/field**
  - `AuditLog` (xem schema tổng hợp): `public_code: String` ("AUD-88219", "EXP-202410-092", "SEC-99021", "MEM-44912"), `category: enum(permission|payout|membership|security)`, `action: String` ("member.role.update", "payout.approved", "auth.new_device", "member.join.approved"), `actor_user_id` + `actor_role_snapshot` ("Hoàng Nam (Chủ nhiệm)"), `target_user_id` ("Bích Phương"), `before/after: jsonb`, `occurred_at: timestamptz` (10:45), `device_label: String` ("iPhone 15 Pro", "macOS Safari", "iPad Pro 11\""), `ip: inet` (hiển thị mask "14.161.x.x"), `geo_label: String?` ("Q.7 TP.HCM", "Tân Bình"), `severity: enum(info|warning|critical)`.
  - Lệnh chi `Payout`: `code` ("EXP-202410-092"), `title` ("Tiền thuê 3 sân Q7 tháng 11"), `amount: int` (4800000), `payee` ("Sân Cầu Lông Tân Phong (Vietcombank)"), `approvals: List<{user_id, signed_at}>` (2/2), `status: completed`, `bank_ref` ("VQR-99401").
  - Sự kiện bảo mật: `auth_method: "zalo_otp"`, `result: success`, `anomaly: bool` (false).
  - Gia nhập: `approved_by` (Bích Phương – Thủ quỹ), `elo` (1,280), `source: venue_qr`, `activation_fee_paid: int` (200000, VietQR), `virtual_card_code` ("#SMC-024").
  - Thống kê: `event_count_30d: int` (48), `counts_by_category: Map` (14/22/8/4), `fund_transparency_pct` (100%), `dual_approval_threshold` (2M), `linked_channels: ["zalo_admin_group","email_owner"]`.
- **Hành động & điều hướng**
  - Tìm/lọc → `GET /api/v1/clubs/{club_id}/audit-logs?q=&category=&severity=&from=&to=&actor_id=&target_id=&cursor=` (cursor pagination, nhóm ngày ở client).
  - Thống kê hero → `GET /api/v1/clubs/{club_id}/audit-logs/summary?days=30`.
  - "Chi tiết" → `/clubs/:clubId/audit/:auditId` (màn `95df37…`). "Hồ sơ" → hồ sơ thành viên. Thẻ lệnh chi → chi tiết lệnh chi (`/clubs/:clubId/payouts/:id`).
  - `ios_share` / "Xuất báo cáo kiểm toán" → `POST /api/v1/clubs/{club_id}/audit-logs/exports {format: pdf|xlsx, from, to, category}` → job → gửi bản ký số tới email BQT (theo script demo "Đã gửi bản ký số đến Email BQT!").
  - `tune` (2 chỗ) → sheet lọc nâng cao (khoảng ngày, người thực hiện, mức độ).
- **Quy tắc nghiệp vụ suy ra**
  - Nhật ký **bất biến**: không ai (kể cả Chủ nhiệm) được sửa/xoá → DB append-only (REVOKE UPDATE/DELETE, trigger chặn), hash chain.
  - Sự kiện cần ghi: thay đổi vai trò & hạn mức, cấp vai trò trọng tài theo giải ("Trọng tài giải SmashCup Q7" → role có thể gắn phạm vi theo giải đấu), lệnh duyệt chi (kèm chữ ký đồng kiểm), đăng nhập thiết bị mới của tài khoản có quyền quản trị (cần OTP Zalo), duyệt gia nhập.
  - Thủ quỹ được duyệt gia nhập (Bích Phương duyệt Lê Mai Trang) → permission `member.join.approve` cấp cho treasurer.
  - Gia nhập có thể kèm "quỹ kích hoạt" 200.000₫ nạp trước.
  - Thông báo song song tới Zalo BQT và email Chủ nhiệm.
  - IP hiển thị dạng mask cho người xem; IP đầy đủ chỉ trong chi tiết cho admin.
- **Trạng thái còn thiếu**
  - Loading/skeleton, empty theo bộ lọc, lỗi, phân trang "tải thêm"; trạng thái export đang chạy/thất bại; cảnh báo nghiêm trọng (đăng nhập thất bại, OTP sai nhiều lần, thiết bị bị chặn) — chỉ có ví dụ thành công; phân quyền xem (thành viên thường xem gì).
- **Vấn đề / điểm chưa nhất quán**
  - Số liệu: hero 48 sự kiện nhưng hiển thị 5; ghi "24 thành viên" (khớp danh sách) trong khi nền sheet vai trò ghi 42.
  - "SmashPay Ledger v4.2" và "100% minh bạch quỹ" là chỉ số marketing, khó định nghĩa → cần công thức hoặc bỏ.
  - Thiết bị: thẻ ghi "iPhone 15 Pro", chi tiết ghi "iPhone 15 Pro Max".
  - Lê Mai Trang đã duyệt 20/10 nhưng vẫn chờ duyệt ở màn danh sách; người duyệt là Thủ quỹ (cần xác nhận quyền).
  - Tên sân lệnh chi "Sân Cầu Lông Tân Phong" trong khi CLB đánh ở Victoria Court.
  - Nhiều prefix mã (AUD/EXP/SEC/MEM/VQR/SMC) — nên một `audit_log.public_code` duy nhất, tham chiếu thực thể nguồn riêng.
  - Hai nút `tune` và hai nút xuất (header + bottom) trùng chức năng.

---

### Chi tiết bản ghi kiểm toán #AUD-88219 (`95df3704914e4634bac64faffcd78f2f`)

- **Mục đích & người dùng**
  - Xem đầy đủ một bản ghi kiểm toán: ai làm gì với ai, thay đổi trước/sau, bằng chứng toàn vẹn, ngữ cảnh thiết bị/mạng; tải PDF và xác thực tính toàn vẹn sổ cái. Người dùng: Chủ nhiệm, Thủ quỹ, (tuỳ chọn) thành viên kiểm tra minh bạch.
- **Bố cục**
  1. Header h-16: back, overline "Bảo mật & Đối soát", tiêu đề "Chi Tiet Ban Ghi Kiem Toan" (không dấu), copy hash, share, more_vert, avatar.
  2. Toast ẩn (sao chép SHA-256).
  3. Thẻ trạng thái: "#AUD-88219", chip "Đã ghi nhận vĩnh viễn", tag "Phân quyền & Hạn mức", tiêu đề "Nâng hạn mức duyệt chi & Kích hoạt đồng kiểm", thời gian "10:45:18 • Thứ Năm, 24/10/2024 (GMT+7)".
  4. "Tác nhân & Thành viên thụ hưởng" (tag "HSM Signed"): thẻ Hoàng Nam (Bạch Kim I, @nam_captain • Chủ nhiệm, "FaceID OK", Elo 1,650) → mũi tên → Bích Phương (Bạc I, @phuong_fin • Thủ quỹ chính, "Thụ hưởng", Elo 1,320); pill "Cơ chế xác thực: SmashPay HSM + Zalo OTP — Hợp lệ".
  5. "Biến động thẩm quyền & Hạn mức" (Delta +2.0M): hạn mức VietQR 3.000.000₫ → 5.000.000₫ (+2.000.000₫/lượt); dòng quyền: Đồng kiểm kép (> 2.000.000₫) Chưa bật → Đã kích hoạt; Gạch nợ & kết nối tài khoản sân — Giữ nguyên; Thay đổi STK nhận tiền CLB — Từ chối/Khóa ("Đặc quyền duy nhất của Đại hội CLB").
  6. Khối navy "Bằng chứng mật mã toàn vẹn" (Merkle Root Node): SHA-256 hash + sao chép; Vị trí khối #BLK-10492 ("Khối tuần hoàn số 88"); Đồng thuận quản trị 4/4 Nodes; "Chữ ký RSA-2048: Hoàng Nam"; link "Merkle Tree →".
  7. "Môi trường & Tọa độ GPS" (Audit Metatrace): thiết bị iPhone 15 Pro Max, iOS 18.0.1, SmashPay v4.2.1 (Build 884) — Tin cậy; IP 14.161.88.24 (Viettel), TP.HCM — Cố định; Sân Victoria Court • Sân 3, 10.7291° N 106.7218° E — Tại sân; ảnh bản đồ "Bán kính xác thực: 12 mét từ lưới trung tâm".
  8. Footer cố định: "Tải PDF", "Xác thực sổ cái CLB".
- **Component tái sử dụng**
  - `AuditStatusHeaderCard`, `ActorTargetFlow` (`MemberMiniCard` ×2 + connector), `VerificationMethodPill`, `LimitDiffCard` (`ValueDiffRow` dạng lớn), `PermissionChangeRow` (`added | removed | unchanged | denied`), `IntegrityProofCard` (`HashBox` copyable), `DeviceContextTile`, `GeoContextTile` (map thumbnail), `AppToast`, `StickyActionBar`.
- **Dữ liệu hiển thị → entity/field**
  - `AuditLog`: `id: bigint`, `public_code: "AUD-88219"`, `category: permission`, `action: "member.role_scope.update"`, `summary: String` (tiêu đề), `occurred_at: timestamptz` (2024-10-24T10:45:18+07:00).
  - `actor`: `user_id`, `display_name`, `handle`, `role_snapshot: "club_admin"`, `tier_snapshot`, `elo_snapshot` (1650), `auth_context: {method: "faceid", step_up: "zalo_otp", verified: true}`.
  - `target`: `user_id`, `role_snapshot: "treasurer"`, `role_title: "Thủ quỹ chính"`.
  - `before: jsonb` `{per_tx_limit: 3000000, dual_approval_enabled: false, permissions: [...]}`; `after: jsonb` `{per_tx_limit: 5000000, dual_approval_enabled: true, ...}`; `diff` tính ở server (delta +2.000.000).
  - Từ chối: `denied_changes: [{permission: "finance.payee_account.update", reason: "general_assembly_only"}]`.
  - Toàn vẹn: `hash: char(64)` (SHA-256), `prev_hash: char(64)`, `signature: bytea` (RSA-2048 hoặc Ed25519), `signer_key_id`, `batch_id` ("BLK-10492"), `batch_seq` (88), `merkle_root`.
  - Môi trường: `device: {model: "iPhone 15 Pro Max", os: "iOS 18.0.1", app_version: "4.2.1", build: 884, trusted: true}`, `ip: inet` (14.161.88.24), `isp: "Viettel Telecom"`, `geo_city`, `location: geography(Point)` (10.7291, 106.7218) + `venue_id` + `court_no` (3) + `accuracy_m` (12).
- **Hành động & điều hướng**
  - Copy hash (header + trong khối) → clipboard + toast.
  - Share → share sheet link nội bộ `/clubs/:clubId/audit/:auditId` (chỉ người có quyền mở được).
  - more_vert → báo cáo bất thường / xem bản ghi liên quan.
  - "Merkle Tree →" → `GET /api/v1/clubs/{club_id}/audit-logs/{id}/proof` (inclusion proof).
  - "Tải PDF" → `GET /api/v1/clubs/{club_id}/audit-logs/{id}/certificate.pdf` (PDF ký số).
  - "Xác thực sổ cái CLB" → `POST /api/v1/clubs/{club_id}/audit-logs/verify` (server duyệt chuỗi hash từ checkpoint, trả `{valid: bool, checked: n, broken_at?: id}`).
  - Chạm thẻ thành viên → hồ sơ thành viên.
- **Quy tắc nghiệp vụ suy ra**
  - Đổi hạn mức/quyền tài chính yêu cầu **step-up auth** của actor: sinh trắc (FaceID) + Zalo OTP; kết quả xác thực lưu vào audit.
  - Bản ghi ký số bởi khoá phía server (thiết kế ghi "HSM Signed") và gán vào batch có Merkle root.
  - Quyền đổi STK nhận tiền CLB không cấp được cho Thủ quỹ — "Đặc quyền duy nhất của Đại hội CLB" (tức cần biểu quyết?).
  - Ghi nhận cả thay đổi bị từ chối (`denied`) → audit cả các thao tác không thành công.
  - Audit lưu thiết bị, phiên bản app, IP, ISP, vị trí (nếu có) của actor.
- **Trạng thái còn thiếu**
  - Kết quả xác thực thất bại (chuỗi bị gãy) — chỉ có trạng thái thành công; bản ghi không có GPS (đa số thao tác làm ngoài sân); người xem không có quyền xem IP/GPS; loading; bản ghi liên quan (ví dụ lệnh chi đầu tiên dùng hạn mức mới).
- **Vấn đề / điểm chưa nhất quán**
  - Hash mẫu `e3b0c442…b855` là SHA-256 của **chuỗi rỗng** — chỉ là placeholder, nhưng nhắc dev không hardcode.
  - "4/4 Nodes đồng thuận", "Khối tuần hoàn", "Merkle Root Node" ám chỉ blockchain — over-engineering cho CLB 24 người. Đề xuất: hash chain (`prev_hash`) + checkpoint Merkle root hằng ngày ký bằng khoá server (KMS), không có "nodes".
  - GPS + "bán kính 12 mét từ lưới trung tâm" cho thao tác phân quyền là vô nghĩa và nhạy cảm quyền riêng tư (Nghị định 13/2023 về dữ liệu cá nhân) → chỉ lưu khi người dùng cho phép, mặc định không thu.
  - "Chữ ký RSA-2048: Hoàng Nam" ngụ ý khoá riêng của người dùng — thực tế là chữ ký server; nếu muốn chữ ký người dùng cần khoá trên thiết bị (Secure Enclave), phức tạp.
  - "Đặc quyền Đại hội CLB" vs "chỉ Chủ nhiệm sáng lập (Founder)" ở màn sheet vai trò — mâu thuẫn chủ thể quyền.
  - Đơn vị "Delta +2.0M" vs "+2.000.000₫/lượt" — thống nhất định dạng VND.
  - Tiêu đề không dấu; header có 4 icon + avatar dễ tràn trên màn 360dp.
  - Ở nhật ký "iPhone 15 Pro", ở đây "iPhone 15 Pro Max".

---

## Tổng hợp nhóm

### 1. Ma trận vai trò × permission

Ký hiệu: ✓ có, ✗ không, ◐ có điều kiện/scope, — không áp dụng. "Founder" = quyền chỉ Chủ nhiệm (hoặc Đại hội) — cần chốt.

| Permission (code) | Mô tả | Chủ nhiệm `club_admin` | Thủ quỹ `treasurer` | Ban chuyên môn `referee` | Thành viên `member` | Thành viên bị hạn chế |
|---|---|---|---|---|---|---|
| `club.settings.update` | Cấu hình CLB, lịch, sân | ✓ | ✗ | ✗ | ✗ | ✗ |
| `club.policy.update` | Đổi quy chế CLB / quy chế thu phí | ✓ (Founder) | ✗ | ✗ | ✗ | ✗ |
| `club.transfer_ownership` | Bàn giao Chủ nhiệm | ✓ | ✗ | ✗ | ✗ | ✗ |
| `club.dissolve` | Giải tán CLB | ✓ | ✗ | ✗ | ✗ | ✗ |
| `club.vote` | Biểu quyết giải thưởng & quy chế | ✓ | ✓ | ✓ | ✓ | ✗ |
| `member.invite` | Mời thành viên | ✓ | ✓ | ◐ | ✗ | ✗ |
| `member.join.approve` | Duyệt/từ chối gia nhập | ✓ | ✓ | ✗ | ✗ | ✗ |
| `member.remove` | Xoá khỏi CLB | ✓ | ✗ | ✗ | ✗ | ✗ |
| `member.role.assign` | Gán/đổi vai trò | ✓ | ✗ | ✗ | ✗ | ✗ |
| `member.restriction.update` | Bật/tắt hạn chế, grace period | ✓ | ◐ (không bảo lãnh) | ✗ | ✗ | ✗ |
| `finance.payout.approve` | Duyệt lệnh chi VietQR | ✓ (co-signer) | ◐ ≤ `per_tx_limit`, > ngưỡng cần đồng kiểm | ✗ | ✗ | ✗ |
| `finance.approval_limit.update` | Cấp hạn mức duyệt chi | ✓ | ✗ | ✗ | ✗ | ✗ |
| `finance.debt.settle` | Gạch nợ slot/quỹ | ✓ | ✓ | ✗ | ✗ | ✗ |
| `finance.debt.waive` | Miễn/giảm nợ | ✓ | ✗ | ✗ | ✗ | ✗ |
| `finance.reminder.send` | Nhắc phí / gửi QR nạp | ✓ | ✓ | ✗ | ✗ | ✗ |
| `finance.report.export` | Xuất báo cáo thu chi | ✓ | ✓ | ✗ | ✗ | ✗ |
| `finance.payee_account.update` | Đổi STK nhận tiền CLB | ◐ (Đại hội/Founder) | ✗ | ✗ | ✗ | ✗ |
| `finance.statement.view` | Xem sao kê công khai | ✓ | ✓ | ✓ | ✓ | ✓ |
| `match.pairing.manage` | Xếp cặp theo Elo | ✓ | ✗ | ✓ | ✗ | ✗ |
| `match.score.record` | Nhập tỷ số, xác nhận biên bản | ✓ | ✗ | ✓ | ✗ | ✗ |
| `rating.elo.adjust` | Điều chỉnh Elo sau trận | ✓ | ✗ | ◐ (switch + biên bản 2 đội) | ✗ | ✗ |
| `tournament.bracket.manage` | Nhánh đấu, bốc thăm, giải thưởng | ✓ | ✗ | ◐ ≤ `max_tournament_tier` | ✗ | ✗ |
| `session.register` | Đăng ký slot/lịch giao lưu tuần | ✓ | ✓ | ✓ | ✓ | ◐ (switch) |
| `court.prime_time.hold` | Giữ sân giờ vàng | ✓ | ✓ | ✓ | ✓ | ✗ (nợ > 300k) |
| `match.ranked.play` | Thi đấu tính Elo | ✓ | ✓ | ✓ | ✓ | ◐ (switch) |
| `feed.post` / `feed.comment` | Đăng bài, bình luận | ✓ | ✓ | ✓ | ✓ | ◐ (switch) |
| `audit.view` | Xem nhật ký bảo mật | ✓ (đầy đủ IP) | ✓ | ◐ (phần chuyên môn) | ◐ (bản minh bạch, ẩn IP) | ◐ |
| `audit.export` | Xuất báo cáo kiểm toán | ✓ | ✓ | ✗ | ✗ | ✗ |

Ràng buộc gán vai trò:
- `club_admin`: đúng 1 người/CLB; chỉ đổi qua luồng chuyển giao (người nhận chấp nhận + step-up auth cả hai phía).
- Không gán `club_admin | treasurer | referee` cho thành viên có `outstanding_debt > 0`.
- Actor không tự nâng quyền/hạn mức của chính mình.
- Đổi vai trò, hạn mức, STK nhận, miễn nợ → bắt buộc step-up auth (biometric + Zalo OTP, token TTL 5 phút).

### 2. Mô hình RBAC đề xuất (PostgreSQL)

| Bảng | Cột chính | Ghi chú |
|---|---|---|
| `role` | `code text PK` (`club_admin`, `treasurer`, `referee`, `member`), `name_vi`, `rank smallint`, `is_system bool`, `max_per_club int?` (admin = 1) | Seed cố định; có thể mở `club_id` cho role tuỳ biến sau. |
| `permission` | `code text PK`, `group` (`club`/`member`/`finance`/`match`/`tournament`/`feed`/`audit`), `description_vi`, `requires_step_up bool`, `is_sensitive bool` | |
| `role_permission` | `role_code FK`, `permission_code FK`, PK kép | Ma trận mặc định. |
| `club_member` | `id uuid`, `club_id`, `user_id`, `member_code` ("MB-8824"), `status` (`pending|active|restricted|suspended|left|removed`), `role_title text?`, `joined_at`, `left_at`, `version int` | UNIQUE(`club_id`,`user_id`). |
| `club_member_role` | `id`, `club_member_id FK`, `role_code FK`, `scope jsonb` (treasurer: `{per_tx_limit, dual_approval_enabled, dual_approval_threshold, co_signer_role}`; referee: `{max_tournament_tier, can_adjust_elo, can_draw, tournament_id?}`), `granted_by`, `granted_at`, `expires_at?`, `revoked_at?`, `revoked_by?` | Partial unique index `WHERE role_code='club_admin' AND revoked_at IS NULL` theo `club_id`. Cho phép đa vai trò. |
| `member_permission_override` | `club_member_id`, `permission_code`, `effect` (`allow|deny`), `reason` (`fee_arrears`, `manual`), `source` (`system|admin`), `expires_at?`, `created_by` | Dùng cho công tắc hạn chế tạm thời; `deny` thắng `allow`. |
| `member_grace_period` | `club_member_id`, `days`, `guarantor_member_id`, `starts_at`, `expires_at`, `revoked_at?` | |
| `approval_policy` (tuỳ chọn tách khỏi scope) | `club_id`, `max_treasurer_limit`, `dual_approval_threshold_default`, `prime_time_block_debt_threshold` (300000), `restrict_after_overdue_months` (2) | Quy chế quỹ của CLB. |
| `club_join_request` | `id`, `club_id`, `user_id`, `source`, `referred_by`, `self_declared_elo`, `phone_verified`, `status`, `decided_by`, `decided_at`, `reason?` | |
| `step_up_challenge` | `id`, `user_id`, `method` (`biometric|zalo_otp`), `purpose`, `verified_at`, `expires_at`, `consumed_at` | Token gắn vào audit. |

Quyền hiệu lực = ∪ `role_permission` của các role đang hiệu lực − override `deny` + override `allow`, rồi áp scope (hạn mức, cấp giải). Tính ở FastAPI dependency `require_permission("finance.payout.approve", club_id)`; cache per-request.

### 3. Schema `audit_log` (append-only)

```sql
CREATE TABLE audit_log (
  id              bigserial PRIMARY KEY,
  public_code     text UNIQUE NOT NULL,          -- 'AUD-88219'
  club_id         uuid NOT NULL REFERENCES club(id),
  category        text NOT NULL,                 -- permission | payout | membership | security | finance
  action          text NOT NULL,                 -- 'member.role_scope.update', 'payout.approved', 'auth.new_device'...
  severity        text NOT NULL DEFAULT 'info',  -- info | warning | critical
  outcome         text NOT NULL DEFAULT 'success', -- success | denied | failed
  actor_user_id   uuid NULL,                     -- NULL = system job
  actor_role_snapshot text[] NOT NULL DEFAULT '{}',
  target_user_id  uuid NULL,
  entity_type     text NULL,                     -- 'club_member_role' | 'payout' | 'join_request'
  entity_id       text NULL,
  summary         text NOT NULL,                 -- 'Nâng hạn mức duyệt chi & Kích hoạt đồng kiểm'
  before          jsonb NULL,
  after           jsonb NULL,
  metadata        jsonb NOT NULL DEFAULT '{}',   -- denied_changes, co_signers, bank_ref...
  auth_context    jsonb NULL,                    -- {method:'biometric', step_up:'zalo_otp', challenge_id}
  ip              inet NULL,
  user_agent      text NULL,
  device          jsonb NULL,                    -- {model, os, app_version, build, device_id, trusted}
  geo             geography(Point,4326) NULL,    -- chỉ khi người dùng cho phép
  geo_label       text NULL,
  request_id      uuid NULL,
  occurred_at     timestamptz NOT NULL DEFAULT now(),
  prev_hash       char(64) NULL,
  hash            char(64) NOT NULL,             -- sha256(prev_hash || canonical_json(row))
  signature       bytea NULL,                    -- chữ ký server (KMS), không phải khoá người dùng
  signer_key_id   text NULL,
  batch_id        bigint NULL REFERENCES audit_checkpoint(id)
);
CREATE INDEX ON audit_log (club_id, occurred_at DESC);
CREATE INDEX ON audit_log (club_id, category, occurred_at DESC);
CREATE INDEX ON audit_log (target_user_id, occurred_at DESC);
-- append-only
REVOKE UPDATE, DELETE, TRUNCATE ON audit_log FROM app_user;
CREATE TRIGGER audit_log_no_mutation BEFORE UPDATE OR DELETE ON audit_log
  FOR EACH ROW EXECUTE FUNCTION raise_immutable();

CREATE TABLE audit_checkpoint (          -- thay cho "block / 4 nodes"
  id bigserial PRIMARY KEY, club_id uuid, from_id bigint, to_id bigint,
  merkle_root char(64), signature bytea, created_at timestamptz DEFAULT now()
);
```

- Ghi audit trong **cùng transaction** với thay đổi nghiệp vụ; chuỗi hash tính theo `club_id` (khoá advisory lock theo CLB để tuần tự).
- Ghi cả thao tác `denied`/`failed` (đổi quyền bị từ chối, OTP sai).
- IP/GPS: ẩn/mask với người không có `audit.view` đầy đủ; retention theo chính sách dữ liệu cá nhân.
- Sự kiện bắt buộc ghi: `member.join.approved/rejected`, `member.removed`, `member.role.assigned/revoked`, `member.role_scope.updated`, `club.ownership.transferred`, `member.restriction.updated`, `member.grace_period.granted`, `debt.waived/discounted`, `debt.settled`, `payout.created/approved/co_signed/rejected/completed`, `club.payee_account.updated`, `club.policy.updated`, `auth.new_device`, `auth.step_up.failed`, `audit.exported`, `members.exported`.

### 4. Danh sách endpoint

| Method | Path | Mục đích |
|---|---|---|
| GET | `/api/v1/clubs/{club_id}` | Thông tin CLB (hero) |
| GET | `/api/v1/clubs/{club_id}/members?q&role&status&fee_status&period&tier&cursor` | Danh bạ thành viên |
| GET | `/api/v1/clubs/{club_id}/members/stats` | Đếm theo vai trò, chưa đóng quỹ |
| GET | `/api/v1/clubs/{club_id}/members/{user_id}` | Chi tiết thành viên + nợ + quyền hiệu lực |
| GET | `/api/v1/clubs/{club_id}/members/{user_id}/access` | Roles, scopes, overrides, lock reasons cho `RoleEditSheet` |
| PUT | `/api/v1/clubs/{club_id}/members/{user_id}/access` | Lưu vai trò + scope + hạn chế (If-Match, X-Step-Up-Token) |
| POST | `/api/v1/clubs/{club_id}/ownership-transfers` | Chuyển giao Chủ nhiệm (+ `/{id}/accept`) |
| DELETE | `/api/v1/clubs/{club_id}/members/{user_id}` | Xoá (soft) thành viên |
| POST | `/api/v1/clubs/{club_id}/invitations` | Mời thành viên (link/QR/Zalo) |
| GET | `/api/v1/clubs/{club_id}/join-requests?status=pending` | Hàng chờ duyệt |
| POST | `/api/v1/clubs/{club_id}/join-requests/{id}/approve` · `/reject` | Duyệt/từ chối |
| POST | `/api/v1/clubs/{club_id}/members/{user_id}/payment-reminders` | Nhắc phí (VietQR, Zalo) |
| POST | `/api/v1/clubs/{club_id}/payment-requests` | Tạo QR nạp quỹ |
| POST | `/api/v1/clubs/{club_id}/members/{user_id}/debt-adjustments` | Miễn/giảm nợ |
| POST | `/api/v1/clubs/{club_id}/members/{user_id}/grace-periods` | Gia hạn có bảo lãnh |
| GET | `/api/v1/clubs/{club_id}/members/{user_id}/transactions` | Lịch sử đóng quỹ |
| POST | `/api/v1/clubs/{club_id}/members/export` | Xuất danh sách Excel/PDF |
| GET | `/api/v1/clubs/{club_id}/fee-policy` · PUT | Quy chế quỹ (ngưỡng nợ, đồng kiểm…) |
| GET | `/api/v1/roles` · `/api/v1/permissions` | Danh mục vai trò/quyền (seed) |
| POST | `/api/v1/auth/step-up` · `/api/v1/auth/step-up/{id}/verify` | Xác thực lại (biometric/Zalo OTP) |
| GET | `/api/v1/clubs/{club_id}/audit-logs?q&category&severity&from&to&actor_id&target_id&cursor` | Nhật ký |
| GET | `/api/v1/clubs/{club_id}/audit-logs/summary?days=30` | Chỉ số hero |
| GET | `/api/v1/clubs/{club_id}/audit-logs/{id}` | Chi tiết bản ghi |
| GET | `/api/v1/clubs/{club_id}/audit-logs/{id}/proof` | Inclusion proof (Merkle) |
| GET | `/api/v1/clubs/{club_id}/audit-logs/{id}/certificate.pdf` | PDF ký số |
| POST | `/api/v1/clubs/{club_id}/audit-logs/verify` | Kiểm tra chuỗi hash |
| POST | `/api/v1/clubs/{club_id}/audit-logs/exports` · GET `/exports/{job_id}` | Xuất báo cáo kiểm toán |

### 5. Component dùng chung (Flutter)

| Widget | Dùng ở | Ghi chú |
|---|---|---|
| `RoleBadge` / `RankEloChip` | tất cả | Map `role_code` → icon (`shield_person`, `account_balance_wallet`, `military_tech`, `group`) + màu |
| `MemberCard` / `MemberMiniCard` / `MemberSnapshotHeader` | 4b4f, sheet, audit detail | Một model `MemberSummary` (freezed) |
| `FilterChipBar<T>` | 4b4f, 2ba2 | Chip có count, cuộn ngang |
| `SearchField` | 4b4f, 2ba2 | Debounce 300ms |
| `RoleEditSheet` (+ `RoleSelectorList`, `RoleOptionTile`, `FinanceLimitSection`, `RefereeScopeSection`, `MemberStandingSection`) | 3 màn gộp | Riverpod `roleEditControllerProvider.family(memberId)` |
| `PermissionChecklist` / `PermissionSwitchTile` / `PermissionChangeRow` | sheet, audit | Trạng thái granted/revoked/locked/added/removed/unchanged/denied |
| `ValueDiffRow` / `LimitDiffCard` / `ChangeDiffPreview` | sheet, 2ba2, 95df | Before (gạch) → after |
| `SteppedScopeSlider` + `AmountPresetChips` + `CurrencyAmountDisplay` | Finance/Referee section | Format VND `intl` |
| `AuditEventCard` (polymorphic theo `category`) | 2ba2 | Sealed class `AuditEvent` |
| `AuditNoticeCallout` / `ImmutableNoticeCard` | sheet, 2ba2 | |
| `IntegrityProofCard` / `HashBox` | 95df | Copy + toast |
| `DeviceContextTile` / `GeoContextTile` / `EventMetaFooter` | 2ba2, 95df | Mask IP theo quyền |
| `StickyActionBar` / `SheetActionFooter` | tất cả | Nút có state idle/loading/success |
| `StepUpAuthGate` | sheet, chuyển giao, miễn nợ | `local_auth` + Zalo OTP, trả step-up token |
| `AppToast` | tất cả | |

### 6. Vấn đề xuyên suốt cần chốt với thiết kế/PO

1. Header "Court Split Modal Sheet" bị copy vào cả 3 sheet vai trò; 2 tiêu đề không dấu.
2. Dữ liệu mẫu lệch: số thành viên 24 vs 42; Lê Quốc Anh (handle, Elo, nợ 65k vs 350k); Lê Mai Trang chờ duyệt vs đã duyệt; iPhone 15 Pro vs Pro Max; sân Victoria Court vs Tân Phong.
3. Ai là co-signer đồng kiểm: Chủ nhiệm (sheet, audit) hay Thủ quỹ dự phòng (danh sách)? Đề xuất: `co_signer_role` cấu hình, mặc định `club_admin`, fallback Thủ quỹ khác (không được là người tạo lệnh).
4. Ai có quyền đổi STK nhận/quy chế: "Chủ nhiệm sáng lập (Founder)" hay "Đại hội CLB"? Nếu Đại hội → cần module biểu quyết (`club.vote`).
5. Tên vai trò chưa thống nhất (Ban chuyên môn / Ban trọng tài & Kỹ thuật / Referee; Thủ quỹ / Finance Approver).
6. Không màn nào thể hiện bước step-up auth trước khi lưu; chỉ thấy kết quả "FaceID OK + Zalo OTP" trong audit.
7. "Blockchain" (nodes, block, consensus) và GPS cho audit là over-engineering + rủi ro privacy → dùng hash chain + checkpoint ký server; GPS opt-in.
8. Ngữ nghĩa switch hạn chế không đồng nhất (ON = cho phép vs ON = khoá).
9. Không có bottom nav ở cả 6 màn (đều là màn con) — cần quy ước ẩn bottom nav cho route con trong `go_router` (ShellRoute).
