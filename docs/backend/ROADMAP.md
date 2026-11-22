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
- [x] Đăng nhập OTP (SMS console / eSMS / SpeedSMS, Zalo console), Google, Apple, (Facebook, email: ngoài phạm vi gốc); hợp nhất danh tính `ACCOUNT_LINK_REQUIRED` → `/auth/link/confirm`; refresh token xoay vòng + cửa sổ 30 giây; tối đa 10 phiên; thiết bị và push token.
- [x] Onboarding gán Elo khởi điểm; `GET /me`, `PATCH /me/profile`, `/me/settings`, `/tiers`, `/seasons`; gate `ONBOARDING_REQUIRED`. *Chưa có:* xem hồ sơ người khác (`/players/{id}`) — làm cùng CLB vì cần lọc quyền riêng tư theo CLB chung.
- [x] Rate-limit OTP (SĐT 5/giờ + 10/ngày, IP 20/giờ, thiết bị 10/giờ), khoá SĐT sau 3 challenge sai. *Chưa có:* App Check / CAPTCHA (BR-01-09), rate-limit đăng nhập email.
- [x] Step-up bằng OTP (`/me/step-up`), liên kết / gỡ danh tính (`/me/identities`), danh sách phiên.
- [x] Xoá tài khoản: `GET /me/deletion-check`, `DELETE /me` (step-up) và job `account_purge`. *Chặn theo vai trò CLB* bổ sung ở Sprint 2.

## Sprint 2: CLB, phân quyền, mời (F03, F04 lõi, F10)
- [ ] Migration 0005–0007 và 0011. Seed venue CANON.
- [ ] Tạo CLB (kèm quỹ, policy, Chủ nhiệm, mã mời); CLB của tôi; tham gia (open / approval / invite_only); duyệt yêu cầu; rời CLB; đặt CLB chính.
- [ ] `PermissionService` kèm cache, `require()`; gán và thu hồi vai trò (I-01, I-15).
- [ ] `StepUpService` (OTP trước, sinh trắc học sau); `AuditService` có chuỗi hash.
- [ ] Mời: tạo, tạo lại, huỷ mã; xem trước công khai; chấp nhận (nhánh vào CLB).

## Sprint 3: Buổi giao lưu (F05)
- [ ] Migration 0009 (FK nối sang các bảng quỹ để ở sprint 4 nếu quỹ chưa có).
- [ ] Tạo, sửa, huỷ buổi; buổi lặp lại kèm job sinh buổi; lịch.
- [ ] Đăng ký và hàng chờ (test đồng thời: 50 người giữ slot cùng lúc không vượt số slot); huỷ đăng ký và đôn hàng chờ; check-in.
- [ ] Mời: chấp nhận (nhánh vào buổi); realtime kênh `session:{id}`.
- [ ] Job: đóng đăng ký, nhắc lịch, đánh dấu vắng mặt.

## Sprint 4: Quỹ (F08 lõi), sprint quan trọng nhất
- [ ] Migration 0008 cùng các trigger sổ quỹ. Property test bằng hypothesis: mọi chuỗi nghiệp vụ đều giữ Σ = 0.
- [ ] `LedgerService` (post, reverse, hold); `ChargeService` (quỹ tháng, phí buổi); **tất toán buổi** (F05 UC-05-10).
- [ ] Nạp tiền: tạo intent VietQR, webhook ngân hàng (adapter mock), đối soát, xác nhận thủ công, xử lý lệch số tiền, trễ hạn, trùng.
- [ ] Phiếu chi: tạo, gửi, duyệt 1 hoặc 2 cấp (kèm xác thực lại), chi tiền có biên lai.
- [ ] Công nợ: tính `standing`, ân hạn 7 ngày; realtime kênh `club:{id}:fund`.

## Sprint 5: Trận đấu & Elo (F06)
- [ ] Migration 0010. Viết `ScoringEngine` dạng logic thuần, có test đủ luật BWF (deuce, chạm 30, đổi sân, undo).
- [ ] Gợi ý ghép cặp; tạo trận; ghi điểm (REST theo lô, có `client_event_id`); khoá ghi điểm; realtime kênh `match:{id}`.
- [ ] Xác nhận và khiếu nại; tự xác nhận khi quá hạn; tính Elo idempotent; huỷ trận thì đảo Elo; bảng xếp hạng.

## Sprint 6: Thông báo & hoàn thiện MVP (F11 thông báo)
- [ ] Migration 0012. Ánh xạ sự kiện sang thông báo (các loại thuộc P0 trong F11); gửi qua FCM; giờ yên lặng; thực hiện hành động trong thông báo.
- [ ] Seed CANON đầy đủ để demo với app Flutter.
- [ ] Load test bằng k6; review bảo mật (OWASP API Top 10); cảnh báo và dashboard.
- [ ] **Mốc MVP: chạy xuyên suốt J0 → J1 → J4 → J5 → J10 trên app.**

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
- **D-06 (phát hành iOS cùng lúc)** ảnh hưởng tới Apple Sign-in (sprint 1) và StoreKit (sprint 9).
