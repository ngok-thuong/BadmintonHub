# SmashClub Design System — "Rally"

> **Nguồn sự thật duy nhất** cho giao diện FE của BadmintonHub/SmashClub: prototype (`badmintonhub-fe/prototype`), app Flutter (`badmintonhub-fe/mobile`) và mọi màn mới trên Stitch.
> Phiên bản **1.2**, cập nhật 19/11/2026: 1.1 chốt *app nền sáng*, 1.2 tách *thiết kế riêng cho iOS và Android*.
> Code tương ứng: `prototype/assets/js/theme.js` (tokens), `prototype/assets/css/app.css` (component và motion), `prototype/assets/js/app.js` (hành vi).
> Đọc kèm: `IA.md` (điều hướng), `CANON.md` (dữ liệu mẫu), `features/*.md` (đặc tả tính năng).

---

## 0. Bảy nguyên tắc vàng
1. **App nền sáng.** Nền trang luôn là `paper #F5F6FA`, nội dung nằm trên thẻ trắng. Màu tối chỉ dùng trong danh sách cho phép ở §2.3.
2. **Mỗi màn có tối đa một điểm nhấn tối.** Thường là một thẻ `card-dark` chứa thông tin quan trọng nhất của màn.
3. **Lime chỉ đặt trên nền tối hoặc làm nền cho chữ ink.** Không bao giờ viết chữ lime trên nền sáng.
4. **Xanh court là màu hành động.** Một màn chỉ có một nút `btn-primary` chính.
5. **Mọi con số dùng font `num`.** Gồm Elo, tiền, tỉ số, giờ và mã. Luôn bật tabular-nums.
6. **Tiếng Việt có dấu đầy đủ, dữ liệu mẫu theo `CANON.md`.** Không tự bịa số liệu.
7. **Mọi tương tác đều có phản hồi.** Gồm nhấn, chuyển trang, thành công, lỗi. Đồng thời tôn trọng `prefers-reduced-motion`.

---

## 1. Concept
**"Sân cầu lúc lên đèn".** Ý tưởng không phải là làm app tối, mà là dùng *chi tiết* để gợi không khí sân đấu buổi tối:
- đường kẻ sân mờ trên thẻ hero;
- màu **lime** của đèn và quả cầu bay, dùng cho những gì đang "sống" (LIVE, Elo tăng, slot trống);
- màu **xanh court** của thảm sân, dùng cho hành động.

Cảm giác hướng tới: thể thao, tin cậy (có liên quan đến tiền), gọn gàng và nhanh.

---

## 2. Màu

### 2.1 Bảng màu (tokens)
| Nhóm | 950 | 900 | 800 | 700 | 600 | 500 | 400 | 300 | 200 | 100 | 50 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **ink** | `#070A1A` | **`#0B1026`** | `#141B3A` | `#232B52` | `#3A4370` | `#6B7290` | `#9AA0B8` | `#C5C9D8` | `#E4E7F0` | `#EEF0F6` | `#F5F6FA` |
| **court** | | | | `#0F3FCC` | **`#1E5BFF`** | `#3D74FF` | `#6B95FF` | | `#C7D6FF` | `#E6EDFF` | `#F2F6FF` |
| **lime** | | | | | `#7FA300` | `#B8E62E` | **`#D4FF3A`** | | `#EBFF9E` | `#F4FFD1` | |
| **coral** | | | | | `#E0392D` | **`#FF5A4E`** | | | `#FFC2BC` | `#FFE9E6` | |
| **gold** | | | | | `#C98A00` | `#FFB800` | **`#FFC83D`** | | | `#FFF4D1` | |

Các alias thường dùng: `paper = #F5F6FA` · `line = #E4E7F0` · `muted = #6B7290` · `white = #FFFFFF`.

### 2.2 Vai trò ngữ nghĩa
| Vai trò | Token | Dùng cho |
|---|---|---|
| Nền trang | `paper` | Mọi màn (trừ 3 màn immersive) |
| Bề mặt | `white` | Thẻ, sheet, input |
| Bề mặt phụ | `ink-100 #EEF0F6` | `card-soft`, `btn-ghost`, track |
| Chữ chính | `ink-900` | Tiêu đề, nội dung |
| Chữ phụ | `muted` | Mô tả, nhãn, thời gian |
| Viền | `line` | Thẻ phẳng, input, phân cách |
| Hành động | `court-600` | Nút chính, link, trạng thái được chọn, focus ring |
| Sống / thành công | `lime-400` trên nền tối · `lime-100` + `#5E7A00` trên nền sáng | LIVE, Elo +, đã check-in, slot trống |
| Lỗi / nợ / thua | `coral-500` · nền mềm `coral-100` + chữ `coral-600` | Thua, nợ quỹ, xoá, lỗi mạng |
| Cảnh báo / hạng / quản trị | `gold-400` · nền mềm `gold-100` + chữ `#9A6A00` | Hạng Vàng, chip "Quản trị", hạn sắp hết |
| Thông tin | `court-100` + `court-700` | Chip thông tin, banner gợi ý |

### 2.3 Khi nào được dùng nền tối (danh sách cho phép)
| Được phép | Cách dùng |
|---|---|
| **Thẻ hero** (`card-dark`) | Mỗi màn tối đa 1 thẻ: buổi tối nay, số dư quỹ, hero CLB, hồ sơ, paywall, phần "Thắng" ở sheet kết quả |
| **Bottom nav** | Thanh nổi màu ink |
| **Splash** | Toàn màn hình |
| **Đăng nhập** | Chỉ nửa trên (hero thương hiệu). Nửa dưới là sheet trắng |
| **Máy quét QR** | Toàn màn hình (camera) |

**Không bao giờ dùng nền tối cho:** trang lỗi, cài đặt, danh sách, form, ghi điểm trực tiếp, thông báo.

### 2.4 Tương phản
- Chữ ink trên paper hoặc trắng: AAA.
- Chữ trắng trên `court-600`: khoảng 5,8:1 (AA).
- Chữ `muted` trên paper: khoảng 4,6:1. Chỉ dùng cho chữ từ 12px trở lên.
- Chữ lime trên ink: rất cao. Chữ lime trên trắng: **cấm**.
- Thông tin không được chỉ dựa vào màu. Thắng/thua phải có chữ "THẮNG/THUA" hoặc icon; nợ phải có số tiền.

---

## 3. Chữ

### 3.1 Font
| Vai trò | Font | Ghi chú |
|---|---|---|
| Toàn bộ chữ | **Be Vietnam Pro** 400/500/600/700/800 | Hiển thị dấu tiếng Việt chuẩn |
| Số (`.num`, `.money`) | **Space Grotesk** 500/600/700 | `font-variant-numeric: tabular-nums`, letter-spacing −0.02em |
| Icon | **Material Symbols Rounded** | Xem §6 |

### 3.2 Thang cỡ chữ
| Token | Cỡ / line-height | Weight | Tracking | Dùng cho |
|---|---|---|---|---|
| `display` | 34 / 38 | 800 | −0.035em | Wordmark, tiêu đề splash |
| `h1` | 26 / 32 | 800 | −0.025em | Tiêu đề lớn trong trang, số Elo lớn |
| `h2` | 20 / 26 | 700–800 | −0.015em | Tiêu đề thẻ hero |
| `h3` | 16 / 22 | 700 | −0.01em | Tên thẻ, tên CLB |
| section title | 17 / 22 | 800 | −0.02em | `section-head h2` |
| header title | 18 / 24 | 800 | −0.02em | Tiêu đề trên app bar |
| `body` | 14 / 20 | 400–600 | 0 | Nội dung |
| `small` | 12 / 16 | 400–600 | 0 | Phụ đề, meta |
| `micro` | 10.5 / 14 | 700 | +0.06–0.08em, VIẾT HOA | Kicker, nhãn nhóm |
| `score` | 56 / 56 | 700 (num) | −0.04em | Bảng điểm trực tiếp |
| `money` | 32 / 36 | 700 (num) | −0.03em | Số dư quỹ |

### 3.3 Quy tắc
- Line-height của tiêu đề tối thiểu bằng 1,1 lần cỡ chữ, để dấu tiếng Việt không bị cắt.
- **Kicker** (chữ nhỏ viết hoa phía trên tiêu đề) có màu court trên nền sáng và lime trên nền tối.
- Định dạng dữ liệu:
  - Tiền viết `65.000 ₫` (dấu chấm phân nghìn, khoảng trắng trước ₫). Không viết `65k`, trừ khi nằm trong chip chọn nhanh (`+50k`).
  - Elo viết `1.420`, thay đổi Elo viết `+18` hoặc `−12` (dùng dấu trừ thật `−`).
  - Thứ và ngày: `Thứ Năm, 19/11/2026` hoặc ngắn gọn `T5 · 19/11`. Giờ: `19:30`. Khoảng giờ dùng en dash: `19:30 – 21:30`.
  - Tỉ số: `21–18`, kết quả trận `2–1`.
  - Mã viết HOA và dùng font num: `8QXK2M`, `#EXP-1042`, `#AUD-88219`.

---

## 4. Khoảng cách và bố cục
- **Lưới 4pt.** Các bước thường dùng: 4 · 8 · 12 · 16 · 20 · 24 · 32.
- Chiều rộng tối đa của app là **430px**. Trên desktop, app được căn giữa như một khung điện thoại.
- **Lề ngang của trang: 16px.** Khoảng cách giữa các section: **20px**.
- Padding thẻ: `card` 16px · `card-dark` 18px · `card-soft` 12px.
- **Header** cao 64px cộng safe-area-top. **Bottom nav** cao 76px tổng (thanh 60px, cách mép 10px) cộng safe-area-bottom.
- Padding của `.app-main`: trên = header + 8px; dưới = nav + 24px. Màn không có nav thì dưới = 112px, chừa chỗ cho `action-bar`.
- **Vùng chạm tối thiểu 44×44px.** Icon button 42px; nút ghi điểm 72px.

### 4.1 Bốn khuôn màn hình
| Khuôn | Cấu trúc | Ví dụ |
|---|---|---|
| **Tab** | header (brand mark) · `app-main` · bottom nav | Trang chủ, Lịch đấu, Khám phá, CLB của tôi, Cá nhân |
| **Chi tiết** | header (nút back) · (club-tabs) · `app-main` · có thể có nav | Chi tiết buổi, Quỹ, BXH |
| **Form / luồng** | header (back hoặc close) · `app-main` · `action-bar` cố định ở đáy, không có nav | Tạo buổi, Tạo CLB, OTP, Sửa hồ sơ |
| **Immersive** | không có header chuẩn, toàn màn hình | Splash, máy quét QR |

### 4.2 Thiết kế theo nền tảng: iOS và Android
Brand (màu, font, hoạ tiết, component) **giống nhau** trên cả hai nền tảng. **Phần khung hệ thống** thì theo quy ước của từng nền tảng, để app không bị che và có cảm giác như app gốc.

| Hạng mục | **iOS** (iPhone có Dynamic Island hoặc notch) | **Android** (Material 3, camera đục lỗ) |
|---|---|---|
| Vùng an toàn trên | `safe-area-inset-top` khoảng 59pt (Dynamic Island), 47pt (notch). **Không đặt gì** trong vùng này ngoài nền header | Thanh trạng thái 24–36dp. Edge-to-edge, nội dung bắt đầu dưới thanh trạng thái |
| Vùng an toàn dưới | Thanh home 34pt. Thanh nav nổi đặt **phía trên** nó, có lớp mờ phía sau | Thanh cử chỉ khoảng 20dp, được tính vào padding của thanh nav |
| Header màn chi tiết | Chevron ‹ (`arrow_back_ios_new`), **tiêu đề căn giữa** 17pt/800 | Mũi tên ← (`arrow_back`), **tiêu đề căn trái** 20/700, cao 64 |
| Header màn tab | Brand mark và tiêu đề căn trái (giống nhau trên hai nền tảng) | Như iOS |
| Bottom nav | **Thanh nổi** màu ink, bo 22, viên lime trượt, cách mép 10px | **NavigationBar M3**: tràn viền, nền `#F2F4FA`, cao 80dp, viên lime 64×32 nằm sau icon, nhãn 12/600 (đang chọn: 800) |
| Nhấn nút | Scale .97 và mờ .88, **không có ripple** | **Ripple** và rung nhẹ (`vibrate 6ms`) |
| Toggle | Kiểu iOS: 46×28, núm trắng | **Switch M3**: 52×32, núm 16 → 24, có viền |
| Toast / snackbar | **Banner trên cùng**, ngay dưới Dynamic Island | **Snackbar dưới cùng**, nằm trên thanh nav, bo 8 |
| Tay nắm sheet | 36×5, xám `#C5C9D8` | 32×4, xám `#9AA0B8` |
| Chuyển trang | **Push iOS**: trang mới trượt vào 100% từ phải, trang cũ lùi 30% và tối đi, 380ms; back thì đảo chiều; vuốt từ mép trái để back | **Shared axis X**: trượt 8% kèm fade 420ms; hỗ trợ cử chỉ back dự đoán (predictive back) |
| Thanh trạng thái trên màn tối | Chữ trắng (`light-content`) ở Splash, Đăng nhập, máy quét QR | Như iOS (chữ sáng) |

Quy tắc chung: **mọi phần tử cố định ở trên hoặc dưới màn hình** (header, nav, `action-bar`, FAB, toast, khung camera) phải cộng thêm `--safe-t` / `--safe-b` (prototype) hoặc `MediaQuery.padding` / `SafeArea` (Flutter). **Không bao giờ** dùng `top: 0` mà không cộng vùng an toàn.

**Prototype:**
- `theme.js` tự nhận nền tảng từ user agent và gán `html[data-platform="ios|android"]`.
- Có thể ép bằng `?platform=ios|android`. Mô phỏng máy bằng `?device=iphone|android` (vẽ thanh trạng thái, Dynamic Island hoặc lỗ camera, thanh home); `?device=none` để tắt.
- `index.html` có nút chuyển **iPhone 15 Pro / Pixel 8**.
- Trang tối đặt `<body data-statusbar="light">`.
- Mọi trang có meta PWA (`apple-mobile-web-app-capable`, `black-translucent`), nên khi "Thêm vào màn hình chính" trên iPhone, app chạy toàn màn hình và vẫn không bị che.

---

## 5. Hình khối và chiều sâu
| Token | Giá trị | Dùng cho |
|---|---|---|
| radius `card` | 20px | Thẻ thường |
| radius hero | 24px | `card-dark` |
| radius `btn` | 14px (sm 11px, lg 16px) | Nút, input |
| radius `sheet` | 28px (2 góc trên) | Bottom sheet |
| radius `pill` | 999px | Chip, avatar, toggle |
| radius nav | 22px | Thanh bottom nav |
| shadow `card` | `0 1px 2px rgba(11,16,38,.04), 0 8px 24px -12px rgba(11,16,38,.14)` | Thẻ |
| shadow `lift` | `0 2px 4px rgba(11,16,38,.06), 0 18px 40px -16px rgba(11,16,38,.28)` | Thẻ nổi, popover |
| shadow `court` | `0 10px 30px -10px rgba(30,91,255,.55)` | Nút chính, FAB |
| shadow `glow` | lime 45% / 55% | Chỉ dành cho LIVE |

Không dùng bóng đổ cứng (đen, offset lớn). Chiều sâu tạo bằng lớp sáng hoặc tối và độ mờ (blur).

---

## 6. Icon
- Dùng **Material Symbols Rounded** (class `.ms`). Mặc định 22px, `FILL 0`, `wght 500`.
- Kích cỡ: `ms-xs` 15 · `ms-sm` 18 · mặc định 22 · `ms-lg` 28.
- Trạng thái *active* (tab đang chọn, đã thích) dùng `ms-fill` (FILL 1, wght 600).
- Icon nằm trong ô màu (`row-icon` 40px, bo 12px): nền là màu mềm của nhóm ngữ nghĩa, icon là màu đậm của cùng nhóm.
- Bộ icon cố định cho các khái niệm:

| Khái niệm | Icon |
|---|---|
| buổi | `calendar_month` |
| trận / ghi điểm | `scoreboard` |
| sân | `location_on` / `map` |
| quỹ | `account_balance_wallet` |
| nạp tiền | `qr_code_2` |
| QR quét | `qr_code_scanner` |
| Elo | `trending_up` |
| hạng | `workspace_premium` |
| quản trị | `shield_person` |
| thành viên | `groups` |
| thông báo | `notifications` |

---

## 7. Hoạ tiết nhận diện
1. **Đường kẻ sân:** `.card-dark` tự có SVG đường biên sân mờ (độ mờ 9%), cùng quầng sáng court ở góc trên phải và lime ở góc dưới trái.
2. **Rally stripe:** `.rally-stripe`, sọc chéo lime xen `#C2EE22`. Dùng duy nhất cho tag **LIVE / TỐI NAY / ĐANG DIỄN RA**.
3. **Brand mark:** ô vuông bo 11px màu ink. Bên trong là quả cầu: đế lime, lông trắng, vòng xanh court.
4. **Wordmark:** "Smash" màu trắng hoặc ink, "**Club**" màu lime trên nền tối.
5. **Quả cầu 3D** (`data-shuttle3d`), chỉ ở 4 nơi: Splash, nửa trên Đăng nhập, hero Trang chủ (bản mini), sheet kết thúc trận. Không lạm dụng.

---

## 8. Component

> Mỗi component ghi theo dạng: **class trong prototype**, cột **Flutter** là tên widget nên dùng trong `lib/core/ui/`.

| Component | Prototype | Thông số | Flutter |
|---|---|---|---|
| App bar | `<header data-app-header data-kicker data-title data-back data-actions>` | Xem §4.2 cho phần khác nhau giữa iOS và Android. 64px, nền paper 82% kèm blur 18; cuộn xuống thì có bóng; trái là brand mark hoặc back; action là icon button 42px | `RallyAppBar` |
| Bottom nav | `<nav data-app-nav data-active>` | 5 tab: Trang chủ · Lịch đấu · Khám phá · CLB · Cá nhân; viên lime trượt sang tab mới (spring 550ms); badge coral 7px | `RallyNavBar` |
| Tab con CLB | `<div data-club-tabs data-active>` | Tổng quan · Bảng tin · Quỹ · Xếp hạng · Thành viên; gạch chân court 3px trượt theo tab | `ClubTabBar` |
| Nút | `btn` + `btn-primary / ink / lime / ghost / outline / glass / danger / danger-soft` | Cao 48 (sm 36, lg 56), bo 14, chữ 14.5/700, nhấn thì scale .965, có ripple | `RallyButton(variant:, size:)` |
| Chip | `chip` + `chip-court / lime / lime-soft / coral / gold / ink / glass / outline`, `chip-lg`, `chip-select` | Cao 24 (lg 32), chữ 11.5/700, icon 14 | `RallyChip` |
| Segmented | `.seg[data-seg-for]` (`seg-dark`) | Track `#E9ECF3`, thumb trắng trượt (spring 450ms), nút cao 36 | `RallySegmented` |
| Input | `field` · `field-label` · `input` · `input-icon` | Cao 50, viền 1.5px `line`; khi focus viền court kèm vòng 4px court 12% | `RallyTextField` |
| Toggle / check / slider | `toggle` · `check` · `input.range` | Toggle 46×28; check 22px bo 7; slider có phần đã chọn tô court | `RallySwitch`, `RallyCheckbox`, `RallySlider` |
| Thẻ | `card` · `card-flat` · `card-soft` · `card-dark` · `glass` | Xem §5; `glass` = trắng 8% kèm blur 12, chỉ đặt trong `card-dark` | `RallyCard(tone:)`, `RallyHeroCard` |
| Hàng danh sách | `list` · `list-row` · `row-icon` | Padding 12px theo chiều dọc, phân cách `ink-100` | `RallyListTile` |
| Avatar | `avatar` (`-sm` 30 · mặc định 40 · `-lg` 56 · `-xl` 84), `av-1…6`, `av-ink`, `is-online`, `avatar-stack` | Chữ viết tắt; người dùng hiện tại là `av-ink` (nền ink, chữ lime); stack chồng −8px | `RallyAvatar`, `AvatarStack` |
| Thanh tiến độ | `progress > i[data-progress]` (`-lime`, `-dark`) | Cao 8, chạy dần trong 1,1s | `RallyProgressBar` |
| FAB | `fab` | Cao 56, bo 18, màu court, nảy vào khi mở trang | `RallyFab` |
| Thanh CTA | `action-bar` | Cố định ở đáy, nền chuyển màu từ paper | `BottomActionBar` |
| Bottom sheet | `.sheet#id` + `data-sheet-open/close`, `?sheet=` | Bo 28, có tay nắm 44×5, kéo xuống quá 90px thì đóng, backdrop ink 50% | `showRallySheet()` |
| Toast | `SC.toast(msg, icon)` / `data-toast` | Nền ink, icon lime, xuất hiện ở trên cùng, tự ẩn sau 2,4s | `RallyToast` (SnackBar tuỳ biến) |
| QR | `data-qr` (`qr.js`) | Module ink trên nền trắng, logo ở giữa, tia quét lime | `qr_flutter` + `RallyQrCard` |
| Skeleton | `skeleton` | Nền `#E9ECF3`, dải shimmer chạy 1,4s | `RallySkeleton` |
| Trạng thái rỗng / lỗi | xem `pages/system/states.html` | Vòng tròn màu mềm 96px kèm icon, tiêu đề h3, mô tả muted, 1 nút chính và 1 nút phụ | `RallyStateView(type:)` |
| Ô nhập mã | 6 ô 48×56, font num, tự nhảy ô | Dùng cho OTP, mã mời, mã CLB | `CodeInput` |

### 8.1 Trạng thái của component
- **Hover:** nền tối hơn 1 bậc (`ghost` → `ink-200`).
- **Nhấn:** scale 0.92–0.965 và ripple.
- **Disabled:** độ mờ 45%, bỏ pointer events. Luôn kèm dòng giải thích vì sao bị khoá.
- **Focus:** vòng 4px court 12% (input) hoặc outline court.
- **Loading:** spinner trong nút; nội dung đang tải thay bằng skeleton.

---

## 9. Pattern nghiệp vụ

| Pattern | Quy ước hiển thị |
|---|---|
| **Hạng Elo** | `chip-gold` + icon `workspace_premium` + tên hạng ("Vàng II"); số Elo dùng font num ngay cạnh. Thang hạng xem `CANON.md` |
| **Elo thay đổi** | Tăng: `chip-lime` (nền tối) hoặc `chip-lime-soft` (nền sáng), "+18". Giảm: `chip-coral`, "−12" |
| **Vai trò CLB** | Chủ nhiệm `chip-gold` · Thủ quỹ `chip-court` · Ban chuyên môn `chip-ink` · Thành viên `chip` |
| **Tiền quỹ** | Số dư: `money` trong `card-dark`. Thu: chữ ink, có "+". Chi: chữ ink, có "−". Nợ: `coral-600` |
| **Slot buổi** | Đã đăng ký: avatar. Trống: viền nét đứt lime nhấp nháy. Hàng chờ: `chip-gold`. Đã check-in: tick lime |
| **Trạng thái phiếu chi** | Chờ duyệt `chip-gold` · Đã duyệt `chip-lime-soft` · Từ chối `chip-coral` · Cần 2 người duyệt: banner `gold-100` |
| **LIVE / tối nay** | `rally-stripe` + `live-dot` |
| **Quản trị** | Mục chỉ dành cho quản trị có `chip-gold` "Quản trị" kèm icon `shield_person` |
| **Hành động nhạy cảm** | Đổi quyền, duyệt chi, xoá tài khoản: mở sheet xác nhận lại (FaceID và OTP, hoặc gõ "XOÁ"), nút dùng `btn-danger` |
| **Mã mời** | Chữ to, font num, 6 ký tự cách đều; bấm để sao chép, nút đổi thành ✓ |

---

## 10. Chuyển động (motion)

### 10.1 Tokens
| Token | Giá trị | Dùng cho |
|---|---|---|
| `ease-out` | `cubic-bezier(.16,1,.3,1)` | Mặc định: vào trang, sheet, thanh tiến độ |
| `ease-spring` | `cubic-bezier(.34,1.56,.64,1)` | Nút, chip, nav pill, segmented, toast |
| fast | 200ms | Hover, đổi màu |
| base | 350–450ms | Segmented, chip pop |
| slow | 500–700ms | Sheet, reveal, nav pill |
| count | 1200ms, ease-out mũ 4 | Đếm số |
| stagger | 60ms mỗi phần tử, tối đa 480ms | Các phần tử vào trang |

### 10.2 Danh mục hiệu ứng
| Hiệu ứng | Ở đâu | Cách làm |
|---|---|---|
| Chuyển trang | Mọi trang | View Transitions: trang mới trượt vào 8% kèm fade 420ms, trang cũ lùi 6%; khi back thì đảo chiều; header và nav đứng yên |
| Vào trang | Con trực tiếp của `.app-main` | Fade lên 14px, lần lượt cách nhau 60ms |
| Đếm số | `data-count` | Số dư, Elo, thống kê |
| Nghiêng 3D | `data-tilt` (tối đa 7°) | Thẻ hero, thẻ CLB, có phản sáng |
| Nav pill | Bottom nav | Trượt từ tab cũ sang tab mới bằng spring |
| Ghi điểm | match-live | Số lật (flip), cầu bay theo parabol, ô giao cầu đổi bên |
| Thành công | Đăng ký, tạo, nạp, duyệt | Confetti 4 màu và toast; tick vẽ dần |
| Lỗi | Mã sai, thiếu trường | Rung (`shake`) 500ms kèm viền coral |
| Hàng chờ / LIVE | `live-dot` | Vòng sóng lan ra (ping) 1,6s |
| QR | `qr.js` | Tia quét chạy lên xuống; tạo mã mới thì QR "nở" ra |
| Podium | BXH | Các khối mọc lên lần lượt, avatar nảy |
| Quả cầu 3D | §7.5 | Bay vào theo cung; kéo để xoay; chạm đúp để smash |

### 10.3 Quy tắc
- Hiệu ứng phải phục vụ một trong ba mục đích: **định hướng** (chuyển trang), **phản hồi** (nhấn, thành công, lỗi), hoặc **nhấn mạnh** (số quan trọng). Không thêm hiệu ứng chỉ để trang trí.
- Không hiệu ứng nào dài quá 1,6s, trừ animation lặp nhẹ như ping và float.
- Khi người dùng bật `prefers-reduced-motion`: tắt toàn bộ animation, nội dung hiện ngay, confetti và quả cầu 3D không chạy.

---

## 11. Nội dung và câu chữ
- Xưng hô **"bạn"**, giọng thân thiện và ngắn gọn. Ví dụ: "Giữ slot #8", không viết "Vui lòng tiến hành đăng ký".
- Nút bắt đầu bằng động từ: *Tạo buổi, Nạp quỹ, Giữ slot, Duyệt, Gửi yêu cầu*.
- Thông báo lỗi phải nói **lý do và cách xử lý**. Ví dụ: "Elo của bạn 1.200 thấp hơn mức tối thiểu 1.250 · Nhắn chủ nhiệm".
- Thuật ngữ cố định:
  - **Buổi giao lưu** (session) chứa nhiều **trận** (match).
  - **CLB** là nhóm.
  - **Quỹ** là tiền của CLB; app chỉ ghi sổ, không có "ví" hay "SmashPay".
  - **Chủ nhiệm, Thủ quỹ, Ban chuyên môn, Thành viên** là 4 vai trò.
- Không dùng tiếng Anh trong UI, trừ thuật ngữ quen thuộc: Elo, QR, OTP, LIVE, Pro.

---

## 12. Khả năng tiếp cận (accessibility)
- Vùng chạm tối thiểu 44px. Nút ghi điểm và nút chính ở sân nên cao từ 56px trở lên.
- Mọi icon button phải có `aria-label` (Flutter: `Semantics` hoặc `tooltip`).
- Hỗ trợ phóng to chữ hệ thống đến 130% mà không vỡ bố cục: không cố định chiều cao cho khối chứa chữ.
- Trạng thái thể hiện bằng màu thì phải kèm chữ hoặc icon (§2.4).
- Màn ghi điểm có tuỳ chọn **giữ màn hình sáng** (wake lock).

---

## 13. Ánh xạ sang Flutter (`badmintonhub-fe/mobile`)
```
lib/core/ui/
  tokens/app_colors.dart      // ink/court/lime/coral/gold scales + semantic (AppColors.paper, .action, .live…)
  tokens/app_typography.dart  // Be Vietnam Pro + Space Grotesk (google_fonts), TextTheme theo §3.2, AppText.num()
  tokens/app_spacing.dart     // s4..s32, pageGutter=16, sectionGap=20
  tokens/app_radius.dart      // card 20, hero 24, button 14, sheet 28
  tokens/app_shadows.dart     // card, lift, court, glow
  tokens/app_motion.dart      // Curves: easeOut=Cubic(.16,1,.3,1), spring=Cubic(.34,1.56,.64,1); durations
  theme/app_theme.dart        // ThemeData.light(): scaffoldBackgroundColor=paper, colorScheme(primary=court600, secondary=ink900, tertiary=lime400, error=coral500, surface=white)
  widgets/…                   // RallyButton, RallyChip, RallyCard, RallyHeroCard, RallyAppBar, RallyNavBar, ClubTabBar, RallySegmented, CodeInput, RallyStateView, RallySkeleton, AvatarStack…
```
- **Theo nền tảng (§4.2):**
  - Kiểm tra bằng `Theme.of(context).platform` / `defaultTargetPlatform`. Đặt các widget thích ứng trong `lib/core/ui/adaptive/`:
    - `AdaptiveAppBar`: iOS căn giữa và dùng `CupertinoIcons.back`; Android căn trái và dùng `Icons.arrow_back`.
    - `AdaptiveNavBar`: iOS là thanh nổi tuỳ biến; Android là `NavigationBar` M3 với `indicatorColor: lime400`.
    - `Switch.adaptive`; toast dùng `RallyToast` (iOS ở trên, Android dùng `SnackBar` ở dưới).
  - Chuyển trang: `PageTransitionsTheme` với iOS là `CupertinoPageTransitionsBuilder` (có vuốt để back), Android là `PredictiveBackPageTransitionsBuilder` hoặc shared axis (gói `animations`).
  - Vùng an toàn: luôn bọc bằng `SafeArea` hoặc dùng `MediaQuery.paddingOf(context)`. Bật edge-to-edge trên Android (`SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)`). Màu chữ thanh trạng thái dùng `AnnotatedRegion<SystemUiOverlayStyle>` (dark cho trang sáng, light cho Splash, Đăng nhập, máy quét QR).
  - Rung phản hồi: Android dùng `HapticFeedback.selectionClick()`; iOS chỉ rung ở sự kiện quan trọng (`lightImpact`).
- Chỉ dùng `ThemeData` sáng. Không làm dark theme cho đến khi có quyết định mới; mục Cài đặt hiện ghi "Tối: Sắp có".
- Package: `google_fonts`, `material_symbols_icons` (bản Rounded), `qr_flutter`, `mobile_scanner`, `flutter_animate` (stagger, shake, pop), `confetti`; quả cầu 3D dùng `flutter_cube` hoặc model glTF với `model_viewer_plus`.
- Chuyển trang: `go_router` với `CustomTransitionPage` slide 8% kèm fade 420ms theo `easeOut`.
- Đếm số: `TweenAnimationBuilder<double>`. Nghiêng 3D: `Transform` với `Matrix4.rotateX/Y` theo vị trí ngón tay.

---

## 14. Quy trình làm màn mới
1. Thêm route vào `IA.md` và `prototype/assets/js/app.js` (`ROUTES`).
2. Thêm dữ liệu mẫu vào `CANON.md` nếu chưa có.
3. Nếu thiết kế trên Stitch: dùng design system **"SmashClub Rally"** (`assets/10743326013899865321`), khổ MOBILE, prompt ghi rõ "LIGHT page background". Lưu HTML gốc vào `stitch-export/`.
4. Dựng trang trong prototype bằng component ở §8. Không copy class Tailwind của Stitch.
5. Chạy checklist §15, chụp màn hình bằng headless Chrome rồi soát lại.

## 15. Checklist trước khi merge UI
- [ ] Nền sáng; nếu có khối tối thì nằm trong danh sách cho phép ở §2.3 và tối đa 1 thẻ hero.
- [ ] Không có chữ lime trên nền sáng.
- [ ] Chỉ có 1 nút chính (`btn-primary` hoặc `btn-lime`) trên mỗi màn hoặc mỗi sheet.
- [ ] Mọi con số dùng font `num`; tiền, Elo, ngày đúng định dạng ở §3.3; số liệu khớp `CANON.md`.
- [ ] Tiếng Việt đủ dấu; thuật ngữ đúng §11.
- [ ] Mọi nút đều dẫn tới trang, toast hoặc sheet; không có nút "chết".
- [ ] Có trạng thái loading, rỗng và lỗi khi màn có dữ liệu từ API.
- [ ] Vùng chạm từ 44px; icon button có nhãn.
- [ ] Không tràn ngang ở khổ 360–430px; không có lỗi console.
- [ ] Đã xem trên **cả iPhone 15 Pro và Pixel 8** (`index.html`): không phần nào bị Dynamic Island, lỗ camera, thanh home hoặc thanh cử chỉ che; header, nav, toast, toggle và back đúng kiểu nền tảng (§4.2).
- [ ] Animation tuân theo §10 và tắt được bằng reduced-motion.

## 16. Lịch sử thay đổi
| Ngày | Phiên bản | Thay đổi |
|---|---|---|
| 19/11/2026 | 1.0 | Ra đời bộ nhận diện "Rally" (thay cho "SmashPay" của Stitch); tokens, component, motion |
| 19/11/2026 | 1.2 | **Thiết kế riêng cho iOS và Android** (§4.2): vùng an toàn cho Dynamic Island và thanh home; header, nav (thanh nổi so với M3 NavigationBar), toggle, toast, chuyển trang theo nền tảng; mô phỏng thiết bị trong prototype |
| 19/11/2026 | 1.1 | Chốt **app nền sáng**: màn ghi điểm và các màn lỗi chuyển sang sáng; danh sách cho phép dùng nền tối; thêm component cho đăng nhập, onboarding, paywall và trạng thái |
