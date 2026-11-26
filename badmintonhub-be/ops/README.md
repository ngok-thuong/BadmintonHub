# Vận hành: metrics, cảnh báo, dashboard

| Tệp | Nội dung |
|---|---|
| `prometheus/alerts.yml` | Recording rule và alert rule (sức khoẻ, tỉ lệ lỗi, độ trễ p95, WebSocket) |
| `prometheus/alerts.test.yml` | Unit test của rule (`promtool test rules`) |
| `prometheus/scrape.example.yml` | Cấu hình scrape mẫu (job phải tên `badmintonhub-api`; job `badmintonhub-api-ready` probe `/health/ready` qua blackbox exporter) |
| `grafana/badmintonhub-api.json` | Dashboard Grafana "BadmintonHub API" (import, chọn datasource Prometheus) |

## Metrics API xuất ra (`GET /metrics`, `app/core/metrics.py`)

| Metric | Kiểu | Nhãn |
|---|---|---|
| `bh_http_requests_total` | counter | `method`, `route`, `status` |
| `bh_http_request_duration_seconds` (`_bucket`, `_sum`, `_count`) | histogram, bucket 5 ms đến 10 s | `method`, `route` |
| `bh_http_requests_in_flight` | gauge | — |
| `bh_ws_connections` | gauge (theo từng tiến trình) | — |
| `process_start_time_seconds`, `process_resident_memory_bytes`, `process_cpu_seconds_total`, `process_open_fds` | chuẩn của prometheus-client | — |

- `route` là **mẫu route không có tiền tố `/api/v1`** (ví dụ `/clubs/{club_id}`), đường dẫn không khớp route nào gộp vào `unmatched`. Request tới `/metrics` không được đếm.
- Bảo vệ: đặt `METRICS_TOKEN`, Prometheus gửi `Authorization: Bearer <token>`. Không có token thì `/metrics` chỉ mở ở development/test, còn staging/production trả 404.
- Mỗi tiến trình uvicorn có registry riêng: chạy một tiến trình mỗi container và scrape từng replica, không scrape qua load balancer.

## Cảnh báo

| Nhóm | Alert | Điều kiện | Mức |
|---|---|---|---|
| Sức khoẻ | `BhApiInstanceDown` | `up == 0` trong 2 phút | critical |
| | `BhApiNoInstances` | job không còn target trong 5 phút | critical |
| | `BhApiRestarted` | khởi động lại hơn 2 lần trong 15 phút | warning |
| | `BhApiNoTraffic` | không có request nào trong 15 phút | warning |
| | `BhApiNotReady` | `GET /health/ready` thất bại (Postgres hoặc Redis không trả lời trong 2 giây) suốt 2 phút | critical |
| Lỗi | `BhHighErrorRate` | 5xx trên 2 % trong 5 phút (có ít nhất 0,2 RPS) | warning |
| | `BhVeryHighErrorRate` | 5xx trên 10 % trong 2 phút | critical |
| | `BhRouteErrors` | một route có 5xx trên 5 % trong 10 phút | warning |
| | `BhBankWebhookRejected` | webhook ngân hàng bị từ chối hơn 5 lần trong 15 phút | warning |
| | `BhLoginThrottling` | hơn 1 request xác thực bị 429 mỗi giây trong 10 phút | warning |
| Độ trễ | `BhReadLatencyP95High` | p95 của GET trên 300 ms trong 10 phút (NFR-02) | warning |
| | `BhLatencyP95High` | p95 toàn bộ trên 1 s trong 5 phút | critical |
| | `BhRouteLatencyP95High` | p95 một route trên 1 s trong 10 phút (trừ đăng nhập mật khẩu) | warning |
| | `BhLoginLatencyP95High` | p95 đăng nhập mật khẩu trên 2,5 s trong 10 phút | warning |
| | `BhRequestsPilingUp` | hơn 100 request đang xử lý trên một instance trong 5 phút | warning |
| WebSocket | `BhWsConnectionsHigh` | hơn 2 000 kết nối trên một instance trong 10 phút | warning |
| | `BhWsConnectionsDropped` | tổng kết nối giảm quá nửa trong 5 phút (khi trước đó trên 20) | warning |
| | `BhWsNoConnections` | có lưu lượng HTTP nhưng 0 kết nối WebSocket trong 15 phút | warning |

Ngưỡng là điểm khởi đầu. Ngưỡng 2 000 kết nối WebSocket là ước lượng, chưa có soak test (xem `docs/backend/LOADTEST.md`). `/health` chỉ là liveness (không kiểm tra DB/Redis, dùng cho liveness probe: khởi động lại không chữa được DB sập). `/health/ready` là readiness: `SELECT 1` tới Postgres và `PING` tới Redis, trả 503 khi một trong hai lỗi; dùng cho readiness probe của load balancer/orchestrator và cho `BhApiNotReady` qua blackbox exporter (module `http_2xx`, job `badmintonhub-api-ready` trong `scrape.example.yml`). Cả hai không trả tên môi trường ở staging/production. Chưa cấu hình Alertmanager (nơi nhận cảnh báo) vì chưa có môi trường staging.

## Kiểm tra

```bash
promtool check rules ops/prometheus/alerts.yml
(cd ops/prometheus && promtool test rules alerts.test.yml)
promtool check config --syntax-only ops/prometheus/scrape.example.yml
python3 -c "import json; json.load(open('ops/grafana/badmintonhub-api.json'))"
```
