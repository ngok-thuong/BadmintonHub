# BadmintonHub (SmashClub): Đặc tả chức năng

> Bộ tài liệu phân tích nghiệp vụ cho **ứng dụng mobile** (Flutter, iOS và Android) và backend (FastAPI + PostgreSQL/PostGIS).
> Phiên bản 1.0, ngày 19/11/2026. Trạng thái: **bản nháp để review**.

| Tài liệu | Nội dung |
|---|---|
| [USE-CASES.md](USE-CASES.md) | Actor, sơ đồ use case theo module, danh mục toàn bộ use case (ID, ưu tiên, màn hình) |
| [ERD.md](ERD.md) | Mô hình dữ liệu: ERD theo domain, từ điển bảng, enum, ràng buộc, index |
| [features/](features/) | Phân tích chi tiết 12 module: use case, luồng, quy tắc nghiệp vụ, trạng thái, màn hình, API |
| `../design/` | Thiết kế: [DESIGN-SYSTEM](../design/DESIGN-SYSTEM.md), [IA](../design/IA.md) (route và luồng màn hình), [CANON](../design/CANON.md) (dữ liệu mẫu) |

---

## 1. Tầm nhìn sản phẩm
Một ứng dụng giúp **CLB cầu lông phong trào** vận hành trọn vòng:
1. **lên lịch** buổi giao lưu;
2. **mời và đăng ký** slot (bằng QR);
3. **ghép cặp và ghi điểm**;
4. **tính Elo và xếp hạng**;
5. **chia tiền sân, quản lý quỹ** minh bạch;
6. **tìm sân và đặt sân**;
7. **gắn kết cộng đồng** qua bảng tin.

Người dùng chính là **Chủ nhiệm và Thủ quỹ** (đây là người trả tiền gói Pro) và **người chơi** (đây là người dùng hằng ngày).

## 2. Phạm vi và lộ trình
| Giai đoạn | Mục tiêu | Module |
|---|---|---|
| **MVP (P0)** | Một CLB dùng app thay cho Zalo và Excel | F01 Xác thực · F02 Hồ sơ & Elo (cơ bản) · F03 CLB & thành viên · F05 Buổi giao lưu · F06 Trận & xếp hạng · F08 Quỹ (ghi sổ, VietQR, chi) · F10 Mời QR · F11 Thông báo |
| **P1** | Tăng trưởng, kiếm tiền | F04 Phân quyền nâng cao và kiểm toán · F07 Sân và đặt sân · F09 Bảng tin · F11 Tìm kiếm · F12 Gói Pro |
| **P2** | Mở rộng | Giải đấu, đặt sân có thanh toán trước, Story 24h, chat, đo tốc độ smash, dark mode, web cho chủ sân |

**Ngoài phạm vi (quyết định đã chốt):**
- App **không giữ tiền hộ**. Tiền nằm trong tài khoản ngân hàng thật của CLB; app chỉ ghi sổ và đối soát. Lý do: tránh phải xin giấy phép trung gian thanh toán.
- Không dùng thang trình độ chữ cái (A/B/C); chỉ dùng Elo.
- Không đo tốc độ smash bằng AI.
- Không dùng blockchain hay lưu GPS trong audit.

## 3. Actor
| Actor | Mô tả | Ghi chú |
|---|---|---|
| **Khách** (Guest) | Chưa đăng nhập, hoặc người ngoài CLB mở link hay QR | Chỉ xem được bản xem trước công khai, tối thiểu |
| **Người chơi** (Player) | Người dùng đã đăng nhập | Mọi người dùng đều là Player |
| **Thành viên** (Member) | Player thuộc ít nhất một CLB | Vai trò mặc định trong CLB |
| **Ban chuyên môn** (Pro Committee) | Phụ trách tổ chức buổi, ghép cặp, xác nhận trận, chỉnh Elo | Có thể có nhiều người |
| **Thủ quỹ** (Treasurer) | Ghi nhận thu chi, duyệt chi trong hạn mức, đối soát | Có thủ quỹ chính và thủ quỹ dự phòng |
| **Chủ nhiệm** (Chairman) | Toàn quyền CLB, duyệt cấp 2, phân quyền, mua gói Pro | **Mỗi CLB chỉ có 1 người**; muốn đổi phải chuyển giao |
| **Trọng tài / người ghi điểm** (Scorer) | Người ghi điểm một trận cụ thể | Do Ban chuyên môn chỉ định, hoặc là người tham gia trận |
| **Ngân hàng** (Bank webhook) | Hệ thống bên ngoài gửi thông báo "báo Có" | Qua cổng thanh toán hoặc dịch vụ đối soát |
| **Google Play / App Store** | Hệ thống thanh toán gói Pro | Xác thực giao dịch và gửi thông báo realtime (RTDN, App Store Server Notifications) |
| **Hệ thống** (Scheduler) | Job nền | Nhắc lịch, đôn hàng chờ, hết hạn mã, tính nợ, đồng bộ |

## 4. Bản đồ module
| Mã | Module | Tài liệu | UC |
|---|---|---|---|
| F01 | Xác thực & Onboarding | [F01-auth-onboarding.md](features/F01-auth-onboarding.md) | UC-01-xx |
| F02 | Hồ sơ người chơi, Elo & cài đặt | [F02-profile-rating.md](features/F02-profile-rating.md) | UC-02-xx |
| F03 | CLB & thành viên | [F03-clubs-membership.md](features/F03-clubs-membership.md) | UC-03-xx |
| F04 | Phân quyền & kiểm toán | [F04-roles-audit.md](features/F04-roles-audit.md) | UC-04-xx |
| F05 | Buổi giao lưu | [F05-sessions.md](features/F05-sessions.md) | UC-05-xx |
| F06 | Trận đấu, ghi điểm & xếp hạng | [F06-matches-ranking.md](features/F06-matches-ranking.md) | UC-06-xx |
| F07 | Sân & đặt sân | [F07-venues-booking.md](features/F07-venues-booking.md) | UC-07-xx |
| F08 | Quỹ CLB & tài chính | [F08-club-fund.md](features/F08-club-fund.md) | UC-08-xx |
| F09 | Bảng tin & cộng đồng | [F09-feed.md](features/F09-feed.md) | UC-09-xx |
| F10 | Mời & QR | [F10-invites-qr.md](features/F10-invites-qr.md) | UC-10-xx |
| F11 | Thông báo & tìm kiếm | [F11-notifications-search.md](features/F11-notifications-search.md) | UC-11-xx |
| F12 | Gói Pro & thanh toán | [F12-billing-pro.md](features/F12-billing-pro.md) | UC-12-xx |

```mermaid
flowchart LR
  F01[F01 Xác thực] --> F02[F02 Hồ sơ & Elo]
  F02 --> F03[F03 CLB]
  F03 --> F04[F04 Phân quyền & audit]
  F03 --> F05[F05 Buổi giao lưu]
  F10[F10 Mời & QR] --> F03
  F10 --> F05
  F07[F07 Sân] --> F05
  F05 --> F06[F06 Trận & Elo]
  F06 --> F02
  F05 --> F08[F08 Quỹ]
  F03 --> F08
  F04 -. kiểm soát .-> F08
  F03 --> F09[F09 Bảng tin]
  F06 --> F09
  F11[F11 Thông báo & tìm kiếm] -. mọi module .- F05
  F12[F12 Gói Pro] -. mở khoá .-> F03
```

## 5. Thuật ngữ
| Thuật ngữ | Định nghĩa |
|---|---|
| **CLB** (Club) | Nhóm chơi cầu cố định, có thành viên, quỹ và lịch |
| **Buổi giao lưu** (Session) | Một lần chơi tại một sân, trong một khoảng giờ, có số slot giới hạn. Một buổi chứa nhiều trận |
| **Slot** | Một chỗ chơi trong buổi |
| **Hàng chờ** (Waitlist) | Danh sách FIFO khi buổi đã đủ slot, tối đa 4 người |
| **Trận** (Match) | Một trận đơn hoặc đôi gồm 2 hoặc 3 game (luật BWF: 21 điểm, deuce cách 2 điểm, chạm 30 là thắng) |
| **Trận xếp hạng** (Ranked) | Trận được tính Elo, sau khi cả hai đội đã xác nhận |
| **Elo** | Điểm năng lực. Mỗi người có một điểm toàn cục theo mùa, K = 32 |
| **Hạng** (Tier) | Suy ra từ khoảng Elo: Đồng, Bạc, Vàng, Bạch Kim, Kim Cương. Mỗi hạng có các bậc III → I |
| **Quỹ** (Fund) | Sổ quỹ của CLB, gắn với một tài khoản ngân hàng thật |
| **Khả dụng / tạm giữ** | Tạm giữ là phần đã cam kết, ví dụ chi phí buổi tối nay. Khả dụng = tổng − tạm giữ |
| **Khoản phải thu** (Charge) | Khoản thành viên phải đóng: quỹ tháng, phí buổi |
| **Ân hạn** (Grace period) | Gia hạn 7 ngày cho khoản nợ, có Chủ nhiệm bảo lãnh |
| **Phiếu chi** (Expense request) | Đề nghị chi từ quỹ, phải được duyệt |
| **Mã mời** (Invite) | Mã 6 ký tự kèm deep link và QR, dùng để vào buổi hoặc vào CLB |
| **Xác thực lại** (Step-up) | Xác thực thêm (sinh trắc học hoặc OTP) trước khi làm hành động nhạy cảm |
| **Entitlement** | Quyền dùng tính năng Pro của một CLB |

## 6. Quy ước trong tài liệu
- **ID:**
  - Use case: `UC-<module>-<số>`, ví dụ `UC-05-03`.
  - Quy tắc nghiệp vụ: `BR-<module>-<số>`.
  - Yêu cầu phi chức năng: `NFR-<số>`.
- **Ưu tiên:** P0 (MVP), P1, P2.
- **Màn hình:** dẫn theo route của prototype (`badmintonhub-fe/prototype/pages/...`) và route Flutter trong `IA.md`.
- **Dữ liệu:** tên bảng và cột theo [ERD.md](ERD.md) (snake_case, số nhiều). Tiền là `bigint` VND, không có số thập phân. Thời gian là `timestamptz` theo múi Asia/Ho_Chi_Minh khi hiển thị.
- **API:** REST `/api/v1/...` trả JSON. Lỗi theo dạng `{ "code": "SESSION_FULL", "message": "...", "details": {} }`.

## 7. Yêu cầu phi chức năng
| ID | Yêu cầu |
|---|---|
| NFR-01 | **Nền tảng:** iOS 15+ và Android 8+ (API 26). Giao diện thích ứng theo từng nền tảng, xem DESIGN-SYSTEM §4.2 |
| NFR-02 | **Hiệu năng:** mở app nguội dưới 2,5s trên máy tầm trung; API p95 dưới 300ms; danh sách phân trang theo con trỏ (cursor) |
| NFR-03 | **Offline:** ghi điểm trực tiếp chạy offline, lưu sự kiện vào hàng đợi cục bộ rồi đồng bộ sau. Lịch và chi tiết buổi đọc được từ cache |
| NFR-04 | **Realtime:** livescore, slot buổi, duyệt chi cập nhật qua WebSocket hoặc SSE, độ trễ dưới 2s |
| NFR-05 | **Bảo mật:** JWT access 15 phút cùng refresh token xoay vòng; rate-limit OTP và tra mã mời; hành động nhạy cảm bắt buộc xác thực lại; audit log chỉ ghi thêm và có chuỗi hash |
| NFR-06 | **Quyền riêng tư:** tuân thủ Nghị định 13/2023/NĐ-CP. Thu thập tối thiểu; có chức năng xoá tài khoản (CH Play và App Store bắt buộc); không lưu GPS lâu dài |
| NFR-07 | **Toàn vẹn tài chính:** sổ kép (double-entry); mọi bút toán cân bằng bằng 0; không sửa hay xoá bút toán, chỉ đảo bút toán |
| NFR-08 | **Đồng thời:** giữ slot, đặt sân và nhận tiền nạp phải idempotent, có khoá hoặc ràng buộc. Không bán vượt số slot, không đặt trùng sân |
| NFR-09 | **Ngôn ngữ:** tiếng Việt là mặc định; chuẩn bị i18n (ARB); định dạng tiền và ngày theo vi-VN |
| NFR-10 | **Quan sát:** log có cấu trúc, trace id trả về trong lỗi (ví dụ `SC-500-8QXK`), có crash reporting |
| NFR-11 | **Khả năng tiếp cận:** vùng chạm từ 44pt; hỗ trợ phóng chữ 130%; tương phản đạt AA |

## 8. Quyết định cần product owner chốt (tổng hợp 20/11/2026)
Đây là các câu hỏi xuyên module. Câu hỏi riêng của từng module nằm ở mục **11. Câu hỏi mở** trong mỗi tài liệu `features/`.

| # | Vấn đề | Đề xuất của nhóm phân tích | Ảnh hưởng |
|---|---|---|---|
| D-01 | **Ranh giới gói Miễn phí và Pro.** Paywall đang xếp *VietQR tự đối soát* và *duyệt chi nhiều cấp* vào Pro, nhưng đây là tính năng P0 của MVP. CLB mẫu Smashers Q7 dùng gói Miễn phí, có 24 thành viên (vượt giới hạn 20) mà vẫn dùng các tính năng đó | **Miễn phí:** tối đa **30** thành viên, ghi sổ, nạp VietQR (Thủ quỹ xác nhận thủ công), duyệt chi 1 cấp. **Pro:** tự đối soát qua webhook ngân hàng, duyệt 2 cấp và hạn mức theo vai trò, nhật ký kiểm toán và xuất báo cáo, giải đấu, không giới hạn thành viên. CANON đổi Smashers Q7 thành "Pro · dùng thử 30 ngày" | F08, F12, CANON, paywall, banner 24/20 |
| D-02 | Mỗi thành viên giữ **1 vai trò** hay nhiều vai trò cùng lúc (ví dụ vừa Thủ quỹ vừa Ban chuyên môn) | **1 vai trò.** Prototype đang làm vậy, và ERD 1.1 đã có bất biến I-15 | F04, ERD |
| D-03 | Mùa giải tính theo **năm** (ERD) hay theo **quý** (prototype BXH) | **Theo năm.** BXH thêm bộ lọc tháng | F02, F06 |
| D-04 | Đổi tài khoản ngân hàng nhận tiền của quỹ: ai được phép | Chủ nhiệm, kèm xác thực lại và thông báo cho mọi thành viên, áp dụng sau 24 giờ (có thời gian khiếu nại) | F04, F08 |
| D-05 | Hết 7 ngày ân hạn mà thành viên vẫn chưa trả | Chuyển khoản nợ sang người bảo lãnh (bút toán `guarantee_transfer`); thành viên vẫn ở trạng thái hạn chế cho đến khi trả cho người bảo lãnh | F08 |
| D-06 | Phát hành **iOS cùng lúc** với Android, hay Android trước | Phát hành cùng lúc (Flutter); dùng StoreKit 2 cho gói Pro. **23/11/2026: đã bỏ Sign in with Apple.** Rủi ro: App Store Guideline 4.8 yêu cầu app có đăng nhập bên thứ ba (Google, Facebook) phải có thêm một cách đăng nhập "tương đương về quyền riêng tư" (chỉ lấy tên + email, cho ẩn email, không theo dõi quảng cáo). Đăng nhập SĐT + OTP của chính app có thể không được Apple coi là đủ. Nếu bị từ chối khi review iOS: bật lại Sign in with Apple chỉ trên iOS, hoặc ẩn Google/Facebook trên iOS | F01, F12 |
| D-07 | Nút "Nhắn tin" trên hồ sơ người chơi khi chat nằm ngoài phạm vi | Ở MVP, mở Zalo hoặc gọi điện (nếu người đó cho hiện SĐT). Đánh dấu "Sắp có" | F02 |
| D-08 | Khách không có tài khoản có được giữ slot không (`guest_name`) | Có, nhưng chỉ khi Ban chuyên môn thêm tay. Đăng ký qua QR bắt buộc đăng nhập | F05, F10 |

**Đã xử lý trong lần tổng hợp (20/11):**
- **ERD 1.1:** thêm 7 bảng, thêm cột ở 30 bảng, thống nhất enum `audience` (`public`), bỏ `password` khỏi `auth_method`.
- **Khoá quyền:** chuẩn hoá theo F04 (16 khoá được đổi về tên chuẩn); thêm danh mục khoá cá nhân và khoá hệ thống.
- **CANON:**
  - Tân Phong có giờ cao điểm 17–22h, nên tiền sân 480.000 đúng.
  - Ghi rõ 65.000 ₫ là mức khi đủ 8 người check-in (7 người thì 75.000 ₫).
  - Người nạp quỹ lúc 09:12 đổi thành Thu Hà, vì người đang chờ duyệt không được nạp.
