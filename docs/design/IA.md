# Information Architecture — SmashClub (BadmintonHub)

> Bản IA chuẩn hoá, thay cho cấu trúc gốc trên Stitch. Prototype trong `badmintonhub-fe/prototype/` và app Flutter (`badmintonhub-fe/mobile/lib/features/`) đều theo cấu trúc này.

## 1. Vì sao đổi
| Vấn đề trên Stitch | Cách xử lý |
|---|---|
| Ví quỹ là tab gốc, trong khi quỹ luôn thuộc về **một CLB** | Đưa Quỹ vào tab **CLB** thành tab con |
| Tab "Cộng đồng" bị dùng cho cả Bảng tin lẫn Khám phá sân | Tách thành tab **Khám phá** (sân + kèo mở) và **CLB → Bảng tin** |
| Màn BXH có bottom nav khác các màn khác | Một bottom nav duy nhất, BXH là tab con của CLB |
| Không có màn Cá nhân, không có lối vào các màn quản trị | Thêm `profile`; quản trị đi qua CLB → Thành viên |
| 3 màn "Chỉnh sửa vai trò" gần như giống nhau | Gộp thành `admin/member-access.html` gồm 3 tab: Vai trò · Tài chính · Chuyên môn |

## 2. Điều hướng chính
**Bottom nav (5 tab):** `Trang chủ` · `Lịch đấu` · `Khám phá` · `CLB` · `Cá nhân`

**CLB có thanh tab con** (hiển thị trên đầu mọi màn thuộc CLB): `Tổng quan` · `Bảng tin` · `Quỹ` · `Xếp hạng` · `Thành viên`

**Màn toàn cảnh (immersive)**, không có bottom nav: splash, ghi điểm trực tiếp, các form tạo mới, sheet xác nhận.

## 3. Sitemap & route
| Route (prototype) | Tab | Stitch screen | Flutter route (gợi ý) |
|---|---|---|---|
| `pages/onboarding/splash.html` | — | *(mới)* | `/splash` |
| `pages/home/home.html` | Trang chủ | `e25a7f83…` Trang chủ | `/home` |
| `pages/sessions/calendar.html` | Lịch đấu | `58b8b2b6…` Lịch giao lưu & Calendar | `/sessions` |
| `pages/sessions/session-create.html` | Lịch đấu | `263f8504…` Tạo buổi giao lưu mới | `/sessions/new` |
| `pages/sessions/session-detail.html` | Lịch đấu | `e1551215…` Chi tiết buổi giao lưu | `/sessions/:id` |
| `pages/matches/match-setup.html` | Lịch đấu | `def45e8f…` Tạo trận đấu & Ghép cặp | `/sessions/:id/matches/new` |
| `pages/matches/match-live.html` | *(immersive)* | `b4818682…` Ghi điểm trận đấu trực tiếp | `/matches/:id/live` |
| `pages/explore/explore.html` | Khám phá | `2b224230…` Khám phá & Bản đồ sân cầu | `/explore` |
| `pages/explore/venue-detail.html` | Khám phá | `1e20ee12…` Chi tiết sân cầu & Đặt lịch | `/venues/:id` |
| `pages/club/club.html` | CLB · Tổng quan | *(mới)* | `/clubs/:id` |
| `pages/club/feed.html` | CLB · Bảng tin | `7836af91…` Bảng tin CLB | `/clubs/:id/feed` |
| `pages/club/post-create.html` | CLB | `11d5c68c…` Tạo bài viết & Đăng video | `/clubs/:id/posts/new` |
| `pages/club/post-detail.html` | CLB | `0fc85bd8…` Chi tiết bài viết & Bình luận | `/posts/:id` |
| `pages/club/leaderboard.html` | CLB · Xếp hạng | `b6455a31…` Bảng xếp hạng Elo CLB | `/clubs/:id/leaderboard` |
| `pages/club/members.html` | CLB · Thành viên | `4b4ff89e…` Quản lý thành viên & Phân quyền | `/clubs/:id/members` |
| `pages/wallet/wallet.html` | CLB · Quỹ | `c488b282…` Tổng quan Ví quỹ CLB | `/clubs/:id/fund` |
| `pages/wallet/topup.html` | CLB | `bfe7c77f…` Nạp quỹ VietQR | `/clubs/:id/fund/topup` |
| `pages/wallet/expense-create.html` | CLB | `3172f9d9…` Tạo yêu cầu chi quỹ | `/clubs/:id/fund/expenses/new` |
| `pages/wallet/approvals.html` | CLB | `4776a713…` Trung tâm phê duyệt chi | `/clubs/:id/fund/approvals` |
| `pages/wallet/debt-grace.html` | CLB | `abf980db…` Gia hạn nợ 7 ngày | `/clubs/:id/members/:mid/grace` |
| `pages/admin/member-access.html` | CLB | `64ba5b10…` + `b5989cd3…` + `41996850…` (gộp) | `/clubs/:id/members/:mid/access` |
| `pages/admin/security-log.html` | CLB | `2ba2f308…` Nhật ký bảo mật | `/clubs/:id/audit` |
| `pages/admin/audit-detail.html` | CLB | `95df3704…` Chi tiết bản ghi kiểm toán | `/clubs/:id/audit/:aid` |
| `pages/profile/profile.html` | Cá nhân | *(mới)* | `/me` |
| `pages/club/clubs.html` | **CLB** (đích của tab) | *(mới)* CLB của tôi | `/clubs` |
| `pages/club/club-create.html` | CLB | *(mới)* | `/clubs/new` |
| `pages/club/club-invite.html` | CLB | *(mới)* QR mời vào CLB | `/clubs/:id/invite` |
| `pages/club/club-discover.html` | CLB | *(mới)* tìm CLB | `/clubs/discover` |
| `pages/club/club-join.html` | CLB | *(mới)* trang đích QR CLB | `/c/:code` |
| `pages/sessions/session-invite.html` | Lịch đấu | *(mới)* QR đăng ký buổi | `/sessions/:id/invite` |
| `pages/sessions/session-join.html` | Lịch đấu | *(mới)* trang đích QR buổi | `/s/:code` |
| `pages/invite/scan.html` | *(immersive)* | *(mới)* máy quét QR | `/scan` |

| `pages/auth/login.html` | *(immersive)* | Đăng nhập (mobile): **email + mật khẩu** (mặc định, không OTP; nút chính "Đăng nhập", "Quên mật khẩu?" dưới ô mật khẩu, khoá/giới hạn đếm ngược trên nút), "Đăng nhập bằng mã email" đổi sang form mã email (và ngược lại), Google, Facebook; ô SĐT chỉ khi `LOGIN_METHODS` có `phone`; thiếu `password` trong `LOGIN_METHODS` thì chỉ có form mã email | `/login` |
| *(chưa có prototype, dùng chung layout `login.html`)* | *(immersive)* | Tạo tài khoản bước 1: email + mã OTP (server tạo tài khoản ở lần xác thực đầu), thanh 3 bước (Email · Mật khẩu · Hồ sơ), ô **bắt buộc** đồng ý Điều khoản + Chính sách (BR-01-30), nút "Đăng ký với Google / Facebook"; Splash: "Tạo tài khoản" (lime) → đây, "Tôi đã có tài khoản" (glass) → `/login`; hai màn có liên kết qua lại | `/register` |
| *(chưa có prototype)* | — | Tạo tài khoản bước 2 – Đặt mật khẩu (bắt buộc, không có nút quay lại / bỏ qua): mật khẩu + nhập lại, ẩn/hiện, checklist (≥ 8 ký tự, khớp nhau), gợi ý độ mạnh, "Lưu mật khẩu" → `POST /me/password` → onboarding. Chỉ vào được khi đã đăng nhập; tài khoản email mới chưa có mật khẩu bị giữ ở đây | `/register/password` |
| *(chưa có prototype)* | — | Quên mật khẩu (công khai): email → "Gửi mã" (`purpose:"reset_password"`) → cùng màn: 6 ô mã + mật khẩu mới + nhập lại, gửi lại mã có đếm ngược → "Đặt lại mật khẩu" (`POST /auth/password/reset`, các thiết bị khác bị đăng xuất) → toast → trang chủ | `/forgot-password` |
| `pages/auth/otp.html` | — | Nhập mã OTP (dùng chung email / SĐT; `?email=` hoặc `?phone=`); `?flow=register` đổi tiêu đề thành "Xác nhận email", báo khi email đã có tài khoản và chuyển sang `/register/password` nếu tài khoản chưa có mật khẩu | `/login/otp` |
| *(chưa có prototype)* | *(immersive)* | Màn khoá sinh trắc học (F01 UC-01-09): nửa trên tối như Đăng nhập, nút Face ID / vân tay + "Dùng Email OTP" | `/unlock` |
| `pages/onboarding/profile-setup.html` | — | Onboarding 2/3 – Hồ sơ chơi cầu | `/onboarding/profile` |
| `pages/onboarding/join-club.html` | — | Onboarding 3/3 – Tham gia CLB | `/onboarding/club` |
| `pages/system/notifications.html` | (từ chuông header) | Thông báo | `/notifications` |
| `pages/system/search.html` | (từ kính lúp header) | Tìm kiếm | `/search` |
| `pages/system/offline.html` | — | Mất kết nối mạng (light) | — |
| `pages/system/states.html` | — | Mẫu trạng thái lỗi & rỗng (light) | — |
| `pages/profile/settings.html` | Cá nhân | Cài đặt + xoá tài khoản | `/me/settings` |
| *(chưa có prototype)* | Cá nhân | Phương thức đăng nhập (F01 UC-01-07): liệt kê, liên kết Google / Facebook / email (SĐT khi bật), gỡ có step-up; hàng **Mật khẩu**: "Đặt mật khẩu" / "Đổi mật khẩu" (sheet: mật khẩu hiện tại nếu có + mới + nhập lại; step-up khi server yêu cầu) | `/me/settings/sign-in-methods` |
| `pages/profile/profile-edit.html` | Cá nhân | Sửa hồ sơ | `/me/edit` |
| `pages/profile/player.html` | — | Hồ sơ người chơi khác (`?p=HN`) | `/players/:id` |
| `pages/billing/paywall.html` | — | Nâng cấp CLB Pro | `/clubs/:id/upgrade` |

> Tab **CLB** giờ mở `clubs.html` (CLB của tôi). Chi tiết: `docs/design/features/my-clubs-and-qr-invite.md`.

## 4. Luồng chính (user journeys)
```
J1 Đi giao lưu   home ─hero─▶ session-detail ─Ghép cặp─▶ match-setup ─Bắt đầu─▶ match-live ─Kết thúc─▶ (sheet Elo) ─▶ leaderboard
J2 Tổ chức buổi  home/calendar ─＋─▶ session-create ─Chọn sân─▶ explore? ─Tạo─▶ session-detail
J3 Đặt sân       explore ─thẻ sân─▶ venue-detail ─chọn khung giờ─▶ session-create (điền sẵn sân & giờ)
J4 Nạp quỹ       home(pill)/wallet ─Nạp─▶ topup ─đã nhận tiền─▶ (confetti) ─▶ wallet
J5 Chi quỹ       wallet ─Tạo yêu cầu─▶ expense-create ─Gửi─▶ approvals ─Duyệt─▶ (step-up) ─▶ audit-detail
J6 Công nợ       members ─badge nợ─▶ member-access?tab=finance ─Gia hạn─▶ debt-grace ─Xác nhận─▶ members
J7 Phân quyền    club ─Thành viên─▶ members ─▶ member-access ─Lưu─▶ (step-up sheet) ─▶ security-log ─▶ audit-detail
J8 Cộng đồng     club ─Bảng tin─▶ feed ─▶ post-detail │ feed ─＋─▶ post-create ─Đăng─▶ feed
J10 Mời vào buổi session-create/detail ─▶ session-invite (QR) ┄quét┄▶ session-join ─▶ session-detail
J11 Mời vào CLB   clubs ─▶ club-create ─▶ club-invite (QR) ┄quét┄▶ club-join ─▶ clubs
J12 Tự tìm CLB    clubs ─▶ club-discover ─▶ club-join
J0 Khởi động    splash ─Tạo tài khoản─▶ register ─▶ otp ─▶ register/password ─▶ onboarding-profile ─▶ onboarding-club ─▶ home
                 splash ─Tôi đã có tài khoản─▶ login (email + mật khẩu) ─Đăng nhập─▶ home │ login ─Google/Facebook─▶ home
                 login ─Đăng nhập bằng mã email─▶ otp ─▶ home │ login ─Quên mật khẩu?─▶ forgot-password ─Đặt lại─▶ home
                 (đã bật sinh trắc học) splash ─▶ unlock ─Face ID / vân tay─▶ home │ unlock ─Dùng Email OTP─▶ login
J13 Tài khoản    profile ─▶ settings ─▶ profile-edit │ settings ─Đăng xuất─▶ login │ settings ─Xoá TK─▶ (sheet) ─▶ splash
                 settings ─Phương thức đăng nhập─▶ sign-in-methods ─Liên kết email─▶ (sheet mã OTP) │ ─Gỡ─▶ (step-up, mã qua SMS hoặc email)
                 sign-in-methods ─Đặt / Đổi mật khẩu─▶ (sheet) ─(step-up khi cần)─▶ sign-in-methods
J14 Nâng cấp     club / members (24/20) ─▶ paywall ─Dùng thử─▶ club
J15 Người chơi   members / leaderboard / search ─▶ player ─Mời vào kèo─▶ session-invite
J9 Cá nhân       profile ─Elo─▶ leaderboard │ profile ─CLB của tôi─▶ club │ profile ─Quản trị─▶ members/security-log
```

## 5. Cấu trúc thư mục
```
badmintonhub-fe/prototype/
  index.html                 # hub: sitemap + khung điện thoại xem trước
  assets/css/app.css         # component + motion dùng chung
  assets/js/theme.js         # design tokens (Tailwind config)
  assets/js/app.js           # header, bottom nav, tab CLB, sheet, toast, animation
  assets/js/shuttle3d.js     # quả cầu 3D (Three.js)
  pages/<feature>/<screen>.html
docs/design/
  DESIGN-SYSTEM.md · IA.md · CANON.md
  screens/                   # phân tích từng màn
  stitch-export/             # HTML gốc từ Stitch (tham chiếu, không sửa)
badmintonhub-fe/mobile/lib/features/<feature>/{data,domain,presentation}   # Flutter, cùng tên feature
badmintonhub-be/                                                 # FastAPI
```
Tên feature dùng chung giữa prototype và Flutter: `onboarding, home, sessions, matches, explore, club, wallet, admin, profile`.
