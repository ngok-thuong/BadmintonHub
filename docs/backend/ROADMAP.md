# Lộ trình triển khai backend

> Sprint dài 2 tuần. Thứ tự đi theo phụ thuộc giữa các module (MODULES §0) và các luồng MVP: J0 (khởi động), J1/J2 (đi giao lưu, tổ chức buổi), J4/J5 (quỹ), J10/J11 (mời bằng QR).
> **Định nghĩa hoàn thành (DoD)** cho mọi hạng mục:
> - migration có kèm downgrade;
> - test của service đạt độ phủ mục tiêu;
> - các tiêu chí chấp nhận (mục 10 của F-doc) được viết thành test và đều pass;
> - `openapi.json` đã cập nhật và **sinh lại API-CATALOG**;
> - ERD §14 đã cập nhật nếu schema thay đổi;
> - ruff, mypy và CI đều xanh.

## Sprint 0: Nền móng (tuần 1–2)
- [x] Docker Compose: postgis:16 (cổng **5435**, đổi bằng `PG_PORT`), redis:7 (**6380**), api (**8010**), worker. *Chưa có minio.*
- [x] `core/`: config, db (async engine, UUIDv7, naming convention), errors kèm trace id, logging (structlog), pagination, idempotency, outbox `events.publish`, redis + rate-limit sliding window.
- [x] Migration 0001–0002 (extension, hàm, bảng hạ tầng). `alembic upgrade head`, `alembic check`, downgrade chạy trong CI.
- [x] Hạ tầng test: testcontainers (PostGIS thật), fakeredis, helper `phone_login`. *Chưa có factory_boy.*
- [x] CI (GitHub Actions): ruff, mypy, migration, pytest, xuất `openapi.json` và so diff contract.
- [x] Khung `workers/` (ARQ): `outbox_relay`, `housekeeping` (otp/auth_session/idempotency/outbox purge), `account_purge`.

## Sprint 1: Danh tính & hồ sơ (F01, F02 lõi)
- [x] Migration 0003–0004. Seed `tier_definitions` và mùa 2026.
- [x] Đăng nhập OTP (SMS console / eSMS / SpeedSMS, Zalo console), Google, Facebook (Android access token + iOS Limited Login). *23/11/2026: bỏ Apple và email + mật khẩu (migration 0012).* hợp nhất danh tính `ACCOUNT_LINK_REQUIRED` → `/auth/link/confirm`; refresh token xoay vòng + cửa sổ 30 giây; tối đa 10 phiên; thiết bị và push token.
- [x] Onboarding gán Elo khởi điểm; `GET /me`, `PATCH /me/profile`, `/me/settings`, `/tiers`, `/seasons`; gate `ONBOARDING_REQUIRED`. Thống kê, lịch sử Elo / trận và hồ sơ người khác (`/me/stats`, `/me/rating-events`, `/me/matches`, `/players/{id}` + head-to-head) làm ở T-2 (26/11/2026). *Chưa có:* huy hiệu (`/me/badges`), chặn / báo cáo.
- [x] Rate-limit OTP (SĐT 5/giờ + 10/ngày, IP 20/giờ, thiết bị 10/giờ), khoá SĐT sau 3 challenge sai. Đăng nhập email đã có hạn mức (soát lại 26/11/2026): mã OTP email theo BR-01-32 (60 giây giữa 2 lần, 5/giờ và 10/ngày mỗi email, 20/giờ mỗi IP, 10/giờ mỗi thiết bị, trần 80 % quota ngày; `app/services/identity/otp.py:194`), khoá email 30 phút sau 3 challenge cạn lượt (BR-01-35), đăng nhập mật khẩu khoá email sau 5 lần sai và chặn IP sau 30 lần sai trong 15 phút (BR-01-46; `app/services/identity/password.py:146`); App Check và CAPTCHA Turnstile cho luồng email (BR-01-33). Từ 26/11/2026 hạn mức theo IP tính theo IP thật sau proxy (`TRUSTED_PROXIES`, SECURITY_REVIEW F-6). *Chưa có:* CAPTCHA cho luồng OTP **SĐT** (BR-01-09; luồng SĐT đang tắt mặc định).
- [x] Step-up bằng OTP (`/me/step-up`), liên kết / gỡ danh tính (`/me/identities`), danh sách phiên.
- [x] Xoá tài khoản: `GET /me/deletion-check`, `DELETE /me` (step-up) và job `account_purge`. *Chặn theo vai trò CLB* bổ sung ở Sprint 2.

## Sprint 2: CLB, phân quyền, mời (F03, F04 lõi, F10)
- [x] Migration 0005–0007 và 0009 (mời). Seed venue CANON.
- [x] Tạo CLB (policy, Chủ nhiệm, mã mời 7 ngày; *quỹ làm ở Sprint 4*); CLB của tôi; tham gia (open / approval / invite_only); duyệt / từ chối / rút yêu cầu; mời trực tiếp; rời CLB (huỷ đăng ký buổi sắp tới); mời ra / cấm (step-up); đặt CLB chính.
- [x] `PermissionService` theo ma trận F04 §2.2, `require()`; gán và thu hồi vai trò (I-01, I-15) có If-Match + step-up. Cache Redis cho ngữ cảnh thành viên theo (CLB, người dùng), TTL 30 giây (`PERMISSION_CACHE_TTL_SECONDS`, 0 = tắt): mỗi entry mang token hợp lệ (toàn cục, CLB, CLB + người dùng); mọi thay đổi `club_members`, `club_member_roles`, `club_finance_policies` (tự phát hiện qua listener ORM, DML hàng loạt không gắn khoá thì xoá toàn bộ) thay token ngay trước và ngay sau COMMIT trong cùng request (`AppSession`, `app/core/permission_cache.py`); phiên có thay đổi chưa commit bỏ qua cache; Redis lỗi hoặc chậm quá 250 ms thì đọc DB. Test: `tests/test_permission_cache.py`. *Chưa:* ghi đè quyền (P1), chuyển giao Chủ nhiệm (P1).
- [x] `StepUpService` (OTP; sinh trắc học sau); `AuditService` chuỗi hash bằng trigger, xem và xác minh chuỗi.
- [x] Mời: tạo, tạo lại, huỷ mã; xem trước công khai (rate-limit); chấp nhận (vào CLB hoặc gửi yêu cầu).

## Sprint 3: Buổi giao lưu (F05)
- [x] Migration 0008 (+ 0010 `changed_at`). *FK sang bảng quỹ thêm ở migration quỹ.*
- [x] Tạo, sửa (If-Match), huỷ, kết thúc buổi; buổi lặp lại hằng tuần sinh trước 4 tuần + job sinh tiếp; lịch của tôi / của CLB.
- [x] Đăng ký và hàng chờ (test đồng thời 24 người / 8 slot không vượt); huỷ đăng ký (luật 4 giờ, 24 giờ sau khi đổi giờ/sân) và đôn hàng chờ; check-in (thủ công, QR xoay 30 giây, vị trí); chi phí + xem trước tất toán.
- [x] Mời: chấp nhận (nhánh vào buổi). *Chưa:* realtime kênh `session:{id}` (đang phát outbox event).
- [x] Job: đóng đăng ký, chuyển ongoing/finished, đánh dấu vắng mặt, sinh buổi lặp, hết hạn mã.
- [x] App Flutter: màn CLB, thành viên, vai trò, audit, lịch, chi tiết buổi, tạo buổi, mời buổi, tham gia bằng mã, quét QR, trang chủ, khám phá sân chạy bằng API thật (mock khi chưa đăng nhập).

## Sprint 4: Quỹ (F08 lõi), sprint quan trọng nhất
- [x] Migration 0011 (12 bảng quỹ) cùng trigger sổ kép: cân bằng (deferred), chỉ ghi thêm, cache số dư / tạm giữ. Property test bằng hypothesis: chuỗi nghiệp vụ ngẫu nhiên đều giữ Σ = 0, cache khớp, phải thu = Σ khoản mở.
- [x] `LedgerService` (post, đảo, hold); `ChargeService` (nhận tiền theo allocation, cấn trừ FIFO); tạm giữ theo chi phí buổi; **tất toán buổi** (F05 UC-05-10, phạt vắng / huỷ muộn BR-05-18).
- [x] Liên kết TK ngân hàng, số dư đầu kỳ, quy chế quỹ; tổng quan, biểu đồ thu chi, sổ giao dịch, chi tiết bút toán.
- [x] Nạp tiền: intent VietQR (EMVCo), webhook ngân hàng (HMAC, chống trùng, adapter chuẩn hoá), đối soát A1–A8, hàng chờ, xác nhận thủ công, ghi thu tay; hoàn tiền; đảo bút toán (gán lại đúng người, T10). *Chưa:* SSE (app poll 3 giây). Xoay vòng 2 secret webhook (24 giờ, `rotate_webhook_secret`, migration 0018) đã xong 26/11/2026, xem `SECURITY_REVIEW.md` §5.
- [x] Phiếu chi: nháp, gửi, duyệt 1 hoặc 2 cấp (kèm xác thực lại, hạn mức Thủ quỹ), từ chối, sao chép, ghi đã chi có biên lai và tạm giữ.
- [x] Quỹ tháng (job, idempotent), khoản thu tay; công nợ, nhắc nợ (tay + tự động); `standing`; ân hạn 7 ngày + chuyển nợ cho người bảo lãnh (đề xuất BR-08-39, D-05 chưa chốt); miễn / giảm.
- [ ] *Còn:* media (biên lai đang lưu id), thông báo push (đang phát outbox event), realtime kênh `club:{id}:fund`, xuất báo cáo (P1, Pro), D-01 chưa chốt nên chưa chặn theo gói.

## Sprint 5: Trận đấu & Elo (F06)
- [x] Migration 0013 (5 bảng trận, FK `rating_events.match_id`). `ScoringEngine` logic thuần, test đủ luật BWF §3.2 (deuce, chạm 30, đổi sân sau game và ở 11 game quyết định, nghỉ 60/120 giây, xoay ô giao đôi, undo qua ranh giới game) + property test (hypothesis).
- [x] Băng ghế chờ + `waited_turns`; gợi ý ghép cặp (cân bằng / bốc thăm, seed tái lập); xem trước Elo; tạo trận (kể cả lưu đội hình chờ); bắt đầu; ghi điểm REST theo lô (`client_event_id`, `seq`, server replay engine); khoá ghi điểm theo thiết bị + chuyển khoá; nhập kết quả đã đấu. *Chưa:* realtime kênh `match:{id}` / SSE (đang phát outbox `match.score_updated`), link livescore công khai (P1).
- [x] Xác nhận tap/QR, khiếu nại, BCM xử lý (giữ / sửa điểm / huỷ); job `match_auto_confirm`; tính Elo idempotent (CANON +18/−14); huỷ trận đã xác nhận (step-up, 7 ngày) thì đảo Elo; chỉnh Elo tay (UC-06-07); BXH tháng / mùa / tất cả. *Chưa:* cache 15 phút và mũi tên ▲▼ (cần `leaderboard_snapshots`, P1), thông báo push (Sprint 6).

## Sprint 6: Thông báo & hoàn thiện MVP (F11 thông báo)
- [x] **Realtime bằng WebSocket** (`/api/v1/ws`, hub + Redis pub/sub, kênh `user:{id}`, `club:{id}:fund`, `session:{id}`, `match:{id}`; API-CONVENTIONS §6). Thông báo trong app và số chưa đọc đẩy qua WebSocket; app bỏ poll 3 giây ở màn nạp quỹ.
- [x] Migration 0016 (`notifications`, `user_blocks`). Ánh xạ sự kiện sang thông báo (38 loại P0 mà sự kiện hiện có phát được); gửi qua FCM (có giao diện, mặc định no-op khi thiếu khoá); giờ yên lặng. Hành động trong thông báo (UC-11-03): `POST /me/notifications/{id}/actions/{action}` gọi thẳng service F03 (duyệt/từ chối yêu cầu, chấp nhận/bỏ qua lời mời) và F06 (xác nhận trận), ghi `action_state` cho mọi thông báo cùng thực thể (BR-11-28), đẩy realtime `notification.updated`.
- [x] Phần còn lại của F11 (26/11/2026, migration 0017): nhắc lịch `session_reminder` (job `session_reminders` mỗi phút theo `remind_before_min`, mỗi lượt đăng ký một lần cho mỗi giờ bắt đầu, đổi giờ thì nhắc lại, buổi huỷ thì bỏ, BR-11-07 giờ yên lặng); `guest_registration_pending` gửi người tạo buổi và người có `session.roster.manage`, hành động duyệt / từ chối gọi service F05, kèm `guest_registration_approved` / `_rejected` cho khách; collapse-update trong DB (BR-11-04, realtime `notification.updated` có `collapsed: true`); cache Redis số chưa đọc (khoá theo thế hệ, xoá khi tạo / đọc / đọc hết / hành động / xoá / purge, lỗi Redis thì đọc DB). *Chưa:* nhắc mốc huỷ miễn phí và nhắc BCM còn slot (UC-05-11 A1, A2); người vừa đăng ký sau thời điểm nhắc thì không được nhắc.
- [x] Seed CANON đầy đủ để demo với app Flutter (`app/scripts/seed_canon.py`, DATABASE §6; giả lập ngân hàng cho J4: `app/scripts/demo_bank_webhook.py`). *Chưa:* bảng tin (F09), thống kê tháng ngoài trận 18/11.
- [x] Load test bằng k6 (5 kịch bản, kết quả ở `LOADTEST.md`); review bảo mật OWASP API Top 10 2023 (`SECURITY_REVIEW.md`, 13 điểm đã sửa kèm test, ma trận BOLA `tests/test_security_bola.py`); Prometheus `/metrics`, alert rule và dashboard Grafana (`badmintonhub-be/ops/`). *Chưa:* NFR-02 (p95 < 300 ms ở 200 RPS) chưa đạt trên một tiến trình ở máy dev, cần đo lại trên staging; 2 việc bảo mật còn mở (SECURITY_REVIEW §3: O-4 phân trang, O-5 hạn mức theo luồng, chờ D-01); chưa có Alertmanager. Đã đóng 26/11/2026: IP thật sau proxy, rate limit chung, giới hạn WebSocket (F-6 đến F-8), người ghi điểm phải còn là thành viên (F-9), O-6 (image không chạy root, ghim `uv`), O-7 (ma trận phân quyền theo vai), O-8 (xoay khoá JWT theo `kid`), O-9 (`/health/ready`), O-10 (pip-audit + gitleaks trong CI), xem SECURITY_REVIEW §4–§5.
- [x] **Mốc MVP: chạy xuyên suốt J0 → J1 → J4 → J5 → J10 trên app.** *Đạt 25/11/2026 ([MVP_WALKTHROUGH.md](MVP_WALKTHROUGH.md)): J0, J4, J5, J10 đạt; J1 đạt sau khi nối app với API F06 (T-1). Còn lại ngoài mốc: phần F06 ngoài J1 (T-8), lõi đã đóng 26/11/2026 (nhập kết quả, khiếu nại / xử lý, huỷ có step-up, danh sách trận trong buổi). Khối mẫu ở Trang chủ / Cá nhân (T-2) đã đóng 26/11/2026.*

## P1 (sau MVP)
| Sprint | Nội dung |
|---|---|
| 7 | Sân & đặt sân (0101): bảng giá, giữ chỗ có EXCLUDE, CLB giữ sân cố định, đánh giá, tìm sân theo PostGIS, kèo mở |
| 8 | Bảng tin (0102): media presign và transcode, bài viết, bình luận, cảm xúc, kiểm duyệt; tìm kiếm (F11) |
| 9 | Gói Pro (0103): Google Play, App Store, entitlement, giới hạn gói Miễn phí; phân quyền nâng cao (0104): override, chuyển giao Chủ nhiệm, checkpoint audit, xuất báo cáo |
| 10 | Hồ sơ phụ (0105): chặn, báo cáo, xuất dữ liệu cá nhân, huy hiệu, snapshot BXH |

## Phụ thuộc vào quyết định chưa chốt
- **D-01 (ranh giới Miễn phí và Pro)** ảnh hưởng tới `EntitlementService` và các nhánh `PLAN_REQUIRED` ở sprint 4 và 9. Cần chốt **trước sprint 4**.
- **D-05 (hết ân hạn)** ảnh hưởng tới job `grace_expire` (sprint 4).
- **D-06 (phát hành iOS cùng lúc)** ảnh hưởng tới StoreKit (sprint 9) và rủi ro review 4.8 do không có Sign in with Apple (xem README D-06).
