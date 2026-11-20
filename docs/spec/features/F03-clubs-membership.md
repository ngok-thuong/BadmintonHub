# F03 · CLB & thành viên

> **Ưu tiên:** P0 (MVP), trừ UC-03-03 (khám phá CLB) và UC-03-12 (chuyển giao Chủ nhiệm) là P1.
> **Liên kết:** [README](../README.md) · [USE-CASES](../USE-CASES.md#f03--clb--thành-viên) · [ERD §4](../ERD.md#4-clb-thành-viên--phân-quyền) · Thiết kế: [my-clubs-and-qr-invite](../../design/features/my-clubs-and-qr-invite.md), [05-member-role-audit](../../design/screens/05-member-role-audit.md) · Liên quan: [F04](F04-roles-audit.md) (permission key, step-up, audit), [F10](F10-invites-qr.md) (mã mời), [F08](F08-club-fund.md) (quỹ, nợ), [F12](F12-billing-pro.md) (giới hạn gói)
>
> Dữ liệu mẫu theo [CANON](../../design/CANON.md). "Hôm nay" là Thứ Năm 19/11/2026. Góc nhìn mặc định là Tuấn Kiệt (Ban chuyên môn, CLB Smashers Q7).

---

## 1. Mục tiêu & phạm vi

### 1.1 Mục tiêu
1. Người chơi thấy được mọi CLB của mình theo 4 nhóm: **Đang quản lý · Đã tham gia · Chờ duyệt · Lời mời**.
2. Lập CLB trong 3 bước, chọn được chế độ gia nhập (**Mở / Duyệt / Chỉ mời**).
3. Vào CLB bằng 3 cách: tìm kiếm, quét QR hoặc nhập mã (F10), và nhận lời mời trực tiếp. Quản trị duyệt được ngay trong app hoặc từ thông báo.
4. Quản lý vòng đời thành viên (vào, rời, bị mời ra, bị cấm) và giữ bất biến **mỗi CLB có đúng 1 Chủ nhiệm**.

### 1.2 Trong / ngoài phạm vi
| Giai đoạn | Trong phạm vi |
|---|---|
| **P0** | UC-03-01, 02, 04, 05, 06, 07, 08, 09, 10, 11 · lời mời trực tiếp (`club_invitations`) · yêu cầu tự hết hạn sau 14 ngày · cảnh báo giới hạn gói Miễn phí (20 thành viên) |
| **P1** | UC-03-03 Khám phá CLB (gần tôi, cùng trình độ, theo lịch) · UC-03-12 Chuyển giao Chủ nhiệm · xuất danh sách thành viên (Pro) |
| **P2** | Giải tán CLB (`club.delete`) · CLB nhiều chi nhánh |

**Ngoài phạm vi:** chat nhóm; mời từ danh bạ Zalo bằng Zalo OA; thang trình độ chữ cái; "quỹ kích hoạt" khi gia nhập (màn Stitch có nhắc, xem Q-03-04); tìm kiếm bằng giọng nói.

---

## 2. Actor & quyền
Permission key lấy từ [F04 §2.2](F04-roles-audit.md#22-danh-mục-permission-key-và-ma-trận-vai-trò--permission). Bảng dưới chỉ liệt kê các key F03 dùng tới.

| Actor | Permission key | Ghi chú |
|---|---|---|
| Khách | `club.view_public` | Xem trang công khai qua mã mời hoặc CLB có `listed=true`. Muốn gửi yêu cầu thì phải đăng nhập |
| Người chơi | `club.view_public` · tạo CLB (không cần permission CLB) · gửi / rút yêu cầu · nhận lời mời · đặt CLB chính | |
| Thành viên | `club.view`, `members.view`, `fund.view`, `leaderboard.view` | Quỹ chỉ đọc |
| Ban chuyên môn | thêm `members.view_debt`, `members.invite` | Bích Phương đã tạo link mời mà Lê Mai Trang dùng |
| Thủ quỹ | thêm `members.view_debt`, `members.invite`, `members.approve` | |
| Chủ nhiệm | mọi key ở trên, cộng `club.update`, `members.remove`, `club.transfer`, `roles.assign` | Đúng 1 người |
| Hệ thống | — | Cho yêu cầu và lời mời hết hạn, tính `standing`, gửi nhắc |

Ghi đè (F04 UC-04-04): `members.approve`, `members.invite`, `members.view_debt` và `club.update` cho phép Chủ nhiệm cấp thêm cho người khác. `members.remove` và `club.transfer` không ghi đè được.

---

## 3. Use case chi tiết

### UC-03-01 · Xem "CLB của tôi" (P0)
- **Mô tả:** Màn đích của tab CLB. Hiển thị mọi CLB của người dùng, chia 4 nhóm, kèm số việc cần làm.
- **Actor:** Người chơi. **Tiền điều kiện:** Đã đăng nhập.
- **Kích hoạt:** Chạm tab **CLB** trên bottom nav.

**Luồng chính**
1. App gọi song song `GET /me/clubs` và `GET /me/club-requests`.
2. Phần đầu màn: "CLB chính: Smashers Q7 · Bạn đang ở 3 CLB". Bộ đếm: 2 Đang quản lý · 1 Đã tham gia · 1 Chờ duyệt · 1 Lời mời.
3. Ba lối tắt: **Tạo CLB** (UC-03-02) · **Tìm CLB** (UC-03-03) · **Quét QR / Nhập mã** (F10 UC-10-04).
4. Mỗi thẻ CLB gồm: monogram, vai trò của tôi, tên, số thành viên, sân nhà, lịch cố định, quỹ CLB, badge việc cần làm, nút **Mời** (khi có `members.invite`). Ví dụ:
   - **Đang quản lý:** CLB Smashers Q7 (CLB chính, Ban chuyên môn, 24 TV, T3·T5·T7·CN, quỹ 3.450.000 ₫, "2 phiếu chi · 1 yêu cầu"); Cầu Lông Sáng Phú Mỹ Hưng (Chủ nhiệm, lập 10/2026, 12 TV, T2·T4·T6 06:00, quỹ 640.000 ₫, "3 yêu cầu", chế độ Duyệt).
   - **Đã tham gia:** Hội Cầu Lông IT SG (Thành viên, 18 TV, CN: Đức Thịnh, Thứ 7 08:00, "Quỹ: chỉ xem", buổi tới Thứ 7 22/11).
   - **Chờ duyệt:** CLB Rạch Miễu Weekend (36 TV), đã gửi 17/11/2026, "Tự hết hạn nếu chưa duyệt · 01/12/2026", có nút **Rút yêu cầu**.
   - **Lời mời:** Smash Đêm Bình Thạnh (15 TV). Khánh Linh mời ngày 18/11, kèm lời nhắn. Có nút **Từ chối** / **Chấp nhận**.
5. Chạm vào thẻ → `club/club` (UC-03-07). Nhấn giữ hoặc menu ⋯ → **Đặt làm CLB chính** (UC-03-10).

**Luồng thay thế / ngoại lệ**
| Mã | Tình huống | Xử lý |
|---|---|---|
| A1 | Chưa ở CLB nào | Màn trống: "Tìm CLB gần bạn, cùng trình độ hoặc hợp lịch chơi", kèm 3 lối tắt |
| A2 | Nhóm Lời mời trống | "Khi CLB mời bạn, lời mời sẽ hiện ở đây. Có mã từ bạn bè? Quét QR hoặc nhập mã." |
| A3 | Offline | Hiển thị bản cache gần nhất, có nhãn "Cập nhật lúc …". Ẩn các nút ghi |
| E1 | Lỗi tải | Màn lỗi chung kèm trace id (NFR-10) và nút Thử lại |

- **Hậu điều kiện:** Không thay đổi dữ liệu.
- **Quy tắc:** BR-03-01, BR-03-02, BR-03-16.
- **Màn hình:** `club/clubs.html` · Flutter `/clubs`.
- **API:** `GET /api/v1/me/clubs?group=managed|joined`, `GET /api/v1/me/club-requests`.

### UC-03-02 · Tạo CLB (P0)
- **Mô tả:** Người chơi lập CLB mới qua 3 bước và trở thành Chủ nhiệm.
- **Actor:** Người chơi. **Tiền điều kiện:** Đã đăng nhập và có hồ sơ (F01 UC-01-04).
- **Kích hoạt:** `club/clubs` → **Tạo CLB**, hoặc onboarding bước 3 (UC-01-05).

**Luồng chính**
1. **Bước 1 · Thông tin:** tên (bắt buộc, 3–40 ký tự), monogram (tối đa 3 ký tự, tự gợi ý từ tên, ví dụ "SQ7") và màu, mô tả (tối đa 160 ký tự), khu vực (chọn 1 quận: Quận 7, Quận 1, …). Thẻ xem trước cập nhật ngay: "Bạn: Chủ nhiệm · 1 thành viên".
2. **Bước 2 · Sân & lịch:** chọn sân nhà (danh sách sân gần, ghi chú "giữ sân cố định được giảm 10%"); chọn ít nhất 1 ngày chơi cố định và giờ bắt đầu (06:00 · 08:00 · 12:00 · 17:30 · 19:30 · 20:30); chọn khoảng Elo mở cho người ngoài ("Không giới hạn" hoặc ví dụ 1.250–1.650, tức Bạc I → Bạch Kim I).
3. **Bước 3 · Gia nhập:** chọn chế độ **Mở** · **Duyệt** (khuyên dùng) · **Chỉ mời**; tối đa 2 câu hỏi khi xin vào; quỹ tháng mỗi người (Không thu · 100.000 · 150.000 · 200.000 ₫). Có ghi chú: "Tiền nằm ở tài khoản ngân hàng của CLB. App chỉ ghi sổ và đối soát, không giữ tiền hộ."
4. Người dùng xem tóm tắt rồi bấm **Tạo CLB**. App gọi `POST /clubs` kèm `Idempotency-Key`.
5. Trong 1 transaction, server tạo: `clubs` (`created_by`, `slug` sinh từ tên, `plan='free'`); `club_members` cho người tạo (`status='active'`, `joined_at`); `club_member_roles` (`role='chairman'`); `club_schedules`; `club_finance_policies` với giá trị mặc định (ngưỡng 2.000.000 ₫, `grace_days=7`, …); `funds` (chưa có tài khoản ngân hàng, cấu hình ở F08); và **mã mời CLB** đầu tiên (F10, hết hạn sau 7 ngày). Đồng thời ghi audit `club.create` (bản ghi `seq=1` của CLB).
6. Nếu người dùng chưa có CLB chính, CLB mới được đặt làm CLB chính.
7. App chuyển sang `club/club-invite?new=1`: "CLB đã được tạo 🎉 · Chia sẻ mã bên dưới để mời thành viên đầu tiên. Bạn là Chủ nhiệm."

**Luồng thay thế / ngoại lệ**
| Mã | Tình huống | Xử lý | Lỗi API |
|---|---|---|---|
| A1 | Chọn **Chỉ mời** | Tự đặt `listed=false`, hiện "Ẩn khỏi tìm kiếm" | — |
| A2 | Không chọn sân nhà | Cho phép (`home_venue_id = NULL`). Gợi ý chọn sau ở UC-03-11 | — |
| E1 | Không chọn ngày chơi | Chặn ở client: "Chọn ít nhất 1 ngày chơi cố định" | `SCHEDULE_REQUIRED` (422) |
| E2 | Tên rỗng hoặc vượt 40 ký tự; quá 2 câu hỏi; `elo_min > elo_max` | Báo lỗi tại trường | `VALIDATION_ERROR` (422) |
| E3 | Gửi lại do mạng chập chờn | Trả lại CLB đã tạo theo `Idempotency-Key` | — |
| E4 | Đã làm Chủ nhiệm 5 CLB | Chặn: "Bạn đã quản lý tối đa 5 CLB" | `CLUB_LIMIT_REACHED` (409) |

- **Hậu điều kiện:** CLB có đúng 1 Chủ nhiệm (I-01), 1 thành viên, 1 mã mời đang hoạt động.
- **Quy tắc:** BR-03-03, BR-03-04, BR-03-05, BR-03-17.
- **Màn hình:** `club/club-create.html` → `club/club-invite.html` · Flutter `/clubs/new`.
- **API:** `POST /api/v1/clubs`.

### UC-03-03 · Tìm và khám phá CLB (P1)
- **Mô tả:** Tìm CLB đang hiện trong tìm kiếm, gợi ý theo độ khớp với Elo, khu vực và lịch.
- **Actor:** Người chơi. **Kích hoạt:** `club/clubs` → **Tìm CLB**, hoặc `system/search` (tab CLB).

**Luồng chính**
1. App gọi `GET /clubs/search?q=&near=&elo=&slot=&mode=`.
2. Bộ lọc dạng chip: Gần tôi (≤ 6 km) · Cùng trình độ · Sáng · Tối · Cuối tuần · Mở tự do. Có ô "Có mã mời? 6 ký tự" để nhảy sang F10.
3. Server chỉ trả CLB có `listed=true`, `join_mode <> 'invite_only'`, `deleted_at IS NULL`. Kết quả sắp theo độ khớp (BR-03-06). Gợi ý cho Tuấn Kiệt (1.420 · Vàng II): Badminton Thủ Đức Club (42 TV, Mở), Cầu Lông Nữ Q3 (20 TV, Duyệt), Kèo Trưa Văn Phòng Q1 (28 TV, Mở).
4. Chạm một CLB → `club/club-join` (UC-03-04).

**Ngoại lệ:** A1 không có kết quả: "Không có CLB phù hợp", kèm nút **Bỏ lọc** và **Tạo CLB**. A2 chưa cấp quyền vị trí: ẩn chip "Gần tôi" và dùng `player_profiles.areas`. Có ghi chú cố định: "CLB ở chế độ Chỉ mời không hiện trong tìm kiếm. Hãy xin mã hoặc QR từ chủ nhiệm."
- **Quy tắc:** BR-03-06, BR-03-07. **Màn hình:** `club/club-discover.html`. **API:** `GET /api/v1/clubs/search`.

### UC-03-04 · Xem trang công khai của CLB và gửi yêu cầu tham gia (P0)
- **Mô tả:** Trang đích sau khi quét QR, mở link hoặc chọn từ kết quả tìm kiếm. Người chơi xem thông tin tối thiểu, rồi vào ngay hoặc gửi yêu cầu.
- **Actor:** Khách, Người chơi. Mặc định trong CANON là khách Phúc An (Elo 1.385, Vàng II).
- **Tiền điều kiện:** Có mã mời hợp lệ (F10), **hoặc** CLB có `listed=true`.
- **Kích hoạt:** `/c/:code` (deep link), hoặc chạm thẻ ở UC-03-03.

**Luồng chính**
1. App gọi `GET /invites/{code}` (F10), hoặc `GET /clubs/{id}/public`. Kết quả chỉ gồm: tên, monogram, mô tả, số thành viên, Elo trung bình, số buổi/tuần, lịch, quỹ tháng, sân nhà, tên Chủ nhiệm, chế độ gia nhập, câu hỏi gia nhập, và tối đa 3 bài ghim có `type='announcement'`.
2. Có dòng thông báo: "Bạn đang xem **thông tin công khai**. Danh sách thành viên, số điện thoại và sổ quỹ chỉ hiện sau khi bạn vào CLB." Kèm khối "CLB sẽ thấy: Phúc An · Elo 1.385 · Vàng II".
3. Nếu chế độ là **Duyệt**: người dùng nhập lời nhắn (tối đa 200 ký tự) và trả lời các câu hỏi (ví dụ "Bạn thường chơi được những buổi nào?", "Bạn biết CLB qua ai?" – không bắt buộc), rồi bấm **Gửi yêu cầu**.
4. Server tạo `club_join_requests` với `status='pending'`, `invite_id` (nếu đến từ mã), `message`, `answers`, `expires_at = now() + 14 ngày`, rồi thông báo cho người duyệt (§8). Bước gửi yêu cầu không cần audit; bước duyệt hoặc từ chối mới được audit.
5. App hiện tiến trình 3 bước: "Đã gửi yêu cầu · Hôm nay 19/11/2026 · qua mã Q7SMSH" → "Chờ duyệt" → "Vào CLB". Kèm dòng "Yêu cầu tự hết hạn sau 14 ngày (03/12/2026). Mỗi CLB bạn chỉ có 1 yêu cầu đang chờ."

**Luồng thay thế / ngoại lệ**
| Mã | Tình huống | Xử lý | Lỗi API |
|---|---|---|---|
| A1 | Chế độ **Mở** và Elo nằm trong khoảng `elo_min..elo_max` (hoặc CLB không giới hạn) | Bấm **Vào CLB** → tạo `club_members` ngay, ghi audit `member.join` | — |
| A2 | Chế độ **Mở** nhưng Elo ngoài khoảng | Chuyển thành yêu cầu duyệt, kèm ghi chú "Elo ngoài khoảng 1.250–1.650 của CLB" | — |
| A3 | Chế độ **Chỉ mời**, vào bằng mã | Làm theo `invites.requires_approval` của mã (F10 BR-10-07) | — |
| A4 | Chưa đăng nhập | Bấm CTA → `auth/login`. Đăng nhập xong quay lại đúng trang này, giữ lời nhắn đã gõ | — |
| A5 | Đã là thành viên | Hiện "Bạn đã là thành viên của CLB Smashers Q7 · Vai trò Ban chuyên môn · Buổi tới Tối nay 19:30" | `ALREADY_MEMBER` (409) |
| E1 | Đã có yêu cầu đang chờ | Hiện trạng thái chờ hiện có, kèm nút Rút | `JOIN_REQUEST_EXISTS` (409) |
| E2 | Bị từ chối chưa đủ 7 ngày | "Bạn có thể gửi lại từ ngày …" | `JOIN_REQUEST_COOLDOWN` (429) |
| E3 | Bị cấm (`status='banned'`) | Thông báo chung "Bạn không thể tham gia CLB này" | `MEMBER_BANNED` (403) |
| E4 | CLB **Chỉ mời** mở mà không có mã | Không xem được trang | `CLUB_INVITE_ONLY` (403) |
| E5 | Mã hết hạn hoặc đã bị huỷ | Màn "Mã mời đã hết hạn", kèm **Quét mã khác**, ô nhập mã 6 ký tự, **Tìm CLB khác** | `INVITE_EXPIRED` (410) |
| E6 | CLB đã đạt giới hạn gói (BR-03-15) | Vẫn cho gửi yêu cầu, nhưng báo trước "CLB đang đủ chỗ theo gói hiện tại" | — |

- **Hậu điều kiện:** Có 1 yêu cầu `pending`, hoặc người dùng đã là thành viên `active` với vai trò `member`.
- **Quy tắc:** BR-03-07, BR-03-08, BR-03-09, BR-03-10, BR-03-15.
- **Màn hình:** `club/club-join.html` · Flutter `/c/:code`.
- **API:** `GET /api/v1/clubs/{id}/public`, `POST /api/v1/clubs/{id}/join-requests`, `POST /api/v1/invites/{code}/accept` (F10).

### UC-03-05 · Duyệt / từ chối yêu cầu tham gia (P0)
- **Mô tả:** Người có quyền xem yêu cầu (lời nhắn, câu trả lời, Elo, đã xác minh SĐT, người giới thiệu), rồi duyệt hoặc từ chối.
- **Actor:** Chủ nhiệm, Thủ quỹ, hoặc người được ghi đè `members.approve`.
- **Tiền điều kiện:** Yêu cầu có `status='pending'` và `expires_at > now()`.
- **Kích hoạt:** `club/members` (khối "Yêu cầu tham gia"), lối tắt ở `club/club`, `club/club-invite` ("Chờ duyệt 1 yêu cầu · Lê Mai Trang ›"), hoặc thông báo có nút (F11 UC-11-03).

**Luồng chính**
1. App gọi `GET /clubs/{id}/join-requests?status=pending`. Thẻ ví dụ: Lê Mai Trang · "Gửi hôm nay 08:40 · qua link mời của Bích Phương" · "SĐT đã xác minh" · "Chưa có Elo" · lời nhắn "Em chơi ở Q7 được 1 năm, muốn tham gia lịch T5 và CN ạ."
2. Người duyệt bấm **Duyệt vào CLB**.
3. Trong 1 transaction, server: khoá dòng yêu cầu (`FOR UPDATE`) → kiểm tra vẫn `pending` → đặt `status='approved'`, `decided_by`, `decided_at` → tạo `club_members` (`active`, `joined_at`) và `club_member_roles` (`member`) → ghi audit `member.request.approve`.
4. Thông báo cho người xin vào: "Bạn đã vào CLB Smashers Q7". App hiện thẻ "ĐÃ DUYỆT", thu gọn thẻ đó, và tăng bộ đếm thành viên (24 → 25).
5. Nếu người được duyệt chưa có CLB chính, CLB này được đặt làm CLB chính.

**Luồng thay thế / ngoại lệ**
| Mã | Tình huống | Xử lý | Lỗi API |
|---|---|---|---|
| A1 | Từ chối | Mở sheet xác nhận, có lý do tuỳ chọn (tối đa 200 ký tự) → `status='rejected'`, ghi audit `member.request.reject`, thông báo cho người xin. Lý do chỉ gửi cho người xin nếu người duyệt bật "Gửi lý do" | — |
| A2 | Duyệt ngay trong thông báo | Như luồng chính. Nút trong thông báo đổi thành "Đã duyệt bởi …" | — |
| E1 | Người duyệt khác đã xử lý trước | "Yêu cầu đã được Lan Ngọc duyệt lúc …" | `JOIN_REQUEST_NOT_PENDING` (409) |
| E2 | Yêu cầu vừa hết hạn | Ẩn khỏi danh sách | `JOIN_REQUEST_EXPIRED` (410) |
| E3 | Không có `members.approve` | Ẩn nút. Gọi API thì trả lỗi | `PERMISSION_DENIED` (403) |
| E4 | Đạt giới hạn gói (khi F12 bật chặn cứng) | Mở paywall | `PLAN_MEMBER_LIMIT` (402) |
| E5 | Người xin đã rút yêu cầu ngay trước đó | Như E1 | `JOIN_REQUEST_NOT_PENDING` |

- **Hậu điều kiện:** Yêu cầu ở trạng thái cuối (`approved` / `rejected`). Nếu duyệt thì CLB có thêm 1 thành viên `member`.
- **Quy tắc:** BR-03-09, BR-03-11, BR-03-15. **Màn hình:** `club/members.html?f=pending`, `system/notifications.html`. **API:** `POST /api/v1/clubs/{id}/join-requests/{rid}:approve`, `:reject`.

### UC-03-06 · Rút yêu cầu / chấp nhận hoặc từ chối lời mời (P0)
- **Mô tả:** Người chơi tự xử lý yêu cầu mình đã gửi, hoặc lời mời trực tiếp mình nhận được (`club_invitations`).
- **Actor:** Người chơi. **Kích hoạt:** `club/clubs`, nhóm **Chờ duyệt** hoặc **Lời mời**.

**Luồng chính, rút yêu cầu**
1. Ở thẻ CLB Rạch Miễu Weekend, bấm **Rút yêu cầu** → sheet xác nhận.
2. `POST /join-requests/{rid}:withdraw` → `status='withdrawn'`. Thẻ biến khỏi nhóm Chờ duyệt.
3. Người duyệt không nhận thông báo. Yêu cầu biến khỏi danh sách chờ của họ.

**Luồng chính, chấp nhận lời mời**
1. Ở thẻ Smash Đêm Bình Thạnh ("Khánh Linh mời bạn · 18/11"), bấm **Chấp nhận**.
2. `POST /club-invitations/{iid}:accept`. Server kiểm tra người mời vẫn có `members.invite` lúc mời (đã ghi khi tạo), đặt `status='accepted'`, tạo `club_members` với vai trò `member` (**không cần duyệt**), rồi ghi audit `member.invitation.accept`.
3. Thẻ chuyển sang nhóm **Đã tham gia**, có nhãn "Mới vào". Khánh Linh nhận thông báo.

**Ngoại lệ:** A1 **Từ chối** lời mời → `status='declined'`, người mời không bị làm phiền (không có thông báo đẩy, chỉ cập nhật trạng thái). E1 lời mời quá 14 ngày → `CLUB_INVITATION_EXPIRED` (410). E2 yêu cầu đã được duyệt hoặc từ chối trước khi rút → `JOIN_REQUEST_NOT_PENDING`, làm mới thẻ. E3 đang có yêu cầu `pending` vào cùng CLB mà lại nhận lời mời → chấp nhận lời mời thì yêu cầu tự chuyển `withdrawn`.
- **Quy tắc:** BR-03-09, BR-03-12. **Màn hình:** `club/clubs.html`. **API:** `POST /join-requests/{rid}:withdraw`, `POST /club-invitations/{iid}:accept`, `:decline`.

### UC-03-07 · Xem tổng quan CLB (P0)
- **Mô tả:** Trang chủ của một CLB, có thanh tab con: Tổng quan · Bảng tin · Quỹ · Xếp hạng · Thành viên.
- **Actor:** Thành viên (`club.view`). **Kích hoạt:** Chạm thẻ ở UC-03-01, hoặc bấm vào CLB chính ở Trang chủ.

**Luồng chính**
1. `GET /clubs/{id}` trả thẻ hero: "CLB chính · Bạn: Ban chuyên môn · Smashers Q7 · Sân Tân Phong · 12 Nguyễn Thị Thập, Q7"; 4 chỉ số: Thành viên **24** · Quỹ CLB **3.450.000 ₫** · Lịch chơi **4 buổi/tuần** · Elo trung bình **1.398 (Vàng II)**.
2. Dải lịch tuần T2–CN, đánh dấu "Hôm nay" (T5 19:30).
3. Thẻ **Buổi tối nay**: 19:30–21:30, sân 3 & 4, Giao lưu thường kỳ Thứ 5, 7/8 (còn 1 slot), 65.000 ₫ mỗi người, tất toán sau buổi → `sessions/session-detail`.
4. Bài ghim (Minh Hoàng · "Giải nội bộ tháng 12: đăng ký trước 30/11") và Top Elo (Minh Hoàng 1.612, Hải Nam 1.548, Bích Phương 1.486; "Bạn đang hạng 4 · 1.420").
5. Khối **Quản trị**, chỉ hiện khi tôi có ít nhất 1 quyền quản trị. Mỗi dòng hiện theo quyền tương ứng: Phê duyệt chi ("#EXP-1042 · #EXP-1043 đang chờ", cần `fund.expense.approve` hoặc `fund.expense.create`) · Yêu cầu tham gia ("Lê Mai Trang · gửi sáng nay", cần `members.approve` hoặc `members.invite`) · Mời thành viên ("Q7SMSH · đã dùng 5 lần", cần `members.invite`) · Nhật ký bảo mật ("Mới nhất: #AUD-88219 · 10:24 hôm nay", cần `audit.view`).
6. Banner gói: "CLB Pro · 24/20 thành viên · Không giới hạn thành viên · dùng thử 30 ngày" kèm nút **Nâng cấp** (chỉ Chủ nhiệm thấy nút; người khác thấy dòng thông tin).

**Ngoại lệ:** E1 không phải thành viên → chuyển sang `club/club-join` (nếu CLB `listed`), nếu không thì `NOT_A_MEMBER` (403). E2 CLB đã giải tán → `CLUB_NOT_FOUND` (404). A1 offline → đọc cache, hiển thị nhãn thời gian.
- **Quy tắc:** BR-03-13, BR-03-15. **Màn hình:** `club/club.html` · `/clubs/:id`. **API:** `GET /api/v1/clubs/{id}`.

### UC-03-08 · Xem và lọc danh sách thành viên (P0)
- **Mô tả:** Danh bạ thành viên, có bộ đếm theo vai trò, tìm kiếm, lọc, và khối yêu cầu chờ duyệt.
- **Actor:** Thành viên (`members.view`). **Kích hoạt:** Tab con **Thành viên**.

**Luồng chính**
1. `GET /clubs/{id}/members/stats` → "Tổng số **24** thành viên · 1 chờ duyệt". Đếm theo vai trò: 1 Chủ nhiệm · 1 Thủ quỹ · 2 Ban chuyên môn · 20 Thành viên.
2. Banner gói (chỉ quản trị thấy): "Gói Miễn phí · 24/20 thành viên · Đã vượt mức 20 người", kèm nút **Nâng cấp Pro**.
3. Chip lọc: **Tất cả** · **Quản trị** (`role <> 'member'`) · **Đang nợ** (chỉ hiện khi có `members.view_debt`) · **Chờ duyệt** (chỉ hiện khi có `members.approve`). Ô tìm kiếm theo tên hiển thị (không dấu, `pg_trgm` + `unaccent`).
4. `GET /clubs/{id}/members?filter=&q=&cursor=` trả mỗi trang 20, sắp theo vai trò rồi đến Elo giảm dần. Mỗi dòng: avatar, tên, hạng · Elo, chip vai trò, và thêm "duyệt ≤ 2tr" cho Thủ quỹ Lan Ngọc. Lê Quốc Anh hiện "bị hạn chế · Nợ 350.000 ₫" (số tiền chỉ hiện khi người xem có `members.view_debt`).
5. Chạm vào một thành viên: người có `roles.assign` sang `admin/member-access`; người khác sang `profile/player`.
6. Chú thích cuối trang: "CLB chỉ có 1 Chủ nhiệm. Người đang nợ quỹ không được giao vai trò quản trị. Mọi thay đổi quyền đều cần xác thực lại và được ghi vào Nhật ký bảo mật."

**Ngoại lệ:** A1 không khớp bộ lọc → "Không có thành viên khớp bộ lọc". A2 hết yêu cầu chờ → "Không còn yêu cầu nào chờ duyệt". E1 Thành viên thường gọi `filter=debt` → `PERMISSION_DENIED`.
- **Quy tắc:** BR-03-13, BR-03-14. **Màn hình:** `club/members.html` · `/clubs/:id/members`. **API:** `GET /api/v1/clubs/{id}/members`, `GET …/members/stats`.

### UC-03-09 · Rời CLB / mời ra khỏi CLB (P0)
- **Mô tả:** Thành viên tự rời CLB, hoặc Chủ nhiệm mời một thành viên ra (có thể cấm quay lại).
- **Actor:** Thành viên (rời) · Chủ nhiệm (`members.remove`).
- **Kích hoạt:** `club/club` → menu ⋯ → **Rời CLB**; hoặc `admin/member-access` → **Mời ra khỏi CLB**.

**Luồng chính, rời CLB**
1. Sheet xác nhận liệt kê hệ quả: các slot đã đăng ký từ hôm nay trở đi sẽ bị huỷ (miễn phí, áp dụng quy tắc 4 giờ của F05); nợ còn lại vẫn giữ trong sổ quỹ; không còn xem được quỹ và bảng tin.
2. `DELETE /clubs/{id}/members/me` → `club_members.status='left'`, `left_at`; vai trò hiện tại có `revoked_at`; huỷ các `session_registrations` tương lai; ghi audit `member.leave`.
3. Nếu đây là CLB chính → hệ thống chọn CLB `active` có `joined_at` gần nhất làm CLB chính mới, hoặc để trống.

**Luồng chính, mời ra**
1. Chủ nhiệm chọn **Mời ra khỏi CLB**, nhập lý do (bắt buộc), tuỳ chọn **Cấm quay lại**.
2. Step-up L1 (F04 UC-04-05) → `POST /clubs/{id}/members/{mid}:remove` với `{reason, ban}`.
3. Server đặt `status='removed'` (hoặc `'banned'`), thu hồi vai trò, huỷ đăng ký tương lai, ghi audit `member.remove` / `member.ban`, rồi thông báo cho người bị mời ra.

**Ngoại lệ**
| Mã | Tình huống | Xử lý | Lỗi API |
|---|---|---|---|
| E1 | Chủ nhiệm muốn rời | Chặn: "Chuyển giao Chủ nhiệm trước khi rời" → UC-03-12 | `CHAIRMAN_MUST_TRANSFER` (409) |
| E2 | Mời Chủ nhiệm ra | Chặn | `CANNOT_REMOVE_CHAIRMAN` (409) |
| E3 | Còn nợ khi rời | Cho phép, nhưng sheet cảnh báo "Bạn còn nợ 350.000 ₫, khoản này vẫn được ghi nhận" | — |
| E4 | Là người tạo một phiếu chi đang `pending` | Phiếu giữ nguyên. Thủ quỹ có thể huỷ | — |
| E5 | Đang là Thủ quỹ duy nhất | Cảnh báo Chủ nhiệm "CLB sẽ không còn Thủ quỹ" | — |
| E6 | Thiếu step-up khi mời ra | Mở sheet step-up | `STEP_UP_REQUIRED` (401) |

- **Hậu điều kiện:** `club_members.status ∈ {left, removed, banned}`. Lịch sử tài chính, trận và audit giữ nguyên.
- **Quy tắc:** BR-03-18, BR-03-19, BR-03-20. **Màn hình:** `club/club.html`, `admin/member-access.html`. **API:** `DELETE /api/v1/clubs/{id}/members/me`, `POST /api/v1/clubs/{id}/members/{mid}:remove`.

### UC-03-10 · Đặt CLB chính (P0)
- **Mô tả:** Chọn CLB mặc định dùng cho Trang chủ và ví quỹ.
- **Actor:** Người chơi. **Kích hoạt:** Nhấn giữ thẻ CLB, hoặc menu ⋯ → **Đặt làm CLB chính** ("Nhấn giữ thẻ CLB để đặt làm CLB chính").
- **Luồng chính:** 1. `PUT /me/primary-club` với `{club_id}`. 2. Trong 1 transaction, server bỏ `is_primary` ở CLB cũ và đặt `is_primary=true` cho CLB mới (I-02). 3. Huy hiệu "CLB chính" chuyển sang thẻ mới; Trang chủ tải lại.
- **Ngoại lệ:** E1 không phải thành viên `active` → `NOT_A_MEMBER` (403). A1 đã là CLB chính → trả 200, không đổi gì.
- **Quy tắc:** BR-03-02. **Màn hình:** `club/clubs.html`. **API:** `PUT /api/v1/me/primary-club`.

### UC-03-11 · Sửa thông tin và lịch cố định của CLB (P0)
- **Mô tả:** Chủ nhiệm sửa tên, monogram, mô tả, khu vực, sân nhà, lịch cố định, chế độ gia nhập, câu hỏi, khoảng Elo và `listed`.
- **Actor:** Chủ nhiệm (`club.update`). **Kích hoạt:** `club/club` → ⋯ → **Sửa CLB** (dùng lại form của `club-create`); `club/club-invite` → "Cài đặt mã mời" (chế độ gia nhập, Hiện trong tìm kiếm).

**Luồng chính**
1. `GET /clubs/{id}` trả về giá trị hiện tại và `version`.
2. Chủ nhiệm sửa rồi bấm Lưu → `PATCH /clubs/{id}` kèm `If-Match`.
3. Server kiểm tra, ghi dữ liệu, rồi ghi audit `club.update` có `before` / `after` (chỉ các trường đã đổi).
4. Nếu lịch cố định đổi: báo cho thành viên "Lịch CLB đổi: T3 · T5 · T7 · CN 19:30". Các buổi **đã tạo** không đổi; chuỗi buổi lặp lại (`session_series`) do F05 xử lý.

**Ngoại lệ:** A1 đổi sang **Chỉ mời** → `listed=false` tự động; mã mời hiện có vẫn hoạt động. A2 đổi từ **Duyệt** sang **Mở** → các yêu cầu `pending` vẫn giữ để duyệt tay; app gợi ý "Duyệt tất cả (3)". A3 đổi quỹ tháng → đi theo luồng F08 (`fund.policy.update`, step-up L2), không qua endpoint này. E1 xoá hết ngày chơi → `SCHEDULE_REQUIRED`. E2 sai `version` → `VERSION_CONFLICT` (412). E3 không có quyền → `PERMISSION_DENIED`.
- **Quy tắc:** BR-03-03, BR-03-04, BR-03-07. **Màn hình:** `club/club.html`, `club/club-create.html` (chế độ sửa), `club/club-invite.html`. **API:** `PATCH /api/v1/clubs/{id}`, `PUT /api/v1/clubs/{id}/schedules`.

### UC-03-12 · Chuyển giao Chủ nhiệm (P1)
- **Mô tả:** Chủ nhiệm trao vai trò `chairman` cho một thành viên khác. Người nhận phải đồng ý, và cả hai cùng xác thực lại.
- **Actor:** Chủ nhiệm (`club.transfer`), người nhận.
- **Tiền điều kiện:** Người nhận `active`, `standing='good'`, không có khoản quá hạn (F04 BR-04-03), không bị cấm. Không có lần chuyển giao nào khác đang chờ.
- **Kích hoạt:** `admin/member-access?tab=role` → ô Chủ nhiệm → **Bắt đầu chuyển giao**. Cũng bắt buộc trước khi Chủ nhiệm xoá tài khoản (F02 UC-02-08) hoặc rời CLB.

**Luồng chính**
1. Chủ nhiệm chọn người nhận (ví dụ Bích Phương) và vai trò của bản thân sau chuyển giao (mặc định Thành viên; có thể chọn Thủ quỹ hoặc Ban chuyên môn).
2. Step-up L2 → `POST /clubs/{id}/ownership-transfers`. Server tạo yêu cầu chuyển giao `pending`, hết hạn sau 72 giờ, rồi ghi audit `club.transfer.request`.
3. Người nhận nhận thông báo có nút → xem điều khoản ("Bạn sẽ chịu trách nhiệm người duyệt bước 2 cho mọi khoản chi từ 2.000.000 ₫ và người bảo lãnh gia hạn nợ").
4. Người nhận bấm **Đồng ý** → step-up L2 → `POST /ownership-transfers/{tid}:accept`.
5. Trong 1 transaction, server: thu hồi `chairman` của người cũ → cấp vai trò đã chọn cho người cũ → thu hồi vai trò hiện tại của người nhận → cấp `chairman` cho người nhận (I-01 luôn đúng khi commit) → ghi audit `club.transfer.accept`.
6. Thông báo cho toàn CLB: "Bích Phương là Chủ nhiệm mới của CLB Smashers Q7".

**Ngoại lệ:** A1 người nhận từ chối → `declined`, audit `club.transfer.decline`. A2 Chủ nhiệm huỷ trước khi người nhận đồng ý → `cancelled`. A3 quá 72 giờ → `expired` (Scheduler). E1 người nhận đang nợ → `TRANSFER_TARGET_INELIGIBLE` (409). E2 đã có lần chuyển giao đang chờ → `TRANSFER_PENDING_EXISTS` (409). E3 người nhận rơi vào trạng thái nợ trước khi đồng ý → khi accept trả `TRANSFER_TARGET_INELIGIBLE`.
- **Hậu điều kiện:** Đúng 1 Chủ nhiệm. Các `grace_periods` đang hiệu lực giữ `guarantor_id` cũ. Phiếu chi đang chờ bước 2 chuyển sang Chủ nhiệm mới. Gói Pro vẫn gắn với `subscriptions.purchaser_id` cũ (Q-03-05).
- **Quy tắc:** BR-03-21, BR-03-22. **Màn hình:** `admin/member-access.html?tab=role`. **API:** `POST /api/v1/clubs/{id}/ownership-transfers`, `POST /api/v1/ownership-transfers/{tid}:accept`, `:decline`, `:cancel`.

---

## 4. Quy tắc nghiệp vụ
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-03-01 | "Đang quản lý" là CLB mà tôi giữ vai trò `chairman`, `treasurer` hoặc `pro_committee` đang hiệu lực. "Đã tham gia" là CLB mà vai trò của tôi là `member` | Phân nhóm thẻ ở UC-03-01 |
| BR-03-02 | Mỗi người có tối đa 1 CLB chính (`is_primary`, I-02). Vào CLB đầu tiên thì CLB đó tự thành CLB chính. Rời CLB chính thì tự chuyển sang CLB có `joined_at` gần nhất | Trang chủ và ví quỹ luôn có ngữ cảnh |
| BR-03-03 | Tên CLB 3–40 ký tự, mô tả ≤ 160, monogram ≤ 3 ký tự in hoa, `join_questions` ≤ 2 câu (mỗi câu ≤ 100 ký tự), có ít nhất 1 dòng `club_schedules`. Nếu có `elo_min` và `elo_max` thì `elo_min ≤ elo_max` | Đúng với form prototype |
| BR-03-04 | `slug` sinh từ tên (bỏ dấu, chữ thường, nối bằng `-`), nếu trùng thì thêm hậu tố số. `slug` không đổi khi đổi tên | Link ổn định |
| BR-03-05 | Người tạo CLB trở thành Chủ nhiệm. Khi tạo CLB, server đồng thời tạo `club_finance_policies` mặc định, `funds` và 1 mã mời CLB hết hạn sau 7 ngày | CLB dùng được ngay |
| BR-03-06 | Độ khớp trong khám phá (0–100) = 50 × độ gần Elo (1 − \|Elo TB CLB − Elo của tôi\| / 400, không âm) + 30 × trùng khung giờ + 20 × khoảng cách (≤ 6 km là đủ điểm) | Gợi ý dễ giải thích |
| BR-03-07 | CLB ở chế độ `invite_only` luôn có `listed=false` và không xuất hiện trong tìm kiếm. Chỉ vào được qua mã mời hoặc lời mời trực tiếp | Đúng định nghĩa chế độ "Chỉ mời" |
| BR-03-08 | Trang công khai chỉ trả thông tin tối thiểu (UC-03-04 bước 1). Không trả danh sách thành viên, SĐT hay sổ quỹ | NFR-06, quyền riêng tư |
| BR-03-09 | Mỗi người chỉ có **1 yêu cầu `pending`** cho mỗi CLB. Yêu cầu tự chuyển `expired` sau **14 ngày** (`expires_at`); Scheduler chạy mỗi giờ | CANON |
| BR-03-10 | Bị từ chối thì chỉ được gửi lại sau 7 ngày (`JOIN_REQUEST_COOLDOWN`). Rút yêu cầu hoặc yêu cầu hết hạn thì không bị chờ | Chống làm phiền người duyệt |
| BR-03-11 | Người duyệt là Chủ nhiệm hoặc người có `members.approve`. Ai bấm trước thì được tính (khoá dòng); người sau nhận `JOIN_REQUEST_NOT_PENDING` | Đồng thời |
| BR-03-12 | Lời mời trực tiếp (`club_invitations`) chỉ do người có `members.invite` gửi, có hiệu lực 14 ngày. Chấp nhận là vào ngay, không cần duyệt. Chỉ gửi được cho người có `user_settings.invite_policy` cho phép | Người mời đã chịu trách nhiệm; tôn trọng quyền riêng tư |
| BR-03-13 | Thành viên mới nhận vai trò `member`, xem quỹ ở chế độ chỉ đọc và nhận lịch buổi | Thiết kế §4.3 |
| BR-03-14 | Số nợ của người khác chỉ hiện với người có `members.view_debt`. Thành viên thường chỉ thấy chip "bị hạn chế". SĐT chỉ hiện khi `phone_visible_to_club=true` | Quyền riêng tư |
| BR-03-15 | Gói Miễn phí: tối đa 20 thành viên `active`. **P0:** chỉ cảnh báo (banner "24/20", không chặn), vì MVP chưa bán gói Pro. **Khi F12 chạy:** từ thành viên thứ 21 trở đi, duyệt hoặc vào ngay trả `PLAN_MEMBER_LIMIT` (402); thành viên hiện có không bị ảnh hưởng | CANON; F12 UC-12-06 |
| BR-03-16 | Badge việc cần làm: "n yêu cầu" (có `members.approve` hoặc `members.invite`); "n phiếu chi" (có `fund.expense.approve` hoặc `fund.expense.create`) | Mỗi người chỉ thấy việc liên quan tới mình |
| BR-03-17 | Một người làm Chủ nhiệm tối đa 5 CLB (`CLUB_LIMIT_REACHED`) | Chống tạo CLB rác. Giá trị cần chốt (Q-03-02) |
| BR-03-18 | Chủ nhiệm không được rời CLB hay bị mời ra. Muốn vậy phải chuyển giao trước (UC-03-12) | I-01 |
| BR-03-19 | Rời CLB hoặc bị mời ra **không xoá** lịch sử: `charges`, `postings`, `matches`, `rating_events`, `audit_logs` giữ nguyên. Nợ vẫn còn trong sổ | NFR-07, minh bạch |
| BR-03-20 | Bị cấm (`banned`) thì không gửi được yêu cầu, không dùng được mã mời và không nhận được lời mời vào CLB đó. Chỉ Chủ nhiệm gỡ cấm được | Bảo vệ CLB |
| BR-03-21 | Chuyển giao cần 2 bước đồng ý: Chủ nhiệm khởi tạo (L2) và người nhận chấp nhận (L2) trong vòng 72 giờ. Cả hai bước đều được audit | Bất biến 1 Chủ nhiệm, chống chiếm quyền |
| BR-03-22 | Người nhận chuyển giao phải thoả điều kiện nhận vai trò quản trị (F04 BR-04-03) ở **thời điểm chấp nhận** | Bất biến về nợ |

---

## 5. Trạng thái & luồng

### 5.1 Yêu cầu tham gia (`club_join_requests.status`)
```mermaid
stateDiagram-v2
  [*] --> pending: Gửi yêu cầu
  pending --> approved: Người duyệt chấp nhận
  pending --> rejected: Người duyệt từ chối
  pending --> withdrawn: Người xin rút lại
  pending --> expired: Quá 14 ngày
  approved --> [*]
  rejected --> [*]
  withdrawn --> [*]
  expired --> [*]
```

### 5.2 Thành viên (`club_members.status`)
```mermaid
stateDiagram-v2
  [*] --> active: Duyệt, vào ngay, nhận lời mời hoặc tạo CLB
  active --> left: Tự rời CLB
  active --> removed: Chủ nhiệm mời ra
  active --> banned: Mời ra kèm cấm
  left --> [*]
  removed --> [*]
  banned --> [*]
```
Quay lại CLB (sau `left` hoặc `removed`) sẽ tạo **dòng `club_members` mới**; dòng cũ giữ làm lịch sử. `standing` (`good` ⇄ `restricted`) là thuộc tính riêng của dòng `active` (F04 §4.2).

### 5.3 Lời mời trực tiếp (`club_invitations.status`)
```mermaid
stateDiagram-v2
  [*] --> pending: Người có members.invite gửi
  pending --> accepted: Người được mời chấp nhận
  pending --> declined: Người được mời từ chối
  pending --> expired: Quá 14 ngày
  accepted --> [*]
  declined --> [*]
  expired --> [*]
```

### 5.4 Vào CLB qua mã ở chế độ Duyệt
```mermaid
sequenceDiagram
  actor PA as Phúc An
  participant App
  participant API
  actor TQ as Lan Ngọc Thủ quỹ
  PA->>App: Mở link smashclub.app/c/Q7SMSH
  App->>API: GET /invites/Q7SMSH
  API-->>App: Thông tin công khai, join_mode approval
  PA->>App: Nhập lời nhắn và bấm Gửi yêu cầu
  App->>API: POST /invites/Q7SMSH/accept
  API->>API: Tạo club_join_requests pending, hết hạn 03/12
  API-->>App: 201 requested
  API-->>TQ: Thông báo Phúc An xin vào CLB, nút Duyệt
  TQ->>API: POST join-requests rid approve
  API->>API: Tạo club_members và vai trò member, ghi audit
  API-->>PA: Bạn đã vào CLB Smashers Q7
```

### 5.5 Chuyển giao Chủ nhiệm
```mermaid
stateDiagram-v2
  [*] --> pending: Chủ nhiệm khởi tạo với step-up L2
  pending --> accepted: Người nhận đồng ý với step-up L2
  pending --> declined: Người nhận từ chối
  pending --> cancelled: Chủ nhiệm huỷ
  pending --> expired: Quá 72 giờ
  accepted --> [*]
  declined --> [*]
  cancelled --> [*]
  expired --> [*]
```

---

## 6. Dữ liệu

### 6.1 Bảng dùng tới
| Bảng | Field quan trọng | Ghi chú |
|---|---|---|
| `clubs` | `name`, `slug`, `monogram`, `color`, `description`, `area_code`, `home_venue_id`, `join_mode`, `join_questions`, `listed`, `monthly_dues`, `elo_min`, `elo_max`, `plan`, `created_by`, `deleted_at` | `join_mode ∈ {open, approval, invite_only}` |
| `club_members` | `club_id`, `user_id`, `status`, `is_primary`, `standing`, `joined_at`, `left_at` | I-02 |
| `club_member_roles` | `role`, `scope`, `granted_by`, `revoked_at` | I-01; chi tiết ở F04 |
| `club_schedules` | `weekday` (1=T2 … 7=CN), `start_time`, `end_time`, `venue_id` | Smashers Q7: 2, 4, 6, 7 (T3, T5, T7, CN) |
| `club_join_requests` | `user_id`, `invite_id`, `message`, `answers`, `status`, `decided_by`, `decided_at`, `expires_at` | +14 ngày |
| `club_invitations` | `invitee_id`, `invited_by`, `status` | Lời mời trực tiếp |
| `club_finance_policies` | toàn bộ cột | Tạo mặc định ở UC-03-02 |
| `invites`, `invite_redemptions` | `target_type='club'` | F10 |
| `player_ratings`, `tier_definitions` | `rating`, `season_id` | Elo trung bình, độ khớp |
| `user_settings` | `invite_policy`, `phone_visible_to_club`, `searchable` | Quyền riêng tư |
| `audit_logs` | xem F04 §4.4 | |

### 6.2 Số liệu dẫn xuất
| Số liệu | Công thức | Ví dụ CANON |
|---|---|---|
| Số thành viên | `COUNT(club_members) WHERE status='active'` | 24 |
| Elo trung bình | `AVG(player_ratings.rating)` của thành viên `active` trong mùa hiện tại, không tính người còn `provisional_left > 0` | 1.398 (Vàng II) |
| Số buổi/tuần | `COUNT(club_schedules)` | 4 |
| Đếm theo vai trò | F04 §6.2 | 1 / 1 / 2 / 20 |
| Việc cần làm | Số `club_join_requests` `pending` · số `expense_requests` `pending` | 1 yêu cầu · 2 phiếu chi |
| Ngày hết hạn yêu cầu | `created_at + 14 ngày` | 17/11 → 01/12; 19/11 → 03/12 |

### 6.3 Đề xuất bổ sung ERD
| # | Đề xuất | Lý do |
|---|---|---|
| ERD-03-01 | Partial unique `club_join_requests (club_id, user_id) WHERE status='pending'` | BR-03-09 |
| ERD-03-02 | Partial unique `club_members (club_id, user_id) WHERE status='active'` | Không có 2 dòng `active`; quay lại thì tạo dòng mới |
| ERD-03-03 | `club_invitations`: thêm `message text` (≤ 200), `expires_at timestamptz`, `decided_at` | Lời mời của Khánh Linh có lời nhắn; BR-03-12 |
| ERD-03-04 | `club_join_requests`: thêm `reject_reason text`, `reason_shared bool` | UC-03-05 A1 |
| ERD-03-05 | Bảng mới `club_ownership_transfers(id, club_id, from_member_id, to_member_id, from_next_role, status pending/accepted/declined/cancelled/expired, expires_at, decided_at, step_up_from_id, step_up_to_id)` | UC-03-12 chưa có bảng |
| ERD-03-06 | `club_members`: thêm `removed_by`, `remove_reason` | Truy vết lý do mời ra |
| ERD-03-07 | `clubs.monthly_dues` đổi kiểu từ `int` sang `bigint` | Quy ước tiền là `bigint` (ERD §0) |
| ERD-03-08 | Tính năng "bài công khai" ở trang công khai cần cờ hiển thị trên `posts` (ví dụ `public bool`) | UC-03-04 đang tạm dùng bài ghim có `type='announcement'` |

---

## 7. API
| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/api/v1/me/clubs?group=managed\|joined` | Đăng nhập | CLB của tôi, kèm vai trò, chỉ số, việc cần làm | — |
| GET | `/api/v1/me/club-requests` | Đăng nhập | Yêu cầu đã gửi (`pending`) và lời mời nhận được (`pending`) | — |
| PUT | `/api/v1/me/primary-club` | Thành viên CLB đó | `{club_id}` | `NOT_A_MEMBER` |
| POST | `/api/v1/clubs` | Đăng nhập | Tạo CLB (`Idempotency-Key`) | `VALIDATION_ERROR`, `SCHEDULE_REQUIRED`, `CLUB_LIMIT_REACHED` |
| GET | `/api/v1/clubs/search?q&near&elo&slot&mode&cursor` | Đăng nhập (P1) | Tìm CLB `listed` | `RATE_LIMITED` |
| GET | `/api/v1/clubs/{id}/public` | Công khai | Trang công khai (CLB `listed`) | `CLUB_INVITE_ONLY`, `CLUB_NOT_FOUND` |
| GET | `/api/v1/clubs/{id}` | `club.view` | Tổng quan, `version` | `NOT_A_MEMBER` |
| PATCH | `/api/v1/clubs/{id}` | `club.update` | Sửa thông tin, `join_mode`, `listed`, câu hỏi, Elo (`If-Match`) | `VERSION_CONFLICT`, `VALIDATION_ERROR` |
| PUT | `/api/v1/clubs/{id}/schedules` | `club.update` | Thay toàn bộ lịch cố định | `SCHEDULE_REQUIRED` |
| POST | `/api/v1/clubs/{id}/join-requests` | Đăng nhập | Gửi yêu cầu (từ khám phá) `{message, answers}` | `JOIN_REQUEST_EXISTS`, `JOIN_REQUEST_COOLDOWN`, `ALREADY_MEMBER`, `MEMBER_BANNED`, `CLUB_INVITE_ONLY` |
| GET | `/api/v1/clubs/{id}/join-requests?status=pending` | `members.approve` | Hàng chờ | `PERMISSION_DENIED` |
| POST | `/api/v1/clubs/{id}/join-requests/{rid}:approve` | `members.approve` | Duyệt | `JOIN_REQUEST_NOT_PENDING`, `JOIN_REQUEST_EXPIRED`, `PLAN_MEMBER_LIMIT` |
| POST | `/api/v1/clubs/{id}/join-requests/{rid}:reject` | `members.approve` | `{reason?, share_reason}` | `JOIN_REQUEST_NOT_PENDING` |
| POST | `/api/v1/join-requests/{rid}:withdraw` | Người gửi | Rút yêu cầu | `JOIN_REQUEST_NOT_PENDING` |
| POST | `/api/v1/clubs/{id}/invitations` | `members.invite` | Mời trực tiếp `{invitee_id, message}` | `ALREADY_MEMBER`, `INVITE_POLICY_BLOCKED`, `MEMBER_BANNED` |
| POST | `/api/v1/club-invitations/{iid}:accept` · `:decline` | Người được mời | Nhận / từ chối | `CLUB_INVITATION_EXPIRED`, `PLAN_MEMBER_LIMIT` |
| GET | `/api/v1/clubs/{id}/members?filter=all\|admins\|debt\|pending&q&cursor` | `members.view` (`debt` cần `members.view_debt`) | Danh bạ | `PERMISSION_DENIED` |
| GET | `/api/v1/clubs/{id}/members/stats` | `members.view` | Đếm theo vai trò, chờ duyệt, giới hạn gói | — |
| DELETE | `/api/v1/clubs/{id}/members/me` | Thành viên | Rời CLB | `CHAIRMAN_MUST_TRANSFER` |
| POST | `/api/v1/clubs/{id}/members/{mid}:remove` | `members.remove` + step-up L1 | `{reason, ban}` | `CANNOT_REMOVE_CHAIRMAN`, `STEP_UP_REQUIRED` |
| POST | `/api/v1/clubs/{id}/ownership-transfers` | `club.transfer` + step-up L2 | `{to_member_id, my_next_role}` (P1) | `TRANSFER_TARGET_INELIGIBLE`, `TRANSFER_PENDING_EXISTS` |
| POST | `/api/v1/ownership-transfers/{tid}:accept` · `:decline` · `:cancel` | Người nhận / Chủ nhiệm | Accept cần step-up L2 | `TRANSFER_EXPIRED`, `TRANSFER_TARGET_INELIGIBLE` |

---

## 8. Thông báo & sự kiện
Mọi thông báo có `notifications.category='club'`.

| Sự kiện | Người nhận | `type` | Hành động trong thông báo |
|---|---|---|---|
| Có yêu cầu tham gia mới | Chủ nhiệm và mọi người có `members.approve` | `join_request` | **Duyệt** / **Từ chối** (UC-11-03) |
| Yêu cầu được duyệt | Người xin vào | `join_request_approved` | Mở `club/club` |
| Yêu cầu bị từ chối | Người xin vào | `join_request_rejected` | (lý do nếu được chia sẻ) |
| Yêu cầu hết hạn | Người xin vào | `join_request_expired` | Gửi lại |
| Nhận lời mời trực tiếp | Người được mời | `club_invitation` | **Chấp nhận** / **Từ chối** |
| Lời mời được chấp nhận | Người mời | `club_invitation_accepted` | — |
| Bị mời ra khỏi CLB | Người bị mời ra | `member_removed` | — |
| Lịch cố định đổi | Mọi thành viên | `club_schedule_changed` | Mở lịch |
| Đề nghị chuyển giao / đã chuyển giao | Người nhận / mọi thành viên | `ownership_transfer_request` / `ownership_transferred` | **Đồng ý** / **Từ chối** |

Sự kiện realtime (WebSocket kênh `club:{id}`): `member.joined`, `member.left`, `join_request.created`, `join_request.decided`. Các sự kiện này cập nhật bộ đếm ở `club/members` và `club/clubs` mà không cần tải lại.

---

## 9. Trường hợp biên & NFR riêng
| # | Trường hợp | Xử lý |
|---|---|---|
| 1 | Hai người duyệt cùng bấm một yêu cầu | `SELECT … FOR UPDATE`; người sau nhận `JOIN_REQUEST_NOT_PENDING` |
| 2 | Người xin vào xoá tài khoản khi đang chờ | Yêu cầu chuyển `withdrawn` |
| 3 | Người xin vào gửi yêu cầu qua mã, sau đó mã bị huỷ (F10 regenerate) | Yêu cầu đang chờ giữ nguyên ("Yêu cầu đang chờ duyệt vẫn giữ nguyên") |
| 4 | CLB đổi `join_mode` từ Duyệt sang Mở | Yêu cầu `pending` không tự duyệt |
| 5 | Chủ nhiệm xoá tài khoản | Bắt buộc chuyển giao trước (CANON: Tuấn Kiệt phải chuyển giao ở Phú Mỹ Hưng) |
| 6 | Người dùng ở 10 CLB | `GET /me/clubs` vẫn trả trong 1 lần gọi; giới hạn 50 CLB `active` mỗi người |
| 7 | Tạo CLB trùng tên trong cùng khu vực | Cho phép; `slug` thêm hậu tố |
| 8 | Lê Mai Trang nạp quỹ 150.000 ₫ lúc 09:12 trong khi vẫn đang chờ duyệt (CANON) | Mâu thuẫn, xem Q-03-04 **→ Đã xử lý (20/11): CANON đổi người nạp thành Thu Hà; người chưa vào CLB không được nạp quỹ.** |

**NFR riêng:** `GET /me/clubs` p95 < 200 ms (dùng một truy vấn gộp cho các bộ đếm); tìm CLB p95 < 300 ms với `pg_trgm` + `unaccent`; Scheduler cho yêu cầu hết hạn chạy mỗi giờ, sai lệch tối đa 1 giờ; mọi chuỗi giao diện đi qua ARB (NFR-09).

---

## 10. Tiêu chí chấp nhận

**UC-03-01**
1. **Given** Tuấn Kiệt có dữ liệu như CANON, **When** mở tab CLB, **Then** thấy 2 Đang quản lý, 1 Đã tham gia, 1 Chờ duyệt, 1 Lời mời; thẻ Smashers Q7 có huy hiệu "CLB chính" và badge "2 phiếu chi · 1 yêu cầu".
2. **Given** người dùng chưa ở CLB nào, **When** mở tab CLB, **Then** thấy màn trống có 3 lối tắt Tạo CLB · Tìm CLB · Quét QR.

**UC-03-02**
1. **Given** người dùng điền đủ 3 bước với chế độ Duyệt, **When** bấm Tạo CLB, **Then** có `clubs` với `join_mode='approval'`, người tạo là `chairman` duy nhất, có 1 `invites` loại `club` hết hạn sau 7 ngày, và app mở `club-invite`.
2. **Given** chưa chọn ngày chơi nào, **When** bấm Tiếp tục ở bước 2, **Then** bị chặn với thông báo "Chọn ít nhất 1 ngày chơi cố định"; gọi API trực tiếp thì trả `422 SCHEDULE_REQUIRED`.
3. **Given** gửi `POST /clubs` 2 lần cùng `Idempotency-Key`, **Then** chỉ có 1 CLB được tạo.

**UC-03-04**
1. **Given** Phúc An mở `/c/Q7SMSH` (chế độ Duyệt), **When** gửi yêu cầu kèm lời nhắn, **Then** có `club_join_requests` `pending` với `invite_id` của mã Q7SMSH và `expires_at = 03/12/2026`.
2. **Given** Phúc An đã có yêu cầu `pending`, **When** gửi thêm lần nữa, **Then** trả `409 JOIN_REQUEST_EXISTS`.
3. **Given** khách chưa đăng nhập, **When** xem trang công khai, **Then** response không có danh sách thành viên, SĐT hay số dư quỹ chi tiết.

**UC-03-05**
1. **Given** yêu cầu của Lê Mai Trang đang `pending`, **When** Lan Ngọc bấm Duyệt, **Then** Lê Mai Trang trở thành `member` `active`, số thành viên tăng từ 24 lên 25, và có audit `member.request.approve` do Lan Ngọc thực hiện.
2. **Given** Lan Ngọc đã duyệt, **When** Minh Hoàng bấm Duyệt cùng yêu cầu đó, **Then** trả `409 JOIN_REQUEST_NOT_PENDING`.
3. **Given** Tuấn Kiệt (Ban chuyên môn, không có `members.approve`), **When** gọi `:approve`, **Then** trả `403 PERMISSION_DENIED`.

**UC-03-06**
1. **Given** yêu cầu vào CLB Rạch Miễu Weekend đang `pending`, **When** Tuấn Kiệt bấm Rút yêu cầu, **Then** `status='withdrawn'` và thẻ biến khỏi nhóm Chờ duyệt.
2. **Given** lời mời của Khánh Linh vào Smash Đêm Bình Thạnh, **When** Tuấn Kiệt bấm Chấp nhận, **Then** Tuấn Kiệt là `member` `active` của CLB đó mà không qua bước duyệt, và thẻ chuyển sang nhóm Đã tham gia.

**UC-03-07**
1. **Given** Tuấn Kiệt mở Smashers Q7, **Then** thấy 24 thành viên, quỹ 3.450.000 ₫, 4 buổi/tuần, Elo trung bình 1.398, thẻ buổi tối nay 7/8.
2. **Given** Hải Nam (Thành viên, không có quyền quản trị), **When** mở cùng trang, **Then** không có khối Quản trị.

**UC-03-08**
1. **Given** Smashers Q7, **When** mở tab Thành viên, **Then** bộ đếm là 1 Chủ nhiệm · 1 Thủ quỹ · 2 Ban chuyên môn · 20 Thành viên.
2. **Given** Hải Nam (Thành viên), **When** xem dòng Lê Quốc Anh, **Then** thấy chip "bị hạn chế" nhưng không thấy "350.000 ₫"; chip lọc "Đang nợ" bị ẩn.
3. **Given** Tuấn Kiệt gõ "quoc anh" (không dấu), **Then** kết quả có Lê Quốc Anh.

**UC-03-09**
1. **Given** Minh Quân có slot ở buổi Thứ 7 22/11, **When** rời CLB, **Then** `status='left'`, đăng ký buổi 22/11 bị huỷ không mất phí, và có audit `member.leave`.
2. **Given** Minh Hoàng là Chủ nhiệm, **When** chọn Rời CLB, **Then** trả `409 CHAIRMAN_MUST_TRANSFER`.
3. **Given** Chủ nhiệm mời Văn Đức ra kèm cấm, **When** Văn Đức mở lại `/c/Q7SMSH`, **Then** trả `403 MEMBER_BANNED`.

**UC-03-10**
1. **Given** CLB chính là Smashers Q7, **When** đặt Hội Cầu Lông IT SG làm CLB chính, **Then** chỉ còn 1 dòng `is_primary=true` (IT SG), và Trang chủ hiển thị IT SG.
2. **Given** CLB mà người dùng đã rời, **When** gọi `PUT /me/primary-club`, **Then** trả `403 NOT_A_MEMBER`.

**UC-03-11**
1. **Given** Smashers Q7 ở chế độ Duyệt, **When** Minh Hoàng đổi sang Chỉ mời, **Then** `listed=false`, CLB biến khỏi kết quả tìm kiếm, và có audit `club.update` với `before.join_mode='approval'`.
2. **Given** hai thiết bị cùng sửa ở `version=3`, **When** thiết bị thứ hai lưu, **Then** trả `412 VERSION_CONFLICT`.

---

## 11. Câu hỏi mở
| # | Câu hỏi | Đề xuất tạm |
|---|---|---|
| Q-03-01 | Smashers Q7 dùng gói Miễn phí với 24/20 thành viên, nhưng prototype vẫn cho duyệt Lê Mai Trang. Giới hạn là cứng hay mềm? | P0 mềm (chỉ cảnh báo). Khi F12 chạy thì chặn cứng thành viên mới (BR-03-15). Chốt cùng F12 |
| Q-03-02 | Giới hạn số CLB một người được làm Chủ nhiệm (đang đề xuất 5) và số CLB một người được tham gia (50)? | Chốt với PO |
| Q-03-03 | Thời gian chờ gửi lại yêu cầu sau khi bị từ chối (7 ngày) có hợp lý không? | Giữ 7 ngày, cho Chủ nhiệm cấu hình ở P2 |
| Q-03-04 | CANON: Lê Mai Trang nạp 150.000 ₫ (09:12) khi vẫn đang chờ duyệt. Người chưa vào CLB có được nạp quỹ không? Màn Stitch có nhắc "quỹ kích hoạt 200.000 ₫" | Không cho nạp khi chưa là thành viên. Sửa CANON: Lê Mai Trang được duyệt trước 09:12, hoặc bỏ giao dịch đó **→ Đã xử lý (20/11): CANON đổi người nạp thành Thu Hà; người chưa vào CLB không được nạp quỹ.** |
| Q-03-05 | Sau chuyển giao, gói Pro vẫn do người mua cũ trả tiền qua store. Có cần luồng chuyển người thanh toán không? | Giữ `purchaser_id`, nhắc Chủ nhiệm mới mua lại khi gói hết hạn. Chốt cùng F12 |
| Q-03-06 | Thành viên thường có được bấm "Chia sẻ" mã mời CLB hiện hành không (thẻ Hội IT SG có nút Chia sẻ)? | Cho chia sẻ **link trang công khai** khi CLB `listed`, không cho tạo mã (F10 BR-10-03) |
| Q-03-07 | Chủ nhiệm không hoạt động lâu (ví dụ 90 ngày) thì CLB có cơ chế khôi phục không? | P2: Thủ quỹ đề nghị, có hỗ trợ của đội vận hành |
| Q-03-08 | Màn 05 (Stitch) ghi sân Victoria Court, 42 thành viên, quỹ 200.000 ₫/tháng, trong khi CANON ghi Sân Tân Phong, 24 thành viên, 150.000 ₫/tháng | Theo CANON; màn 05 cần sửa |
