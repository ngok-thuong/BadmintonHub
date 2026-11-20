# Use case: BadmintonHub (SmashClub)

> Danh mục use case **chính thức**. Tài liệu `features/Fxx-*.md` triển khai chi tiết từng UC nhưng **không được đổi ID**.
> Ưu tiên: **P0** = MVP, P1 = sau MVP, P2 = tương lai. Actor xem [README §3](README.md#3-actor).

## 1. Tổng quan actor và module
```mermaid
flowchart LR
  Guest([Khách]):::a
  Player([Người chơi]):::a
  Member([Thành viên]):::a
  Pro([Ban chuyên môn]):::a
  Treas([Thủ quỹ]):::a
  Chair([Chủ nhiệm]):::a
  Bank([Ngân hàng / webhook]):::s
  Store([Google Play / App Store]):::s
  Sys([Hệ thống / scheduler]):::s

  Guest --- F01[F01 Đăng nhập & onboarding]
  Guest --- F10[F10 Xem lời mời QR]
  Player --- F02[F02 Hồ sơ & Elo]
  Player --- F03[F03 Tìm / tham gia / tạo CLB]
  Player --- F07[F07 Khám phá sân & kèo mở]
  Player --- F11[F11 Thông báo & tìm kiếm]
  Member --- F05[F05 Đăng ký buổi, check-in]
  Member --- F06[F06 Ghi điểm, xác nhận, BXH]
  Member --- F08[F08 Nạp quỹ, xem sổ, tạo phiếu chi]
  Member --- F09[F09 Bảng tin]
  Pro --- F05
  Pro --- F06
  Treas --- F08
  Chair --- F04[F04 Phân quyền & audit]
  Chair --- F12[F12 Gói Pro]
  Chair --- F08
  Bank --- F08
  Store --- F12
  Sys --- F05
  Sys --- F08
  Sys --- F11
  classDef a fill:#E6EDFF,stroke:#1E5BFF,color:#0B1026
  classDef s fill:#FFF4D1,stroke:#C98A00,color:#0B1026
```

Quan hệ kế thừa giữa các actor: **Chủ nhiệm ⊃ (Thủ quỹ, Ban chuyên môn) ⊃ Thành viên ⊃ Người chơi ⊃ Khách.** Riêng quyền của Thủ quỹ và Ban chuyên môn **có thể giới hạn theo phạm vi** (hạn mức duyệt chi, quy mô giải). Chi tiết ở F04.

---

## 2. Danh mục use case

### F01 · Xác thực & Onboarding
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-01-01 | Đăng nhập / đăng ký bằng số điện thoại + OTP | Khách | P0 | `auth/login`, `auth/otp` |
| UC-01-02 | Đăng nhập bằng Google / Apple | Khách | P0 | `auth/login` |
| UC-01-03 | Gửi lại OTP (SMS, Zalo) | Khách | P0 | `auth/otp` |
| UC-01-04 | Khai báo hồ sơ chơi cầu (trình độ ban đầu, nội dung, khu vực, khung giờ, tay thuận) | Người chơi mới | P0 | `onboarding/profile-setup` |
| UC-01-05 | Chọn cách vào CLB khi onboarding (QR / mã, gợi ý, tạo mới, bỏ qua) | Người chơi mới | P0 | `onboarding/join-club` |
| UC-01-06 | Làm mới phiên / đăng xuất / đăng xuất mọi thiết bị | Người chơi | P0 | `profile/settings` |
| UC-01-07 | Liên kết hoặc huỷ liên kết phương thức đăng nhập | Người chơi | P1 | `profile/settings` |

### F02 · Hồ sơ người chơi, Elo & cài đặt
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-02-01 | Xem hồ sơ của tôi (Elo, hạng, thống kê, huy hiệu, CLB) | Người chơi | P0 | `profile/profile` |
| UC-02-02 | Sửa hồ sơ | Người chơi | P0 | `profile/profile-edit` |
| UC-02-03 | Xem hồ sơ người chơi khác, đối đầu với tôi | Người chơi | P0 | `profile/player` |
| UC-02-04 | Xem lịch sử Elo và trận | Người chơi | P0 | `profile/profile`, `profile/player` |
| UC-02-05 | Cài đặt thông báo | Người chơi | P0 | `profile/settings` |
| UC-02-06 | Cài đặt quyền riêng tư (ai xem Elo, hiện trong tìm kiếm, ai được mời) | Người chơi | P1 | `profile/settings` |
| UC-02-07 | Chặn / báo cáo người chơi | Người chơi | P1 | `profile/player` |
| UC-02-08 | Xoá tài khoản | Người chơi | P0 | `profile/settings` |
| UC-02-09 | Nhận huy hiệu thành tích | Hệ thống | P1 | `profile/profile` |

### F03 · CLB & thành viên
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-03-01 | Xem "CLB của tôi" (quản lý / tham gia / chờ duyệt / lời mời) | Người chơi | P0 | `club/clubs` |
| UC-03-02 | Tạo CLB | Người chơi | P0 | `club/club-create` |
| UC-03-03 | Tìm và khám phá CLB | Người chơi | P1 | `club/club-discover`, `system/search` |
| UC-03-04 | Xem trang công khai của CLB và gửi yêu cầu tham gia | Khách, Người chơi | P0 | `club/club-join` |
| UC-03-05 | Duyệt / từ chối yêu cầu tham gia | Chủ nhiệm (hoặc có quyền `members.approve`) | P0 | `club/members`, `system/notifications` |
| UC-03-06 | Rút yêu cầu / chấp nhận hoặc từ chối lời mời | Người chơi | P0 | `club/clubs` |
| UC-03-07 | Xem tổng quan CLB | Thành viên | P0 | `club/club` |
| UC-03-08 | Xem và lọc danh sách thành viên | Thành viên | P0 | `club/members` |
| UC-03-09 | Rời CLB / mời ra khỏi CLB | Thành viên / Chủ nhiệm | P0 | `club/club`, `admin/member-access` |
| UC-03-10 | Đặt CLB chính | Người chơi | P0 | `club/clubs` |
| UC-03-11 | Sửa thông tin và lịch cố định của CLB | Chủ nhiệm | P0 | `club/club` |
| UC-03-12 | Chuyển giao Chủ nhiệm | Chủ nhiệm | P1 | `admin/member-access` |

### F04 · Phân quyền & kiểm toán
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-04-01 | Gán / thu hồi vai trò thành viên | Chủ nhiệm | P0 | `admin/member-access?tab=role` |
| UC-04-02 | Cấp hạn mức duyệt chi cho Thủ quỹ | Chủ nhiệm | P1 | `admin/member-access?tab=finance` |
| UC-04-03 | Cấp thẩm quyền chuyên môn (quy mô giải, chỉnh Elo) | Chủ nhiệm | P1 | `admin/member-access?tab=pro` |
| UC-04-04 | Ghi đè quyền riêng lẻ (cho thêm / thu bớt) | Chủ nhiệm | P1 | `admin/member-access` |
| UC-04-05 | Xác thực lại trước hành động nhạy cảm | Người có quyền | P0 | sheet step-up (dùng chung) |
| UC-04-06 | Xem nhật ký bảo mật / kiểm toán | Chủ nhiệm, Thủ quỹ | P1 | `admin/security-log` |
| UC-04-07 | Xem chi tiết bản ghi và xác minh toàn vẹn chuỗi hash | Chủ nhiệm | P1 | `admin/audit-detail` |
| UC-04-08 | Xuất báo cáo kiểm toán (PDF/Excel) | Chủ nhiệm | P2 (Pro) | `admin/security-log` |

### F05 · Buổi giao lưu
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-05-01 | Xem lịch buổi (tuần / tháng / danh sách, lọc) | Thành viên | P0 | `sessions/calendar` |
| UC-05-02 | Tạo buổi (một lần / lặp lại) | Ban chuyên môn, Chủ nhiệm | P0 | `sessions/session-create` |
| UC-05-03 | Sửa / huỷ buổi | Người tạo, Ban chuyên môn | P0 | `sessions/session-detail` |
| UC-05-04 | Xem chi tiết buổi | Thành viên, Khách (qua mời) | P0 | `sessions/session-detail` |
| UC-05-05 | Đăng ký slot | Thành viên, Khách vãng lai | P0 | `sessions/session-detail`, `sessions/session-join` |
| UC-05-06 | Vào hàng chờ / tự đôn khi có người huỷ | Thành viên / Hệ thống | P0 | `sessions/session-join` |
| UC-05-07 | Huỷ đăng ký | Thành viên | P0 | `sessions/session-detail` |
| UC-05-08 | Check-in tại sân (QR hoặc vị trí) | Thành viên | P0 | `sessions/session-detail` |
| UC-05-09 | Nhập chi phí buổi và chia tiền | Ban chuyên môn, Thủ quỹ | P0 | `sessions/session-create`, `sessions/session-detail` |
| UC-05-10 | Tất toán buổi (tạo khoản phải thu theo người đã check-in) | Thủ quỹ / Hệ thống | P0 | `sessions/session-detail` |
| UC-05-11 | Nhắc lịch trước giờ đấu | Hệ thống | P0 | thông báo |
| UC-05-12 | Thêm / bớt thành viên vào buổi bằng tay | Ban chuyên môn | P0 | `sessions/session-detail` |

### F06 · Trận đấu, ghi điểm & xếp hạng
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-06-01 | Tạo trận và ghép cặp (thủ công / tự động cân bằng Elo) | Ban chuyên môn | P0 | `matches/match-setup` |
| UC-06-02 | Ghi điểm trực tiếp (có undo, đổi giao cầu, nghỉ, offline) | Người ghi điểm | P0 | `matches/match-live` |
| UC-06-03 | Theo dõi tỉ số trực tiếp | Thành viên | P1 | `matches/match-live`, `sessions/session-detail` |
| UC-06-04 | Kết thúc trận và xác nhận kết quả (2 đội) | Đại diện 2 đội | P0 | `matches/match-live` (sheet) |
| UC-06-05 | Khiếu nại / huỷ kết quả trận | Thành viên / Ban chuyên môn | P1 | `matches/match-live` |
| UC-06-06 | Tính và cập nhật Elo sau trận xếp hạng | Hệ thống | P0 | — |
| UC-06-07 | Chỉnh Elo thủ công kèm biên bản | Ban chuyên môn (có quyền) | P1 | `admin/member-access?tab=pro` |
| UC-06-08 | Xem bảng xếp hạng CLB (tháng / mùa / tất cả) | Thành viên | P0 | `club/leaderboard` |
| UC-06-09 | Nhập kết quả trận đã đấu (không ghi điểm trực tiếp) | Ban chuyên môn | P0 | `matches/match-setup` |

### F07 · Sân & đặt sân
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-07-01 | Khám phá sân trên bản đồ / danh sách, lọc | Người chơi | P1 | `explore/explore` |
| UC-07-02 | Xem chi tiết sân, giá theo khung giờ, đánh giá | Người chơi | P1 | `explore/venue-detail` |
| UC-07-03 | Xem khung giờ trống và giữ chỗ (đặt sân) | Người chơi, Ban chuyên môn | P1 | `explore/venue-detail` |
| UC-07-04 | Tạo buổi từ khung giờ đã chọn | Ban chuyên môn | P1 | `explore/venue-detail` → `sessions/session-create` |
| UC-07-05 | CLB giữ sân cố định (giảm 10%) | Chủ nhiệm | P1 | `explore/venue-detail` |
| UC-07-06 | Đánh giá sân | Người chơi đã chơi | P1 | `explore/venue-detail` |
| UC-07-07 | Tìm kèo mở (buổi công khai còn slot) | Người chơi | P1 | `explore/explore?ex=open` |
| UC-07-08 | Quản lý dữ liệu sân (nhập, cập nhật giá) | Quản trị hệ thống | P1 | admin nội bộ |

### F08 · Quỹ CLB & tài chính
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-08-01 | Xem tổng quan quỹ (số dư, khả dụng, tạm giữ, biểu đồ) | Thành viên | P0 | `wallet/wallet` |
| UC-08-02 | Nạp quỹ bằng VietQR | Thành viên | P0 | `wallet/topup` |
| UC-08-03 | Đối soát tiền về (webhook báo Có → khớp mã → ghi sổ) | Ngân hàng / Hệ thống | P0 | — |
| UC-08-04 | Xác nhận thủ công một khoản đã nhận | Thủ quỹ | P0 | `wallet/wallet` |
| UC-08-05 | Tạo phiếu chi | Thành viên có quyền / Thủ quỹ | P0 | `wallet/expense-create` |
| UC-08-06 | Duyệt / từ chối phiếu chi (1 hoặc 2 cấp theo số tiền) | Thủ quỹ, Chủ nhiệm | P0 | `wallet/approvals` |
| UC-08-07 | Ghi nhận đã chi kèm biên lai | Thủ quỹ | P0 | `wallet/approvals` |
| UC-08-08 | Phát sinh quỹ tháng định kỳ | Hệ thống | P0 | — |
| UC-08-09 | Theo dõi công nợ thành viên và nhắc nợ | Thủ quỹ / Hệ thống | P0 | `wallet/wallet`, `club/members` |
| UC-08-10 | Gia hạn nợ 7 ngày kèm bảo lãnh | Chủ nhiệm | P1 | `wallet/debt-grace` |
| UC-08-11 | Miễn / giảm khoản phải thu | Chủ nhiệm | P1 | `admin/member-access?tab=finance` |
| UC-08-12 | Xem sổ quỹ và chi tiết giao dịch | Thành viên | P0 | `wallet/wallet` |
| UC-08-13 | Hoàn tiền (huỷ buổi, chuyển nhầm) | Thủ quỹ | P1 | `wallet/wallet` |
| UC-08-14 | Xuất báo cáo thu chi | Thủ quỹ | P1 (Pro) | `wallet/wallet` |

### F09 · Bảng tin & cộng đồng
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-09-01 | Xem bảng tin CLB (lọc theo loại) | Thành viên | P1 | `club/feed` |
| UC-09-02 | Đăng bài (ảnh / video, gắn trận / sân / bạn) | Thành viên | P1 | `club/post-create` |
| UC-09-03 | Thả cảm xúc | Thành viên | P1 | `club/feed`, `club/post-detail` |
| UC-09-04 | Bình luận / trả lời (2 cấp) | Thành viên | P1 | `club/post-detail` |
| UC-09-05 | Ghim bài / thông báo CLB | Chủ nhiệm, Ban chuyên môn | P1 | `club/feed` |
| UC-09-06 | Sửa / xoá bài; ẩn bài vi phạm | Tác giả / Chủ nhiệm | P1 | `club/post-detail` |
| UC-09-07 | Báo cáo nội dung | Thành viên | P1 | `club/post-detail` |

### F10 · Mời & QR
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-10-01 | Tạo / chia sẻ QR mời vào buổi | Ban chuyên môn, người tạo buổi | P0 | `sessions/session-invite` |
| UC-10-02 | Tạo / chia sẻ QR mời vào CLB | Chủ nhiệm (hoặc có quyền `members.invite`) | P0 | `club/club-invite` |
| UC-10-03 | Tạo mã mới / huỷ mã / cài đặt mã | Người tạo mã | P0 | `club/club-invite`, `sessions/session-invite` |
| UC-10-04 | Quét QR / nhập mã | Khách, Người chơi | P0 | `invite/scan` |
| UC-10-05 | Mở deep link khi chưa cài app (trang web dự phòng → cài app → quay lại đúng màn hình) | Khách | P1 | web landing |
| UC-10-06 | Xem thống kê lượt quét / dùng mã | Người tạo mã | P1 | `club/club-invite`, `sessions/session-invite` |

### F11 · Thông báo & tìm kiếm
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-11-01 | Nhận push notification | Người chơi | P0 | hệ điều hành |
| UC-11-02 | Xem trung tâm thông báo, lọc, đánh dấu đã đọc | Người chơi | P0 | `system/notifications` |
| UC-11-03 | Thực hiện hành động ngay trong thông báo (duyệt, chấp nhận, xem) | Người chơi | P0 | `system/notifications` |
| UC-11-04 | Tìm kiếm chung (sân, người chơi, CLB, kèo) | Người chơi | P1 | `system/search` |
| UC-11-05 | Lịch sử tìm kiếm | Người chơi | P1 | `system/search` |

### F12 · Gói Pro & thanh toán
| ID | Use case | Actor | Ưu tiên | Màn hình |
|---|---|---|---|---|
| UC-12-01 | Xem paywall và so sánh gói | Chủ nhiệm | P1 | `billing/paywall` |
| UC-12-02 | Đăng ký dùng thử / mua gói Pro (Google Play Billing, App Store) | Chủ nhiệm | P1 | `billing/paywall` |
| UC-12-03 | Xác thực giao dịch và cấp entitlement | Hệ thống, Store | P1 | — |
| UC-12-04 | Gia hạn, huỷ, hết hạn, ân hạn thanh toán (thông báo realtime từ store) | Store, Hệ thống | P1 | — |
| UC-12-05 | Khôi phục giao dịch | Chủ nhiệm | P1 | `billing/paywall` |
| UC-12-06 | Giới hạn gói Miễn phí (20 thành viên, các tính năng Pro) | Hệ thống | P1 | banner tại `club/members`, `club/club` |

---

## 3. Sơ đồ use case chính theo luồng
### 3.1 Vòng đời một buổi giao lưu (J1, J2, J10)
```mermaid
sequenceDiagram
  actor BCM as Ban chuyên môn
  actor TV as Thành viên
  participant App
  participant API
  participant Sys as Scheduler
  BCM->>App: Tạo buổi (UC-05-02)
  App->>API: POST /clubs/{id}/sessions
  API-->>App: session + invite 8QXK2M (UC-10-01)
  BCM-->>TV: Chia sẻ QR / link
  TV->>App: Quét QR (UC-10-04) → Giữ slot (UC-05-05)
  App->>API: POST /invites/8QXK2M/accept
  API-->>TV: registered #8 (hoặc waitlist)
  Sys-->>TV: Nhắc trước 2 giờ (UC-05-11)
  TV->>App: Check-in (UC-05-08)
  BCM->>App: Ghép cặp (UC-06-01) → Ghi điểm (UC-06-02)
  TV->>App: Xác nhận kết quả (UC-06-04)
  API->>API: Tính Elo (UC-06-06)
  BCM->>App: Tất toán buổi (UC-05-10)
  API-->>TV: Khoản phải thu 65.000 ₫ (charges)
  TV->>App: Nạp VietQR (UC-08-02)
```

### 3.2 Vòng đời một phiếu chi (J5)
```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> pending: Gửi (UC-08-05)
  pending --> approved: Đủ số người duyệt (UC-08-06)
  pending --> rejected: Một người từ chối
  pending --> cancelled: Người tạo huỷ
  approved --> paid: Thủ quỹ ghi nhận đã chi + biên lai (UC-08-07)
  paid --> [*]
  rejected --> [*]
  cancelled --> [*]
```

## 4. Ma trận truy vết màn hình và use case
Mỗi màn trong `docs/design/IA.md` có ít nhất 1 UC, và mỗi UC P0 có ít nhất 1 màn. Danh sách màn của từng UC nằm trong cột "Màn hình" ở trên. Màn **không có UC riêng** (chỉ trình bày): `onboarding/splash`, `system/offline`, `system/states`, `home/home` (tổng hợp từ UC-02-01, UC-05-01, UC-08-01, UC-06-08).
