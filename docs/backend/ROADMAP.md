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
- [ ] Docker Compose: postgis:16 (cổng **5433**), redis:7 (**6380**), minio (**9000/9001**); `.env.example` đã có đủ biến (ARCHITECTURE §9).
- [ ] `core/`: config, db (async engine, UnitOfWork), errors kèm trace id, logging (structlog), pagination, idempotency, outbox `events.publish`.
- [ ] Migration 0001–0002 (extension, hàm, bảng hạ tầng). `alembic upgrade head` chạy được trong CI.
- [ ] Hạ tầng test: testcontainers, factories, fixture client có sẵn người dùng đã đăng nhập.
- [ ] CI (GitHub Actions): ruff, mypy, pytest, xuất openapi, so sánh diff contract.
- [ ] Khung `workers/` (ARQ), job `outbox_relay`.

## Sprint 1: Danh tính & hồ sơ (F01, F02 lõi)
- [ ] Migration 0003–0004. Seed `tier_definitions` và mùa 2026.
- [ ] Đăng nhập OTP (SMS console), Google, Apple; refresh token xoay vòng; thiết bị và push token.
- [ ] Onboarding gán Elo khởi điểm; `GET/PATCH /me`, `/me/settings`; xem hồ sơ người khác (có lọc quyền riêng tư).
- [ ] Rate-limit OTP và đăng nhập.
- [ ] Xoá tài khoản: yêu cầu xoá và job `account_purge`.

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
