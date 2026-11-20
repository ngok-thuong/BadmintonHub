# Phân tích giao diện — "Badminton Community Mobile App" (Stitch)

Stitch project: `3821463572234138015` · 23 màn mobile · phân tích ngày 2026-11-19.

| File | Nhóm | Màn |
|---|---|---|
| [01-home.md](01-home.md) | Trang chủ | Trang chủ SmashClub |
| [02-session-match-ranking.md](02-session-match-ranking.md) | Buổi giao lưu · Trận · Ranking | Lịch giao lưu, Tạo buổi, Chi tiết buổi, Tạo trận & ghép cặp, Ghi điểm trực tiếp, BXH Elo |
| [03-court-feed.md](03-court-feed.md) | Sân cầu · Bảng tin | Khám phá & bản đồ sân, Chi tiết sân & đặt lịch, Bảng tin CLB, Tạo bài viết/video, Chi tiết bài & bình luận |
| [04-wallet.md](04-wallet.md) | Ví quỹ · Công nợ | Tổng quan ví, Nạp quỹ VietQR, Tạo yêu cầu chi, Phê duyệt chi, Gia hạn nợ 7 ngày |
| [05-member-role-audit.md](05-member-role-audit.md) | Thành viên · Phân quyền · Kiểm toán | Quản lý thành viên, 3 biến thể Chỉnh sửa vai trò, Nhật ký bảo mật, Chi tiết bản ghi kiểm toán |

## Quyết định cần chốt trước khi code
1. **Tên app:** SmashClub / BadmintonHub (thiết kế còn có SmashRank, SmashPay).
2. **Mô hình tiền:** app giữ tiền (ví SmashPay, auto-payout) cần giấy phép trung gian thanh toán. Đề xuất MVP chỉ **ghi sổ + đối soát**, tiền nằm ở tài khoản ngân hàng thật của CLB.
3. **Thanh toán buổi giao lưu:** trả trước (giữ tiền, hoàn khi hủy trước 4h) hay tất toán sau buổi.
4. **Hệ trình độ:** chữ cái (B-/C) và tier Elo song song. Thang tier đang hở khoảng; K-factor lệch (24/32).
5. **Chính sách duyệt chi:** 1 hay 2 người duyệt, phân tầng theo số tiền, ai là người đồng kiểm.
6. **Bottom nav:** tab "Cộng đồng" đang bị dùng cho cả Khám phá sân và Bảng tin; màn BXH có nav khác.
7. **Phạm vi MVP:** nên hoãn đo tốc độ smash bằng AI, Story 24h, audit "blockchain"/GPS.

## Lỗi thiết kế cần sửa trên Stitch
- Tiêu đề thiếu dấu hoặc copy nhầm: "Trang Chu", "Chi Tiet Buoi Dau", "Elo Clb", "Court Split Modal Sheet" (4 màn), "Phê Duyệt Khoản Chi" ở màn tạo yêu cầu.
- Sai số: tổng Elo đội B ở Tạo trận ghi 2.680, đúng là 3.030, kéo theo tỉ lệ thắng sai.
- Dữ liệu mẫu lệch giữa các màn: số thành viên, nợ, Elo, giờ buổi, năm, giá, số tài khoản.
- Màn Tạo bài có 2 nút Đăng; màn Chi tiết bài có 2 ô nhập bình luận; checkbox bảo lãnh được tick sẵn.
