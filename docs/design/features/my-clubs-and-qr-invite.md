# Tính năng: CLB của tôi + Mời / đăng ký bằng QR

Trạng thái: **đề xuất, đã dựng prototype** · 19/11/2026

## 1. Bài toán
1. **Không có nơi xem danh sách CLB.** Tab CLB đang mở thẳng vào Smashers Q7. Người dùng không thấy mình đang **quản lý** nhóm nào, **tham gia** nhóm nào, hay đang **chờ duyệt** ở đâu.
2. **Mời người vào buổi hoặc trận rất thủ công.** Hiện chủ nhiệm phải gửi tin Zalo, rồi tự thêm tên từng người. Cần một mã QR hoặc link để người chơi **tự đăng ký slot**, áp dụng cho cả buổi tối nay lẫn buổi lên lịch sau.
3. **Vào CLB cũng thủ công.** Cần 3 cách: **tìm kiếm** CLB, **quét QR** hoặc **nhập mã mời**. Mỗi CLB tự chọn **duyệt tay** hay **tự động vào**.

## 2. Thay đổi IA
- Tab **CLB** trên bottom nav dẫn tới `club/clubs.html` (CLB của tôi). Bấm vào một CLB thì mở `club/club.html` với các tab con như cũ. Nút quay lại từ trang CLB đưa về danh sách.
- Thêm nút **Quét QR** (`data-actions="scan"`) ở header Trang chủ và CLB của tôi. Nút này mở `invite/scan.html`, một máy quét dùng chung cho mọi loại QR của app.

| Route | Mục đích | Nav |
|---|---|---|
| `club/clubs.html` | CLB của tôi: Đang quản lý · Đã tham gia · Chờ duyệt · Lời mời | club |
| `club/club-create.html` | Tạo CLB: thông tin, khu vực, sân nhà, lịch, chế độ gia nhập | — |
| `club/club-invite.html` | QR, link và mã mời vào CLB, cùng cài đặt mời | — |
| `club/club-discover.html` | Tìm và khám phá CLB (gần tôi, theo trình độ, theo lịch) | — |
| `club/club-join.html` | Trang đích sau khi quét, bấm link hoặc chọn từ kết quả tìm kiếm: xem CLB và gửi yêu cầu hoặc vào ngay | — |
| `sessions/session-invite.html` | QR, link và mã đăng ký vào một buổi | — |
| `sessions/session-join.html` | Trang đích của QR buổi: xem buổi, đăng ký slot hoặc vào hàng chờ | — |
| `invite/scan.html` | Máy quét QR (camera), có thêm ô nhập mã thủ công | — |

**Lưu ý thuật ngữ.** Trong app, *buổi giao lưu (Session)* là thứ có slot để đăng ký; *trận (Match)* là các cặp đấu được ghép **trong** một buổi. Vì vậy QR **"đăng ký vào trận đấu"** chính là QR **đăng ký vào buổi**: người chơi giữ slot của buổi, sau đó được ghép cặp ở `match-setup`. Nếu cần một trận lẻ (kèo 4 người), đó là một buổi có 4 slot và 1 trận.

## 3. Luồng
```
J10 Mời vào buổi   session-create ─Tạo─▶ session-invite (QR) ──share/hiển thị──┐
                   session-detail ─"Mời bằng QR"─▶ session-invite                │
                                                                                ▼
                   [người chơi] scan / link ─▶ session-join ─Đăng ký─▶ (giữ slot | hàng chờ) ─▶ session-detail
J11 Mời vào CLB    clubs ─Tạo CLB─▶ club-create ─Tạo─▶ club-invite (QR)
                   club / members ─"Mời thành viên"─▶ club-invite
                   [người chơi] scan / link / mã ─▶ club-join ─▶ (vào ngay | gửi yêu cầu → Chờ duyệt) ─▶ clubs
J12 Tự tìm CLB     clubs ─Tìm CLB─▶ club-discover ─chọn─▶ club-join
J13 Duyệt yêu cầu  [quản trị] clubs / members ─"Yêu cầu tham gia"─▶ Duyệt | Từ chối  (có sẵn ở members.html)
```

## 4. Quy tắc nghiệp vụ
### 4.1 Mã mời (dùng chung cho buổi và CLB)
- Một mã mời gồm **code 6 ký tự** từ bảng 32 ký tự (bỏ các ký tự dễ nhầm 0/O, 1/I) và một **deep link** `https://smashclub.app/s/<code>` cho buổi hoặc `/c/<code>` cho CLB. Domain hiện tại chỉ là **placeholder**.
- QR chỉ chứa **link**, không chứa dữ liệu cá nhân. Quét bằng camera điện thoại thường: nếu đã cài app thì mở app qua Android App Links hoặc iOS Universal Links; nếu chưa thì mở trang web giới thiệu kèm nút tải từ CH Play.
- Thuộc tính của mã: `expires_at`, `max_uses` (tuỳ chọn), `uses`, `requires_approval`, `audience` (`club_members` | `anyone`), `elo_min` và `elo_max` (tuỳ chọn), `status` (`active` | `revoked` | `expired`).
- Quản trị có thể **Tạo mã mới**: mã cũ bị huỷ ngay, nên ảnh QR đã lỡ chia sẻ ra ngoài sẽ hết tác dụng.
- Mã **buổi** mặc định hết hạn khi buổi bắt đầu. Hạn đăng ký có thể đặt sớm hơn, ví dụ "đóng đăng ký lúc 18:30".
- Mã **CLB** mặc định hết hạn sau 7 ngày; có thể chọn 24h, 7 ngày, 30 ngày hoặc không hết hạn.

### 4.2 Đăng ký buổi qua QR
| Tình huống | Kết quả |
|---|---|
| Còn slot, người dùng đạt điều kiện | Giữ slot ngay, trạng thái `registered`. Hiện chi phí dự kiến/người |
| Hết slot | Vào **hàng chờ FIFO** (tối đa 4 người). Khi có người huỷ, người đầu hàng chờ được đôn lên và nhận thông báo |
| Buổi chỉ cho thành viên, người quét chưa thuộc CLB | Gợi ý: "Tham gia CLB để đăng ký" → `club-join`, **hoặc** đăng ký vãng lai nếu buổi cho phép khách |
| Elo ngoài khoảng 1.250–1.650 | Không cho đăng ký, nêu rõ lý do. Quản trị vẫn có thể thêm tay |
| Đang nợ quỹ quá hạn (ví dụ Lê Quốc Anh) | Chặn và kèm link "Thanh toán 350.000 ₫" → `topup` |
| Đã đăng ký rồi | Hiện "Bạn đã có slot #4" kèm nút Huỷ (miễn phí nếu còn hơn 4 giờ trước giờ đấu) |
| Mã hết hạn hoặc đã bị huỷ | Màn lỗi thân thiện kèm "Nhắn chủ nhiệm" |
| Buổi lặp lại hằng tuần | Chọn **ngày** muốn đăng ký: tối nay, Thứ 7 22/11, … (đăng ký cho buổi lên lịch sau) |

### 4.3 Vào CLB qua QR, mã hoặc tìm kiếm
- Chế độ gia nhập do CLB chọn khi tạo: **Mở** (vào ngay), **Duyệt** (gửi yêu cầu kèm lời nhắn, có thể thêm 1–2 câu hỏi), hoặc **Chỉ mời** (không hiện trong tìm kiếm, chỉ vào được bằng QR hoặc mã).
- Người chơi chỉ có một yêu cầu đang chờ cho mỗi CLB, và có thể rút lại yêu cầu.
- Người duyệt: Chủ nhiệm và người có quyền `members.approve`. Yêu cầu tự hết hạn sau 14 ngày.
- Khi vào CLB, người chơi nhận vai trò *Thành viên*, được xem quỹ ở chế độ chỉ đọc và nhận lịch buổi.
- Mọi hành động **tạo mã, huỷ mã, duyệt, từ chối** đều được ghi vào nhật ký kiểm toán.

### 4.4 CLB của tôi
- **Đang quản lý:** CLB mà tôi có vai trò Chủ nhiệm, Thủ quỹ hoặc Ban chuyên môn. Có badge việc cần làm như "2 yêu cầu tham gia" hoặc "2 phiếu chi chờ duyệt".
- **Đã tham gia:** CLB mà tôi là Thành viên.
- **Chờ duyệt:** yêu cầu tôi đã gửi; có thể rút lại.
- **Lời mời:** CLB mời tôi; có thể chấp nhận hoặc từ chối.
- Mỗi người có 1 **CLB chính**, dùng cho Trang chủ và ví quỹ. Đổi CLB chính bằng cách nhấn giữ thẻ CLB hoặc mở menu ⋯.

## 5. Dữ liệu và API (gợi ý cho `badmintonhub-be`)
```sql
invite (
  id uuid pk, code char(6) unique, target_type text check (target_type in ('session','club')),
  target_id uuid, created_by uuid, audience text, requires_approval bool,
  elo_min int null, elo_max int null, max_uses int null, uses int default 0,
  expires_at timestamptz null, revoked_at timestamptz null, created_at timestamptz
)
session_registration (..., source text check (source in ('manual','invite','search')), invite_id uuid null, status text -- registered|waitlist|cancelled|checked_in)
club_join_request (id, club_id, user_id, invite_id null, message text, answers jsonb, status text -- pending|approved|rejected|withdrawn|expired, decided_by, decided_at)
```
| Method | Endpoint | Ghi chú |
|---|---|---|
| `GET` | `/api/v1/me/clubs?role=managed\|member` | Danh sách CLB của tôi, kèm số việc cần làm |
| `GET` | `/api/v1/me/club-requests` | Yêu cầu tôi đã gửi và lời mời tôi nhận |
| `POST` | `/api/v1/clubs` | Tạo CLB |
| `GET` | `/api/v1/clubs/search?q=&near=&elo=&day=` | Tìm CLB. Không trả CLB ở chế độ "Chỉ mời" |
| `POST` | `/api/v1/{sessions\|clubs}/{id}/invites` | Tạo mã mời (quyền quản trị) |
| `DELETE` | `/api/v1/invites/{id}` | Huỷ mã |
| `GET` | `/api/v1/invites/{code}` | **Xem trước công khai**: chỉ trả thông tin tối thiểu, không có danh sách thành viên hay số điện thoại |
| `POST` | `/api/v1/invites/{code}/accept` | Đăng ký slot hoặc gửi yêu cầu vào CLB, tuỳ loại mã |
| `POST` | `/api/v1/clubs/{id}/join-requests/{rid}:approve` · `:reject` | Duyệt hoặc từ chối |

**Bảo mật.**
- Giới hạn tần suất (rate-limit) cho `GET/POST /invites/{code}`, để chặn dò mã.
- Code 6 ký tự lấy từ bảng 32 ký tự cho khoảng 1,07 tỷ tổ hợp (32⁶). Kết hợp rate-limit và thời hạn là đủ.
- `accept` phải idempotent, và giữ slot trong transaction có khoá để không bị **vượt quá số slot** khi nhiều người quét cùng lúc.

## 6. Flutter
- Quét QR dùng `mobile_scanner`, tạo QR dùng `qr_flutter`, deep link dùng `app_links` cùng `go_router` redirect.
- Các route cần thêm: `/scan`, `/s/:code`, `/c/:code`, `/clubs`, `/clubs/new`, `/clubs/discover`, `/clubs/:id/invite`, `/sessions/:id/invite`.

## 7. Ngoài phạm vi (để sau)
- In QR thành poster A5 dán ở sân (bản prototype có sẵn nút "Lưu ảnh", "In poster").
- Mã NFC.
- Mời thẳng từ danh bạ Zalo bằng Zalo OA.
