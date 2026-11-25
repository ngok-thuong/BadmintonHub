# Mốc MVP Sprint 6: chạy xuyên suốt J0 → J1 → J4 → J5 → J10

Ngày chạy: **25/11/2026** (giờ VN), nhánh `e2e/sprint6-mvp-journeys`.
Chạy trên **stack thật**: API FastAPI + worker ARQ + Postgres (`bh_mvp`) + Redis (db 3), dữ liệu seed CANON, app Flutter build web và được điều khiển bằng Playwright (Chrome headless, khổ 393×852). Định nghĩa luồng lấy từ `docs/design/IA.md` §4.

## 0. Kết quả

| Luồng | Kết quả | Tóm tắt |
|---|---|---|
| **J0** Khởi động | **PASS** | 10/10 bước, mọi lệnh gọi API 2xx. Màn Trang chủ sau khi vào vẫn còn các khối dữ liệu mẫu (xem §3, tồn đọng T-2) |
| **J1** Đi giao lưu | **PARTIAL** | Phần buổi chơi (hero → chi tiết buổi → điểm danh → chi phí) chạy thật. Phần **ghép cặp → ghi điểm → Elo → BXH trên app vẫn là dữ liệu prototype, không gọi API** (tồn đọng T-1, lớn). Backend F06 cho đúng luồng này đã kiểm qua HTTP: xem §2 J1 |
| **J4** Nạp quỹ | **PASS** | 5/5 bước sau khi sửa lỗi B-1. Báo Có giả lập bằng webhook đã ký, app nhận realtime qua WebSocket |
| **J5** Chi quỹ | **PASS** | 8/8 bước sau khi sửa B-2. Step-up bằng mã email, bản ghi kiểm toán nối chuỗi hash |
| **J10** Mời vào buổi | **PASS** | 5/5 bước sau khi sửa B-3. Bước "quét QR bằng camera" là NOT VERIFIABLE, thay bằng mở link mà QR mã hoá |

**Mốc MVP chưa được tick trong ROADMAP** vì J1 chưa đạt trên app.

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

### J1 Đi giao lưu: PARTIAL
`home ─hero─▶ session-detail ─Ghép cặp─▶ match-setup ─Bắt đầu─▶ match-live ─Kết thúc─▶ (sheet Elo) ─▶ leaderboard` · script `j1.mjs` · ảnh `e2e-artifacts/J1/` · đăng nhập Tuấn Kiệt (Ban chuyên môn)

| # | Bước | Trên app | API | Ảnh |
|---|---|---|---|---|
| 1 | Trang chủ: hero "buổi tối nay" | PASS, dữ liệu thật | `GET /me/sessions?filter=registered`, `GET /sessions/{id}/registrations` | `01-home-hero` |
| 2 | Chi tiết & điểm danh → chi tiết buổi: 7/8 slot, 7 người đã check-in, chi phí 75.000 ₫/người | PASS, dữ liệu thật | `GET /sessions/{id}`, `…/registrations`, `…/settlement/preview` | `02`–`04` |
| 3 | Ghép cặp & tạo trận → match-setup | Màn mở được nhưng là **dữ liệu prototype** (tiêu đề "BUỔI T5 · 19/11", đội hình CANON) | **không gọi API** | `05`, `06` |
| 4 | Bắt đầu trận & ghi điểm → match-live, +1 Đội A ×7 | Chạy bằng `ScoringEngine` trong app, **không lưu lên server** | **không gọi API** | `07-match-live` |
| 5 | Hết trận → sheet Elo (+18 / −18) | Số tính trong app từ dữ liệu mẫu | **không gọi API** | `08-result-elo-sheet` |
| 6 | Xem BXH → leaderboard | Bảng xếp hạng mẫu (`/clubs/smashers-q7/leaderboard`) | **không gọi API** | `09-leaderboard` |

Bước kiểm "app có gọi API trận đấu không" FAIL (`10-FAIL-APP_API_wiring…`): từ bước 3 trở đi không có lệnh gọi `/bench`, `/pairing`, `/matches`, `/leaderboard` nào. Đây là tồn đọng **T-1**.

**Kiểm chéo backend (cùng luồng, qua HTTP trên stack thật, trong `j1.mjs`):**

| # | Bước | Kết quả |
|---|---|---|
| 1 | `GET /sessions/{id}/bench` | PASS: 7 người đã check-in (1612, 1548, 1486, 1420, 1395, 1372, 1338) |
| 2 | `POST /sessions/{id}/pairing/suggest` (MD, balanced) | PASS: Kiệt + Hải Nam vs Minh Quân + Minh Hoàng, chênh 8 Elo TB, 49% / 51% |
| 3 | `POST /sessions/{id}/matches` (TK + MQ vs VĐ + HN, xếp hạng) → `POST /matches/{id}/start` | PASS. Lưu ý: chỉ tạo được trận từ 30 phút trước giờ bắt đầu buổi (trước đó trả 409 `SESSION_NOT_ONGOING`, đúng nghiệp vụ) |
| 4 | `POST /matches/{id}/events` 42 sự kiện điểm | PASS: server tự dựng lại tỉ số 21–0, 21–0, trận `finished` |
| 5 | `POST /matches/{id}/confirmations` đội A (Tuấn Kiệt) + đội B (Văn Đức) | PASS: trận `confirmed`, K = 32, Tuấn Kiệt 1.420 → 1.438 (**+18**), Minh Quân 1.372 → 1.390 (+18), đội B −18, khớp CANON |
| 6 | `GET /clubs/{id}/leaderboard` | PASS: BXH tháng cập nhật (Hải Nam 1.548 → 1.530) |

Kết luận J1: backend đủ cho cả luồng; phần thiếu nằm ở app (T-1).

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

Không có thay đổi nào ở backend.

### Tồn đọng (chưa sửa)
| Mã | Mức | Nội dung |
|---|---|---|
| **T-1** | **Lớn, chặn mốc MVP** | App chưa có client F06. `match_setup_screen`, `match_live_screen`, `match_result_sheet`, `leaderboard_screen` dùng `match_mock.dart` / `leaderboardMock`; route cứng `/matches/tonight-1/live` và `/clubs/smashers-q7/leaderboard`; `session_detail_screen.dart` còn `TODO(api)`. Cần: `match_api.dart` (bench, pairing/suggest, tạo trận, start, gửi lô sự kiện điểm theo `client_event_id`/`seq`, xác nhận, BXH) + nối 4 màn + realtime kênh `match:{id}`. Backend đã sẵn sàng (xem kiểm chéo J1) |
| T-2 | Vừa | Trang chủ của người đã đăng nhập còn khối mẫu: thẻ Elo (TK · 1.420 · Ban chuyên môn), avatar "TK", "Phong độ tháng", "CLB của tôi" (thẻ trỏ tới slug mẫu → 422 khi bấm), "Trận gần nhất", ô nhanh "Ghi điểm". Màn Cá nhân / hồ sơ người chơi cũng còn mock. Cần API hồ sơ + thống kê người chơi ở app |
| T-3 | Nhỏ | Màn nhận lời mời hiện mã khu vực thô `hcm_q7` thay vì "Quận 7" (app chưa có bảng tên khu vực dùng chung) |
| T-4 | Nhỏ | Chi tiết kiểm toán của duyệt chi hiện nhãn chung "Lan Ngọc: thay đổi", đối tượng `expense_request`, trạng thái `pending/approved` dạng thô (thiếu nhãn tiếng Việt cho nhóm hành động quỹ) |
| T-5 | Nhỏ | Sổ quỹ: dòng nạp qua webhook chỉ có tiêu đề là nội dung chuyển khoản (`SMQ7 XXXXXX`), không có "Nạp quỹ · …" như dòng seed |
| T-6 | Nhỏ (a11y) | Ô mã step-up không có trong cây semantics (`Opacity 0`), trình đọc màn hình không thấy ô nhập. Số dư ở thẻ hero Quỹ CLB cũng không có nhãn semantics |

## 4. Không kiểm được ở môi trường này (NOT VERIFIABLE, không tính là lỗi)
- Thông báo đẩy FCM / APNs tới thiết bị (FCM mặc định no-op khi thiếu khoá). Thông báo trong app và realtime qua WebSocket thì có kiểm ở J4.
- Đăng nhập Google / Facebook thật.
- Camera: quét QR (J10), chụp hoá đơn (J5).
- Thư OTP thật qua Resend / Brevo; chuyển khoản và webhook ngân hàng thật.
- Sinh trắc học, bàn phím số và autofill mã OTP của iOS / Android. Walk-through chạy bản **web** của app, chưa chạy trên máy Android / iOS.

## 5. Kết quả test sau khi sửa
- `flutter analyze`: No issues found.
- `flutter test`: 289 test, tất cả pass.
- Backend: không đổi mã nên không chạy lại `pytest` (bộ test dùng DB khác, ngoài phạm vi được phép của lần chạy này).
