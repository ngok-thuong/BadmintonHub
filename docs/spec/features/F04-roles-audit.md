# F04 · Phân quyền & kiểm toán

> **Ưu tiên:** P0 cho UC-04-01 (gán / thu hồi vai trò) và UC-04-05 (xác thực lại). P1 cho phân quyền nâng cao (hạn mức, thẩm quyền chuyên môn, ghi đè, nhật ký). P2 (Pro) cho xuất báo cáo kiểm toán.
> **Liên kết:** [README](../README.md) · [USE-CASES](../USE-CASES.md#f04--phân-quyền--kiểm-toán) · [ERD §4, §9](../ERD.md) · Màn hình: [05-member-role-audit](../../design/screens/05-member-role-audit.md) · Liên quan: [F03](F03-clubs-membership.md), [F08](F08-club-fund.md), [F10](F10-invites-qr.md)
>
> **Tài liệu này là nguồn sự thật cho danh mục permission key.** Các module khác (F03, F05, F06, F07, F08, F09, F10, F12) dùng đúng các key ở §2.2.

---

## 1. Mục tiêu & phạm vi

### 1.1 Mục tiêu
1. Mỗi hành động trong CLB được kiểm tra bằng **một permission key** dạng `module.action`. Quyền có được từ vai trò, cộng với ghi đè, trong giới hạn phạm vi (scope).
2. Hành động nhạy cảm (tiền, quyền, Elo) bắt buộc **xác thực lại** (step-up) ngay trước khi thực hiện.
3. Mọi thay đổi quản trị đều để lại **bản ghi kiểm toán chỉ ghi thêm**, nối với nhau bằng chuỗi hash, có checkpoint ký theo ngày. Không ai sửa hay xoá được, kể cả Chủ nhiệm.

### 1.2 Trong phạm vi
| Giai đoạn | Nội dung |
|---|---|
| **P0** | 4 vai trò hệ thống (`chairman`, `treasurer`, `pro_committee`, `member`) · gán / thu hồi vai trò (UC-04-01) · ma trận quyền mặc định · trạng thái hạn chế khi nợ · step-up (UC-04-05) · **ghi** audit có chuỗi hash cho mọi action bắt buộc (§4.4) |
| **P1** | Hạn mức duyệt chi (UC-04-02) · thẩm quyền chuyên môn (UC-04-03) · ghi đè quyền riêng lẻ (UC-04-04) · màn nhật ký bảo mật (UC-04-06) · chi tiết bản ghi và xác minh chuỗi (UC-04-07) · checkpoint ký theo ngày |
| **P2 (Pro)** | Xuất báo cáo kiểm toán PDF/Excel (UC-04-08) · bản minh bạch rút gọn cho thành viên thường |

### 1.3 Ngoài phạm vi
- Vai trò tuỳ biến do CLB tự đặt tên (chỉ có 4 vai trò hệ thống).
- Blockchain, "nodes đồng thuận", chữ ký bằng khoá riêng của người dùng. Toàn vẹn dựa vào chuỗi hash cộng chữ ký **của server**.
- Lưu GPS hay vị trí trong audit (README §2, NFR-06).
- Biểu quyết toàn CLB ("Đại hội CLB"); xem Câu hỏi mở Q-04-03.
- Quản trị hệ thống nội bộ (admin của SmashClub), xem F07 UC-07-08.

---

## 2. Actor & quyền

### 2.1 Vai trò và kế thừa
Kế thừa: **Chủ nhiệm ⊃ (Thủ quỹ, Ban chuyên môn) ⊃ Thành viên ⊃ Người chơi ⊃ Khách** (USE-CASES §1). Thủ quỹ và Ban chuyên môn **không kế thừa lẫn nhau**.

| Vai trò | `club_member_roles.role` | Số lượng / CLB | Scope (`club_member_roles.scope`) | CANON (Smashers Q7) |
|---|---|---|---|---|
| Chủ nhiệm | `chairman` | **đúng 1** (I-01) | `{}` | Minh Hoàng |
| Thủ quỹ | `treasurer` | 0..n (chính / dự phòng) | `approval_limit` (VND), `is_backup` | Lan Ngọc, hạn mức 2.000.000 ₫ |
| Ban chuyên môn | `pro_committee` | 0..n | `max_bracket_pairs` (8 · 16 · 32 · 64), `can_adjust_elo` | Bích Phương (32 cặp, được chỉnh Elo), Tuấn Kiệt (16 cặp, không chỉnh Elo) |
| Thành viên | `member` | còn lại | `{}` | 20 người |
| Thành viên bị hạn chế | `member` cộng `club_members.standing = 'restricted'` | — | — | Lê Quốc Anh, nợ 350.000 ₫ |

Mỗi thành viên **giữ đúng 1 vai trò đang hiệu lực** (prototype: "1 vai trò / người"). Màn `members` của Smashers Q7 đếm được 1 Chủ nhiệm · 1 Thủ quỹ · 2 Ban chuyên môn · 20 Thành viên, tổng 24.

### 2.2 Danh mục permission key và ma trận vai trò × permission
Ký hiệu: ✓ có · ✗ không · ◐ có điều kiện (ghi ở cột Điều kiện). **HC** là thành viên bị hạn chế. **Ghi đè** cho biết key đó có được ghi đè (UC-04-04) hay không: `+` cho phép thêm, `−` cho phép thu bớt, `×` không ghi đè được. **Step-up** là mức xác thực lại ở §4.3 (L1 hoặc L2).

#### CLB & thành viên (F03)
| Permission | Mô tả | CN | TQ | BCM | TV | HC | Khách | Điều kiện / scope | Ghi đè | Step-up |
|---|---|---|---|---|---|---|---|---|---|---|
| `club.view_public` | Xem trang công khai CLB | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | Qua mã mời hoặc CLB có `listed=true` | × | — |
| `club.view` | Xem tổng quan, lịch cố định | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ | | × | — |
| `club.update` | Sửa thông tin, lịch cố định, chế độ gia nhập, câu hỏi, khoảng Elo, `listed` | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | | `+` | — |
| `club.transfer` | Chuyển giao Chủ nhiệm | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | Chỉ Chủ nhiệm đương nhiệm | × | L2 |
| `club.delete` | Giải tán CLB (P2) | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | Quỹ có số dư bằng 0 | × | L2 |
| `members.view` | Xem danh sách thành viên | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ | SĐT chỉ hiện khi `user_settings.phone_visible_to_club` | × | — |
| `members.view_debt` | Xem số nợ của người khác | ✓ | ✓ | ✓ | ✗ | ✗ | ✗ | Thành viên thường chỉ thấy chip "bị hạn chế" | `+` | — |
| `members.invite` | Tạo / huỷ mã mời CLB, mời trực tiếp | ✓ | ✓ | ✓ | ✗ | ✗ | ✗ | | `+ −` | — |
| `members.approve` | Duyệt / từ chối yêu cầu tham gia | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | | `+ −` | — |
| `members.remove` | Mời ra khỏi CLB, cấm quay lại | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | Không áp dụng cho Chủ nhiệm | × | L1 |
| `members.export` | Xuất danh sách thành viên (Pro) | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | Gói Pro | `+` | L1 |

#### Phân quyền & kiểm toán (F04)
| Permission | Mô tả | CN | TQ | BCM | TV | HC | Khách | Điều kiện / scope | Ghi đè | Step-up |
|---|---|---|---|---|---|---|---|---|---|---|
| `roles.assign` | Gán / thu hồi vai trò | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | BR-04-03 đến BR-04-06 | × | L2 (gán quản trị) · L1 (hạ xuống `member`) |
| `roles.scope.update` | Đổi hạn mức duyệt chi, thẩm quyền chuyên môn | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | Không tự sửa scope của mình | × | L2 |
| `roles.override` | Ghi đè quyền riêng lẻ | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | Chỉ áp cho key có cột Ghi đè khác `×` | × | L1 |
| `audit.view` | Xem nhật ký bảo mật và chi tiết bản ghi | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | Gói Miễn phí: 30 ngày gần nhất | `+` | — |
| `audit.verify` | Xác minh toàn vẹn chuỗi hash | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | Gói Pro: toàn bộ chuỗi | × | — |
| `audit.export` | Xuất báo cáo kiểm toán (P2) | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | Gói Pro | × | L1 |

#### Buổi giao lưu (F05) và Mời buổi (F10)
| Permission | Mô tả | CN | TQ | BCM | TV | HC | Khách | Điều kiện / scope | Ghi đè | Step-up |
|---|---|---|---|---|---|---|---|---|---|---|
| `session.view` | Xem lịch, chi tiết buổi | ✓ | ✓ | ✓ | ✓ | ✓ | ◐ | Khách: chỉ buổi mở qua mã mời | × | — |
| `session.register` | Đăng ký slot, vào hàng chờ, huỷ | ✓ | ✓ | ✓ | ✓ | ◐ | ◐ | HC: mặc định **tắt**. Khách: vãng lai nếu `sessions.audience` cho phép | `+ −` | — |
| `session.create` | Tạo buổi (một lần / lặp lại) | ✓ | ✗ | ✓ | ✗ | ✗ | ✗ | | `+ −` | — |
| `session.update` | Sửa / huỷ buổi | ✓ | ✗ | ✓ | ◐ | ✗ | ✗ | TV: chỉ buổi do mình tạo (`sessions.created_by`) | `+ −` | — |
| `session.roster.manage` | Thêm / bớt người vào buổi bằng tay, bỏ qua giới hạn Elo | ✓ | ✗ | ✓ | ✗ | ✗ | ✗ | | `+ −` | — |
| `session.invite` | Tạo / huỷ / cài đặt mã mời buổi | ✓ | ✗ | ✓ | ◐ | ✗ | ✗ | TV: chỉ buổi do mình tạo | `+ −` | — |
| `session.checkin.manage` | Điểm danh hộ, đánh dấu vắng | ✓ | ✗ | ✓ | ✗ | ✗ | ✗ | | `+ −` | — |
| `session.cost.edit` | Nhập chi phí buổi, quỹ bù | ✓ | ✓ | ✓ | ✗ | ✗ | ✗ | | `+ −` | — |
| `session.settle` | Tất toán buổi, sinh khoản phải thu | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | | `+` | L1 |

#### Trận đấu & Elo (F06)
| Permission | Mô tả | CN | TQ | BCM | TV | HC | Khách | Điều kiện / scope | Ghi đè | Step-up |
|---|---|---|---|---|---|---|---|---|---|---|
| `match.create` | Tạo trận, ghép cặp, nhập kết quả đã đấu | ✓ | ✗ | ✓ | ✗ | ✗ | ✗ | | `+ −` | — |
| `match.score` | Ghi điểm trực tiếp | ✓ | ✗ | ✓ | ◐ | ◐ | ✗ | TV, HC: khi là `matches.scorer_id` | `+ −` | — |
| `match.confirm` | Xác nhận / khiếu nại kết quả | ◐ | ◐ | ◐ | ◐ | ◐ | ✗ | Chỉ người trong `match_participants` | × | — |
| `match.ranked.play` | Được ghép vào trận xếp hạng | ✓ | ✓ | ✓ | ✓ | ✓ | ◐ | HC: mặc định **bật**, Chủ nhiệm có thể tắt | `−` | — |
| `match.void` | Huỷ kết quả, xử lý khiếu nại | ✓ | ✗ | ✓ | ✗ | ✗ | ✗ | | `+ −` | L1 |
| `elo.adjust` | Chỉnh Elo thủ công kèm biên bản | ✓ | ✗ | ◐ | ✗ | ✗ | ✗ | BCM: `scope.can_adjust_elo = true` | × | L1 |
| `tournament.manage` | Điều hành giải nội bộ (P2) | ✓ | ✗ | ◐ | ✗ | ✗ | ✗ | BCM: số cặp ≤ `scope.max_bracket_pairs` | × | — |
| `leaderboard.view` | Xem bảng xếp hạng CLB | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ | | × | — |

#### Quỹ (F08)
| Permission | Mô tả | CN | TQ | BCM | TV | HC | Khách | Điều kiện / scope | Ghi đè | Step-up |
|---|---|---|---|---|---|---|---|---|---|---|
| `fund.view` | Xem tổng quan, sổ quỹ (chỉ đọc) | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ | | × | — |
| `fund.topup` | Nạp quỹ VietQR | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ | HC luôn được nạp để trả nợ | × | — |
| `fund.expense.create` | Tạo phiếu chi | ✓ | ✓ | ✓ | ✗ | ✗ | ✗ | | `+ −` | — |
| `fund.expense.approve` | Duyệt / từ chối phiếu chi | ✓ | ◐ | ✗ | ✗ | ✗ | ✗ | TQ: BR-04-08. Không duyệt phiếu do mình tạo (I-08) | × | L1 |
| `fund.expense.pay` | Ghi nhận đã chi kèm biên lai | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | | × | L1 |
| `fund.payment.confirm` | Xác nhận thủ công một khoản đã nhận | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | | × | L1 |
| `fund.charge.remind` | Nhắc nợ, gửi VietQR nhắc | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | | `+ −` | — |
| `fund.charge.waive` | Miễn / giảm khoản phải thu | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | | × | L2 |
| `fund.grace.grant` | Gia hạn nợ 7 ngày, đứng bảo lãnh | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | Người bảo lãnh là Chủ nhiệm | × | L2 |
| `fund.refund` | Hoàn tiền | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | | × | L1 |
| `fund.report.export` | Xuất báo cáo thu chi (Pro) | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | Gói Pro | `+` | — |
| `fund.policy.update` | Sửa `club_finance_policies`, `clubs.monthly_dues` | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | | × | L2 |
| `fund.account.update` | Đổi tài khoản ngân hàng nhận tiền | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | Xem Q-04-03 | × | L2 |

#### Sân, bảng tin, gói Pro (F07, F09, F12)
| Permission | Mô tả | CN | TQ | BCM | TV | HC | Khách | Điều kiện / scope | Ghi đè | Step-up |
|---|---|---|---|---|---|---|---|---|---|---|
| `booking.create` | Giữ chỗ sân cho CLB | ✓ | ✗ | ✓ | ✗ | ✗ | ✗ | Đặt sân cá nhân không cần quyền CLB | `+ −` | — |
| `booking.peak_hold` | Giữ khung giờ cao điểm 17–21h | ✓ | ✓ | ✓ | ✓ | ✗ | ✗ | HC tự khoá khi nợ trên `restrict_debt_over` (300.000 ₫) | `−` | — |
| `venue.hold.manage` | Giữ sân cố định (giảm 10%) | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | | × | L1 |
| `feed.view` | Xem bảng tin CLB | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ | | × | — |
| `feed.post` | Đăng bài | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ | HC: mặc định bật | `−` | — |
| `feed.comment` | Bình luận, thả cảm xúc | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ | HC: mặc định bật | `−` | — |
| `feed.pin` | Ghim bài / thông báo CLB | ✓ | ✗ | ✓ | ✗ | ✗ | ✗ | | `+ −` | — |
| `feed.moderate` | Ẩn bài vi phạm | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | | `+` | — |
| `billing.manage` | Mua / huỷ / khôi phục gói Pro | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | | × | — |


#### 2.2.1 Khoá bổ sung từ các module (v1.1, hợp nhất 20/11/2026)
| Khoá | Chủ nhiệm | Thủ quỹ | Ban chuyên môn | Thành viên | Ghi chú |
|---|:-:|:-:|:-:|:-:|---|
| `fund.entry.reverse` | ✓ (step-up) | ✓ (step-up) | — | — | Đảo bút toán (F08). Không bao giờ sửa hay xoá bút toán |
| `feed.announce` | ✓ | — | ✓ | — | Đăng bài loại `announcement` (F09) |
| `feed.react` | ✓ | ✓ | ✓ | ✓ | Thả cảm xúc (F09). Thành viên bị hạn chế vẫn được |
| `billing.view` | ✓ | ✓ | — | — | Xem trạng thái gói Pro của CLB (F12) |
| `members.contact.read` | ✓ | ✓ | ✓ | theo `user_settings.phone_visible_to_club` | Xem SĐT thành viên (F02) |

**Bảng tên cũ → tên chuẩn** (đã thay trong các tài liệu F01–F12):
- F08: `fund.debt.grace` → `fund.grace.grant`; `fund.debt.remind` → `fund.charge.remind`; `fund.debt.view` → `members.view_debt`; `fund.expense.payout` → `fund.expense.pay`; `fund.refund.create` → `fund.refund`.
- F06: `match.pairing.manage` → `match.create`; `match.result.confirm` → `match.confirm`; `match.score.record` → `match.score`; `rating.elo.adjust` → `elo.adjust`.
- F05: `session.expense.manage` → `session.cost.edit`.
- F07: `court.booking.create` → `booking.create`; `court.prime_time.hold` → `booking.peak_hold`; `court.recurring_hold.manage` → `venue.hold.manage`.
- F12: `billing.purchase` và `billing.restore` → `billing.subscribe`.
- F09: `feed.report` → `report.create`.

#### 2.2.2 Khoá cá nhân và khoá hệ thống (không thuộc RBAC của CLB)
- **Khoá cá nhân:** mọi Player có sẵn, chỉ áp dụng trên dữ liệu của chính mình.
  - `auth.*` (đăng nhập, OTP, liên kết danh tính, phiên);
  - `profile.self.read`, `profile.self.update`, `settings.self.update`, `privacy.self.update`, `rating.self.history.read`;
  - `notification.self.*`, `device.register`, `account.self.delete`;
  - `onboarding.*`, `profile.read` (tuân theo quyền riêng tư của người được xem);
  - `user.block`, `report.create`, `search.query`, `venue.view`, `venue.review.create` (chỉ khi đã chơi ở sân đó).
- **Khoá hệ thống hoặc quản trị nền tảng:** không gán cho người dùng CLB.
  - `badge.award`, `season.rollover`, `notification.dispatch`, `notification.purge`, `auth.session.purge`, `account.purge` (job nền);
  - `platform.venue.manage` (quản trị dữ liệu sân), `report.review` (kiểm duyệt nội dung).

### 2.3 Actor ngoài CLB
| Actor | Quyền trong F04 |
|---|---|
| Hệ thống (Scheduler) | Ghi audit với `actor_id = NULL`: hạn chế / gỡ hạn chế theo nợ, thu hồi vai trò tự động (BR-04-07), tạo checkpoint hằng ngày |
| Người chơi (ngoài CLB) | Không có permission CLB. Chỉ có `club.view_public` |

---

## 3. Use case chi tiết

### UC-04-01 · Gán / thu hồi vai trò thành viên (P0)
- **Mô tả:** Chủ nhiệm đổi vai trò của một thành viên giữa `treasurer`, `pro_committee` và `member`. Vai trò `chairman` chỉ đổi qua chuyển giao (UC-03-12).
- **Actor:** Chủ nhiệm (`roles.assign`).
- **Tiền điều kiện:** Người thao tác có `club_members.status='active'` và đang giữ vai trò `chairman`. Thành viên đích có `status='active'`.
- **Kích hoạt:** `club/members` → chạm một thành viên → `admin/member-access?tab=role` → chọn vai trò → **Lưu thay đổi**.

**Luồng chính**
1. App gọi `GET /clubs/{id}/members/{mid}/access`. Server trả về vai trò hiện tại, scope, danh sách quyền hiệu lực, các ghi đè, `version`, và với mỗi ô vai trò thì trả kèm `lock_reason` (nếu có).
2. App hiển thị 4 ô vai trò. Ô bị khoá có lý do: `requires_transfer` (ô Chủ nhiệm), `debt_outstanding` ("Đang nợ 350.000 ₫, tất toán trước khi nhận vai trò quản trị").
3. Chủ nhiệm chọn vai trò mới. App tính lại danh sách "Quyền đi kèm vai trò" (đánh dấu `+ mới` / `− bỏ`) và khối "Thay đổi chưa lưu" (trước → sau).
4. Nếu vai trò mới là `treasurer` hoặc `pro_committee`, app điền scope mặc định (BR-04-09): `approval_limit = 1.000.000`, hoặc `max_bracket_pairs = 8, can_adjust_elo = false`.
5. Chủ nhiệm bấm **Lưu thay đổi**. App mở sheet step-up (UC-04-05), mức L2 khi gán vai trò quản trị, mức L1 khi hạ xuống `member`.
6. App gọi `PUT /clubs/{id}/members/{mid}/access`, kèm `If-Match: <version>` và `X-Step-Up-Token`.
7. Trong 1 transaction, server: kiểm tra BR-04-03 đến BR-04-06 → đặt `revoked_at = now()` cho dòng `club_member_roles` cũ → chèn dòng mới (`granted_by`, `granted_at`) → ghi `audit_logs` action `role.grant` (hoặc `role.revoke`), có `before` và `after`.
8. Server gửi thông báo cho thành viên đích và Chủ nhiệm (§8). App hiện toast "Đã cập nhật vai trò", kèm link tới bản ghi audit.

**Luồng thay thế / ngoại lệ**
| Mã | Tình huống | Xử lý | Lỗi API |
|---|---|---|---|
| A1 | Chọn ô Chủ nhiệm | Không chọn được. Hiện nút "Bắt đầu chuyển giao" → UC-03-12 | — |
| A2 | Đích là Chủ nhiệm hiện tại | Các ô khác bị khoá: "Chủ nhiệm phải chuyển giao trước khi đổi vai trò" | `ROLE_REQUIRES_TRANSFER` (409) |
| A3 | Hạ `treasurer` → `member` khi còn phiếu chi do người này duyệt dở (bước 1 xong, chờ bước 2) | Cho phép. Bản duyệt đã ký giữ nguyên. Hiện cảnh báo "1 phiếu chi đang chờ bước 2" | — |
| E1 | Đích đang nợ hoặc `standing='restricted'` | Chặn khi gán vai trò quản trị | `MEMBER_HAS_DEBT` (409) |
| E2 | Tự đổi vai trò của chính mình | Chặn | `SELF_PRIVILEGE_CHANGE` (403) |
| E3 | Người khác vừa sửa (sai `version`) | Tải lại sheet, giữ lựa chọn của người dùng, hiện diff mới | `VERSION_CONFLICT` (412) |
| E4 | Thiếu hoặc sai step-up token | Mở lại sheet step-up | `STEP_UP_REQUIRED` (401) |
| E5 | Không phải Chủ nhiệm | Ẩn nút Lưu. Gọi API thì bị chặn và ghi audit `role.grant.denied` | `PERMISSION_DENIED` (403) |

- **Hậu điều kiện:** Thành viên đích có đúng 1 dòng `club_member_roles` với `revoked_at IS NULL`. Quyền hiệu lực đổi ngay ở request kế tiếp: cache quyền bị xoá, app nhận sự kiện `permissions.changed`. Có 1 bản ghi audit nối vào chuỗi.
- **Quy tắc:** BR-04-01, BR-04-03, BR-04-04, BR-04-05, BR-04-06, BR-04-09, BR-04-14, BR-04-20.
- **Màn hình:** `admin/member-access.html?tab=role&m=ln` · Flutter `/clubs/:id/members/:mid/access`.
- **API:** `GET` / `PUT /api/v1/clubs/{club_id}/members/{member_id}/access`.

### UC-04-02 · Cấp hạn mức duyệt chi cho Thủ quỹ (P1)
- **Mô tả:** Chủ nhiệm đặt `approval_limit`, là số tiền tối đa mà một Thủ quỹ được **tự duyệt một mình** cho mỗi phiếu chi.
- **Actor:** Chủ nhiệm (`roles.scope.update`).
- **Tiền điều kiện:** Đích đang giữ vai trò `treasurer`. Có `club_finance_policies.dual_approval_threshold` (2.000.000 ₫).
- **Kích hoạt:** `admin/member-access?tab=finance`.

**Luồng chính**
1. App hiển thị hạn mức hiện tại, ví dụ Lan Ngọc **1.000.000 ₫**, kèm thanh trượt bước 250.000 ₫ và các chip 1.000.000 / 2.000.000 ₫.
2. Chủ nhiệm kéo lên 2.000.000 ₫. Khối "Áp vào yêu cầu đang chờ" tính trước cho từng phiếu theo BR-04-08:
   - #EXP-1042 (1.240.000 ₫): "Lan Ngọc tự duyệt được". Trước đó, với hạn mức 1.000.000 ₫, phiếu này "Vượt hạn mức → chuyển Chủ nhiệm".
   - #EXP-1043 (2.400.000 ₫): "Cần 2 người duyệt: Thủ quỹ + Chủ nhiệm".
3. Chủ nhiệm bấm Lưu → step-up L2 (FaceID + OTP) → `PUT …/access` với `scope.approval_limit = 2000000`.
4. Server ghi `club_member_roles.scope` và audit `limit.change`, với `before = {approval_limit: 1000000}` và `after = {approval_limit: 2000000}`. Bản ghi mẫu là **#AUD-88219**, lúc 10:24 hôm nay.
5. Thông báo cho Lan Ngọc: "Hạn mức duyệt chi của bạn: 2.000.000 ₫".

**Ngoại lệ:** E1 hạn mức lớn hơn ngưỡng 2 người duyệt → `LIMIT_ABOVE_THRESHOLD` (422). E2 hạn mức âm hoặc không phải bội số 1.000 → `VALIDATION_ERROR` (422). E3 Chủ nhiệm tự sửa scope của mình → không áp dụng (Chủ nhiệm không có hạn mức riêng, xem BR-04-08). E4 đích không phải Thủ quỹ → tab hiện khoá "Hạn mức chỉ áp dụng cho Thủ quỹ" kèm nút "Sang tab Vai trò".
- **Hậu điều kiện:** Phiếu chi đang `pending` được đánh giá lại theo hạn mức mới ở lần duyệt kế tiếp. Không phiếu nào tự chuyển sang `approved`.
- **Quy tắc:** BR-04-08, BR-04-10, BR-04-14. **Màn hình:** `admin/member-access?tab=finance`. **API:** `PUT …/access`.

### UC-04-03 · Cấp thẩm quyền chuyên môn (P1)
- **Mô tả:** Chủ nhiệm đặt scope cho một thành viên Ban chuyên môn: quy mô giải tối đa được điều hành và quyền chỉnh Elo.
- **Actor:** Chủ nhiệm (`roles.scope.update`). **Tiền điều kiện:** Đích giữ vai trò `pro_committee`.
- **Kích hoạt:** `admin/member-access?tab=pro&m=tk`.

**Luồng chính**
1. App hiển thị thanh trượt 4 nấc: Nội bộ (8 cặp, 16 VĐV) · Mini Cup (16 cặp) · Mở rộng (32 cặp) · Giải lớn (64 cặp). Kèm 2 công tắc: "Chỉnh Elo sau trận" (cần biên bản xác nhận của cả 2 đội, K = 32) và "Bốc thăm & xếp lịch giải". Riêng "Ghép cặp buổi giao lưu" luôn bật với Ban chuyên môn.
2. Chủ nhiệm đặt Tuấn Kiệt ở mức Mini Cup (16 cặp) và bật "Bốc thăm". Sau đó bấm Lưu → step-up L2.
3. Server ghi `scope = {max_bracket_pairs: 16, can_adjust_elo: false}` và audit `scope.change`. Bản ghi mẫu là **#AUD-88171** (17/11 16:30): "Minh Hoàng cấp quyền bốc thăm giải cho Tuấn Kiệt · Mini Cup (16 cặp)".

**Ngoại lệ:** E1 `max_bracket_pairs ∉ {8, 16, 32, 64}` → `VALIDATION_ERROR`. E2 đích đang nợ → `MEMBER_HAS_DEBT`. E3 hạ quy mô khi đang điều hành một giải lớn hơn mức mới → cho phép, nhưng giải đang chạy giữ nguyên người điều hành đến khi kết thúc (P2).
- **Quy tắc:** BR-04-11, BR-04-14. **Màn hình:** `admin/member-access?tab=pro`. **API:** `PUT …/access`.

### UC-04-04 · Ghi đè quyền riêng lẻ (P1)
- **Mô tả:** Cho thêm (`allowed=true`) hoặc thu bớt (`allowed=false`) **một** permission của một thành viên mà không cần đổi vai trò. Ví dụ: cho Hải Nam (Thành viên) quyền `members.approve`; tắt `session.register` của Lê Quốc Anh.
- **Actor:** Chủ nhiệm (`roles.override`).
- **Tiền điều kiện:** Permission đó có cột Ghi đè khác `×` ở §2.2.
- **Kích hoạt:** `admin/member-access` → mục "Quyền riêng lẻ" (cả 3 tab), hoặc khối "Hạn chế khi đang nợ" ở tab Tài chính.

**Luồng chính**
1. App liệt kê các permission ghi đè được, kèm trạng thái: theo vai trò · đã thêm · đã thu bớt.
2. Chủ nhiệm bật hoặc tắt một hay nhiều quyền, rồi nhập lý do (bắt buộc, 5–200 ký tự).
3. Lưu → step-up L1 → `PUT …/access` với `overrides: [{permission, allowed}]`.
4. Server upsert `member_permission_overrides` (`granted_by`). Mỗi dòng ghi 1 bản audit `override.grant` hoặc `override.revoke`.

**Ngoại lệ:** E1 key không ghi đè được (×), hoặc chiều ghi đè không được phép → `OVERRIDE_NOT_ALLOWED` (422). E2 thêm quyền quản trị cho người đang nợ → `MEMBER_HAS_DEBT`. E3 ghi đè lên Chủ nhiệm → `OVERRIDE_NOT_ALLOWED`. E4 ghi đè trùng với quyền vai trò sẵn có (ví dụ thêm `members.approve` cho Thủ quỹ) → server bỏ qua, trả cảnh báo `details.noop`.
- **Hậu điều kiện:** Quyền hiệu lực tính theo §5.1. Ghi đè vẫn còn khi vai trò đổi, nhưng sheet hiển thị lại để Chủ nhiệm rà.
- **Quy tắc:** BR-04-12, BR-04-13, BR-04-07. **Màn hình:** `admin/member-access`. **API:** `PUT …/access`.

### UC-04-05 · Xác thực lại trước hành động nhạy cảm (P0)
- **Mô tả:** Trước khi thực hiện một hành động có cột Step-up ở §2.2, người dùng phải chứng minh lại danh tính. Mức **L1** là sinh trắc học **hoặc** OTP. Mức **L2** là sinh trắc học **và** OTP.
- **Actor:** Người có quyền (Chủ nhiệm, Thủ quỹ, Ban chuyên môn có `elo.adjust`).
- **Tiền điều kiện:** Phiên đăng nhập hợp lệ. Thiết bị nằm trong `devices`.
- **Kích hoạt:** Bấm nút hành động (Lưu thay đổi, Duyệt chi, Miễn nợ…), **hoặc** API trả `STEP_UP_REQUIRED`.

**Luồng chính** (sheet "Xác thực lại để lưu", 3 bước: FaceID · Mã OTP · Ghi nhật ký)
1. App tính `payload_hash = sha256(canonical_json(body))` của request sắp gửi, rồi gọi `POST /auth/step-up` với `{purpose: "roles.scope.update", club_id, payload_hash}`.
2. Server tạo `step_up_challenges` (`status='pending'`, `expires_at = now() + 5 phút`, `method`) và gửi OTP 6 số qua Zalo (dự phòng SMS) nếu mức là L2, hoặc nếu thiết bị không có sinh trắc học.
3. App gọi sinh trắc học hệ điều hành (FaceID hoặc vân tay). Khoá thiết bị ký `challenge_id`. Sheet hiện "iPhone 15 · thiết bị tin cậy".
4. Người dùng nhập OTP (đồng hồ "Mã hết hạn sau 04:59", nút Gửi lại sau 60 giây).
5. App gọi `POST /auth/step-up/{id}/verify`. Server kiểm tra rồi đặt `status='passed'`, trả `step_up_token`: dùng 1 lần, TTL 5 phút, gắn với `purpose`, `club_id`, `payload_hash`.
6. App gửi request nghiệp vụ kèm header `X-Step-Up-Token`. Server tiêu thụ token và ghi `audit_logs.auth_method = 'biometric+otp'` (hoặc `'otp'`).

**Luồng thay thế / ngoại lệ**
| Mã | Tình huống | Xử lý | Lỗi API |
|---|---|---|---|
| A1 | Thiết bị không có sinh trắc học | L1 dùng OTP. L2 dùng OTP; audit ghi `auth_method='otp'` và đánh dấu "không sinh trắc" | — |
| A2 | Duyệt nhiều phiếu chi một lượt | `payload_hash` tính trên danh sách id, 1 token dùng cho cả lô | — |
| E1 | Sinh trắc thất bại 3 lần | Chuyển sang OTP, nhưng L2 vẫn cần sinh trắc học (thử lại sau) | — |
| E2 | OTP sai | Tăng số lần thử. Sai 5 lần → khoá step-up 15 phút, ghi audit `auth.step_up.locked` | `STEP_UP_INVALID` (401), `STEP_UP_LOCKED` (429) |
| E3 | Hết 5 phút | `status='expired'`, phải tạo challenge mới | `STEP_UP_EXPIRED` (401) |
| E4 | Body request khác `payload_hash` | Từ chối, ghi audit `auth.step_up.mismatch` | `STEP_UP_MISMATCH` (401) |
| E5 | Dùng lại token đã tiêu thụ | Từ chối | `STEP_UP_INVALID` (401) |
| E6 | Người dùng bấm "Để sau" | Đóng sheet, giữ thay đổi chưa lưu ở client | — |

- **Hậu điều kiện:** Challenge ở trạng thái `passed` (đã tiêu thụ), `failed` hoặc `expired`. Mỗi lần thất bại đều có audit.
- **Quy tắc:** BR-04-15, BR-04-16, BR-04-17. **Màn hình:** sheet step-up dùng chung (`admin/member-access` → nút Lưu; `wallet/approvals`; `wallet/debt-grace`). **API:** `POST /auth/step-up`, `POST /auth/step-up/{id}/verify`.

### UC-04-06 · Xem nhật ký bảo mật / kiểm toán (P1)
- **Mô tả:** Dòng thời gian các sự kiện quản trị của CLB, nhóm theo ngày, có lọc và tìm kiếm.
- **Actor:** Chủ nhiệm, Thủ quỹ (`audit.view`).
- **Tiền điều kiện:** Có quyền. Gói Miễn phí chỉ xem được 30 ngày gần nhất (BR-04-22).
- **Kích hoạt:** `club/club` → "Nhật ký bảo mật" (mới nhất: #AUD-88219 · 10:24 hôm nay), hoặc `club/members` → link ở chú thích.

**Luồng chính**
1. `GET /clubs/{id}/audit-logs/summary?days=30` trả các chỉ số hero: **48 sự kiện / 30 ngày** · **100% khối khớp hash** · **1 đăng nhập lạ** · hash mới nhất `9f2c…a71e`.
2. `GET /clubs/{id}/audit-logs?category=&cursor=` trả mỗi trang 20 bản ghi, mới nhất trước. App nhóm theo ngày: "Hôm nay · 19/11 · 3 sự kiện", "Hôm qua · 18/11"…
3. Có các chip lọc theo nhóm (§4.4): Tất cả · Đổi quyền · Duyệt chi · Đăng nhập lạ · Thành viên. Ô tìm kiếm tìm theo người thực hiện, người bị tác động, hoặc mã.
4. Mỗi thẻ hiển thị: tên action, mã, giờ, câu tóm tắt, phần diff trước → sau (nếu có), phương thức xác thực, thiết bị · IP đã che (`113.161.xx.xx`).
5. Chạm vào một thẻ → UC-04-07.

**Ngoại lệ:** E1 không có quyền → `PERMISSION_DENIED`; ẩn mục khỏi `club/club`. E2 gói Miễn phí lọc xa hơn 30 ngày → `PLAN_FEATURE_REQUIRED` (402), mở paywall. E3 bộ lọc không có kết quả → "Không có sự kiện nào thuộc loại này".
- **Quy tắc:** BR-04-19, BR-04-21, BR-04-22. **Màn hình:** `admin/security-log.html`. **API:** `GET …/audit-logs`, `GET …/audit-logs/summary`.

### UC-04-07 · Xem chi tiết bản ghi và xác minh toàn vẹn chuỗi hash (P1)
- **Mô tả:** Xem đầy đủ một bản ghi (ai làm, với ai, trước và sau, xác thực bằng gì, thiết bị nào), rồi yêu cầu server xác minh chuỗi.
- **Actor:** Chủ nhiệm (xem và xác minh). Thủ quỹ được xem, không được xác minh.
- **Kích hoạt:** Chạm thẻ ở `admin/security-log` → `admin/audit-detail?aid=…`.

**Luồng chính**
1. `GET /clubs/{id}/audit-logs/{aid}` trả bản ghi #AUD-88219: "Nâng hạn mức duyệt chi của Lan Ngọc", 10:24:18 · Thứ Năm 19/11/2026 (GMT+7). Minh Hoàng (Chủ nhiệm) → Lan Ngọc (Thủ quỹ). Trước 1.000.000 ₫ → sau 2.000.000 ₫ (+1.000.000 ₫). Xác thực FaceID + OTP qua Zalo. Thiết bị iPhone 15 · SmashClub iOS. IP `113.161.xx.xx` (đã che).
2. Khối "Chuỗi hash" hiển thị bản trước, bản này và bản sau: #88217 `c71a…03bd` → #88218 `4be0…19c2` → **#88219 `9f2c…a71e`** → #88220 (đang chờ). Thuật toán SHA-256. Có nút sao chép hash.
3. Chủ nhiệm bấm **Xác minh toàn vẹn** → `POST /clubs/{id}/audit-logs/verify` với `{to_seq: 88219}`.
4. Server lấy checkpoint gần nhất có chữ ký hợp lệ, tính lại hash từ checkpoint đó tới `to_seq`, rồi trả `{valid: true, checked: n, checkpoint_date}`. App đổi các mắt xích sang trạng thái ✓.

**Ngoại lệ:** E1 chuỗi bị đứt → trả `{valid: false, broken_at_seq}`. App hiện cảnh báo đỏ "Chuỗi bị đứt tại #…". Hệ thống gửi cảnh báo `critical` cho Chủ nhiệm và đội vận hành; đây không phải lỗi HTTP. E2 Thủ quỹ bấm xác minh → nút bị ẩn; gọi API thì trả `PERMISSION_DENIED`. E3 bản ghi thuộc CLB khác → `NOT_FOUND` (404).
- **Quy tắc:** BR-04-18, BR-04-19, BR-04-21. **Màn hình:** `admin/audit-detail.html`. **API:** `GET …/audit-logs/{aid}`, `POST …/audit-logs/verify`.

### UC-04-08 · Xuất báo cáo kiểm toán (P2, Pro)
- **Mô tả:** Xuất các bản ghi trong một khoảng ngày ra PDF (có kèm hash checkpoint và chữ ký server) hoặc Excel.
- **Actor:** Chủ nhiệm (`audit.export`). **Tiền điều kiện:** CLB có entitlement Pro.
- **Luồng chính:** 1. Bấm "Xuất báo cáo kiểm toán (PDF)" → chọn khoảng ngày (tối đa 12 tháng), nhóm, định dạng. 2. Step-up L1. 3. `POST /clubs/{id}/audit-exports` → job ARQ. 4. Xong job: gửi thông báo kèm link tải có hạn 24 giờ. 5. Ghi audit `audit.export`.
- **Ngoại lệ:** `PLAN_FEATURE_REQUIRED` (402) · `EXPORT_RANGE_TOO_LARGE` (422) · job thất bại → thông báo "Xuất báo cáo thất bại", cho thử lại.
- **Quy tắc:** BR-04-21, BR-04-23. **Màn hình:** `admin/security-log` (thanh dưới). **API:** `POST /clubs/{id}/audit-exports`, `GET /audit-exports/{job_id}`.

---

## 4. Quy tắc nghiệp vụ

### 4.1 Bảng quy tắc
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-04-01 | Mỗi CLB có **đúng 1** Chủ nhiệm đang hiệu lực (`role='chairman' AND revoked_at IS NULL`, I-01). Chỉ đổi được qua UC-03-12, trong 1 transaction | Bất biến về trách nhiệm pháp lý và tài chính |
| BR-04-02 | Mỗi `club_member` có **đúng 1** dòng `club_member_roles` đang hiệu lực. Khi vào CLB, dòng mặc định là `member` | Prototype "1 vai trò / người"; giúp ma trận dễ đoán |
| BR-04-03 | **Người đang nợ không được giữ vai trò quản trị.** "Đang nợ" là có `charges` với `status IN ('open','partially_paid')` và `due_date < hôm nay`, **hoặc** `standing='restricted'`. Gán `treasurer` hoặc `pro_committee` khi đang nợ sẽ trả `MEMBER_HAS_DEBT` | Bất biến CANON. Tránh xung đột lợi ích |
| BR-04-04 | Không ai tự thay đổi vai trò, scope hay ghi đè **của chính mình** (`actor ≠ target`) | Chống tự nâng quyền |
| BR-04-05 | Chỉ Chủ nhiệm có `roles.assign`, `roles.scope.update`, `roles.override`. Các key này không ghi đè được | Tập trung quyền phân quyền |
| BR-04-06 | Thu hồi vai trò là đặt `revoked_at`, không xoá dòng. Lịch sử vai trò giữ vĩnh viễn | Truy vết |
| BR-04-07 | Khi `standing` chuyển sang `restricted`: (a) nếu đang giữ `treasurer` hoặc `pro_committee` thì hệ thống tự thu hồi về `member` (audit `role.auto_revoke`, `actor_id=NULL`) và báo cho Chủ nhiệm; (b) nếu là Chủ nhiệm thì khoá các quyền `fund.expense.approve`, `fund.expense.pay`, `roles.*` cho tới khi tất toán, và hiện banner "Tất toán hoặc chuyển giao" | Giữ bất biến BR-04-03 trong khi I-01 không cho phép bỏ trống Chủ nhiệm |
| BR-04-08 | Duyệt chi (chi tiết ở F08 UC-08-06), với T = `club_finance_policies.dual_approval_threshold` = 2.000.000 ₫: **(1)** số tiền < T và ≤ `approval_limit` → 1 Thủ quỹ duyệt là đủ; **(2)** số tiền < T và > `approval_limit` → chuyển Chủ nhiệm duyệt; **(3)** số tiền ≥ T → cần 2 người: bước 1 Thủ quỹ (không xét hạn mức), bước 2 Chủ nhiệm. Chủ nhiệm không có hạn mức riêng. Người tạo phiếu không được duyệt (I-08) | CANON: dưới 2.000.000 ₫ cần 1 người, từ 2.000.000 ₫ cần 2 người |
| BR-04-09 | Scope mặc định khi gán vai trò: `treasurer` → `{approval_limit: 1000000, is_backup: false}`; `pro_committee` → `{max_bracket_pairs: 8, can_adjust_elo: false}` | Mặc định an toàn (quyền tối thiểu) |
| BR-04-10 | `0 ≤ approval_limit ≤ dual_approval_threshold`, là bội số 1.000 ₫. Vượt thì trả `LIMIT_ABOVE_THRESHOLD` | Hạn mức lớn hơn T không có tác dụng (khoản ≥ T luôn cần 2 người) |
| BR-04-11 | `max_bracket_pairs ∈ {8, 16, 32, 64}`. `elo.adjust` của Ban chuyên môn chỉ hiệu lực khi `can_adjust_elo = true`, và luôn cần biên bản (`rating_events.note`) | Phạm vi theo quy mô giải |
| BR-04-12 | Thứ tự tính quyền hiệu lực (§5.1): vai trò → hạn chế do nợ → ghi đè `allowed=false` → ghi đè `allowed=true` → scope. Nếu cùng một key có cả hai ghi đè thì **thu bớt thắng** | Dễ đoán, an toàn |
| BR-04-13 | Ghi đè **không** áp lên Chủ nhiệm. Ghi đè `allowed=true` cho quyền quản trị (ngoài tập quyền mặc định của `member`) thì không được cấp cho người đang nợ | Giữ bất biến |
| BR-04-14 | Mọi thay đổi vai trò, scope, ghi đè dùng khoá lạc quan (`If-Match: version`), và ghi audit có `before` / `after` đầy đủ | Chống ghi đè lẫn nhau, phục vụ kiểm toán |
| BR-04-15 | Step-up token dùng **1 lần**, TTL **5 phút**, gắn với `user_id + purpose + club_id + payload_hash`. OTP 6 số, hiệu lực 5 phút, gửi lại sau 60 giây | NFR-05; chống phát lại |
| BR-04-16 | Mức L2 (sinh trắc học + OTP): `roles.assign` (gán quản trị), `roles.scope.update`, `club.transfer`, `club.delete`, `fund.charge.waive`, `fund.grace.grant`, `fund.policy.update`, `fund.account.update`. Mức L1: các key Step-up còn lại ở §2.2 | Tương xứng với mức rủi ro |
| BR-04-17 | Sai OTP 5 lần trong 1 challenge, hoặc 10 lần trong 1 giờ → khoá step-up 15 phút, ghi `auth.step_up.locked`, báo cho Chủ nhiệm nếu người bị khoá là Thủ quỹ | Chống dò mã |
| BR-04-18 | `audit_logs` chỉ ghi thêm (REVOKE UPDATE, DELETE; trigger chặn). `hash = sha256(prev_hash ‖ canonical_json(row))`, `seq` tăng liên tục theo `club_id`. Bản đầu tiên có `prev_hash` = 32 byte 0 | I-12 |
| BR-04-19 | Bản ghi audit được ghi **trong cùng transaction** với thay đổi nghiệp vụ, tuần tự hoá bằng `pg_advisory_xact_lock(club_id)`. Nếu ghi audit lỗi thì rollback cả thao tác | Không có thay đổi nào mà không có dấu vết |
| BR-04-20 | Thao tác bị từ chối do thiếu quyền ở **key nhạy cảm** (có Step-up), và step-up thất bại, cũng phải ghi audit (action có hậu tố `.denied`, `.failed`, `.locked`), trong một transaction riêng | Phát hiện lạm dụng |
| BR-04-21 | Không lưu GPS. IP lưu đầy đủ trong `audit_logs.ip` nhưng luôn **che** khi hiển thị hoặc xuất (`113.161.xx.xx`). `device` chỉ gồm model, hệ điều hành, phiên bản app | NĐ 13/2023, NFR-06 |
| BR-04-22 | Audit luôn được **ghi** cho mọi gói. Gói Miễn phí **xem** được 30 ngày gần nhất. Gói Pro xem toàn bộ, xác minh toàn bộ chuỗi, xuất báo cáo | CANON: "nhật ký kiểm toán" là tính năng Pro |
| BR-04-23 | Checkpoint chạy lúc 00:05 hằng ngày (Asia/Ho_Chi_Minh): với mỗi CLB có bản ghi mới, tính Merkle root của các `hash` trong khoảng `seq` của ngày đó, rồi ký bằng khoá server (Ed25519, lưu trong KMS) | I-12 "checkpoint ký theo ngày"; xác minh nhanh, không cần blockchain |
| BR-04-24 | Mã hiển thị: `#AUD-<seq>`. Nếu bản ghi tham chiếu một thực thể có mã riêng (`expense_requests.code`, ví dụ #EXP-1043) thì thẻ hiển thị mã thực thể đó, còn chi tiết vẫn có `#AUD-<seq>` | Một hệ mã thống nhất |

### 4.2 Hạn chế do nợ (thành viên `standing='restricted'`)
Điều kiện (ERD §12): nợ quá `restrict_after_months_overdue` (2) tháng **hoặc** nợ > `restrict_debt_over` (300.000 ₫), **và** không có `grace_periods` đang hiệu lực.

| Quyền | Mặc định khi bị hạn chế | Chủ nhiệm hoặc Thủ quỹ chỉnh được? (công tắc tab Tài chính) |
|---|---|---|
| `session.register` | **Tắt** | Có (ghi đè `allowed=true`) |
| `match.ranked.play` | Bật | Có (ghi đè `allowed=false`) |
| `feed.post`, `feed.comment` | Bật | Có |
| `booking.peak_hold` | **Tắt** khi nợ > 300.000 ₫ | Không |
| Mọi quyền quản trị | Tắt, vai trò bị thu hồi (BR-04-07) | Không |
| `fund.topup`, `fund.view` | Bật | Không, luôn bật |

Ví dụ Lê Quốc Anh: bị hệ thống hạn chế lúc 13/11 00:05 (audit **#AUD-88102**: "Nợ 350.000 ₫ vượt ngưỡng 300.000 ₫ · tự gỡ khi tất toán"). Khi nợ về 0, hoặc khi Chủ nhiệm cấp gia hạn 7 ngày (F08 UC-08-10), hệ thống đặt `standing='good'`, ghi `member.standing.restore`, và các ghi đè gắn với lần hạn chế đó hết hiệu lực.

### 4.3 Mức xác thực lại
| Mức | Yếu tố | `audit_logs.auth_method` | Dùng cho |
|---|---|---|---|
| L1 | Sinh trắc học **hoặc** OTP | `biometric+otp` hoặc `otp` | Duyệt chi, ghi đã chi, xác nhận khoản nhận, hoàn tiền, mời ra khỏi CLB, chỉnh Elo, ghi đè quyền, hạ vai trò, xuất báo cáo, tất toán buổi |
| L2 | Sinh trắc học **và** OTP (Zalo, dự phòng SMS) | `biometric+otp` | Gán vai trò quản trị, đổi scope, chuyển giao, miễn nợ, bảo lãnh, đổi quy chế quỹ, đổi tài khoản nhận |

### 4.4 Danh sách action bắt buộc audit
Mọi action dưới đây **phải** có bản ghi `audit_logs`. Cột "Nhóm lọc" khớp với các chip ở `admin/security-log`.

| Nhóm lọc | Action | Nguồn (UC) | `target_type` |
|---|---|---|---|
| Đổi quyền | `role.grant`, `role.revoke`, `role.auto_revoke` | UC-04-01, BR-04-07 | `club_member` |
| Đổi quyền | `limit.change`, `scope.change` | UC-04-02, UC-04-03 | `club_member` |
| Đổi quyền | `override.grant`, `override.revoke` | UC-04-04 | `club_member` |
| Đổi quyền | `club.transfer.request`, `club.transfer.accept`, `club.transfer.decline`, `club.transfer.cancel`, `club.transfer.expire` | UC-03-12 | `club` |
| Đổi quyền | `role.grant.denied`, `auth.step_up.failed`, `auth.step_up.locked`, `auth.step_up.mismatch` | BR-04-20 | `user` |
| Thành viên | `member.join`, `member.request.approve`, `member.request.reject`, `member.invitation.send`, `member.invitation.accept` | UC-03-04, 05, 06 | `club_member` / `club_join_request` |
| Thành viên | `member.leave`, `member.remove`, `member.ban` | UC-03-09 | `club_member` |
| Thành viên | `member.standing.restrict`, `member.standing.restore` | §4.2 | `club_member` |
| Thành viên | `club.update` (thông tin, lịch, `join_mode`, `listed`, khoảng Elo), `club.create` | UC-03-02, UC-03-11 | `club` |
| Thành viên | `invite.create`, `invite.regenerate`, `invite.revoke`, `invite.settings.change` | F10 UC-10-01 đến 03 | `invite` |
| Duyệt chi | `expense.create`, `expense.approve`, `expense.reject`, `expense.cancel`, `expense.pay` | F08 UC-08-05 đến 07 | `expense_request` |
| Duyệt chi | `payment.manual_confirm`, `topup.reconcile`, `refund.create`, `charge.waive`, `grace.grant`, `grace.expire`, `journal.reverse` | F08 | `charge` / `journal_entry` |
| Duyệt chi | `fund.policy.change`, `fund.account.change`, `session.settle` | F08, F05 UC-05-10 | `fund` / `session` |
| Chuyên môn | `elo.adjust`, `match.void`, `session.roster.add`, `session.roster.remove`, `session.cancel` | F06 UC-06-05, 07 · F05 | `match` / `session` |
| Thành viên | `post.hide`, `post.pin` | F09 UC-09-05, 06 | `post` |
| Đăng nhập lạ | `auth.new_device` (chỉ với người đang giữ vai trò quản trị; ghi vào mỗi CLB mà người đó quản trị) | F01 | `user` |
| Đổi quyền | `audit.export`, `members.export`, `billing.subscribe`, `billing.cancel` | UC-04-08, F12 | `club` |

Không cần audit: xem nội dung, đăng ký hay huỷ slot của chính mình, thả cảm xúc, đọc thông báo (các thao tác này có log ứng dụng, không vào chuỗi hash).

---

## 5. Trạng thái & luồng

### 5.1 Tính quyền hiệu lực
```mermaid
flowchart TD
  A[Request có club_id và permission key] --> B{club_members.status = active?}
  B -- Không --> Z[Từ chối PERMISSION_DENIED]
  B -- Có --> C[Lấy quyền theo vai trò đang hiệu lực, cộng quyền của member]
  C --> D{standing = restricted?}
  D -- Có --> E[Bỏ quyền quản trị và các quyền mặc định tắt khi nợ]
  D -- Không --> F[Áp ghi đè allowed = false]
  E --> F
  F --> G[Áp ghi đè allowed = true nếu key cho phép và không vi phạm BR-04-13]
  G --> H{Có key?}
  H -- Không --> Z
  H -- Có --> I{Có điều kiện scope?}
  I -- Có --> J{Thoả hạn mức hoặc quy mô?}
  J -- Không --> Y[Từ chối SCOPE_EXCEEDED]
  J -- Có --> K{Cần step-up?}
  I -- Không --> K
  K -- Có, thiếu token --> X[401 STEP_UP_REQUIRED]
  K -- Không hoặc token hợp lệ --> OK[Thực hiện và ghi audit trong cùng transaction]
```

### 5.2 Vòng đời step-up challenge (`step_up_challenges.status`)
```mermaid
stateDiagram-v2
  [*] --> pending: POST /auth/step-up
  pending --> passed: Sinh trắc và OTP đúng
  pending --> failed: Sai 5 lần
  pending --> expired: Quá 5 phút
  passed --> [*]: Token được tiêu thụ hoặc hết TTL
  failed --> [*]
  expired --> [*]
```

### 5.3 Vòng đời một vai trò (`club_member_roles`)
```mermaid
stateDiagram-v2
  [*] --> active: role.grant
  active --> active: scope.change hoặc limit.change
  active --> revoked: role.revoke do Chủ nhiệm
  active --> revoked: role.auto_revoke khi bị hạn chế do nợ
  active --> revoked: member.leave hoặc member.remove
  active --> revoked: club.transfer.accept
  revoked --> [*]
```

### 5.4 Lưu thay đổi quyền có step-up và audit
```mermaid
sequenceDiagram
  actor CN as Chủ nhiệm Minh Hoàng
  participant App
  participant API
  participant DB as PostgreSQL
  CN->>App: Kéo hạn mức Lan Ngọc lên 2.000.000 và bấm Lưu
  App->>API: POST /auth/step-up purpose roles.scope.update
  API-->>App: challenge_id, OTP gửi qua Zalo
  CN->>App: FaceID và nhập OTP
  App->>API: POST /auth/step-up/id/verify
  API-->>App: step_up_token TTL 5 phút
  App->>API: PUT /clubs/id/members/mid/access với If-Match và X-Step-Up-Token
  API->>DB: BEGIN và advisory lock theo club_id
  API->>DB: UPDATE scope của club_member_roles
  API->>DB: INSERT audit_logs seq 88219, prev_hash 4be0..19c2
  API->>DB: COMMIT
  API-->>App: 200 kèm audit seq 88219
  API-->>CN: Thông báo đã đổi quyền
```

### 5.5 Chuỗi hash và checkpoint
```mermaid
flowchart LR
  G[Genesis prev_hash bằng 0] --> R1[seq 88217 hash c71a..03bd]
  R1 --> R2[seq 88218 hash 4be0..19c2]
  R2 --> R3[seq 88219 hash 9f2c..a71e]
  R3 --> R4[seq 88220 đang chờ]
  R1 -.-> CP[Checkpoint 18/11 Merkle root ký Ed25519]
  R2 -.-> CP
```

---

## 6. Dữ liệu

### 6.1 Bảng dùng tới
| Bảng | Vai trò trong F04 | Field quan trọng |
|---|---|---|
| `club_members` | Chủ thể nhận quyền | `status`, `standing`, `club_id`, `user_id` |
| `club_member_roles` | Vai trò cùng scope | `role`, `scope` (`approval_limit`, `is_backup`, `max_bracket_pairs`, `can_adjust_elo`), `granted_by`, `granted_at`, `revoked_at` |
| `member_permission_overrides` | Ghi đè | `permission`, `allowed`, `granted_by` |
| `club_finance_policies` | Ngưỡng duyệt chi và hạn chế | `dual_approval_threshold` (2.000.000), `creator_cannot_approve`, `restrict_after_months_overdue` (2), `restrict_debt_over` (300.000) |
| `charges`, `grace_periods` | Để suy ra "đang nợ" | `status`, `due_date`, `amount`, `paid_amount`; `grace_periods.status` |
| `step_up_challenges` | Xác thực lại | `purpose`, `method`, `status`, `expires_at` |
| `devices` | Thiết bị tin cậy | `platform`, `app_version`, `last_active_at` |
| `audit_logs` | Nhật ký | `club_id`, `actor_id`, `action`, `target_type`, `target_id`, `before`, `after`, `auth_method`, `device`, `ip`, `prev_hash`, `hash`, `seq` |
| `expense_approvals` | Liên kết step-up với lần duyệt | `step_up_id` |
| `subscriptions` / `clubs.plan` | Quyết định tính năng Pro | `status`, `plan` |

### 6.2 Số liệu dẫn xuất
| Số liệu | Công thức |
|---|---|
| Quyền hiệu lực | §5.1. Cache theo request, xoá khi có `role.*`, `override.*`, `member.standing.*` |
| "Đang nợ" | `EXISTS charges WHERE user_id=… AND status IN ('open','partially_paid') AND due_date < current_date` OR `standing='restricted'` |
| Đếm vai trò (thẻ `club/members`) | `COUNT(*) GROUP BY role` trên các dòng `revoked_at IS NULL` của thành viên `active` → 1 / 1 / 2 / 20 |
| Chỉ số hero nhật ký | Số sự kiện 30 ngày = `COUNT(*) WHERE created_at > now() − 30 ngày`. "% khối khớp hash" = số checkpoint hợp lệ / tổng checkpoint trong 30 ngày. "Đăng nhập lạ" = số `auth.new_device` trong 30 ngày |
| Hash rút gọn | 4 ký tự hex đầu, "…", 4 ký tự hex cuối |
| `canonical_json(row)` | JSON theo RFC 8785 (JCS) của các cột trừ `hash`: `id, club_id, seq, actor_id, action, target_type, target_id, before, after, auth_method, device, ip, created_at` |

### 6.3 Đề xuất bổ sung ERD
| # | Đề xuất | Lý do |
|---|---|---|
| ERD-04-01 | Thêm cột `club_id` (denormalized) vào `club_member_roles` cùng partial unique `(club_id) WHERE role='chairman' AND revoked_at IS NULL` | I-01 có nhắc nhưng sơ đồ §4 chưa có cột này |
| ERD-04-02 | Partial unique `club_member_roles (club_member_id) WHERE revoked_at IS NULL` | BR-04-02 (1 vai trò / người) |
| ERD-04-03 | `club_member_roles`: thêm `revoked_by uuid FK` | Biết ai thu hồi (hoặc NULL nếu là hệ thống) |
| ERD-04-04 | `scope` của `pro_committee`: thêm khoá `can_draw` (bốc thăm và xếp lịch giải) | Prototype có công tắc "Bốc thăm & xếp lịch giải" và audit #AUD-88171 |
| ERD-04-05 | `member_permission_overrides`: thêm `reason text`, `expires_at timestamptz`, `revoked_at timestamptz`, cùng unique `(club_member_id, permission) WHERE revoked_at IS NULL` | Lý do là bắt buộc (UC-04-04); ghi đè do nợ phải tự hết hạn khi tất toán |
| ERD-04-06 | Bảng mới `audit_checkpoints(id, club_id, from_seq, to_seq, merkle_root bytea, signature bytea, key_id text, created_at)` | I-12 nhắc "checkpoint ký theo ngày" nhưng chưa có bảng |
| ERD-04-07 | `audit_logs`: thêm `step_up_id uuid FK → step_up_challenges` | Liên kết bằng chứng xác thực với bản ghi |
| ERD-04-08 | `step_up_challenges`: thêm `club_id`, `payload_hash bytea`, `attempts int`, `consumed_at timestamptz` | BR-04-15, BR-04-17 |
| ERD-04-09 | `devices`: thêm `public_key text` (khoá Secure Enclave hoặc Keystore) và `trusted_at` | Server xác minh được bước sinh trắc học (thiết bị ký challenge) |
| ERD-04-10 | Enum `audit_logs.auth_method`: bỏ `password` (app không có mật khẩu), thêm `system` cho job nền | Khớp với F01 |

---

## 7. API
| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/api/v1/permissions` | Đăng nhập | Danh mục key, nhóm, mức step-up, cờ ghi đè được | — |
| GET | `/api/v1/clubs/{club_id}/permissions/me` | Thành viên | Quyền hiệu lực và scope của tôi (để ẩn hoặc hiện nút) | `NOT_A_MEMBER` |
| GET | `/api/v1/clubs/{club_id}/members/{member_id}/access` | `roles.assign` | Vai trò, scope, ghi đè, `lock_reason`, `version`, phần nợ | `PERMISSION_DENIED` |
| PUT | `/api/v1/clubs/{club_id}/members/{member_id}/access` | `roles.assign` / `roles.scope.update` / `roles.override` | Body `{role, scope, overrides[], reason}`. Header `If-Match`, `X-Step-Up-Token` | `MEMBER_HAS_DEBT`, `ROLE_REQUIRES_TRANSFER`, `SELF_PRIVILEGE_CHANGE`, `LIMIT_ABOVE_THRESHOLD`, `OVERRIDE_NOT_ALLOWED`, `VERSION_CONFLICT`, `STEP_UP_REQUIRED` |
| POST | `/api/v1/auth/step-up` | Đăng nhập | Body `{purpose, club_id, payload_hash}` → `{challenge_id, level, otp_channel, expires_at}` | `STEP_UP_LOCKED`, `RATE_LIMITED` |
| POST | `/api/v1/auth/step-up/{challenge_id}/verify` | Chủ challenge | Body `{otp?, device_signature?}` → `{step_up_token, expires_at}` | `STEP_UP_INVALID`, `STEP_UP_EXPIRED`, `STEP_UP_LOCKED` |
| GET | `/api/v1/clubs/{club_id}/audit-logs` | `audit.view` | Lọc `category, actor_id, target_id, from, to, q, cursor`. Mỗi trang 20 | `PLAN_FEATURE_REQUIRED` |
| GET | `/api/v1/clubs/{club_id}/audit-logs/summary?days=30` | `audit.view` | Chỉ số hero | — |
| GET | `/api/v1/clubs/{club_id}/audit-logs/{audit_id}` | `audit.view` | Chi tiết, kèm 1 bản liền trước và 1 bản liền sau trong chuỗi | `NOT_FOUND` |
| POST | `/api/v1/clubs/{club_id}/audit-logs/verify` | `audit.verify` | Body `{to_seq?}` → `{valid, checked, broken_at_seq?, checkpoint_date}` | `PLAN_FEATURE_REQUIRED` (khi vượt 30 ngày ở gói Miễn phí) |
| POST | `/api/v1/clubs/{club_id}/audit-exports` | `audit.export` + step-up L1 | Body `{format: pdf/xlsx, from, to, category?}` → `{job_id}` (P2) | `PLAN_FEATURE_REQUIRED`, `EXPORT_RANGE_TOO_LARGE` |
| GET | `/api/v1/audit-exports/{job_id}` | Người tạo job | Trạng thái và link tải (24 giờ) | `NOT_FOUND` |

Mọi lỗi theo dạng `{code, message, details}`. `STEP_UP_REQUIRED` có `details = {purpose, level: "L1"/"L2"}` để app tự mở sheet.

---

## 8. Thông báo & sự kiện
| Sự kiện | Người nhận | Kênh | `notifications.type` |
|---|---|---|---|
| Được gán hoặc thu hồi vai trò | Thành viên đích | Push + trung tâm thông báo | `role_changed` |
| Đổi hạn mức hoặc thẩm quyền | Thành viên đích | Push | `role_scope_changed` |
| Tự thu hồi vai trò do nợ (BR-04-07) | Thành viên đích, Chủ nhiệm | Push | `role_auto_revoked` |
| Bị hạn chế hoặc được gỡ hạn chế | Thành viên đích; Thủ quỹ (thông tin) | Push | `standing_changed` |
| Step-up bị khoá | Chính chủ; Chủ nhiệm nếu chính chủ là Thủ quỹ | Push | `security_alert` |
| Đăng nhập lạ của người có vai trò quản trị | Chính chủ, Chủ nhiệm | Push | `security_new_device` |
| Chuỗi hash bị đứt | Chủ nhiệm, đội vận hành (pager) | Push + email nội bộ | `audit_chain_broken` |
| Xuất báo cáo xong | Người yêu cầu | Push | `audit_export_ready` |

Sự kiện realtime: `permissions.changed {club_id, member_id}` qua WebSocket. App nhận được thì tải lại `/permissions/me`.

---

## 9. Trường hợp biên & NFR riêng
| # | Trường hợp | Xử lý |
|---|---|---|
| 1 | Hai Chủ nhiệm cùng lúc (chuyển giao đang chạy) | Không xảy ra được. Thu hồi và cấp nằm trong 1 transaction; unique index bảo vệ I-01 |
| 2 | Thủ quỹ duy nhất bị hạ vai trò khi có 2 phiếu chờ duyệt | Phiếu < T có hạn mức không đủ thì chuyển sang Chủ nhiệm. App cảnh báo "CLB không còn Thủ quỹ" |
| 3 | Chủ nhiệm tạo phiếu ≥ 2.000.000 ₫ | Bước 2 không thể là Chủ nhiệm (I-08); xem Q-04-02 |
| 4 | Phiếu đang duyệt dở thì hạn mức đổi | Đánh giá lại ở lần duyệt kế tiếp. Chữ ký đã có giữ nguyên |
| 5 | Mất mạng sau khi verify step-up, trước khi gửi request | Token còn TTL 5 phút. Gửi lại với `Idempotency-Key` cũ |
| 6 | Audit insert xung đột `seq` | Không xảy ra nhờ advisory lock. Nếu có lỗi thì rollback và thử lại tối đa 3 lần |
| 7 | Gỡ hạn chế do nợ thì ghi đè "tắt đăng ký" còn không? | Ghi đè có `reason='debt'` tự hết hạn (ERD-04-05). Ghi đè Chủ nhiệm đặt tay vẫn giữ |
| 8 | Người dùng xoá tài khoản | `actor_id` vẫn giữ (FK tới user đã xoá mềm). Hiển thị "Người dùng đã xoá". Không viết lại audit |

**NFR riêng:**
- Kiểm tra quyền thêm không quá **5 ms** mỗi request (cache quyền theo `club_member_id` trong Redis, TTL 60 giây, xoá khi có thay đổi).
- Ghi audit không làm p95 của thao tác vượt 300 ms (NFR-02).
- Xác minh 10.000 bản ghi dưới 2 giây.
- Audit lưu tối thiểu 5 năm (Q-04-05).
- Khoá ký checkpoint xoay vòng mỗi năm. `key_id` lưu theo từng checkpoint để xác minh được dữ liệu cũ.

---

## 10. Tiêu chí chấp nhận

### UC-04-01 (P0)
1. **Given** Minh Hoàng là Chủ nhiệm và Hải Nam là Thành viên không nợ, **When** Minh Hoàng gán Hải Nam làm Thủ quỹ và qua step-up L2, **Then** Hải Nam có đúng 1 dòng `club_member_roles` đang hiệu lực với `role='treasurer'` và `scope.approval_limit=1000000`, dòng `member` cũ có `revoked_at`, có 1 bản audit `role.grant` với `auth_method='biometric+otp'`.
2. **Given** Lê Quốc Anh đang nợ 350.000 ₫ (`standing='restricted'`), **When** Chủ nhiệm mở tab Vai trò, **Then** ô Thủ quỹ và ô Ban chuyên môn bị khoá với lý do "Đang nợ 350.000 ₫"; gọi `PUT …/access` với `role='treasurer'` trả `409 MEMBER_HAS_DEBT`, không có thay đổi dữ liệu.
3. **Given** thành viên bất kỳ, **When** Chủ nhiệm chọn ô Chủ nhiệm, **Then** không chọn được, chỉ có nút "Bắt đầu chuyển giao"; gọi `PUT …/access` với `role='chairman'` trả `409 ROLE_REQUIRES_TRANSFER`.
4. **Given** Tuấn Kiệt (Ban chuyên môn), **When** Tuấn Kiệt gọi `PUT …/access` cho chính mình hoặc cho người khác, **Then** trả `403` (`SELF_PRIVILEGE_CHANGE` hoặc `PERMISSION_DENIED`), và có 1 bản audit `role.grant.denied`.
5. **Given** hai thiết bị cùng mở sheet của Lan Ngọc ở `version=7`, **When** thiết bị A lưu xong rồi thiết bị B lưu, **Then** B nhận `412 VERSION_CONFLICT`.

### UC-04-05 (P0)
1. **Given** Minh Hoàng bấm Lưu một thay đổi L2, **When** FaceID thành công và OTP đúng trong 5 phút, **Then** server trả `step_up_token`; request `PUT` kèm token thành công; dùng lại token đó lần thứ hai trả `401 STEP_UP_INVALID`.
2. **Given** challenge đang `pending`, **When** nhập sai OTP 5 lần, **Then** challenge chuyển `failed`, step-up bị khoá 15 phút (`429 STEP_UP_LOCKED`), có audit `auth.step_up.locked`.
3. **Given** token cấp cho `payload_hash` có hạn mức 2.000.000, **When** app gửi body với hạn mức 5.000.000, **Then** trả `401 STEP_UP_MISMATCH`, không thay đổi dữ liệu.
4. **Given** quá 5 phút kể từ lúc tạo challenge, **When** verify, **Then** trả `401 STEP_UP_EXPIRED` và challenge có `status='expired'`.

### UC-04-02 → UC-04-07 (P1, kịch bản chính)
1. **Given** Lan Ngọc có hạn mức 1.000.000 ₫, **When** Chủ nhiệm nâng lên 2.000.000 ₫, **Then** bản audit `limit.change` có `before.approval_limit=1000000`, `after.approval_limit=2000000`; #EXP-1042 (1.240.000 ₫) hiện "Lan Ngọc tự duyệt được".
2. **Given** ngưỡng 2.000.000 ₫, **When** đặt hạn mức 3.000.000 ₫, **Then** trả `422 LIMIT_ABOVE_THRESHOLD`.
3. **Given** chuỗi audit của Smashers Q7 nguyên vẹn, **When** Chủ nhiệm xác minh tới #88219, **Then** kết quả `valid=true`; nếu sửa trực tiếp một byte ở bản #88218 trong DB kiểm thử thì kết quả `valid=false, broken_at_seq=88218`.
4. **Given** CLB ở gói Miễn phí, **When** Thủ quỹ lọc nhật ký từ 01/09, **Then** trả `402 PLAN_FEATURE_REQUIRED`.

---

## 11. Câu hỏi mở
| # | Câu hỏi | Đề xuất tạm |
|---|---|---|
| Q-04-01 | Có cho đa vai trò không (ví dụ vừa Thủ quỹ vừa Ban chuyên môn)? ERD cho phép nhiều dòng `club_member_roles`, prototype ghi "1 vai trò / người" | Chốt 1 vai trò (BR-04-02). Cần thêm quyền lẻ thì dùng ghi đè |
| Q-04-02 | Chủ nhiệm tạo phiếu ≥ 2.000.000 ₫ thì ai duyệt bước 2? Màn 05 có chỗ ghi người đồng kiểm là "Thủ quỹ dự phòng" | Bước 1 và bước 2 do 2 Thủ quỹ khác nhau (có `is_backup`). Nếu CLB chỉ có 1 Thủ quỹ thì chặn và yêu cầu bổ nhiệm. Chốt cùng F08 |
| Q-04-03 | Đổi tài khoản nhận tiền: chỉ Chủ nhiệm (step-up L2), hay cần "biểu quyết của CLB" như prototype ghi? | MVP: Chủ nhiệm + L2, có thông báo bắt buộc tới mọi thành viên và thời gian chờ 24 giờ trước khi có hiệu lực. Biểu quyết để P2 |
| Q-04-04 | Prototype có thanh trượt hạn mức tới 5.000.000 ₫ và chip 3.000.000 ₫, mâu thuẫn với BR-04-10 (≤ 2.000.000 ₫) | Sửa prototype: giới hạn thanh trượt ở `dual_approval_threshold` |
| Q-04-05 | Lưu audit bao lâu? Chuỗi hash bất biến xung đột với quyền xoá dữ liệu cá nhân (NĐ 13/2023) | Lưu 5 năm. Khi người dùng xoá tài khoản thì giữ `actor_id`, không viết lại. Cân nhắc chỉ băm IP (HMAC) trong `canonical_json` |
| Q-04-06 | `seq` 88219 cho một CLB 24 người lập từ 03/2024 (khoảng 48 sự kiện / tháng) là phi thực tế | Coi CANON là số minh hoạ; `seq` thật bắt đầu từ 1 theo từng CLB |
| Q-04-07 | Mã #TXN-5521, #MEM-4412, #SEC-9902 ở `security-log` không có bảng nguồn trong ERD | Thống nhất `#AUD-<seq>`, chỉ giữ mã thực thể khi bảng có cột `code` (BR-04-24) |
| Q-04-08 | Thành viên thường có được xem "bản minh bạch rút gọn" của nhật ký không (màn `audit-detail` có nhắc)? | P2: chỉ các sự kiện Duyệt chi, ẩn IP và thiết bị |
| Q-04-09 | CANON xếp "duyệt chi nhiều cấp" vào tính năng Pro, nhưng Smashers Q7 (gói Miễn phí) đang dùng 2 cấp cho #EXP-1043 | Chốt cùng F08 và F12. Đề xuất giữ 2 cấp cho mọi gói (an toàn tiền) |
