# F10 · Mời & QR

> **Ưu tiên:** P0 cho UC-10-01 đến UC-10-04. P1 cho UC-10-05 (deep link khi chưa cài app) và UC-10-06 (thống kê).
> **Liên kết:** [README](../README.md) · [USE-CASES](../USE-CASES.md#f10--mời--qr) · [ERD §9](../ERD.md#9-cộng-đồng-mời-thông-báo-gói-pro-kiểm-toán) (`invites`, `invite_redemptions`) · Kế thừa và chuẩn hoá từ [my-clubs-and-qr-invite](../../design/features/my-clubs-and-qr-invite.md) · Liên quan: [F03](F03-clubs-membership.md) (vào CLB), [F05](F05-sessions.md) (giữ slot, hàng chờ), [F04](F04-roles-audit.md) (permission key, audit), [F12](F12-billing-pro.md) (giới hạn gói)
>
> **Thuật ngữ:** QR "đăng ký vào trận" chính là QR **đăng ký vào buổi**. Người chơi giữ slot của buổi, rồi được ghép cặp ở `match-setup`. Một kèo lẻ 4 người là một buổi có 4 slot và 1 trận.

---

## 1. Mục tiêu & phạm vi

### 1.1 Mục tiêu
1. Thay việc nhắn Zalo rồi thêm tên tay bằng **một mã 6 ký tự kèm link và QR**. Người chơi tự giữ slot buổi, hoặc tự vào / xin vào CLB.
2. Một **máy quét dùng chung** (`invite/scan`) cho mọi QR của app, có thêm ô nhập mã tay.
3. Người tạo mã kiểm soát được mã: hạn dùng, đối tượng, khoảng Elo, số lượt, và **huỷ ngay** khi lỡ chia sẻ ra ngoài.

### 1.2 Trong / ngoài phạm vi
| Giai đoạn | Trong phạm vi |
|---|---|
| **P0** | Mã buổi (tự tạo khi tạo buổi, mã riêng cho từng ngày của buổi lặp lại) · mã CLB (tự tạo khi tạo CLB) · chia sẻ link, Zalo, Messenger, sao chép, hiển thị QR toàn màn hình · tạo mã mới, huỷ mã, cài đặt mã · quét camera, chọn ảnh QR từ thư viện, nhập mã tay · xem trước công khai · accept idempotent · rate-limit chống dò mã · audit |
| **P1** | Trang web dự phòng cùng deferred deep link (UC-10-05) · thống kê lượt quét và lượt dùng theo phễu (UC-10-06) · nhiều mã CLB cùng lúc (Pro) |
| **P2** | In poster A5 (prototype đã có nút "Poster", "In poster") · mã NFC · mời qua Zalo OA |

**Ngoài phạm vi:** QR thanh toán VietQR (F08, cùng máy quét nhưng do F08 xử lý); QR check-in tại sân (F05 UC-05-08); QR xác nhận kết quả trận (F06).

---

## 2. Actor & quyền
Permission key theo [F04 §2.2](F04-roles-audit.md#22-danh-mục-permission-key-và-ma-trận-vai-trò--permission).

| Actor | Permission key | Phạm vi trong F10 |
|---|---|---|
| Khách (chưa đăng nhập) | — | Quét QR bằng camera hệ điều hành, xem trước công khai `GET /invites/{code}`. Muốn accept thì phải đăng nhập |
| Người chơi | — (chỉ cần đăng nhập) | Quét, nhập mã, accept: giữ slot, vào hàng chờ, đăng ký vãng lai, vào CLB, gửi yêu cầu |
| Người tạo buổi | `session.invite` (◐: chỉ buổi do mình tạo) | Tạo, cài đặt, huỷ, tạo mới mã buổi của mình |
| Ban chuyên môn | `session.invite`, `members.invite` | Mọi mã buổi của CLB; mã CLB |
| Thủ quỹ | `members.invite` | Mã CLB |
| Chủ nhiệm | `session.invite`, `members.invite`, `club.update` | Mọi mã; đổi chế độ gia nhập và `listed` ngay trên màn mời |
| Hệ thống | — | Đánh dấu mã hết hạn, đếm lượt quét, thông báo |

---

## 3. Use case chi tiết

### UC-10-01 · Tạo / chia sẻ QR mời vào buổi (P0)
- **Mô tả:** Mỗi buổi giao lưu có một mã 6 ký tự, link `https://smashclub.app/s/<code>` và QR, để người chơi tự đăng ký slot.
- **Actor:** Ban chuyên môn, người tạo buổi (`session.invite`).
- **Tiền điều kiện:** Buổi có `status ∈ {open, full}` và chưa tới `registration_closes_at`.
- **Kích hoạt:** (a) Tạo buổi xong ở `session-create` thì tự chuyển sang `session-invite`, hiện "Buổi đã được tạo · Chia sẻ QR để mọi người đăng ký. Đã gửi thông báo tới 24 thành viên."; (b) `session-detail` → **Mời bằng QR**; (c) `profile/player` → **Mời vào kèo**.

**Luồng chính**
1. Khi buổi được tạo (F05 UC-05-02), server tạo luôn 1 `invites` với `target_type='session'`, `target_id = sessions.id`, `occurrence_date`, `created_by`. `audience`, `elo_min`, `elo_max`, `requires_approval` lấy theo buổi (BR-10-09). `expires_at` lấy theo `registration_closes_at`, nếu không có thì lấy `start_at`.
2. App gọi `GET /sessions/{id}/invite`. Màn hiện: nhãn "ĐANG MỞ ĐĂNG KÝ", "3 lượt quét", tên buổi "Giao lưu thường kỳ Thứ 5", "Thứ 5 19/11 · 19:30 – 21:30 · Sân Tân Phong · sân 3 & 4", "Còn 1/8 slot", đồng hồ đếm ngược "Đóng đăng ký lúc 18:30 hôm nay".
3. Khối mã: QR lớn, mã **8QXK2M** ("Chạm để sao chép", "Người chơi mở SmashClub → Quét QR → Nhập mã"), link `smashclub.app/s/8QXK2M`.
4. Chia sẻ: **Chia sẻ** (share sheet hệ điều hành) · **Zalo** · **Poster** (P2) · sao chép link. Nội dung chia sẻ: "Giao lưu thường kỳ Thứ 5 · 19:30 hôm nay · còn 1/8 slot · đăng ký: https://smashclub.app/s/8QXK2M".
5. **Hiển thị toàn màn hình:** QR ở độ sáng tối đa, giữ màn hình sáng, kèm "Quét để giữ slot · CLB Smashers Q7 · Còn 1/8 slot", dùng khi đứng ở sân.
6. Buổi lặp lại hằng tuần: có thanh "Chọn ngày" (Tối nay Thứ 5 19/11 · 19:30 · còn 1/8; Buổi sau Thứ 7 22/11 · 07:00 · còn 5/8). Mỗi ngày có QR và mã riêng (`R4TW7N` cho Thứ 7 22/11), kèm ghi chú "Mỗi ngày có QR và mã riêng, người quét đăng ký đúng buổi đó".

**Ngoại lệ:** A1 buổi chưa có mã (dữ liệu cũ) → `GET` tự tạo mã. E1 không có quyền → `PERMISSION_DENIED`, nút "Mời bằng QR" bị ẩn. E2 buổi `cancelled` hoặc `finished` → `INVITE_EXPIRED` với `details.reason='closed'`; màn hiện "Buổi đã đóng". E3 offline → hiện QR đã cache (link không đổi) kèm nhãn "Thống kê có thể chưa cập nhật".
- **Hậu điều kiện:** Có đúng 1 mã đang hoạt động cho ngày buổi đó (gói Miễn phí, BR-10-17).
- **Quy tắc:** BR-10-01, 02, 03, 04, 09, 16, 17. **Màn hình:** `sessions/session-invite.html` · `/sessions/:id/invite`. **API:** `GET /sessions/{id}/invite`, `POST /sessions/{id}/invites`.

### UC-10-02 · Tạo / chia sẻ QR mời vào CLB (P0)
- **Mô tả:** Mã CLB kèm link `https://smashclub.app/c/<code>` và QR. Mỗi người quét sẽ vào ngay, hoặc gửi yêu cầu theo chế độ gia nhập.
- **Actor:** Chủ nhiệm, hoặc người có `members.invite` (mặc định cả Thủ quỹ và Ban chuyên môn).
- **Tiền điều kiện:** CLB chưa giải tán.
- **Kích hoạt:** Tạo CLB xong (F03 UC-03-02) · `club/club` → "Mời thành viên" · `club/members` → "Mời bằng QR" · nút **Mời** trên thẻ ở `club/clubs`.

**Luồng chính**
1. `GET /clubs/{id}/invite` trả mã đang hoạt động: **Q7SMSH**, link `smashclub.app/c/Q7SMSH`, chế độ "Duyệt · cần được duyệt".
2. Màn hiện QR, mã (chạm để sao chép), link, các nút chia sẻ (Zalo · Messenger · Khác), và 4 chỉ số: Thành viên 24 · **Đã dùng 5 lần** (không giới hạn) · **Hết hạn 26/11/2026** (còn 7 ngày) · **Chờ duyệt 1 yêu cầu** ("Lê Mai Trang ›" → `club/members?f=pending`).
3. Có dòng: "QR chỉ chứa link, không chứa dữ liệu cá nhân. Mọi thao tác tạo mã, huỷ mã, duyệt và từ chối đều được ghi vào nhật ký kiểm toán."
4. Có nút **Lưu ảnh** (lưu PNG có logo CLB và mã) và **In poster** (P2).

**Ngoại lệ:** A1 vừa tạo CLB (`?new=1`) → banner "CLB đã được tạo 🎉". A2 mã hiện tại đã hết hạn → hiện "Mã đã hết hạn" kèm nút **Tạo mã mới**. E1 không có `members.invite` → `PERMISSION_DENIED`; Thành viên thường chỉ chia sẻ được link trang công khai khi CLB có `listed=true` (BR-10-03).
- **Quy tắc:** BR-10-01, 02, 03, 05, 07, 17. **Màn hình:** `club/club-invite.html` · `/clubs/:id/invite`. **API:** `GET /clubs/{id}/invite`, `POST /clubs/{id}/invites`.

### UC-10-03 · Tạo mã mới / huỷ mã / cài đặt mã (P0)
- **Mô tả:** Người tạo mã (hoặc người có quyền tương đương) đổi cài đặt, tạo mã mới để vô hiệu mã cũ, hoặc huỷ hẳn mã.
- **Actor:** Người có `session.invite` (mã buổi) hoặc `members.invite` (mã CLB).
- **Kích hoạt:** Nút **Mã mới** ở đầu màn; khối "Lỡ chia sẻ ra ngoài? Tạo mã mới để huỷ ngay mã và QR cũ"; khối "Cài đặt mã mời".

**Luồng chính, tạo mã mới (regenerate)**
1. Bấm **Tạo mã mới** → hộp xác nhận. Với buổi: "Mã 8QXK2M và mọi ảnh QR đã chia sẻ sẽ ngừng hoạt động ngay. Người đã đăng ký qua mã cũ vẫn giữ slot." Với CLB: "Mã cũ Q7SMSH sẽ ngừng hoạt động ngay… Yêu cầu đang chờ duyệt vẫn giữ nguyên." Kèm dòng "Giữ nguyên cài đặt đối tượng, Elo và hạn đăng ký".
2. `POST /invites/{id}:regenerate`. Trong 1 transaction, server đặt `revoked_at=now()` cho mã cũ, tạo mã mới cùng cài đặt (`uses=0`, `scans=0`), và ghi audit `invite.regenerate` (`before.code`, `after.code`).
3. App chạy hiệu ứng đổi từng ký tự, rồi cập nhật QR và link.

**Luồng chính, cài đặt mã**
| Cài đặt | Mã buổi | Mã CLB | Lưu vào |
|---|---|---|---|
| Đối tượng | Thành viên CLB · Thành viên + khách | — | `invites.audience` và `sessions.audience` (BR-10-09) |
| Khoảng Elo cho khách | Tối thiểu / tối đa (ví dụ 1.250 – 1.650); ghi chú "Thành viên CLB không bị giới hạn Elo. Quản trị vẫn có thể thêm tay." | Theo `clubs.elo_min/max` | `invites.elo_min/max` |
| Hạn | Giờ cố định (18:30) · 1 giờ trước · Khi bắt đầu | 24 giờ · 7 ngày · 30 ngày · Không hết hạn | `invites.expires_at` (buổi: thêm `sessions.registration_closes_at`) |
| Số lượt tối đa | — (giới hạn bởi số slot) | Không giới hạn · 10 · 25 · 50 (đếm cả lượt gửi yêu cầu) | `invites.max_uses` |
| Hàng chờ khi hết slot | Bật / tắt ("Tối đa 4 người, tự đôn lên khi có người huỷ") | — | `sessions.allow_waitlist` |
| Duyệt khách vãng lai | Bật / tắt ("Khách ngoài CLB cần bạn duyệt trước khi giữ slot") | — | `invites.requires_approval`, `sessions.guests_need_approval` |
| Chế độ gia nhập | — | Mở · Duyệt · Chỉ mời | `clubs.join_mode` (cần `club.update`) |
| Hiện trong tìm kiếm | — | Bật / tắt | `clubs.listed` (cần `club.update`) |

1. Mỗi lần đổi, app gọi `PATCH /invites/{id}` (debounce 600 ms) và hiện "Đã lưu". Server ghi audit `invite.settings.change` (gộp các thay đổi trong 60 giây thành 1 bản ghi).

**Luồng chính, huỷ mã:** Trong menu ⋯ chọn **Huỷ mã** → `DELETE /invites/{id}` → `revoked_at`, audit `invite.revoke`. Màn hiện trạng thái "Chưa có mã đang hoạt động", kèm nút **Tạo mã**.

**Ngoại lệ**
| Mã | Tình huống | Xử lý | Lỗi API |
|---|---|---|---|
| E1 | `elo_min > elo_max`, hoặc Elo ngoài khoảng 800–2.400 | Báo lỗi tại trường | `VALIDATION_ERROR` (422) |
| E2 | Hạn của mã buổi đặt sau `start_at` | Chặn: "Hạn đăng ký phải trước giờ bắt đầu" | `VALIDATION_ERROR` |
| E3 | Hạ `max_uses` xuống thấp hơn `uses` hiện tại | Chặn | `VALIDATION_ERROR` |
| E4 | Đổi chế độ gia nhập khi không có `club.update` | Khối này chỉ đọc | `PERMISSION_DENIED` (403) |
| E5 | Gói Miễn phí tạo mã CLB thứ hai khi mã đầu còn hoạt động | Gợi ý "Tạo mã mới" (thay thế) hoặc nâng cấp | `PLAN_FEATURE_REQUIRED` (402) |
| E6 | Người khác vừa regenerate | Tải lại màn, hiện mã mới | `INVITE_EXPIRED` (410, `reason='revoked'`) |

- **Hậu điều kiện:** Mã cũ (nếu có) không còn dùng được. Slot đã giữ và yêu cầu đang chờ không đổi.
- **Quy tắc:** BR-10-05, 06, 09, 17, 18. **Màn hình:** `club/club-invite.html`, `sessions/session-invite.html`. **API:** `PATCH /invites/{id}`, `POST /invites/{id}:regenerate`, `DELETE /invites/{id}`.

### UC-10-04 · Quét QR / nhập mã (P0)
- **Mô tả:** Mở mã bằng camera trong app, ảnh QR trong thư viện, camera hệ điều hành (deep link), hoặc nhập tay 6 ký tự. Sau đó chuyển tới đúng trang đích và thực hiện accept.
- **Actor:** Khách, Người chơi.
- **Kích hoạt:** Nút **Quét QR** ở header Trang chủ và `club/clubs`; ô "Có mã mời?" ở `club/club-discover`; onboarding bước 3; mở link `/s/<code>` hoặc `/c/<code>`.

**Luồng chính (quét)**
1. `invite/scan` (nền tối, toàn màn hình): "Quét mã QR · Buổi giao lưu hoặc lời mời vào CLB". Có nút đèn flash, "Chọn ảnh QR từ thư viện", ô "Hoặc nhập mã 6 ký tự · Không có chữ O, I, số 0, 1".
2. App xin quyền camera (lần đầu) rồi giải mã QR. Chỉ chấp nhận URL dạng `https://smashclub.app/(s|c)/<code>` (BR-10-19).
3. App gọi `GET /invites/{code}` (xem trước công khai). Server tăng `scans` theo BR-10-15 và ghi `invite_redemptions` với `result='scanned'` (`user_id` có thể NULL).
4. Điều hướng theo `target_type`: `session` → `sessions/session-join` (`/s/:code`); `club` → `club/club-join` (`/c/:code`, xem F03 UC-03-04).

**Luồng chính (trang đích buổi `session-join`, góc nhìn khách Gia Bảo)**
5. Thẻ người mời: "Minh Hoàng · Chủ nhiệm mời bạn đăng ký" · mã 8QXK2M.
6. Thông tin buổi: CLB Smashers Q7 · Giao lưu thường kỳ Thứ 5 · Thứ Năm 19/11 · 19:30 – 21:30 · Sân 3 & 4, Tân Phong · Q7. Buổi lặp lại thì có thêm "Chọn ngày đăng ký" (Tối nay · Thứ 7 22/11).
7. Khối Slot 7/8 và "Điều kiện đăng ký" (đối tượng, khoảng Elo, hạn 18:30). Khối **Chi phí dự kiến**: sân 2 sân × 2 giờ × 120.000 = 480.000 ₫ · Cầu Yonex AS40 và nước 190.000 ₫ · Quỹ CLB bù − 150.000 ₫ · Chia 8 slot: 520.000 / 8 = **65.000 ₫ mỗi người**. Kèm các ghi chú "Chưa trừ tiền khi giữ slot. Sau buổi, chi phí chia theo người đã check-in", "Trừ vào số dư của bạn trong quỹ, hoặc trả qua VietQR", "Huỷ trước 4 tiếng (trước 15:30 hôm nay) thì không mất phí".
8. Bấm **Giữ slot** → `POST /invites/{code}/accept` với `{occurrence_date?, message?}` kèm `Idempotency-Key`.
9. Server (BR-10-08, BR-10-12): khoá dòng `sessions` (`FOR UPDATE`) → kiểm tra theo thứ tự ở BR-10-08 → tạo `session_registrations` với `source='invite'`, `invite_id`, `status='registered'`, `slot_no` → tăng `invites.uses` → ghi `invite_redemptions.result='registered'`.
10. App hiện "Bạn đã giữ slot #8". Người tạo mã nhận thông báo "Gia Bảo đăng ký slot #8 qua QR" (CANON: "Văn Đức đăng ký slot #7 qua QR, lúc 14:05"). Màn `session-invite` hiện "+1 đăng ký".

**Luồng thay thế / ngoại lệ (accept mã buổi)**
| Mã | Tình huống | Kết quả | Lỗi API / `result` |
|---|---|---|---|
| A1 | Hết slot, `allow_waitlist` bật, hàng chờ < 4 | Vào hàng chờ FIFO, `waitlist_pos`. Có người huỷ thì tự đôn lên và được thông báo (F05 UC-05-06) | 200, `status='waitlisted'` / `waitlisted` |
| A2 | Khách ngoài CLB, buổi `members_and_guests`, bật duyệt khách | Sheet "Đăng ký vãng lai": thẻ khách (Vàng II · Elo 1.380 · trong khoảng 1.250 – 1.650), lời nhắn tuỳ chọn → `pending_approval` | 200 / `requested` |
| A3 | Đã đăng ký rồi (ví dụ Tuấn Kiệt, `?state=registered`) | "Bạn đã có slot #4", kèm nút **Huỷ** (miễn phí nếu còn hơn 4 giờ) | 200 idempotent, trả đăng ký sẵn có |
| A4 | Buổi chỉ cho thành viên, người quét chưa vào CLB | "Tham gia CLB để đăng ký" → `club-join` | `SESSION_MEMBERS_ONLY` (403) |
| A5 | Chưa đăng nhập | Đăng nhập xong quay lại đúng `/s/8QXK2M`, giữ ngày đã chọn | 401 `AUTH_REQUIRED` |
| E1 | Hết slot và hàng chờ đầy (4/4) hoặc hàng chờ tắt | "Buổi đã đủ người" | `SESSION_FULL` / `WAITLIST_FULL` (409) |
| E2 | Elo ngoài khoảng 1.250–1.650 (khách) | Nêu rõ lý do: "Elo của bạn 1.200, buổi nhận 1.250–1.650". Quản trị vẫn thêm tay được | `ELO_OUT_OF_RANGE` (422) / `rejected_elo` |
| E3 | Đang nợ quá hạn (Lê Quốc Anh) | Chặn, kèm link "Thanh toán 350.000 ₫" → `wallet/topup` | `MEMBER_HAS_DEBT` (409) / `rejected_debt` |
| E4 | Mã hết hạn, đã đóng đăng ký, hoặc bị huỷ | Màn "Mã 8QXK2M đã hết hạn · Buổi đã đóng đăng ký lúc 18:30, hoặc chủ nhiệm đã tạo mã mới…", kèm "Nhắn chủ nhiệm Minh Hoàng" | `INVITE_EXPIRED` (410, `reason ∈ {expired, revoked, closed}`) / `expired` |
| E5 | Mã không tồn tại | "Không tìm thấy mã. Kiểm tra lại 6 ký tự" | `INVITE_NOT_FOUND` (404) |
| E6 | Tra mã quá 10 lần/phút/IP | "Thử lại sau ít phút" | `RATE_LIMITED` (429) |
| E7 | Bị cấm khỏi CLB | Thông báo chung | `MEMBER_BANNED` (403) |

**Luồng thay thế / ngoại lệ (nhập và quét)**
| Mã | Tình huống | Xử lý |
|---|---|---|
| S1 | QR không phải của SmashClub (URL khác, VietQR) | VietQR thì chuyển F08. Còn lại: "Mã QR này không thuộc SmashClub" |
| S2 | Từ chối quyền camera | Hiện hướng dẫn mở Cài đặt, vẫn dùng được ô nhập mã và chọn ảnh |
| S3 | Nhập chữ thường hoặc có khoảng trắng | Tự đổi sang in hoa, bỏ khoảng trắng |
| S4 | Nhập ký tự ngoài bảng (O, I, 0, 1) | Ô nhập rung, báo "Mã không có chữ O, I, số 0, 1" |
| S5 | Offline | "Cần kết nối mạng để mở mã" và giữ lại mã đã nhập |

- **Hậu điều kiện:** Có bản ghi `invite_redemptions`. Nếu accept thành công thì có `session_registrations` (hoặc `club_join_requests` / `club_members` với mã CLB, theo F03).
- **Quy tắc:** BR-10-08 đến BR-10-15, BR-10-19. **Màn hình:** `invite/scan.html`, `sessions/session-join.html`, `club/club-join.html` · `/scan`, `/s/:code`, `/c/:code`. **API:** `GET /invites/{code}`, `POST /invites/{code}/accept`.

### UC-10-05 · Mở deep link khi chưa cài app (P1)
- **Mô tả:** Người nhận chưa cài app bấm link hoặc quét bằng camera điện thoại. Họ thấy trang web dự phòng, cài app, rồi mở lần đầu là vào đúng trang đích.
- **Actor:** Khách. **Kích hoạt:** Mở `https://smashclub.app/s/<code>` hoặc `/c/<code>` trên máy chưa cài app.

**Luồng chính**
1. Hệ điều hành không tìm thấy app khớp Universal Links / App Links → mở trình duyệt.
2. Server render trang landing (SSR, `noindex`) gồm dữ liệu xem trước tối thiểu như `GET /invites/{code}` (BR-10-14), nút **Tải trên CH Play** / **App Store**, và nút **Đã có app? Mở**.
3. Android: link CH Play mang `referrer=invite_code%3D<code>`. Lần mở đầu, app đọc Play Install Referrer để lấy mã.
4. iOS: trang landing có nút "Sao chép mã và tải app" (người dùng chủ động chạm). Lần mở đầu, app hỏi quyền dán và đọc clipboard nếu nội dung khớp `SMASHCLUB:<code>`.
5. Mở app lần đầu: onboarding (F01). Tới bước "Tham gia CLB" (UC-01-05), app điền sẵn mã và mở thẳng `/s/<code>` hoặc `/c/<code>`.

**Ngoại lệ:** A1 không lấy được mã (iOS từ chối dán) → bước "Tham gia CLB" hiện ô nhập mã 6 ký tự. E1 mã hết hạn trong lúc cài app → màn E4 của UC-10-04. E2 trình duyệt trong Zalo chặn chuyển sang store → trang landing hiện hướng dẫn "Mở bằng trình duyệt".
- **Quy tắc:** BR-10-02, BR-10-14, BR-10-20. **Màn hình:** web landing (ngoài prototype), `onboarding/join-club`. **API:** `GET /invites/{code}` (dùng chung), `/.well-known/apple-app-site-association`, `/.well-known/assetlinks.json`.

### UC-10-06 · Xem thống kê lượt quét / dùng mã (P1)
- **Mô tả:** Người tạo mã xem phễu: lượt quét → đăng ký / gửi yêu cầu → bị chặn (lý do).
- **Actor:** Người có `session.invite` / `members.invite` với mã đó.
- **Kích hoạt:** Khối "Hoạt động của mã" ở `session-invite` (Lượt quét **3** · Đăng ký **1** · Slot còn **1/8**), hoặc các chỉ số ở `club-invite` (Đã dùng **5** lần).

**Luồng chính**
1. `GET /invites/{id}/stats` trả `scans`, `uses`, số theo từng `invite_redemptions.result` (`registered`, `waitlisted`, `requested`, `joined`, `rejected_elo`, `rejected_debt`, `expired`), và biểu đồ theo giờ hoặc ngày.
2. App cập nhật realtime ("+1 đăng ký") qua kênh `invite:{id}`.
3. Chạm "Đăng ký" → danh sách người đăng ký qua mã này (chỉ thành viên CLB, hoặc khách đã đăng ký; không lộ người chỉ quét).

**Ngoại lệ:** A1 mã đã được tạo lại → thống kê tách theo từng mã; có tab "Mã cũ" để xem tổng. E1 không có quyền → `PERMISSION_DENIED`.
- **Quy tắc:** BR-10-15. **Màn hình:** `sessions/session-invite.html`, `club/club-invite.html`. **API:** `GET /invites/{id}/stats`.

---

## 4. Quy tắc nghiệp vụ
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-10-01 | Mã gồm **6 ký tự** lấy ngẫu nhiên (CSPRNG) từ bảng 32 ký tự `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`, tức 32⁶ ≈ 1,07 tỷ tổ hợp. `UNIQUE (code)` trên mọi mã, kể cả mã đã huỷ (I-10). Trùng thì sinh lại (tối đa 5 lần) | Dễ đọc, khó dò |
| BR-10-02 | QR **chỉ chứa link** `https://smashclub.app/s/<code>` (buổi) hoặc `/c/<code>` (CLB), không chứa dữ liệu cá nhân. Domain hiện là placeholder, lấy từ cấu hình | Quyền riêng tư; đổi domain không phải sửa code |
| BR-10-03 | Mã buổi do người có `session.invite` tạo; mã CLB do người có `members.invite` tạo. Thành viên thường không tạo được mã; khi CLB `listed=true` thì họ chia sẻ được link trang công khai | F04 §2.2 |
| BR-10-04 | Mỗi buổi được tạo tự động 1 mã khi tạo buổi. Mã hết hạn ở `registration_closes_at`, nếu không có thì ở `start_at`. Buổi `cancelled` hoặc `finished` thì mã hết hiệu lực ngay | Đúng thiết kế §4.1 |
| BR-10-05 | Mã CLB mặc định hết hạn sau **7 ngày** (tuỳ chọn 24 giờ, 7 ngày, 30 ngày, không hết hạn). `max_uses` mặc định không giới hạn (tuỳ chọn 10, 25, 50). `uses` đếm **cả lượt gửi yêu cầu**, không giảm khi yêu cầu bị rút hoặc bị từ chối | CANON: Q7SMSH hết hạn 26/11, đã dùng 5 lần |
| BR-10-06 | **Tạo mã mới** = trong 1 transaction, huỷ mã cũ (`revoked_at`) và tạo mã mới cùng cài đặt. Slot đã giữ, yêu cầu đang chờ và lịch sử redemptions của mã cũ giữ nguyên | Vô hiệu ngay QR đã lỡ chia sẻ |
| BR-10-07 | Mã CLB: `requires_approval` mặc định là `true` nếu `join_mode ∈ {approval, invite_only}` và là `false` nếu `join_mode='open'`. Với CLB **Chỉ mời**, người tạo mã có thể tắt duyệt (vào ngay). Với CLB **Duyệt**, không tắt được duyệt qua mã | Chế độ gia nhập là của CLB; mã chỉ nới lỏng cho CLB Chỉ mời |
| BR-10-08 | Thứ tự kiểm tra khi accept mã buổi: (1) mã tồn tại → (2) chưa hết hạn, chưa bị huỷ, buổi chưa đóng → (3) không bị cấm → (4) đối tượng (`club_members` / khách) → (5) nợ quá hạn (F04 BR-04-03, hoặc `standing='restricted'` khi chưa có ghi đè `session.register`) → (6) Elo (chỉ với khách) → (7) đã đăng ký? → (8) còn slot? → (9) hàng chờ | Trả lỗi rõ ràng, dễ kiểm thử |
| BR-10-09 | Với mã buổi, các thiết lập "Đối tượng", "Khoảng Elo", "Hạn đăng ký", "Hàng chờ", "Duyệt khách" là **thuộc tính của buổi** (`sessions`). Mã sao chép các giá trị đó, và mỗi lần đổi trên màn mời thì server cập nhật **cả hai** trong 1 transaction. Ánh xạ `sessions.audience` → `invites.audience`: `club_members` → `club_members`, `members_and_guests` → `members_and_guests`, `public` → `public` | Một nguồn sự thật cho F05 (xem Q-10-01) |
| BR-10-10 | Khoảng Elo chỉ áp cho **khách ngoài CLB**. Thành viên CLB không bị giới hạn. Ban chuyên môn vẫn thêm tay được (`session.roster.manage`) | Đúng màn `session-invite` |
| BR-10-11 | Hàng chờ FIFO, tối đa `sessions.waitlist_max` (4). Có người huỷ thì người đầu hàng chờ tự được đôn lên (F05) | CANON |
| BR-10-12 | `POST /invites/{code}/accept` **idempotent** theo (`user_id`, `invite`, `occurrence_date`) và `Idempotency-Key`. Giữ slot trong transaction có `SELECT … FOR UPDATE` trên `sessions`, cộng với I-04, nên không bao giờ vượt `capacity` | NFR-08 |
| BR-10-13 | Rate-limit: tra mã (`GET` / `POST /invites/{code}`) tối đa **10 lần/phút/IP** (I-10) và 30 lần/giờ/người dùng. Sai mã 20 lần trong 1 giờ → khoá tra mã 1 giờ với IP hoặc người dùng đó | Chống dò mã |
| BR-10-14 | Xem trước công khai chỉ gồm: tên buổi hoặc CLB, monogram, thời gian, sân (tên, quận), số slot còn, chi phí dự kiến / người, tên và vai trò người mời, chế độ gia nhập, số thành viên, Elo trung bình. **Không** trả danh sách người đăng ký, SĐT, số dư quỹ chi tiết | NFR-06 |
| BR-10-15 | `scans` tăng một lần cho mỗi (người dùng, hoặc IP nếu ẩn danh) trong mỗi cửa sổ 10 phút. `uses` tăng khi `result ∈ {registered, waitlisted, requested, joined}`. Accept bị chặn (`rejected_*`, `expired`) chỉ ghi redemptions, không tăng `uses` | Số liệu không bị thổi phồng |
| BR-10-16 | Buổi lặp lại: mỗi **ngày** (`sessions` có `series_id`, mỗi buổi một dòng) có mã riêng, và `invites.occurrence_date` = ngày của buổi. Đăng ký theo mã ngày nào thì đúng buổi ngày đó | CANON: 8QXK2M (19/11), R4TW7N (22/11) |
| BR-10-17 | Gói Miễn phí: mỗi CLB có 1 mã CLB đang hoạt động, và mỗi buổi có 1 mã. Gói Pro: tối đa 10 mã CLB đang hoạt động cùng lúc (mã riêng cho từng kênh) | CANON: "mã QR không giới hạn" là tính năng Pro |
| BR-10-18 | Phải audit (F04 §4.4): `invite.create` (trừ mã tự tạo kèm buổi; hành động `session.create` đã được ghi ở F05), `invite.regenerate`, `invite.revoke`, `invite.settings.change`. Duyệt / từ chối yêu cầu đến từ mã được audit ở F03 | Thiết kế §4.3 |
| BR-10-19 | Chuẩn hoá mã nhập tay: bỏ khoảng trắng và dấu `-`, đổi in hoa. Ký tự ngoài bảng 32 ký tự thì từ chối ngay ở client. Máy quét chỉ nhận URL có host khớp cấu hình và path `/s/` hoặc `/c/` | Giảm lỗi, chống QR giả |
| BR-10-20 | Mã lấy từ deferred deep link (UC-10-05) có hiệu lực trong 24 giờ kể từ lần cài app. Mã luôn được kiểm tra lại với server, không tin dữ liệu từ clipboard hay referrer | An toàn |

---

## 5. Trạng thái & luồng

### 5.1 Vòng đời mã mời
Trạng thái được **suy ra**, không có cột riêng (xem §6.2): `active` khi `revoked_at IS NULL AND (expires_at IS NULL OR expires_at > now()) AND (max_uses IS NULL OR uses < max_uses)`.
```mermaid
stateDiagram-v2
  [*] --> active: Tạo kèm buổi, kèm CLB hoặc tạo tay
  active --> active: Đổi cài đặt
  active --> revoked: Tạo mã mới hoặc huỷ mã
  active --> expired: Quá expires_at hoặc buổi đóng
  active --> exhausted: uses đạt max_uses
  exhausted --> active: Tăng max_uses
  revoked --> [*]
  expired --> [*]
```

### 5.2 Quét và giữ slot
```mermaid
sequenceDiagram
  actor GB as Gia Bảo
  participant App
  participant API
  participant DB as PostgreSQL
  actor MH as Minh Hoàng
  GB->>App: Quét QR smashclub.app/s/8QXK2M
  App->>API: GET /invites/8QXK2M
  API->>DB: scans tăng 1, ghi redemption scanned
  API-->>App: Xem trước buổi, còn 1/8 slot, 65.000 mỗi người
  GB->>App: Bấm Giữ slot
  App->>API: POST /invites/8QXK2M/accept kèm Idempotency-Key
  API->>DB: BEGIN, SELECT sessions FOR UPDATE
  API->>DB: Kiểm tra theo BR-10-08
  API->>DB: INSERT session_registrations slot 8, source invite
  API->>DB: uses tăng 1, redemption registered, COMMIT
  API-->>App: 200 registered slot 8
  API-->>MH: Gia Bảo đăng ký slot 8 qua QR
```

### 5.3 Quyết định kết quả accept (mã buổi)
```mermaid
flowchart TD
  A[POST accept] --> B{Mã còn hiệu lực?}
  B -- Không --> X1[410 INVITE_EXPIRED]
  B -- Có --> C{Đủ điều kiện đối tượng?}
  C -- Không --> X2[403 SESSION_MEMBERS_ONLY]
  C -- Có --> D{Đang nợ quá hạn?}
  D -- Có --> X3[409 MEMBER_HAS_DEBT]
  D -- Không --> E{Khách và Elo ngoài khoảng?}
  E -- Có --> X4[422 ELO_OUT_OF_RANGE]
  E -- Không --> F{Đã có đăng ký?}
  F -- Có --> R0[200 trả đăng ký sẵn có]
  F -- Không --> G{Khách và cần duyệt?}
  G -- Có --> R1[pending_approval]
  G -- Không --> H{Còn slot?}
  H -- Có --> R2[registered]
  H -- Không --> I{Hàng chờ bật và dưới 4?}
  I -- Có --> R3[waitlisted]
  I -- Không --> X5[409 SESSION_FULL]
```

### 5.4 Deferred deep link
```mermaid
sequenceDiagram
  actor K as Khách
  participant Web as Trang landing
  participant Store as CH Play hoặc App Store
  participant App
  participant API
  K->>Web: Mở smashclub.app/c/Q7SMSH
  Web->>API: GET /invites/Q7SMSH
  API-->>Web: Xem trước tối thiểu
  K->>Store: Bấm Tải app, referrer chứa mã
  Store-->>K: Cài đặt xong
  K->>App: Mở app lần đầu
  App->>App: Đọc Install Referrer hoặc clipboard
  App->>API: GET /invites/Q7SMSH
  API-->>App: Còn hiệu lực
  App-->>K: Onboarding rồi mở club-join
```

---

## 6. Dữ liệu

### 6.1 Bảng dùng tới
| Bảng | Field quan trọng | Ghi chú |
|---|---|---|
| `invites` | `code`, `target_type` (`session` / `club`), `target_id`, `occurrence_date`, `created_by`, `audience` (`club_members` / `members_and_guests` / `public`), `requires_approval`, `elo_min`, `elo_max`, `max_uses`, `uses`, `scans`, `expires_at`, `revoked_at` | I-10 |
| `invite_redemptions` | `invite_id`, `user_id` (NULL = quét ẩn danh), `result` (`scanned`, `registered`, `waitlisted`, `requested`, `joined`, `rejected_elo`, `rejected_debt`, `expired`) | Nguồn số liệu thống kê |
| `sessions` | `audience`, `elo_min`, `elo_max`, `allow_waitlist`, `waitlist_max`, `guests_need_approval`, `registration_closes_at`, `capacity`, `status`, `start_at` | F05 |
| `session_registrations` | `source='invite'`, `invite_id`, `is_guest`, `status`, `slot_no`, `waitlist_pos` | I-04 |
| `clubs` | `join_mode`, `listed`, `elo_min`, `elo_max` | F03 |
| `club_join_requests` | `invite_id` | Hiển thị "qua link mời của Bích Phương" (`invites.created_by`) |
| `club_members`, `charges` | `status`, `standing`; nợ quá hạn | BR-10-08 |
| `audit_logs` | xem BR-10-18 | F04 |

### 6.2 Số liệu dẫn xuất
| Số liệu | Công thức | Ví dụ CANON |
|---|---|---|
| Trạng thái mã | §5.1 | Q7SMSH `active` tới 26/11 |
| Slot còn | `capacity − COUNT(registrations WHERE status IN ('registered','checked_in'))` | 8 − 7 = 1 |
| Chi phí dự kiến / người | `(Σ session_expenses − fund_subsidy) / capacity` (trước buổi, chia theo slot), làm tròn lên bội số 1.000 ₫. Tất toán thật thì chia theo số người check-in (F05) | (670.000 − 150.000) / 8 = 65.000 ₫ |
| Hạn huỷ miễn phí | `start_at − club_finance_policies.cancel_free_hours` | 19:30 − 4 giờ = 15:30 |
| Tỉ lệ chuyển đổi | `uses / scans` | 1 / 3 ≈ 33% |
| Hiển thị link | `https://<domain>/<s\|c>/<code>` | `smashclub.app/s/8QXK2M` |

### 6.3 Đề xuất bổ sung ERD
| # | Đề xuất | Lý do |
|---|---|---|
| ERD-10-01 | Thống nhất enum `audience`: `sessions.audience` dùng `public`, còn `invites.audience` dùng `anyone`. Đề xuất dùng chung một enum `club_members \| members_and_guests \| public` | Tránh phải ánh xạ (BR-10-09) **→ Đã áp dụng ở ERD 1.1.** |
| ERD-10-02 | `invite_redemptions.result`: thêm `revoked`, `rejected_audience`, `rejected_full`, `rejected_banned`, `pending_approval` | Thống kê lý do bị chặn đầy đủ; tách huỷ mã với hết hạn |
| ERD-10-03 | `invite_redemptions`: thêm `ip_hash bytea` (HMAC IP, để khử trùng lượt quét ẩn danh) và `created_at` (đã có theo quy ước) | BR-10-15, không lưu IP thô |
| ERD-10-04 | `invites`: thêm `replaced_by uuid FK → invites` | Nối mã cũ và mã mới khi regenerate (UC-10-06 tab "Mã cũ") |
| ERD-10-05 | Partial unique `invites (target_type, target_id) WHERE revoked_at IS NULL` cho gói Miễn phí là ràng buộc ở service, không phải ở DB (Pro cho nhiều mã). Ghi rõ trong ERD §11 | BR-10-17 |
| ERD-10-06 | Bảng `deferred_links(id, code, platform, install_referrer, created_at, consumed_at)` (tuỳ chọn, P1) | Đo hiệu quả UC-10-05 |

---

## 7. API
| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/api/v1/sessions/{id}/invite?date=` | `session.invite` | Mã đang hoạt động của buổi (tự tạo nếu chưa có), kèm thống kê tóm tắt | `PERMISSION_DENIED`, `INVITE_EXPIRED` |
| POST | `/api/v1/sessions/{id}/invites` | `session.invite` | Tạo mã cho buổi hoặc cho một ngày của buổi lặp lại | `PLAN_FEATURE_REQUIRED`, `VALIDATION_ERROR` |
| GET | `/api/v1/clubs/{id}/invite` | `members.invite` | Mã CLB đang hoạt động | `PERMISSION_DENIED` |
| POST | `/api/v1/clubs/{id}/invites` | `members.invite` | Tạo mã CLB `{expires_in, max_uses, requires_approval}` | `PLAN_FEATURE_REQUIRED` |
| PATCH | `/api/v1/invites/{invite_id}` | Người tạo hoặc quyền tương ứng | Đổi cài đặt; với mã buổi thì cập nhật cả `sessions` (BR-10-09) | `VALIDATION_ERROR`, `PERMISSION_DENIED` |
| POST | `/api/v1/invites/{invite_id}:regenerate` | như trên | Huỷ mã cũ và tạo mã mới | `INVITE_EXPIRED` |
| DELETE | `/api/v1/invites/{invite_id}` | như trên | Huỷ mã | — |
| GET | `/api/v1/invites/{code}` | **Công khai** (rate-limit) | Xem trước tối thiểu, `target_type`, trạng thái của tôi (nếu đã đăng nhập: đã đăng ký, đã là thành viên…) | `INVITE_NOT_FOUND`, `INVITE_EXPIRED`, `RATE_LIMITED` |
| POST | `/api/v1/invites/{code}/accept` | Đăng nhập | Buổi: `{occurrence_date?, message?}`. CLB: `{message?, answers?}`. Header `Idempotency-Key` | `INVITE_EXPIRED`, `INVITE_MAX_USES`, `SESSION_MEMBERS_ONLY`, `MEMBER_HAS_DEBT`, `ELO_OUT_OF_RANGE`, `SESSION_FULL`, `WAITLIST_FULL`, `MEMBER_BANNED`, `ALREADY_MEMBER`, `JOIN_REQUEST_EXISTS`, `JOIN_REQUEST_COOLDOWN`, `PLAN_MEMBER_LIMIT`, `RATE_LIMITED` |
| GET | `/api/v1/invites/{invite_id}/stats` | Người tạo hoặc quyền tương ứng (P1) | Phễu và biểu đồ | `PERMISSION_DENIED` |

Response mẫu `GET /invites/8QXK2M` (khách chưa đăng nhập):
```json
{ "code": "8QXK2M", "target_type": "session", "status": "active",
  "session": { "title": "Giao lưu thường kỳ Thứ 5", "club": "CLB Smashers Q7",
    "start_at": "2026-11-19T19:30:00+07:00", "end_at": "2026-11-19T21:30:00+07:00",
    "venue": "Sân Tân Phong · sân 3 & 4", "slots_left": 1, "capacity": 8,
    "est_fee": 65000, "registration_closes_at": "2026-11-19T18:30:00+07:00",
    "guest_elo": [1250, 1650] },
  "inviter": { "name": "Minh Hoàng", "role": "chairman" }, "me": null }
```

---

## 8. Thông báo & sự kiện
| Sự kiện | Người nhận | `notifications.type` (`category`) |
|---|---|---|
| Có người đăng ký slot qua QR | Người tạo mã (gộp: tối đa 1 thông báo / 5 phút / buổi) | `session_registered_via_invite` (`session`) |
| Khách vãng lai xin giữ slot | Người tạo mã, Ban chuyên môn | `session_guest_request` (`session`), nút **Duyệt** / **Từ chối** |
| Được đôn từ hàng chờ | Người đó | `waitlist_promoted` (`session`), do F05 phát |
| Yêu cầu vào CLB qua mã | Người duyệt (F03) | `join_request` (`club`) |
| Mã sắp hết hạn (mã CLB, còn 24 giờ) | Người tạo mã | `invite_expiring` (`club`) |
| Mã bị tạo lại bởi người khác | Người tạo mã cũ | `invite_regenerated` (`club`) |

Realtime: kênh `invite:{id}` phát `scan` và `redeem {result}` để cập nhật "3 lượt quét", "+1 đăng ký" trên màn mời. Kênh `session:{id}` phát `slots` (F05).

---

## 9. Trường hợp biên & NFR riêng
| # | Trường hợp | Xử lý |
|---|---|---|
| 1 | 2 người quét cùng lúc khi chỉ còn 1 slot | Khoá dòng `sessions`. Người đến trước được `registered`, người sau `waitlisted` (hoặc `SESSION_FULL`) |
| 2 | Bấm Giữ slot 2 lần do mạng chậm | Cùng `Idempotency-Key`, nên trả cùng kết quả |
| 3 | Mã bị tạo lại khi người dùng đang ở trang đích | Accept trả `INVITE_EXPIRED` (`reason='revoked'`). App hiện màn hết hạn kèm "Nhắn chủ nhiệm" |
| 4 | Đúng 18:30:00, lúc đóng đăng ký | So sánh `now() >= expires_at` theo giờ server. Client chỉ hiển thị đếm ngược |
| 5 | Ảnh QR chụp màn hình bị mờ hoặc nghiêng | `mobile_scanner` có lấy nét tự động; sau 8 giây không đọc được thì gợi ý "Nhập mã 6 ký tự" |
| 6 | Người dùng đã là thành viên quét mã CLB | Trang đích hiện "Bạn đã là thành viên" (F03 A5), không ghi `uses` |
| 7 | Buổi bị huỷ sau khi đã đăng ký qua mã | F05 xử lý huỷ và hoàn tiền. Mã hết hiệu lực ngay |
| 8 | Domain đổi | Mã không đổi. Link cũ chuyển tiếp 301 sang domain mới |

**NFR riêng:**
- `GET /invites/{code}` p95 < 150 ms (cache Redis 30 giây cho phần không đổi; `slots_left` đọc trực tiếp).
- Quét tới khi hiện trang đích < 1,5 giây trên máy tầm trung.
- QR mức sửa lỗi M, kích thước tối thiểu 240 pt khi hiển thị toàn màn hình.
- Tương phản QR đạt AA (NFR-11).
- Toàn bộ chuỗi giao diện đi qua i18n (NFR-09).

---

## 10. Tiêu chí chấp nhận

**UC-10-01**
1. **Given** Tuấn Kiệt (Ban chuyên môn) tạo buổi "Giao lưu thường kỳ Thứ 5" đóng đăng ký 18:30, **When** tạo buổi xong, **Then** có đúng 1 `invites` với `target_type='session'`, mã 6 ký tự thuộc bảng 32 ký tự, `expires_at` = 19/11 18:30, và app mở `session-invite`.
2. **Given** buổi lặp lại có 2 ngày 19/11 và 22/11, **When** chọn "Buổi sau Thứ 7 22/11", **Then** QR và mã đổi sang `R4TW7N` với `occurrence_date = 2026-11-22`.
3. **Given** Hải Nam (Thành viên, không tạo buổi này), **When** gọi `GET /sessions/{id}/invite`, **Then** trả `403 PERMISSION_DENIED`.

**UC-10-02**
1. **Given** Smashers Q7 ở chế độ Duyệt, **When** Lan Ngọc mở `club-invite`, **Then** thấy mã Q7SMSH, "Đã dùng 5 lần", "Hết hạn 26/11/2026", "Chờ duyệt 1 yêu cầu".
2. **Given** CLB vừa được tạo, **Then** có 1 mã CLB `requires_approval` khớp `join_mode` theo BR-10-07, hết hạn sau 7 ngày.

**UC-10-03**
1. **Given** mã 8QXK2M đang hoạt động và Văn Đức đã đăng ký qua mã đó, **When** Tuấn Kiệt bấm "Huỷ mã cũ & tạo mới", **Then** 8QXK2M có `revoked_at`, có mã mới cùng `audience` và Elo, đăng ký của Văn Đức vẫn `registered`, và có audit `invite.regenerate`.
2. **Given** mã cũ đã bị huỷ, **When** khách mở `/s/8QXK2M`, **Then** trả `410 INVITE_EXPIRED` với `details.reason='revoked'`.
3. **Given** cài đặt Elo cho khách, **When** đặt tối thiểu 1.700 và tối đa 1.250, **Then** trả `422 VALIDATION_ERROR`.
4. **Given** gói Miễn phí đã có mã CLB đang hoạt động, **When** `POST /clubs/{id}/invites`, **Then** trả `402 PLAN_FEATURE_REQUIRED`.

**UC-10-04**
1. **Given** buổi còn 1/8 slot, **When** Gia Bảo (khách, Elo 1.380 như thẻ khách ở `session-join`) quét và bấm Giữ slot, **Then** có `session_registrations` `registered` với `slot_no=8`, `source='invite'`, `uses` tăng từ 1 lên 2, và Minh Hoàng nhận thông báo.
2. **Given** buổi đã 8/8 và hàng chờ 0/4, **When** người thứ 9 accept, **Then** nhận `status='waitlisted'` với `waitlist_pos=1`.
3. **Given** Lê Quốc Anh nợ 350.000 ₫, **When** accept mã buổi, **Then** trả `409 MEMBER_HAS_DEBT`, có link thanh toán 350.000 ₫, và redemption có `result='rejected_debt'`.
4. **Given** khách có Elo 1.200, **When** accept mã có khoảng 1.250–1.650, **Then** trả `422 ELO_OUT_OF_RANGE`.
5. **Given** 2 thiết bị accept cùng lúc khi còn 1 slot, **Then** đúng 1 người `registered`, người còn lại `waitlisted`; tổng `registered` không vượt 8.
6. **Given** một IP tra 11 mã khác nhau trong 1 phút, **Then** lần thứ 11 trả `429 RATE_LIMITED`.
7. **Given** người dùng nhập "q7s msh", **Then** app chuẩn hoá thành `Q7SMSH` và mở `club-join`.

---

## 11. Câu hỏi mở
| # | Câu hỏi | Đề xuất tạm |
|---|---|---|
| Q-10-01 | Cài đặt mã buổi (đối tượng, Elo, hạn, hàng chờ, duyệt khách) đang nằm ở **cả** `sessions` và `invites`. Nguồn sự thật là bên nào? | Coi `sessions` là nguồn sự thật. `invites` chỉ giữ bản sao để xem trước nhanh, cập nhật đồng bộ (BR-10-09). Về lâu dài có thể bỏ các cột trùng khỏi `invites` cho mã buổi |
| Q-10-02 | `invites.occurrence_date` cần làm gì khi mỗi ngày của buổi lặp lại đã là một dòng `sessions`? | Giữ để hiển thị và để mời trước cho ngày chưa sinh dòng `sessions` (job sinh buổi của F05). Chốt cùng F05 |
| Q-10-03 | Giới hạn mã của gói Miễn phí (1 mã CLB đang hoạt động) có quá chặt không? CANON chỉ ghi "mã QR không giới hạn" cho Pro | Chốt cùng F12 |
| Q-10-04 | CANON có 2 Elo khác nhau cho khách: Phúc An 1.385 (`club-join`), còn thẻ khách ở `session-join` hiện Elo 1.380 | Sửa prototype về một giá trị (khách Gia Bảo cần có Elo riêng trong CANON) |
| Q-10-05 | Thiết kế §4.1 ghi `status` (`active` / `revoked` / `expired`) là thuộc tính của mã, nhưng ERD không có cột này | Trạng thái được suy ra (§5.1), không thêm cột |
| Q-10-06 | Chi phí dự kiến chia theo `capacity` (8 slot), còn tất toán chia theo số người check-in. Khi buổi chưa đủ người thì con số dự kiến thấp hơn thực tế | Hiển thị thêm "có thể cao hơn nếu ít người check-in". Chốt cùng F05 |
| Q-10-07 | Tra mã có cần CAPTCHA khi bị nghi dò mã không? | Không ở MVP. Dùng rate-limit (BR-10-13) và theo dõi |
