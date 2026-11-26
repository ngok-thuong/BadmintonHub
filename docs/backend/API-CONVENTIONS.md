# Quy ước API

> Áp dụng cho mọi endpoint trong [API-CATALOG.md](API-CATALOG.md). OpenAPI (`/openapi.json`) là **nguồn sự thật** cho contract giữa FE và BE (CLAUDE.md).

## 1. Chung
- Base URL: `https://api.<domain>/api/v1`. Mọi body dùng JSON UTF-8. Thời gian trả về theo ISO 8601 có offset (`2026-11-19T19:30:00+07:00`), lưu trong DB dạng UTC.
- **Tên gọi:** path dùng `kebab-case` và danh từ số nhiều (`/expense-requests`). Field JSON dùng `snake_case`, trùng với tên cột ERD.
- **Tiền:** số nguyên VND (`"amount": 65000`), không gửi chuỗi, không có số thập phân.
- **ID:** UUID. Riêng mã hiển thị như `EXP-1042`, `8QXK2M` là field riêng (`code`).
- **Hành động không thuần CRUD:** dùng sub-resource kiểu động từ, đặt sau dấu `:` hoặc `/`, ví dụ `POST /expense-requests/{id}:approve`, `POST /sessions/{id}/settle`. Trong cùng một module chọn một kiểu và dùng nhất quán (catalog đang dùng cả hai).
- **Header bắt buộc từ app:** `Authorization: Bearer <access>`, `X-App-Version`, `X-Platform: ios|android`, `X-Installation-Id`, `Accept-Language: vi`.

## 2. Mã HTTP và định dạng lỗi
```json
{
  "code": "SESSION_FULL",
  "message": "Buổi đã đủ 8/8 người. Bạn có thể vào hàng chờ.",
  "details": { "capacity": 8, "waitlist_available": true },
  "trace": "SC-409-8QXK"
}
```

| HTTP | Khi nào |
|---|---|
| 200 / 201 / 204 | Thành công; tạo mới; không có nội dung |
| 400 | JSON sai cú pháp |
| 401 `AUTH_REQUIRED` / `TOKEN_EXPIRED` | Chưa đăng nhập hoặc access token hết hạn (app tự refresh) |
| 403 `PERMISSION_DENIED`, `STEP_UP_REQUIRED`, `MEMBER_RESTRICTED`, `PLAN_REQUIRED` | Thiếu quyền, cần xác thực lại, đang bị hạn chế do nợ, cần gói Pro |
| 404 `*_NOT_FOUND` | Không tồn tại **hoặc** không được phép biết là có (tránh lộ sự tồn tại) |
| 409 nghiệp vụ, ví dụ `SESSION_FULL`, `COURT_UNAVAILABLE`, `ALREADY_REGISTERED`, `CHAIRMAN_REQUIRED` | Xung đột trạng thái |
| 410 `INVITE_EXPIRED`, `INVITE_REVOKED` | Tài nguyên đã hết hạn |
| 422 `VALIDATION_ERROR` (kèm `details.fields`), các lỗi quy tắc như `ELO_OUT_OF_RANGE`, `IDEMPOTENCY_MISMATCH` | Dữ liệu không hợp lệ |
| 429 `RATE_LIMITED` (kèm header `Retry-After`) | Vượt rate-limit. Ngoài các hạn mức riêng (OTP, đăng nhập, mã mời…), mọi route `/api/v1` có hạn mức chung mỗi phút: `RATE_LIMIT_USER_PER_MINUTE` theo người dùng (mặc định 600) và `RATE_LIMIT_IP_PER_MINUTE` theo IP khi không có token hợp lệ (mặc định 3 000); `details.retry_after_s` = số giây tới cửa sổ kế tiếp |
| 5xx | Lỗi server; luôn có `trace` |

- `message` viết bằng tiếng Việt và hiển thị được ngay cho người dùng. App vẫn nên map theo `code` để dịch.
- Danh sách `code` lấy từ cột "Lỗi chính" của catalog, gom vào `app/core/errors.py`.

## 3. Phân trang, lọc, sắp xếp
- **Cursor:** `?limit=20&cursor=<opaque>`, trả về `{ "items": [...], "next_cursor": "…" | null }`. Cursor là base64 của `(sort_key, id)`. Không dùng offset cho danh sách lớn.
- `limit` mặc định 20, tối đa 100.
- **Lọc:** dùng query param đặt tên rõ ràng (`?status=pending&from=2026-11-01`). Khoảng thời gian tối đa 93 ngày (`RANGE_TOO_LARGE`).
- **Sắp xếp:** `?sort=-created_at`; mỗi endpoint chỉ cho các key nằm trong danh sách cho phép.

## 4. Idempotency
- **Bắt buộc** gửi `Idempotency-Key: <uuid>` cho các endpoint tạo tiền hoặc giữ chỗ:
  - `POST /funds/{id}/payment-intents`, `…/expense-requests`, `:pay`, `/journal-entries/{id}:reverse`;
  - `POST /invites/{code}/accept`, `/sessions/{id}/registrations`;
  - `POST /bookings`, `POST /billing/verify`.
- Server lưu kết quả 24 giờ (DATABASE §4). Gọi lại cùng key và cùng body thì nhận đúng response cũ; cùng key mà body khác thì nhận `422 IDEMPOTENCY_MISMATCH`.

## 5. Xác thực lại (step-up)
1. Gọi `POST /me/step-up` với `{purpose, payload_hash}` để nhận `{challenge_id, methods: ["biometric","otp"], nonce}`.
2. Gọi `POST /me/step-up/{id}:complete` với `{signature | otp}` để nhận `{step_up_token, expires_in: 300}`.
3. Gửi request chính kèm header `X-Step-Up-Token`. Thiếu token hoặc token không hợp lệ thì nhận `403 STEP_UP_REQUIRED`, kèm `details.purpose`.

`payload_hash = base64(sha256(canonical_json(body)))`, trong đó canonical_json sắp xếp key và không có khoảng trắng.

## 6. Realtime
> **Quyết định (23/11/2026):** realtime **dùng WebSocket** (một kết nối duy nhất mỗi app, ghép kênh). Thông báo trong app, số chưa đọc, trạng thái nạp quỹ, tỉ số trận, slot buổi đều đi qua đây. SSE chỉ là fallback khi mạng chặn WebSocket, không làm kênh chính. Push FCM/APNs vẫn dùng khi app ở nền hoặc đã tắt.

- **WebSocket** tại `wss://api.<domain>/api/v1/ws`. Message đầu tiên phải là `{"type":"auth","token":"<access>"}`.
- Đăng ký kênh: `{"type":"sub","channel":"match:{id}"}`. Server kiểm quyền trên từng kênh.

| Kênh | Sự kiện | Ai nghe |
|---|---|---|
| `match:{id}` | `score`, `serve`, `game_end`, `match_end`, `confirmed` | Thành viên CLB của trận |
| `session:{id}` | `slots` (số slot và hàng chờ), `checkin`, `pairing` | Người xem buổi |
| `club:{id}:fund` | `balance_changed`, `topup_received`, `expense_status` | Thành viên CLB (số dư); Thủ quỹ, Chủ nhiệm, người tạo phiếu (phiếu chi) |
| `user:{id}` | `notification.created`, `notification.updated`, `unread_count`, `payment_intent.updated` | Chính người đó (tự đăng ký sau khi auth) |

**Khung tin nhắn (đã hiện thực, Sprint 6)**

| Hướng | Khung | Ghi chú |
|---|---|---|
| client → server | `{"type":"auth","token":"<access>"}` | Bắt buộc là khung đầu tiên, trong 10 giây. Sai / thiếu: server gửi `{"type":"error","code":"UNAUTHORIZED"}` rồi đóng với mã **4401** |
| server → client | `{"type":"auth_ok","user_id":"<id>"}` | Sau đó server tự đăng ký `user:{id}` và gửi ngay một sự kiện `unread_count` |
| client → server | `{"type":"sub","channel":"..."}` / `{"type":"unsub","channel":"..."}` | Trả `{"type":"subscribed"\|"unsubscribed","channel":"..."}`; không có quyền hoặc kênh lạ: `{"type":"error","code":"FORBIDDEN","channel":"..."}`; vượt `WS_MAX_CHANNELS` (mặc định 50 kênh mỗi socket): `{"type":"error","code":"TOO_MANY_CHANNELS","channel":"..."}` |
| client → server | `{"type":"ping"}` | Trả `{"type":"pong"}`. Im lặng quá 60 giây hoặc khung không phải JSON object: đóng với mã **4408** |
| server → client | `{"type":"error","code":"TOO_MANY_CONNECTIONS"\|"FRAME_TOO_LARGE"\|"RATE_LIMITED"}` rồi đóng | Giới hạn tài nguyên (SECURITY_REVIEW O-3): người dùng đã mở đủ `WS_MAX_CONNECTIONS_PER_USER` socket (mặc định 10, tính trên mọi instance) → mã đóng **4429**; khung lớn hơn `WS_MAX_FRAME_BYTES` (mặc định 64 KiB) → **1009**; quá `WS_MAX_FRAMES_PER_MINUTE` khung client mỗi phút trên một socket (mặc định 120, không tính khung `auth`) → **4429**. App nhận 4429 thì kết nối lại sau ít nhất 60 giây |
| server → client | `{"type":"event","channel":"...","event":"...","data":{...}}` | Mọi sự kiện nghiệp vụ. Khung lạ: `{"type":"error","code":"BAD_MESSAGE"}` |

Quyền đăng ký: `user:{id}` chỉ chính mình; `club:{id}:fund`, `session:{id}`, `match:{id}` cho thành viên đang hoạt động của CLB sở hữu (buổi và trận còn cho người có đăng ký / tham gia). Payload `data` mỗi sự kiện (chỉ id và trạng thái):

| Kênh | `event` | `data` |
|---|---|---|
| `user:{id}` | `notification.created` | một `NotificationOut` (`id, category, type, title, body, data, read_at, created_at, club_id, priority, action_state`) |
| `user:{id}` | `notification.updated` | `{ids:[...], read:true}` (đã đọc); `{ids, action_state, handled_by_name, handled_at}` (đã xử lý hành động, BR-11-28); `{ids:[id], notification: NotificationOut, collapsed:true}` (thông báo mới cùng `collapse_key` ghi đè thẻ chưa đọc, BR-11-04) |
| `user:{id}` | `unread_count` | `{total, session_match, fund, club}` |
| `user:{id}` | `payment_intent.updated` | `{intent_id, status, fund_id}` |
| `club:{id}:fund` | `balance_changed` | `{club_id, fund_id}` (gọi REST lấy số dư) |
| `club:{id}:fund` | `topup_received` | `{club_id, fund_id, intent_id, user_id}` |
| `club:{id}:fund` | `expense_status` | `{club_id, fund_id, expense_request_id, status}` (`pending/approved/rejected/paid/cancelled`); chỉ gửi cho người tạo, người duyệt, Thủ quỹ và Chủ nhiệm |
| `session:{id}` | `slots` | `{session_id, status, capacity, registered, waitlisted}` (đăng ký, huỷ, đôn hàng chờ, đổi buổi) |
| `session:{id}` | `checkin` | `{session_id, user_id}` |
| `session:{id}` | `pairing` | `{session_id, match_id}` |
| `match:{id}` | `score` | `{match_id, seq, game_no, score_a, score_b, server_team, server_side, games:[{no,a,b,w}], ...}` |
| `match:{id}` | `match_end` / `confirmed` | `{match_id, winner_team}` |

Ghi chú hiện thực: các sự kiện đi qua outbox (`outbox_relay` chạy mỗi 2 giây), nên độ trễ tới 2 giây; `serve` và `game_end` chưa tách riêng (đã nằm trong `score`). Khi mất kết nối, client gọi lại REST.

- Heartbeat: client `ping` mỗi 25 giây; server đóng kết nối nếu quá 60 giây không nhận gì. Khi kết nối lại, client gọi REST để lấy trạng thái đầy đủ.
- Cài đặt: `app/core/realtime.py` (hub WebSocket) nghe Redis pub/sub; handler của `outbox_relay` publish sự kiện lên Redis nên mọi instance API đều phát được. Không gửi dữ liệu nhạy cảm qua kênh (chỉ id + trạng thái), client gọi REST nếu cần chi tiết.
- Fallback: SSE `GET /me/stream` và `GET /matches/{id}/live` cho môi trường chặn WebSocket. App đang poll 3 giây ở màn nạp quỹ là tạm thời, bỏ khi có `payment_intent.updated` trên WebSocket.

## 7. Version và tương thích
- Mọi endpoint nằm dưới `/api/v1`. Các thay đổi **không phá vỡ** (thêm field, thêm endpoint) được làm trực tiếp. Thay đổi phá vỡ thì tạo `/api/v2` cho endpoint đó, và giữ `v1` tối thiểu 6 tháng.
- App gửi `X-App-Version`. Nếu nhỏ hơn mức tối thiểu, server trả `426 APP_UPDATE_REQUIRED`, kèm link CH Play hoặc App Store.
- CI so sánh `openapi.json` với bản trước. PR nào xoá hoặc đổi kiểu một field sẽ bị chặn.

## 8. Upload media
`POST /media/presign` với `{kind, mime, size}` nhận `{media_key, upload_url, headers, expires_in}`. Client PUT file thẳng lên S3, sau đó gọi `POST /media/{key}:finalize`. Chỉ sau bước finalize, `media_key` mới gắn được vào bài viết, hồ sơ hay chứng từ.
