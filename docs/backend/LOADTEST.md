# Load test (k6)

Kịch bản nằm ở `badmintonhub-be/loadtest/k6/`, dữ liệu do `loadtest/setup_fixtures.py` sinh ra. Tài liệu này ghi cách chạy và kết quả lần chạy thật gần nhất.

## 1. Cách chạy

Luôn chạy trên một cơ sở dữ liệu **riêng, bỏ đi được** (script ghi thẳng vào Postgres). Không dùng DB dev hay `bh_mvp`.

```bash
# 0. k6 (không cần sudo): tải bản linux-amd64 từ github.com/grafana/k6/releases vào ~/.local/bin
# 1. DB riêng + migrate
docker exec badmintonhub-be-postgres-1 psql -U badminton -d postgres -c "create database bh_loadtest"
cd badmintonhub-be
export DATABASE_URL=postgresql+asyncpg://badminton:badminton@localhost:5435/bh_loadtest
export REDIS_URL=redis://localhost:6380/5
export JWT_SECRET=$(openssl rand -hex 32) ENVIRONMENT=development EMAIL_SENDER=console EMAIL_MX_CHECK=false
uv run alembic upgrade head
# 2. API (một tiến trình, cùng biến môi trường)
uv run uvicorn app.main:app --host 127.0.0.1 --port 8101 --log-level warning &
# 3. Dữ liệu: 40 người chơi, 1 CLB có quỹ, 1 buổi đang diễn ra, 8 trận đang chấm điểm
uv run python -m loadtest.setup_fixtures --users 40 --matches 8 --api http://127.0.0.1:8101
# 4. Từng kịch bản
export BASE_URL=http://127.0.0.1:8101
for s in notifications auth ws fund_topup scoring_batch; do loadtest/run.sh $s; done
```

Lưu ý:
- `loadtest/fixtures.json` chứa access token (sống 15 phút) nên **không commit** (đã có trong `loadtest/.gitignore`). Chạy lại `setup_fixtures` trước mỗi đợt, nhất là trước `scoring_batch` (`seq` của mỗi trận bắt đầu từ 1).
- Tăng tải bằng biến môi trường của k6: `-e STAGES='[{"duration":"30s","target":100}]'`, `-e USERS=40`, `-e VUS=8 -e DURATION=2m`, `-e BATCH_POINTS=5`, `-e WS_HOLD_MS=30000`.
- `run.sh` dùng `k6` cục bộ nếu có, không thì dùng image `grafana/k6`.

## 2. Lần chạy 25/11/2026

| | |
|---|---|
| Phiên bản | nhánh `sprint6-ops-security` (sau commit `56bc248`), k6 v2.4.0 |
| Máy | máy dev dùng chung, 14 nhân, 30 GB RAM; **load average khoảng 7 đến 12** trong lúc đo (nhiều dịch vụ khác và một lượt chạy E2E cùng lúc) |
| API | **1 tiến trình uvicorn** (1 event loop), cổng 8101, log console từng request |
| Dữ liệu | Postgres `bh_loadtest` (docker, cổng 5435), Redis db 5 (cổng 6380); 40 người dùng, mỗi người 60 thông báo, 8 trận `live` |
| Tải | mức vừa phải, mỗi kịch bản 30 đến 35 giây, tổng khoảng 3 phút |

### Kết quả

| Kịch bản | Tải | Số request | RPS | Tỉ lệ lỗi | p95 (đo ở client) | Ngưỡng trong script |
|---|---|---|---|---|---|---|
| `notifications` | 20 VU, 35 s | 1 652 | 43,5 | 0 % | `GET /me/notifications` **437 ms** (p99 476 ms, trung vị 256 ms); `GET /me/notifications/unread-count` **404 ms** | **Không đạt**: p95 < 250 ms và < 150 ms |
| `auth` | 5 VU, 35 s | 628 | 17,7 | 0 % | đăng nhập mật khẩu 611 ms; `GET /auth/me` 77 ms; refresh 102 ms | Đạt (1 500 / 300 / 800 ms) |
| `ws` | 50 VU, 35 s, giữ kết nối 5 s | 298 kết nối (7,5 kết nối/s), 894 khung mỗi chiều | — | 0 lỗi | `auth_ok` 18 ms (lớn nhất 196 ms); pong 1 ms; bắt tay 5,7 ms | Đạt (500 / 200 ms) |
| `fund_topup` | 10 VU, 35 s | 1 664 (411 vòng tạo, gửi lại, đọc, huỷ) | 45,6 | 0 % | tạo payment intent 414 ms (p99 472 ms); `GET /payment-intents/{id}` **252 ms** | **Không đạt sát nút**: GET p95 < 250 ms (252 ms); tạo intent đạt (500 ms) |
| `scoring_batch` | 5 VU, 30 s, 6 sự kiện mỗi request | 469 (2 784 sự kiện, 91 sự kiện/s) | 15,4 | 0 % | `POST /matches/{id}/events` **401 ms** (p99 500 ms, trung vị 82 ms) | **Không đạt sát nút**: p95 < 400 ms (401 ms) |

Mọi kiểm tra chức năng (`checks`) đạt 100 %: đăng nhập, refresh, đăng xuất; gửi lại cùng `Idempotency-Key` trả đúng intent cũ; gửi lại cùng lô sự kiện chấm điểm được nhận là trùng (I-09); mọi kết nối WebSocket đều xác thực được.

Phía server (`GET /metrics` sau khi chạy): không có request nào trả 5xx; tổng theo route khớp với số k6 gửi (`/me/notifications` 1 088, `/funds/{fund_id}/payment-intents` 822, `/matches/{match_id}/events` 469, `/auth/password/login` 217 gồm cả bước `setup()`); `bh_http_requests_in_flight` và `bh_ws_connections` về 0 sau khi kết thúc.

### Nhận xét

1. **Không có lỗi nào** ở mức tải này; các ngưỡng trượt đều là ngưỡng độ trễ.
2. **Một tiến trình API bão hoà ở khoảng 45 request/giây** với các route đọc/ghi thông thường. Ở `notifications`, request nhanh nhất mất 10 ms nhưng trung vị là 245 ms với 20 VU: request xếp hàng trên một event loop. Chưa profile nên chưa khẳng định được nguyên nhân chính (CPU của tiến trình API, hay tranh chấp CPU với các dịch vụ khác trên máy đang có load average xấp xỉ số nhân).
3. **NFR-02 (p95 < 300 ms ở 200 RPS cho API đọc) chưa được chứng minh.** Lần chạy này chỉ đạt khoảng 44 RPS với p95 khoảng 430 ms trên một tiến trình, trên máy đang bận. Cần đo lại trên máy riêng với nhiều tiến trình/replica trước khi kết luận.
4. Đăng nhập mật khẩu trung bình 259 ms, p95 611 ms với 5 VU: Argon2id tốn CPU có chủ đích, đây là route sẽ nghẽn trước khi có đợt đăng nhập đồng loạt.
5. WebSocket rất nhẹ ở 50 kết nối đồng thời; chưa thử giữ lâu hay hàng nghìn kết nối, nên ngưỡng cảnh báo `BhWsConnectionsHigh` (2 000 kết nối mỗi tiến trình) mới là ước lượng.
6. Hai ngưỡng trượt 1 đến 2 ms (`fund_topup`, `scoring_batch`) nằm trong sai số của một máy dùng chung; không nên coi là hồi quy.

### Việc nên làm tiếp

- Đo lại trên máy riêng (hoặc staging) với 2 đến 4 replica sau reverse proxy, tải tăng dần tới 200 RPS, mỗi kịch bản ít nhất 5 phút.
- Profile `GET /me/notifications` và chuỗi xác thực của mỗi request (1 lệnh Redis + đọc `auth_sessions`, `users`, `player_profiles`) để biết thời gian đi đâu; cân nhắc cache số chưa đọc trong Redis (đã ghi ở ROADMAP Sprint 6).
- Pool kết nối DB đang để mặc định của SQLAlchemy (5 + 10 tràn, `app/core/db.py`): cần cấu hình theo số replica trước khi tăng tải.
- Soak test WebSocket (vài nghìn kết nối, giữ 10 phút, có phát sự kiện) để đặt lại ngưỡng cảnh báo.
- Kịch bản còn thiếu: đăng ký buổi chơi đồng thời vào suất cuối, webhook ngân hàng, danh sách buổi chơi.
