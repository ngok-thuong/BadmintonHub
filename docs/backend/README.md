# Backend BadmintonHub: tài liệu phân tích và thiết kế

> Dành cho đội backend (`badmintonhub-be/`). Đặc tả nghiệp vụ nằm ở [`docs/spec/`](../spec/README.md); bộ tài liệu này trả lời câu hỏi **"xây backend như thế nào"**.
> Phiên bản 1.0, ngày 20/11/2026.

| Tài liệu | Nội dung |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | Kiến trúc tổng thể, cấu trúc thư mục, các tầng, xác thực và phân quyền, giao dịch và đồng thời, bảo mật, quan sát, triển khai |
| [MODULES.md](MODULES.md) | 14 module backend: trách nhiệm, bảng sở hữu, service và hàm chính, sự kiện phát và nhận, job |
| [DATABASE.md](DATABASE.md) | Bảng cần cho MVP và cho P1, thứ tự migration, trigger và hàm DB, bảng hạ tầng, seed, partition, lưu giữ và backup |
| [API-CONVENTIONS.md](API-CONVENTIONS.md) | Quy ước REST, lỗi, phân trang, idempotency, step-up, realtime, versioning |
| [API-CATALOG.md](API-CATALOG.md) | **186 endpoint** sinh tự động từ đặc tả F01–F12 (`tools/gen_api_catalog.py`) |
| [ASYNC-INTEGRATIONS.md](ASYNC-INTEGRATIONS.md) | Job nền (ARQ), outbox và sự kiện, WebSocket, webhook ngân hàng và store, push, OTP, lưu trữ media |
| [ROADMAP.md](ROADMAP.md) | Lộ trình triển khai theo sprint, kèm checklist và định nghĩa hoàn thành (DoD) |

## Tóm tắt
- **Kiểu kiến trúc:** *modular monolith*. Một codebase FastAPI, chia module theo domain. Có 4 loại tiến trình: `api`, `worker`, `scheduler`, `media-worker`.
- **Ngăn xếp công nghệ:** Python 3.12 · FastAPI · SQLAlchemy 2 (async, asyncpg) · Alembic · Pydantic v2 · PostgreSQL 16 + PostGIS · Redis 7 (cache, pub/sub, hàng đợi ARQ, rate-limit) · S3 tương thích (dev dùng MinIO) · FCM.
- **Dữ liệu:** 68 bảng nghiệp vụ theo [ERD 1.1](../spec/ERD.md), cộng 3 bảng hạ tầng (`outbox_events`, `idempotency_keys`, `alembic_version`). MVP cần **48 bảng**, P1 thêm 20 bảng.
- **Nguyên tắc vàng:**
  1. Router mỏng, logic nằm ở service.
  2. Tiền chỉ đi qua `LedgerService`, ghi theo sổ kép, chỉ ghi thêm.
  3. Mọi quyền kiểm tra bằng `require(permission)` theo ma trận F04.
  4. Sự kiện phát qua outbox, trong cùng transaction.
  5. Mọi thay đổi schema có migration và cập nhật ERD.

## Chạy cục bộ
> Máy dev đang có dịch vụ khác chiếm cổng 5432–5434, 6379, 8080 và 8081. Vì vậy dev của BadmintonHub dùng **5435** (Postgres), **6380** (Redis), **8010** (API), **9000/9001** (MinIO). Đổi cổng host bằng biến `PG_PORT`, `REDIS_PORT`, `API_PORT` khi chạy `docker compose`.

```bash
cd badmintonhub-be
cp .env.example .env            # rồi chỉnh DATABASE_URL / REDIS_URL theo cổng ở trên
docker compose up -d postgres redis
uv sync
uv run alembic upgrade head
uv run uvicorn app.main:app --reload --port 8010     # http://localhost:8010/docs
uv run arq app.workers.WorkerSettings              # worker + cron
```
Test: `uv run pytest` tự bật một container PostGIS tạm (testcontainers, cần Docker). Muốn dùng Postgres có sẵn thì đặt `TEST_DATABASE_URL`. Redis trong test là `fakeredis`.

Dev OTP: `SMS_PROVIDER=console` in mã OTP ra log của API. Đặt thêm `OTP_DEBUG_ECHO=true` (chỉ có hiệu lực khi `ENVIRONMENT=development`) thì `/auth/otp/request` trả kèm `debug_code` để test app.

Trạng thái hiện tại (22/11/2026): xong Sprint 0 (trừ MinIO, realtime) và Sprint 1 (F01 đầy đủ, F02 phần lõi). Xem [ROADMAP.md](ROADMAP.md).
