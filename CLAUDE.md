# BadmintonHub

Ứng dụng **mobile** cộng đồng cầu lông all-in-one: kết nối người chơi, quản lý nhóm, lên lịch buổi chơi, tổ chức trận đấu, xếp hạng người chơi, tìm sân.

## Tech stack
- **Mobile (FE):** Flutter (Dart) — Riverpod (state), go_router (routing), dio (HTTP), freezed + json_serializable (model), flutter_localizations (i18n)
- **Backend (BE):** Python 3.12 + FastAPI, SQLAlchemy 2 (async), Alembic, Pydantic v2
- **Database:** PostgreSQL + PostGIS (tìm sân theo vị trí)
- **Cache / queue / realtime:** Redis (pub/sub, rate limit), ARQ cho job nền (nhắc lịch, tính ranking)
- **Auth:** JWT access + refresh token; đăng nhập email + mật khẩu (đăng ký xác thực OTP email), mã email phụ, Google, Facebook; không Apple
- **Push:** Firebase Cloud Messaging (FCM/APNs)
- **Tooling:** `uv`, `ruff`, `pytest`, `mypy`; Docker Compose cho môi trường dev

## Cấu trúc repo (monorepo)
```
badmintonhub-fe/            # FRONTEND
  mobile/                   # Flutter app (lib/features/<feature>/{data,domain,presentation})
  prototype/                # Prototype HTML click-through (xem docs/design/IA.md)
badmintonhub-be/            # BACKEND — FastAPI
  app/
    api/            # routers (v1)
    core/           # config, security, deps
    models/         # SQLAlchemy models
    schemas/        # Pydantic schemas
    services/       # business logic (ranking, matchmaking, chia tiền sân)
  alembic/
  tests/
  docker-compose.yml        # postgres(postgis), redis, api
docs/design/                # DESIGN-SYSTEM.md, IA.md, CANON.md, features/, screens/, stitch-export/
docs/spec/                  # Đặc tả: README (phạm vi, actor, NFR), USE-CASES (103 UC), ERD (68 bảng), features/F01–F12
docs/backend/               # Thiết kế BE: ARCHITECTURE, MODULES, DATABASE, API-CONVENTIONS, API-CATALOG (sinh tự động), ASYNC-INTEGRATIONS, ROADMAP
```

## Lệnh thường dùng
**Backend** (trong `badmintonhub-be/`):
- Cài deps: `uv sync`
- Chạy dev: `uv run uvicorn app.main:app --reload`
- Lint/format: `uv run ruff check . && uv run ruff format .`
- Test: `uv run pytest`
- Migration: `uv run alembic revision --autogenerate -m "..."` → `uv run alembic upgrade head`

**Mobile** (trong `badmintonhub-fe/mobile/`):
- Cài deps: `flutter pub get`
- Codegen: `dart run build_runner build --delete-conflicting-outputs`
- Lint: `flutter analyze` · Format: `dart format .`
- Test: `flutter test`
- Chạy: `flutter run`

**Hạ tầng** (trong `badmintonhub-be/`): `docker compose up -d` (postgres + redis + api)

**Prototype** (trong `badmintonhub-fe/prototype/`): `python3 serve.py` (tắt cache) → mở http://localhost:5500

## Domain chính
- **Player**: hồ sơ, trình độ, khu vực
- **Group**: nhóm chơi, thành viên, vai trò (owner/admin/member)
- **Session**: buổi chơi (sân, thời gian, số slot, chi phí chia đều)
- **Match**: trận đơn/đôi, tỉ số, kết quả
- **Ranking**: điểm xếp hạng (Elo/Glicko) cập nhật theo kết quả trận
- **Court**: sân cầu lông, vị trí (PostGIS), giờ mở cửa, giá

## Thiết kế UI (bắt buộc)
- Mọi giao diện FE (prototype, Flutter, màn Stitch mới) tuân theo **`docs/design/DESIGN-SYSTEM.md`** (design system "Rally"). Đọc file này trước khi làm bất kỳ UI nào và chạy checklist §15 trước khi xong.
- **App nền sáng.** Nền tối chỉ dùng cho: 1 thẻ hero mỗi màn, bottom nav, Splash, nửa trên màn Đăng nhập, máy quét QR.
- Điều hướng theo `docs/design/IA.md`. Dữ liệu mẫu theo `docs/design/CANON.md`.
- Stitch: project `3821463572234138015`, design system "SmashClub Rally" (`assets/10743326013899865321`), luôn dùng khổ MOBILE.

## Đặc tả nghiệp vụ
- Trước khi code một chức năng, đọc `docs/spec/features/Fxx-*.md` tương ứng (UC, BR, API, tiêu chí chấp nhận).
- Schema DB, model SQLAlchemy và migration phải khớp **`docs/spec/ERD.md`**; đổi schema thì cập nhật ERD (§14 Lịch sử thay đổi).
- Khoá quyền theo ma trận trong `docs/spec/features/F04-roles-audit.md` §2.2.
- Backend tuân theo `docs/backend/` (kiến trúc tầng, module sở hữu bảng, thứ tự migration, quy ước API). Tiền **chỉ** đi qua `LedgerService` (sổ kép, chỉ ghi thêm).
- Sửa bảng API trong F-doc thì chạy lại `python3 docs/backend/tools/gen_api_catalog.py`.
- Dev cục bộ dùng cổng Postgres **5435**, Redis **6380**, API **8010** (máy đang có dịch vụ khác chiếm 5432/5433/5434/6379/8080; đổi được qua `PG_PORT`/`REDIS_PORT`/`API_PORT` của docker compose).

## Quy ước
- API version hoá dưới `/api/v1`; OpenAPI là nguồn sự thật cho contract FE ↔ BE.
- BE: router mỏng, logic nằm trong `services/`; type hint đầy đủ; mọi thay đổi schema DB phải có Alembic migration.
- FE: tổ chức theo feature (`lib/features/<feature>/{data,domain,presentation}`); không gọi API trực tiếp trong widget.
- UI text mặc định tiếng Việt qua i18n (ARB), không hard-code chuỗi.
- Không commit secrets (`.env`, keystore, `google-services.json`, `GoogleService-Info.plist`).
- Commit message theo Conventional Commits (`feat:`, `fix:`, `chore:`…).
- Viết test cho logic nghiệp vụ (ranking, chia tiền sân, ghép cặp).
