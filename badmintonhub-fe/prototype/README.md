# SmashClub — Prototype giao diện (click-through)

Đây là prototype HTML cho app mobile, chỉ dùng để duyệt UX, luồng điều hướng và motion trước khi code Flutter.

## Chạy
```bash
cd badmintonhub-fe/prototype
python3 serve.py          # giống http.server nhưng tắt cache (sửa CSS/JS là thấy ngay), port 5500
# mở http://localhost:5500  (index = bản đồ màn hình + khung điện thoại)
```
Ở `index.html`, chọn **iPhone 15 Pro** hoặc **Pixel 8** để xem giao diện theo từng nền tảng: thanh trạng thái, Dynamic Island hoặc lỗ camera, thanh home, cùng header, nav và toggle đúng kiểu. Khi mở một trang riêng lẻ, thêm `?device=iphone|android` để mô phỏng, `?platform=ios|android` để ép kiểu, `?device=none` để tắt.

Phải chạy qua HTTP. Nếu mở bằng `file://`, hiệu ứng chuyển trang (View Transitions) sẽ không chạy. Nên xem trên Chrome hoặc Edge với DevTools ở chế độ mobile, khung 390–430px.

## Tài liệu liên quan
- `docs/design/IA.md`: sitemap, route, luồng người dùng. Muốn biết trang nào nối với trang nào thì xem file này.
- `docs/design/DESIGN-SYSTEM.md`: **design system "Rally"** (nguyên tắc, màu, chữ, component, motion, ánh xạ Flutter, checklist). Bắt buộc đọc trước khi làm UI.
- `docs/design/CANON.md`: dữ liệu mẫu. **Mọi trang phải dùng đúng số liệu ở đây.**
- `docs/design/screens/*.md`: phân tích từng màn Stitch, gồm cả lỗi cần sửa.
- `docs/design/stitch-export/*.html`: HTML gốc lấy từ Stitch, chỉ để tham chiếu.

## Khung một trang
```html
<!doctype html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Tên màn · SmashClub</title>
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Be+Vietnam+Pro:wght@400;500;600;700;800&family=Space+Grotesk:wght@500;600;700&family=Material+Symbols+Rounded:opsz,wght,FILL,GRAD@20..48,100..700,0..1,-50..200&display=swap">
<script src="https://cdn.tailwindcss.com/3.4.17"></script>
<script src="../../assets/js/theme.js"></script>
<link rel="stylesheet" href="../../assets/css/app.css">
<!-- chỉ khi dùng quả cầu 3D: -->
<!-- <script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js" defer></script>
     <script src="../../assets/js/shuttle3d.js" defer></script> -->
<script src="../../assets/js/app.js" defer></script>
</head>
<body>
<header data-app-header data-kicker="CLB Smashers Q7" data-title="Quỹ CLB" data-back="home" data-actions="bell,more"></header>
<main class="app-main">
  <div data-club-tabs data-active="fund"></div>   <!-- chỉ các trang thuộc CLB -->
  <section class="card">…</section>
</main>
<nav data-app-nav data-active="club"></nav>       <!-- bỏ đi ở màn immersive / form -->
</body>
</html>
```
Trang mẫu tham khảo: `pages/home/home.html`.

## Hook khai báo (do `assets/js/app.js` xử lý)
| Hook | Ý nghĩa |
|---|---|
| `data-app-header` | `data-title`, `data-kicker`, `data-back` (khóa route như `home`, `wallet`… hoặc `auto` để dùng history.back), `data-actions="search,bell,avatar,more,share,settings,close"`, thêm `data-dark` cho header tối. Phần tử con được giữ lại làm action riêng. |
| `data-app-nav data-active` | `home` · `sessions` · `explore` · `club` · `profile` |
| `data-club-tabs data-active` | `overview` · `feed` · `fund` · `ranking` · `members` |
| `<a href>` / `data-href` | điều hướng. Dùng **đường dẫn tương đối** (`../wallet/topup.html`). Thêm `data-back` để chạy hiệu ứng lùi. |
| `data-success="msg"` | hiện toast, rồi chuyển tới `href`/`data-href` sau 1,1s. Có thể kèm `data-confetti`, `data-delay`. |
| `data-toast="msg"` (`data-toast-icon`) | hiện toast cho tính năng chưa có. Link `href="#"` tự hiện toast mặc định. |
| `data-sheet-open="id"` / `data-sheet-close` | mở/đóng bottom sheet `<div class="sheet" id="id">`. Có thể mở bằng URL `?sheet=id`. |
| `data-count="3450000" data-format="money|int|percent|signed"` | đếm số khi phần tử hiện ra |
| `<div class="progress"><i data-progress="70"></i></div>` | thanh tiến độ chạy dần |
| `data-tilt="6"` | nghiêng 3D theo con trỏ, có phản sáng |
| `.seg[data-seg-for="g"]` + `button[data-seg="a"]` + `[data-seg-panel="g:a"]` | segmented control có thumb trượt. Có thể chọn sẵn tab bằng `?g=a`. |
| `[data-chip-group]` (hoặc `="multi"`) | nhóm chip chọn một hoặc chọn nhiều (`.chip-select`) |
| `input.range` | slider có phần đã chọn được tô màu |
| `data-shuttle3d data-variant="hero|mini" [data-interactive]` | quả cầu 3D. Gọi `el._shuttle.smash()` để chạy hiệu ứng đập cầu. |
| JS: `SC.toast() SC.confetti() SC.openSheet() SC.fmt.money() SC.param()` | API dùng trong script riêng của trang |

## Component CSS (`assets/css/app.css`)
- **Bề mặt:** `card`, `card-flat`, `card-soft`, `card-dark` (có đường kẻ sân), `glass`, `rally-stripe`.
- **Nút:** `btn` + `btn-primary|ink|lime|ghost|outline|glass|danger|danger-soft`, kích cỡ `btn-sm|btn-lg`, `btn-block`.
- **Chip:** `chip` + `chip-court|lime|lime-soft|coral|gold|ink|glass|outline`, `chip-lg`, `chip-select`.
- **Form:** `field`, `field-label`, `input`, `input-icon`, `toggle`, `check`, `range`.
- **Danh sách:** `list`, `list-row`, `row-icon`. **Avatar:** `avatar` (`-sm|-lg|-xl`, `av-1…6`, `av-ink`, `is-online`), `avatar-stack`.
- **Khác:** `progress` (`-lime`, `-dark`), `fab`, `action-bar` (thanh CTA cố định ở đáy cho màn không có nav), `sheet`, `seg`, `seg-dark`, `section-head`, `kicker`, `num`, `money`, `live-dot`, `float`, `skeleton`, `pop`, `shake`, `flip`.
- **Tailwind token:** `ink-*`, `court-*`, `lime-*`, `coral-*`, `gold-*`, `paper`, `line`, `muted`. Font `font-num`. Cỡ chữ `text-display|h1|h2|h3|body|small|micro|score|money`. Bo góc `rounded-card|btn|sheet`. Bóng `shadow-card|lift|glow|court`.

## Quy tắc
1. Dùng tiếng Việt có dấu đầy đủ. Tiền viết `65.000 ₫`, Elo viết `1.420`. Số liệu lấy theo `CANON.md`.
2. Mọi nút và link phải đi tới trang theo `IA.md`, hoặc hiện toast hay mở sheet. Không để nút "chết".
3. Màn form hoặc immersive: không đặt `data-app-nav`, đặt CTA trong `.action-bar`.
4. Chữ lime chỉ đặt trên nền tối. Trên nền sáng dùng `chip-lime-soft` hoặc `text-lime-600`.
5. Không dùng ảnh ngoài. Avatar dùng chữ viết tắt; ảnh và video thay bằng gradient, SVG hoặc khối màu có icon.
