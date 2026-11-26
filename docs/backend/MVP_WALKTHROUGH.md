# Mốc MVP Sprint 6: chạy xuyên suốt J0 → J1 → J4 → J5 → J10

Ngày chạy: **25/11/2026** (giờ VN), nhánh `e2e/sprint6-mvp-journeys`; J1 chạy lại sau khi đóng T-1 trên nhánh `feat/j1-match-scoring-api` (§2 J1).
Chạy trên **stack thật**: API FastAPI + worker ARQ + Postgres (`bh_mvp`) + Redis (db 3), dữ liệu seed CANON, app Flutter build web và được điều khiển bằng Playwright (Chrome headless, khổ 393×852). Định nghĩa luồng lấy từ `docs/design/IA.md` §4.

## 0. Kết quả

| Luồng | Kết quả | Tóm tắt |
|---|---|---|
| **J0** Khởi động | **PASS** | 10/10 bước, mọi lệnh gọi API 2xx. Màn Trang chủ sau khi vào vẫn còn các khối dữ liệu mẫu (xem §3, tồn đọng T-2) |
| **J1** Đi giao lưu | **PASS** | 13/13 bước trên app sau khi đóng T-1 (nhánh `feat/j1-match-scoring-api`): băng ghế + ghép cặp từ API, tạo / bắt đầu trận, ghi điểm qua hàng đợi offline (có đoạn mất mạng), hai đội xác nhận, Elo +18 cập nhật qua WebSocket, BXH thật. Xem §2 J1 |
| **J4** Nạp quỹ | **PASS** | 5/5 bước sau khi sửa lỗi B-1. Báo Có giả lập bằng webhook đã ký, app nhận realtime qua WebSocket |
| **J5** Chi quỹ | **PASS** | 8/8 bước sau khi sửa B-2. Step-up bằng mã email, bản ghi kiểm toán nối chuỗi hash |
| **J10** Mời vào buổi | **PASS** | 5/5 bước sau khi sửa B-3. Bước "quét QR bằng camera" là NOT VERIFIABLE, thay bằng mở link mà QR mã hoá |

**Mốc MVP đã tick trong ROADMAP (25/11/2026).** Sau khi đóng T-1, cả năm luồng được chạy lại trên một stack riêng với mã của nhánh `feat/j1-match-scoring-api` (DB `bh_j1`, Redis db 7, API :8120, web :8193): J1 13/13, J0 10/10, J4 5/5, J5 8/8, J10 5/5. J0 lần đầu FAIL ở bước nhập mật khẩu (harness gõ theo toạ độ, chạy lại thì đạt; màn này không đổi). J4 cần sửa script để gửi webhook giả lập tới đúng cổng API (`201957d`). Ảnh của J0 / J4 / J5 / J10 giữ nguyên bộ đã commit.

Ảnh chụp từng bước: `badmintonhub-fe/mobile/e2e-artifacts/<J>/NN-<bước>.png` (đã commit). Script: `badmintonhub-fe/mobile/tool/e2e_mvp/`.

## 1. Cách chạy lại

```bash
# 0. Postgres (5435) + Redis (6380) của docker compose dev đã chạy. DB riêng cho walk-through: bh_mvp, Redis db 3.
docker exec badmintonhub-be-postgres-1 createdb -U badminton -T template_postgis bh_mvp   # lần đầu
cd badmintonhub-fe/mobile
E=tool/e2e_mvp
$E/be.sh uv run alembic upgrade head
# Buổi "tối nay" phải bắt đầu trong tương lai gần: check-in mở trước 60 phút, tạo trận được từ 30 phút trước giờ bắt đầu
$E/be.sh uv run python -m app.scripts.seed_canon --tonight 23:30 --check-in
$E/be.sh uv run uvicorn app.main:app --host 127.0.0.1 --port 8110 &
$E/be.sh uv run arq app.workers.WorkerSettings &

# 1. App web (API_BASE_URL trỏ :8110) phục vụ ở :8192
$E/build.sh && $E/serve.sh &

# 2. Playwright: playwright-core cài ở /tmp/bh-pw (npm i playwright-core), dùng /usr/bin/google-chrome
cd $E && ./run_all.sh          # hoặc từng luồng: node j0.mjs | j1.mjs | j4.mjs | j5.mjs | j10.mjs
```

- `env.sh`: biến môi trường của stack (OTP trả về trong `debug_code`, email console, CORS cho :8192).
- `lib.mjs`: harness. Flutter vẽ lên canvas nên script bật chế độ accessibility để đọc / bấm theo nhãn semantics; ô nhập liệu được focus theo toạ độ. `x.mjs` là công cụ dò màn hình (`node x.mjs tuan.kiet go:/clubs click:^Nạp$ texts shot:ten`).
- Chạy một stack thứ hai cạnh stack này (máy dùng chung): đặt `E2E_DB`, `E2E_REDIS_DB`, `E2E_API_PORT`, `E2E_WEB_PORT` (mặc định `bh_mvp` / 3 / 8110 / 8192) trước mọi lệnh ở trên, kể cả `build.sh` và `node jN.mjs`. `reset_db.sh HH:MM` tạo lại DB `$E2E_DB` và seed (dừng API / worker của stack đó trước). J1 lần cuối chạy với `bh_j1` / 7 / 8120 / 8193.
- J1 tạo trận trên Sân 3 và đổi Elo: muốn chạy lại thì `reset_db.sh` trước (trận cũ không chặn sân, nhưng Elo và BXH sẽ khác số trong bảng).
- `reset_otp_limits.sh`: chạy lại nhiều lần sẽ chạm hạn mức 5 mã/giờ theo email; script chỉ xoá bộ đếm này trong Redis db 3 của walk-through.
- Chạy lại J4 / J5 / J10 làm thay đổi dữ liệu (thêm lệnh nạp, phiếu chi, đăng ký). Muốn về đúng số CANON thì tạo lại DB `bh_mvp` rồi seed.
- Tài khoản demo: `<ten.khong.dau>@demo.smashclub.app` / `SmashClub@2026`.

## 2. Chi tiết từng luồng

### J0 Khởi động: PASS
`splash ─Tạo tài khoản─▶ register ─▶ otp ─▶ register/password ─▶ onboarding-profile ─▶ onboarding-club ─▶ home` · script `j0.mjs` · ảnh `e2e-artifacts/J0/`

| # | Bước | API | Ảnh |
|---|---|---|---|
| 1 | Splash | — | `01-splash` |
| 2 | Tạo tài khoản → màn đăng ký | — | `02-register` |
| 3 | Nhập email mới + đồng ý điều khoản → Tạo tài khoản | `POST /auth/otp/request` 200 | `03-register-filled`, `04-otp` |
| 4 | Nhập mã 6 số (tự gửi ở số thứ 6) | `POST /auth/otp/verify` 200 | `05-set-password` |
| 5 | Đặt mật khẩu → Lưu | `POST /me/password` 204 | `06-password-filled`, `07-after-password` |
| 6 | Hồ sơ chơi cầu: tên + trình độ 1.200 → Tiếp tục | `PUT /me/onboarding/profile` 200 | `08-profile-filled`, `09-after-profile` |
| 7 | Chọn CLB gợi ý (Badminton Thủ Đức Club) | `GET /invites/TDCLUB`, `GET /clubs/{id}/public` | `10-club-from-onboarding` |
| 8 | Tham gia ngay | `POST /invites/TDCLUB/accept` 200 | `11-after-join` |
| 9 | Vào CLB | `GET /clubs/{id}` 200 | `12-club-detail` |
| 10 | Trang chủ | `GET /me/sessions`, `GET /me/clubs`, `GET /clubs/{id}/fund` | `13-home` |

Ghi chú: thẻ quỹ ở Trang chủ đã hiện đúng CLB vừa tham gia (sau B-1). Thẻ Elo đầu trang vẫn hiện "TK · Vàng II · 1.420" của Tuấn Kiệt cho tài khoản mới (T-2).
NOT VERIFIABLE: đăng ký bằng Google / Facebook (cần client ID + thiết bị thật), thư OTP thật (dùng console sender + `debug_code`), sinh trắc học.

### J1 Đi giao lưu: PASS
`home ─hero─▶ session-detail ─Ghép cặp─▶ match-setup ─Bắt đầu─▶ match-live ─Kết thúc─▶ (sheet Elo) ─▶ leaderboard` · script `j1.mjs` · ảnh `e2e-artifacts/J1/` · Tuấn Kiệt (Ban chuyên môn, tên hiển thị "Kiệt Smash") ghi điểm; Văn Đức (đội B) xác nhận ở trình duyệt thứ hai

Chạy lại 25/11/2026 trên nhánh `feat/j1-match-scoring-api` sau khi đóng **T-1** (stack riêng: DB `bh_j1`, Redis db 7, API :8120, web :8193; seed `--tonight 23:45 --check-in`). **13/13 bước PASS, không có lệnh gọi API nào lỗi.**

| # | Bước | API (app gọi) | Ảnh |
|---|---|---|---|
| 1 | Trang chủ: hero "buổi tối nay" | `GET /me/sessions`, `GET /sessions/{id}/registrations` | `01-home-hero` |
| 2 | Chi tiết & điểm danh: 7/8 slot, 7 người đã check-in, chi phí | `GET /sessions/{id}`, `…/registrations`, `…/settlement/preview` | `02`–`04` |
| 3 | Ghép cặp & tạo trận → match-setup với băng ghế thật: 5 nam phù hợp đôi nam, Bích Phương / Lan Ngọc "không phù hợp", "7/8 đã check-in", "Sân 3 trống" | `GET /sessions/{id}`, `GET /sessions/{id}/bench` | `05`, `06` |
| 4 | Chạm TK, MQ, VĐ, HN rồi "Ghép cặp tự động" → server giữ 4 người đã chọn và chia **TK + MQ vs VĐ + HN**, TB 1.396 / 1.443, **43% / 57%**, "Chênh 47 Elo TB · khá cân, B nhỉnh hơn", dự báo +18 / −14 | `POST /sessions/{id}/pairing/suggest` (`locked` = 4 người) | `07`–`09` |
| 5 | Bắt đầu trận & ghi điểm → trận được tạo (xếp hạng, Sân 3) và bắt đầu, màn trực tiếp | `POST /sessions/{id}/matches` 201 (Idempotency-Key), `GET /matches/{id}`, `POST /matches/{id}/start`, `GET /matches/{id}/events` | `10-match-live` |
| 6 | +1 Đội B, Hoàn tác, rồi 21 × +1 Đội A: nghỉ 60 s ở 11, "Đội A thắng game 1 · 21–0", nghỉ 120 s. Server dựng lại đúng game 1 21–0, `last_seq` 23 | `POST /matches/{id}/events` (theo lô, `client_event_id` + `seq`) | `11`, `12` |
| 7 | **Mất mạng giữa trận** (Playwright `setOffline`): 3 điểm vẫn lên bảng ngay, nhãn "Đang offline · 3 điểm chờ đồng bộ"; có mạng lại, điểm kế tiếp đẩy cả hàng đợi, server lên `last_seq` 27 (4–0), không trùng | như trên | `13-match-live-offline` |
| 8 | Game 2 → 21–0 → sheet **Kết quả "Đội A thắng 2–0"**, "Elo dự kiến · tính khi hai đội xác nhận", +18 / −18 | `GET /matches/{id}` | `14-result-elo-sheet` |
| 9 | Tuấn Kiệt "Xác nhận kết quả" cho đội A → "Kiệt Smash đã xác nhận (đội A) · đang chờ đội B" | `POST /matches/{id}/confirmations` | `15-result-confirmed-A` |
| 10 | Văn Đức (trình duyệt 2): Thông báo → "Xác nhận kết quả trận" → **Xác nhận** → Xem → sheet "Elo đã cập nhật", −18 | `POST /me/notifications/{id}/actions/confirm`, `GET /matches/{id}` | `16`–`18` |
| 11 | Sheet của Tuấn Kiệt **tự cập nhật qua WebSocket `match:{id}`** (sự kiện `confirmed`): "Hai đội đã xác nhận", 1.420 → **1.438 (+18)**, "Bạn lên hạng Vàng I!" | WS `match:{id}` → `GET /matches/{id}` | `19-result-elo-applied` |
| 12 | Xem BXH → `/clubs/{id}/leaderboard` thật: Kiệt Smash 1.438 · Vàng I · "+36 · Tháng" (2 trận trong tháng), thang hạng "Vàng I → Bạch Kim III còn 62 Elo" | `GET /clubs/{id}/leaderboard?period=month`, `GET /clubs/{id}` | `20`–`22` |
| 13 | Kiểm phía server: trận `confirmed`; TK 1.420 → 1.438, MQ 1.372 → 1.390, VĐ 1.338 → 1.320, HN 1.548 → 1.530 (±18, K = 32, khớp F06 UC-06-06); nhật ký 43 `point`, 1 `undo`, 2 `game_end`, 1 `switch_ends`, 1 `match_end` | `GET /matches/{id}`, `GET /matches/{id}/events` | — |

Ghi chú:
- Ghép tự động khi **không** khoá ai thì §3.1 chọn 4 người tốt nhất trong cả 5 nam (Minh Hoàng vào, chênh 8 Elo), đúng thuật toán. Bộ CANON (chênh 47) là kết quả khi khoá 4 người tối nay, nên script chạm chọn 4 người trước.
- Hạng của Tuấn Kiệt trên BXH là **#7**, không phải #4 như bảng mẫu 14 người của prototype: seed có 24 thành viên, Nhật Minh 1.527, Ngọc Hân 1.490, Minh Trí 1.453 đứng trên. Số do server tính, không phải lỗi app.
- Nút "Mã xác nhận" (QR cho đội kia quét) có trên sheet nhưng không kiểm: cần camera (NOT VERIFIABLE). Đội B xác nhận bằng hành động trong thông báo.

### J4 Nạp quỹ: PASS
`home(pill)/wallet ─Nạp─▶ topup ─đã nhận tiền─▶ (confetti) ─▶ wallet` · script `j4.mjs` · ảnh `e2e-artifacts/J4/` · đăng nhập Tuấn Kiệt

| # | Bước | API | Ảnh |
|---|---|---|---|
| 1 | Trang chủ: thẻ quỹ hiện số dư thật của CLB chính | `GET /me/clubs`, `GET /clubs/{id}/fund` 200 | `01-home-fund-pill` |
| 2 | Nạp → màn nạp quỹ, gợi ý 150.000 ₫ | `GET /funds/{id}/topup-suggestions` 200 | `02-topup` |
| 3 | Tạo mã QR → VietQR, đếm ngược 15 phút, nội dung `SMQ7 XXXXXX` | `POST /funds/{id}/payment-intents` 201 | `03-topup-qr`, `04-topup-qr-details` |
| 4 | Ngân hàng báo Có (giả lập: `app.scripts.demo_bank_webhook`, HMAC đúng secret seed) → app tự chuyển sang "VIETINBANK ĐÃ BÁO CÓ · Đã nhận 150.000 ₫ · Đã đối soát tự động" **không cần tải lại** (WebSocket `club:{id}:fund`) | `POST /webhooks/bank/demo` 200 `{"accepted":true}` | `05-topup-received-confetti`, `06-topup-received` |
| 5 | Về Quỹ CLB: số dư +150.000 ₫, sổ giao dịch có dòng `SMQ7 XXXXXX +150.000 ₫ Đã khớp` | `GET /clubs/{id}/fund` (4.050.000 → 4.200.000 ở lần chạy cuối) | `07-wallet`, `08-wallet-breakdown`, `09-wallet-ledger` |

NOT VERIFIABLE: chuyển khoản thật và webhook của nhà cung cấp thật (dùng nhà cung cấp `demo` của seed); thông báo đẩy FCM "đã nhận tiền" tới thiết bị.

### J5 Chi quỹ: PASS
`wallet ─Tạo yêu cầu─▶ expense-create ─Gửi─▶ approvals ─Duyệt─▶ (step-up) ─▶ audit-detail` · script `j5.mjs` · ảnh `e2e-artifacts/J5/` · hai người, hai trình duyệt: Tuấn Kiệt tạo, Lan Ngọc (Thủ quỹ) duyệt

| # | Bước | API | Ảnh |
|---|---|---|---|
| 1 | Tuấn Kiệt: Quỹ CLB | `GET /clubs/{id}/fund` | `01-wallet` |
| 2 | Yêu cầu chi → nhập 100.000 ₫, hạng mục Nước, tiêu đề, ghi chú, "Hoàn ứng cho tôi" | — | `02-expense-create`, `03-expense-create-payee-flow` |
| 3 | Gửi → "Đã gửi #EXP-1051 · cần 1 người duyệt", luồng duyệt Minh Hoàng / Lan Ngọc | `POST /funds/{id}/expense-requests` 201 | `04-expense-sent` |
| 4 | Xem trung tâm phê duyệt (người tạo thấy phiếu đang chờ) | `GET /funds/{id}/expense-requests?status=pending` | `05-approvals-as-requester` |
| 5 | Lan Ngọc: trung tâm phê duyệt, phiếu mới nằm trên cùng | như trên | `06-approvals-as-treasurer` |
| 6 | Duyệt → server yêu cầu xác thực lại → sheet nhập mã gửi tới `la•••@demo.smashclub.app` | `POST /expense-requests/{id}/approve` **403** (STEP_UP_REQUIRED, đúng thiết kế) → `POST /me/step-up` 201 | `07-step-up-sheet` |
| 7 | Nhập mã → đã duyệt; quỹ tạm giữ thêm 100.000 ₫ (870.000 → 970.000) | `POST /me/step-up/{id}:complete` 200 → `POST …/approve` 200 | `08-approved` |
| 8 | Xem bản ghi → Nhật ký bảo mật → bản ghi `#AUD-…` "pending → approved", xác thực bằng OTP, chuỗi hash SHA-256 nối với bản ghi trước | `GET /clubs/{id}/audit-logs`, `GET …/audit-logs/{id}` 200 | `09-security-log`, `10-audit-detail`, `11-audit-detail-chain` |

Ghi chú harness: ô nhập mã của sheet step-up là `TextField` trong suốt (`Opacity 0`) nên không có node semantics; khi bật accessibility thì Flutter web không gõ được vào ô này. Script bấm chip "Mã demo" (chỉ hiện khi `OTP_DEBUG_ECHO=true`), chip này gửi đúng mã qua đúng lệnh gọi xác minh. Trên thiết bị thật người dùng gõ bằng bàn phím số.
NOT VERIFIABLE: thư chứa mã thật; đính ảnh hoá đơn bằng camera (bỏ qua, không bắt buộc ở bước gửi); bước "Ghi đã chi" + biên lai (UC-08-07) nằm ngoài J5.

### J10 Mời vào buổi: PASS
`session-create/detail ─▶ session-invite (QR) ┄quét┄▶ session-join ─▶ session-detail` · script `j10.mjs` · ảnh `e2e-artifacts/J10/` · Tuấn Kiệt mời, một thành viên khác của CLB nhận

Dùng buổi "Giao lưu sáng Thứ 7" (mã `R4TW7N`) vì buổi tối nay đóng đăng ký 60 phút trước giờ bắt đầu.

| # | Bước | API | Ảnh |
|---|---|---|---|
| 1 | Tuấn Kiệt: Lịch đấu → chi tiết buổi Thứ 7 | `GET /sessions/{id}`, `…/registrations` | `01-calendar`, `02-session-detail` |
| 2 | Mời bằng QR → màn mời: QR, mã `R4TW7N`, link `https://smashclub.app/s/R4TW7N`, xem toàn màn hình | `GET /sessions/{id}/invite` 200 | `03-session-invite`, `04-session-invite-fullscreen-qr` |
| — | Quét QR bằng camera điện thoại | **NOT VERIFIABLE** (cần camera). Thay bằng mở đúng đường dẫn mà QR mã hoá: `/s/R4TW7N` | — |
| 3 | Người được mời mở `/s/R4TW7N` → xem trước: "Bích Phương · Ban chuyên môn mời bạn đăng ký", slot còn trống, đủ điều kiện, chi phí dự kiến | `GET /invites/R4TW7N`, `GET /sessions/{id}/registrations` | `05-session-join`, `06-session-join-cost` |
| 4 | Giữ slot → "Bạn đã có slot #N · Vừa đăng ký qua mã R4TW7N" | `POST /invites/R4TW7N/accept` 200, đăng ký `registered` | `07-session-join-done` |
| 5 | Xem chi tiết buổi → có ô "Bạn", số đã đăng ký tăng 1, có nút Hủy vé | `GET /sessions/{id}` | `08-session-detail-as-joiner` |

Mỗi lần chạy lại script chọn người kế tiếp chưa đăng ký (Hồng Đào, Thu Hà, Ánh Thư, Bảo Ngọc, Hoàng Nam).

## 3. Lỗi tìm thấy

### Đã sửa (mỗi lỗi một commit, có test)
| Mã | Luồng | Lỗi | Sửa | Commit |
|---|---|---|---|---|
| B-1 | J4 | Thẻ quỹ và ô "Nạp quỹ" ở Trang chủ trỏ cứng tới slug prototype `/clubs/smashers-q7` và hiện số CANON. Người đã đăng nhập bấm "Nạp" nhận 422 "Chưa tải được quỹ" | `home_providers.dart`: lấy CLB chính (`GET /me/clubs`) và quỹ thật (`GET /clubs/{id}/fund`); ẩn thẻ khi không có CLB / quỹ. 3 widget test mới | `473ee64` |
| B-2 | J5 | Sheet step-up gọi `requestFocus()` khi ô mã còn bị khoá (`_busy`) nên bàn phím không tự mở sau khi gửi mã và sau khi nhập sai. Màn chi tiết kiểm toán ghi "Mã OTP qua SMS" dù mã gửi qua email | Xin focus sau frame mở khoá ô; nhãn trung tính "Mã OTP xác thực lại". Test bổ sung trong `admin_screens_test.dart` (fail khi chưa sửa) | `ae3f9d1` |
| B-3 | J10 | Màn nhận lời mời ghi cứng "Chủ nhiệm mời bạn đăng ký" dù API trả `inviter.role = pro_committee` | Hiện đúng vai trò người mời. 1 widget test mới | `5cef4ed` |
| T-1 | J1 | App chưa có client F06: match-setup, match-live, sheet kết quả, BXH chạy dữ liệu prototype | `matches/data/`: `match_api.dart` (bench, pairing/suggest, ratings/preview, tạo / start / void trận, gửi lô sự kiện, lấy nhật ký, xác nhận, confirm-QR, BXH), `match_models.dart`, `live_scorer.dart` (engine cục bộ + hàng đợi bền `client_event_id`/`seq`, gửi theo lô, backoff khi mất mạng, lệch thì lấy lại nhật ký server, mất khoá thì chỉ xem). Nối 4 màn + kênh WS `match:{id}`. Sửa kèm: podium BXH dùng margin âm (assert ở debug), đo hàng "Bạn" dính khi đang layout, nhãn "Sân 3" cứng ở match-setup. 16 test mới (data layer + màn hình) | `7000356`, `9c75cc4`, `0c2431a`, `45d2645` |
| T-2 | J0 | Trang chủ và màn Cá nhân / hồ sơ người chơi của người đã đăng nhập hiện số liệu mẫu của Tuấn Kiệt (thẻ Elo, avatar, phong độ tháng, CLB của tôi trỏ slug mẫu, trận gần nhất, ô "Ghi điểm") | **BE:** 7 endpoint F02 mới `GET /me/stats`, `/me/rating-events`, `/me/matches`, `/players/{id}`, `/players/{id}/head-to-head`, `/players/{id}/rating-events`, `/players/{id}/matches` (`services/profile/players.py`: thống kê BR-02-07, ẩn Elo BR-02-15, chặn hai chiều → 404, phân trang cursor), 8 test `tests/test_players.py`. **App:** `profile/data/player_api.dart`, `player_models.dart`, `profile_providers.dart`; Trang chủ, Cá nhân, hồ sơ người chơi đọc API (chế độ xem trước khi chưa đăng nhập vẫn là CANON). Huy hiệu mẫu ẩn khi đã đăng nhập (chưa có API huy hiệu). "Ghi điểm" mở buổi sắp tới, không có buổi thì báo. 16 widget test mới | nhánh `feat/t2-home-profile-live-data` |
| T-8 (lõi) | J1 | Phần F06 ngoài J1 chưa có trên app | **App:** "⋯ → Nhập kết quả đã đấu" ở match-setup (UC-06-09, kiểm tra tỉ số giống server §3.2, Idempotency-Key); sheet kết quả có "Khiếu nại" (UC-06-05, trong 24 giờ), BCM "Giữ kết quả / Sửa điểm / Huỷ trận" (`POST /matches/{id}/resolve`), "Huỷ kết quả" trận đã xác nhận có step-up (`match.void`, ≤ 7 ngày); chi tiết buổi có "Trận trong buổi" (`GET /sessions/{id}/matches`). Backend không đổi. 14 test mới (`match_core_test.dart`, `check_games_test.dart`) | nhánh `feat/t8-match-core` |
| T-8 (phần còn lại) | J1 | Chưa chuyển được khoá ghi điểm; nút "⋯" ở màn ghi điểm, "Lưu đội hình chờ" và "Giữ màn hình sáng" chỉ hiện toast; hàng đợi offline nằm trên `shared_preferences`; ô "Ghi điểm" ở Trang chủ chỉ mở chi tiết buổi; màn Offline / Trạng thái và sheet kết quả mẫu trỏ cứng `/matches/tonight-1/live`, `/clubs/smashers-q7/leaderboard` | **App:** màn ghi điểm có "Chuyển khoá về máy này" khi máy không giữ khoá (sau `SCORER_CONFLICT`, hoặc BCM / người ghi đang xem) và trong "⋯", có xác nhận → `POST /matches/{id}/scorer`, bỏ các điểm bấm khi chưa có khoá rồi dựng lại từ nhật ký server; lỗi server hiện đúng thông báo. "⋯" có thêm "Hủy trận (không tính Elo)" cho người ghi / BCM (luồng void sẵn có). "Lưu đội hình chờ" tạo trận `queue: true` (Idempotency-Key, trận hiện "Chờ bắt đầu" trong "Trận trong buổi"). Giữ màn hình sáng bằng `wakelock_plus` 1.6.1 qua `screenWakeProvider`, tự tắt khi rời màn. Hàng đợi offline lên SQLite (`sqflite` 2.4.2, `SqliteOutboxStore` sau `outboxStoreProvider`), lần mở đầu chuyển các hàng đợi cũ từ `shared_preferences` sang; web / desktop và máy không mở được CSDL vẫn dùng `shared_preferences`. "Ghi điểm" mở trận đang đấu / chờ đấu của tôi trong buổi sắp tới (`GET /sessions/{id}/matches`, ưu tiên trận tôi ghi điểm), không có thì chi tiết buổi, không có buổi thì báo; màn Offline và Trạng thái dùng chung lối này, người đã đăng nhập không bao giờ vào trận mẫu. Backend không đổi. 20 test mới (`match_t8_test.dart`, `sqlite_outbox_store_test.dart` chạy `sqflite_common_ffi`) | nhánh `worktree-agent-ab6836405488b5cb6` |
| T-5 | J4 | Sổ quỹ: dòng nạp qua webhook chỉ có tiêu đề là nội dung chuyển khoản (`SMQ7 XXXXXX`), không có "Nạp quỹ · …" như dòng seed. Nguyên nhân: `GET /funds/{id}/ledger` trả `title = memo or kind`, webhook ghi memo là `transfer_content` | App: `ledgerRowTitle()` trong `wallet/presentation/widgets/fund_tx.dart` hiện "Nạp quỹ · <memo>" cho dòng `topup` chưa có chữ "nạp quỹ", nhãn loại bút toán khi memo rỗng / bằng `kind`; dòng và sheet chi tiết dùng chung. Kèm: bàn phím số không còn hiện số dư khả dụng và người duyệt mẫu (Lan Ngọc) khi đã đăng nhập. 3 test mới (`ledger_title_test.dart`). Backend không đổi | `0c17846` |
| T-7 | J1 | Trung tâm thông báo hiện kicker thô theo `type` (`MATCH SCHEDULED`, `MATCH CONFIRM REQUEST`…) | App: `notifications/domain/notification_kinds.dart` gán kicker tiếng Việt + icon cho cả 42 loại trong catalogue backend (`templates.py`), không biết loại thì theo `category`, cuối cùng "Hệ thống". Cùng nhánh: hiện `session_reminder` (bấm mở chi tiết buổi), `guest_registration_pending` có nút Duyệt / Từ chối qua luồng hành động UC-11-03 sẵn có (Từ chối chờ 5 giây, hoàn tác được; `ACTION_ALREADY_HANDLED` hiện người đã xử lý), `guest_registration_approved/rejected`; khung `notification.updated` có `collapsed: true` thay đúng thẻ cũ, đưa lên đầu, chưa đọc, không thêm thẻ trùng. 12 test mới (`notification_types_test.dart`) | `897c2aa` |
| T-3 | J10 | Màn nhận lời mời hiện mã khu vực thô `hcm_q7` thay vì "Quận 7" | Bảng tên khu vực dùng chung **`lib/core/areas.dart`**: `areaName(code)` (`hcm_q7` → "Quận 7", mã `<tp>_q<n>` lạ vẫn ra "Quận n", mã lạ khác → `null` để ẩn, không bao giờ in mã thô), `areaCodeOf(name)`, bảng `kAreaNames` (các mã trong `seed_canon.py` và bộ chọn khu vực onboarding + các quận khác của TP.HCM / Hà Nội; backend lưu `area_code` / `district_code` dạng chuỗi tự do, không có enum). Dùng ở: trang `/c/:code` (sân nhà không có địa chỉ → quận của CLB), thẻ hero Tổng quan CLB, thẻ "Buổi sắp tới", màn Tạo CLB (chip hiện tên, gửi đúng mã `hcm_…`, trước đây gửi chuỗi bỏ dấu kiểu `quan-7`). **Còn lại:** màn `/s/:code` (`sessions/presentation/session_join_screen.dart`, dòng hiện `districtCode`) thuộc phần sessions, chưa đổi sang `areaName` trong lần này. 3 unit test `test/core/areas_test.dart` + 1 widget test `/c/:code` | nhánh `worktree-agent-ac9011f2f3bba9488` |
| T-4 | J5 | Chi tiết kiểm toán của duyệt chi hiện "Lan Ngọc: thay đổi", đối tượng `expense_request`, trạng thái `pending/approved` thô | `admin/presentation/widgets/audit_labels.dart`: nhãn tiếng Việt cho **mọi** action mà backend ghi qua `AuditService.record` (quỹ: `expense.approve/reject/pay/cancel`, `fund.charge.*`, `fund.grace.*`, `fund.refund`, `fund.entry.reverse`, `fund.opening_balance`, `fund.account/policy.update`, `payment.manual_confirm/manual_receipt/ignore`; buổi: `session.*`, `session.roster.*`, `session.guest.*`; trận: `match.void/resolve/auto_confirm`, `rating.adjust`; mã mời: `invite.create/regenerate/settings.change/revoke`), `auditTargetLabel` cho `target_type` (Khoản chi, Quỹ CLB, Khoản thu, Kỳ gia hạn nợ, Bút toán, Giao dịch ngân hàng, Buổi chơi, Trận đấu, Yêu cầu vào CLB…), `auditStatusLabel` (Chờ duyệt, Đã duyệt, Đã từ chối, Đã chi, Đã hủy…), `auditFieldLabel` cho tên trường trong "chi tiết thay đổi", tiền cho mọi trường số tiền, UUID rút gọn. Giờ hiện "Lan Ngọc: duyệt chi", đối tượng "Khoản chi", "Chờ duyệt → Đã duyệt". 4 test `test/features/admin/audit_labels_test.dart` (có test kiểm mọi action đang được ghi đều có nhãn riêng) | nhánh `worktree-agent-ac9011f2f3bba9488` |
| T-2b | J0 | Phần còn lại của T-2: Sửa hồ sơ, Cài đặt, công tắc thông báo / dòng ngôn ngữ ở tab Cá nhân, Splash, onboarding bước 2–3 vẫn đọc dữ liệu mẫu (`meProvider`, `ProfileMock`: "Kiệt Smash", `+84 912 ••• 386`, `kiet•••@gmail.com`, CLB gợi ý mẫu); "Lưu" chỉ hiện toast | **Sửa hồ sơ:** nạp `GET /me`, lưu `PATCH /me/profile` chỉ gửi trường đổi (server chưa nhận `If-Match`, chưa có luồng 412), lỗi `VALIDATION_ERROR` hiện dưới đúng ô, `DISPLAY_NAME_NOT_ALLOWED`, `SELF_RATING_LOCKED` (ô trình độ chỉ hiện khi `games_played = 0`), làm mới `myProfileProvider`; SĐT / email thật, thiếu thì "Thêm" → Phương thức đăng nhập; ảnh đại diện ghi "Sắp có" (chưa có `POST /me/avatar:upload-url`). **Cài đặt:** `GET/PATCH /me/settings` (`settings_providers.dart`, cập nhật lạc quan, lỗi thì trả lại giá trị cũ và báo): 3 nhóm thông báo BR-02-17, nhắc trước 30/60/120/240, giờ yên lặng, `elo_visibility`, `searchable`, `invite_policy`, `phone_visible_to_club`, giao diện; danh sách chặn ghi "Sắp có". Tab Cá nhân dùng chung provider. **Onboarding:** Splash hiện Elo thật, ẩn ô "tối nay" mẫu; bước 2 không chọn sẵn sở thích của người mẫu; bước 3 không hiện CLB gợi ý mẫu (chưa có `/clubs/suggestions`), thay bằng lối vào Khám phá CLB. **Hồ sơ người chơi:** chặn / báo cáo (chưa có API, P1) hiện "Sắp có" và chỉ giải thích, không giả vờ đã chặn / đã gửi; bỏ "Sao chép liên kết" giả khi đã đăng nhập. Sửa kèm: `BiometricToggleRow` gọi `ref` sau khi rời màn. Chế độ xem trước khi chưa đăng nhập giữ CANON. Widget test mới trong `profile_settings_test.dart`, `onboarding_live_test.dart` | nhánh `worktree-agent-ac7bc8b62101642f2` |
| T-6 | J5 | Ô mã step-up không có trong cây semantics (`Opacity 0`); số dư thẻ hero Quỹ CLB không có nhãn | `step_up_sheet.dart`: `Opacity(alwaysIncludeSemantics: true)` + nhãn "Mã xác thực 6 số", các ô vẽ số bị loại khỏi semantics (giữ nguyên giao diện). `wallet_screen.dart`: số dư là một nút semantics riêng "Tổng quỹ đã ghi sổ: … ₫" / "đang ẩn". 2 test trong `a11y_test.dart` (test step-up fail khi chưa sửa) | nhánh `worktree-agent-ac7bc8b62101642f2` |

Không có thay đổi nào ở backend (mọi endpoint F06 cần cho J1 đã có).

Cùng nhánh với T-3 / T-4: các màn CLB, quản trị, mời, Pro không còn hiện dữ liệu mẫu cho người đã đăng nhập. Tổng quan CLB đọc buổi sắp tới (`GET /clubs/{id}/sessions`) và Top Elo (`GET /clubs/{id}/leaderboard`); Tạo CLB đọc sân từ `GET /venues` và Elo của mình từ hồ sơ; Quyền thành viên lấy ngưỡng duyệt kép từ `GET /clubs/{id}/finance-policy` và yêu cầu chi đang chờ từ API; máy quét ẩn nút quét giả lập (mã CANON) khi đã đăng nhập; `ClubTabBar` bắt buộc truyền `clubId` (bỏ mặc định `smashers-q7`), mọi đường dẫn cứng `smashers-q7` trong bảng tin / bài viết / Pro được thay bằng id thật. Tính năng chưa có backend hiện trạng thái **"Sắp ra mắt"** khi đã đăng nhập (bản xem trước khi chưa đăng nhập giữ nguyên prototype): Bảng tin CLB, Bài viết, Tạo bài viết (F09), Nâng cấp CLB Pro (F12, kèm số thành viên / giới hạn gói Miễn phí thật), Tìm CLB (chưa có API danh bạ CLB; ô nhập mã mời vẫn dùng được), ô "Bài ghim" ở Tổng quan CLB.

### Tồn đọng (chưa sửa)
| Mã | Mức | Nội dung |
|---|---|---|
| ~~T-1~~ | ~~Lớn~~ | **Đã đóng** (xem bảng "Đã sửa"). |
| ~~T-2~~ | ~~Vừa~~ | **Đã đóng** (xem bảng "Đã sửa", T-2 và T-2b). Còn chờ backend (P1): huy hiệu (UC-02-09), chặn / báo cáo (UC-02-07, `GET /me/blocks`), ảnh đại diện (`POST /me/avatar:upload-url`), xác minh email (`POST /me/email:verify`), `If-Match` / 412 cho `PATCH /me/profile`, `GET /clubs/suggestions` cho onboarding bước 3. Chưa làm: hỏi "Bỏ thay đổi?" khi rời Sửa hồ sơ (UC-02-02 A1), banner "Thông báo đang bị tắt trong Cài đặt hệ thống" (UC-02-05 bước 4). |
| ~~T-3~~ | ~~Nhỏ~~ | **Đã đóng** (xem bảng "Đã sửa"): `lib/core/areas.dart` dùng ở màn CLB và màn `/s/:code`. |
| ~~T-4~~ | ~~Nhỏ~~ | **Đã đóng** (xem bảng "Đã sửa"). |
| ~~T-5~~ | ~~Nhỏ~~ | **Đã đóng** (xem bảng "Đã sửa"). |
| ~~T-7~~ | ~~Nhỏ~~ | **Đã đóng** (xem bảng "Đã sửa"). |
| ~~T-8~~ | ~~Nhỏ~~ | **Đã đóng** (lõi và phần còn lại, xem bảng "Đã sửa"). Chỉ còn link livescore công khai (P1). |
| ~~T-6~~ | ~~Nhỏ (a11y)~~ | **Đã đóng** (xem bảng "Đã sửa"). |

## 4. Không kiểm được ở môi trường này (NOT VERIFIABLE, không tính là lỗi)
- Thông báo đẩy FCM / APNs tới thiết bị (FCM mặc định no-op khi thiếu khoá). Thông báo trong app và realtime qua WebSocket thì có kiểm ở J4.
- Đăng nhập Google / Facebook thật.
- Camera: quét QR (J10), chụp hoá đơn (J5).
- Thư OTP thật qua Resend / Brevo; chuyển khoản và webhook ngân hàng thật.
- Sinh trắc học, bàn phím số và autofill mã OTP của iOS / Android. Walk-through chạy bản **web** của app, chưa chạy trên máy Android / iOS.

## 5. Kết quả test sau khi sửa
- `flutter analyze`: No issues found.
- `flutter test`: 289 test, tất cả pass.
- Sau T-1 (nhánh `feat/j1-match-scoring-api`): `flutter analyze` No issues found; `flutter test` **305 test, tất cả pass** (thêm 9 test `live_scorer_test.dart`, 7 test `match_screens_test.dart`).
- Backend: không đổi mã nên không chạy lại `pytest` (bộ test dùng DB khác, ngoài phạm vi được phép của lần chạy này).
- Sau T-2 (nhánh `feat/t2-home-profile-live-data`, 26/11/2026): `flutter analyze` No issues found; `flutter test` **321 test, tất cả pass**. Backend: ruff, mypy sạch; `openapi.json` chỉ thêm 7 path và 14 schema. **Chưa chạy lại walk-through J0 trên app** sau T-2.
- Sau T-5, T-7 và dọn dữ liệu mẫu ở Quỹ / Buổi chơi / Khám phá / Tìm kiếm / Thông báo (26/11/2026): `flutter analyze` No issues found; `flutter test` **346 test, tất cả pass** (thêm 25 test: `notification_types_test.dart` 12, `ledger_title_test.dart` 3, `signed_in_live_test.dart` 10). Khi đã đăng nhập, các phần chưa có backend hiện "sắp ra mắt": lịch trống / giữ sân, đánh giá và lưu sân ở chi tiết sân (F07), tìm người chơi / CLB / buổi chơi (F11, riêng sân đã tìm qua `GET /venues?q=`), sửa buổi, xuất sao kê quỹ, lịch sử nạp, xem ảnh biên lai. Backend không đổi. **Chưa chạy lại walk-through J1 / J4 trên app.**
- Sau T-3 / T-4 và phần dữ liệu thật của CLB (nhánh `worktree-agent-ac9011f2f3bba9488`, 26/11/2026): `flutter analyze` No issues found; `flutter test` **338 test, tất cả pass** (thêm `test/core/areas_test.dart`, `test/features/admin/audit_labels_test.dart`, `test/features/admin/member_access_live_test.dart`, `test/features/club/club_live_wiring_test.dart`; một lần chạy song song có 2 test nhạy thời gian ngoài phạm vi (`push_test.dart` token rotation, `notifications_controller_test.dart` undo window) fail, chạy riêng thì pass). Backend không đổi. **Chưa chạy lại walk-through trên app.**
- Sau T-2b và T-6 (nhánh `worktree-agent-ac7bc8b62101642f2`, 26/11/2026): `flutter analyze` No issues found; `flutter test` **338 test, tất cả pass** (thêm 17 test: 9 ở `profile_settings_test.dart`, 2 ở `a11y_test.dart`, 6 ở `onboarding_live_test.dart`). Không đổi backend.
