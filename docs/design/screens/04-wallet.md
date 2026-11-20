# 04 — Ví quỹ CLB & công nợ

Nhóm màn hình quản lý quỹ chung của CLB (thu qua VietQR, chi qua yêu cầu được duyệt, hoàn tiền slot) và công nợ thành viên (gia hạn / bảo lãnh). Dữ liệu mẫu xoay quanh "CLB Smashers Q7", tháng 10/2024.

Quy ước chung cho cả nhóm:
- Tiền lưu `BIGINT` VND (integer, không thập phân): `amount_vnd`. Hiển thị bằng formatter `vi_VN` ("3.450.000 ₫"). Dạng rút gọn "3.45M", "320k", "65K" chỉ để hiển thị.
- Thời gian lưu `timestamptz` (UTC), hiển thị theo `Asia/Ho_Chi_Minh`.
- "SmashPay" là tên ví nội bộ xuất hiện trong thiết kế, gồm ví quỹ CLB và ví cá nhân của thành viên.

---

### Tổng quan Ví quỹ CLB (`c488b282cf26485ba23c5f5adcdd025c`)

- **Mục đích & người dùng**: Dashboard tab "Ví quỹ" (shell `mobile_tab`, có bottom nav). Member xem số dư và lịch sử minh bạch. Thủ quỹ/Approver (badge "Thủ quỹ / Approver") còn thấy banner chờ duyệt, nút "Nhắc đóng quỹ" và xuất sao kê.
- **Bố cục**:
  1. Header cố định: logo tròn + tiêu đề "Ví Quỹ", chuông thông báo, avatar.
  2. Group selector (dropdown "Quỹ nhóm hoạt động": CLB Smashers Q7 (Chính), Hội Cầu Lông IT Q1, "+ Tạo quỹ nhóm mới") + badge vai trò + chỉ báo "Napas / VietQR Live".
  3. Hero card gradient navy: "Tổng số dư quỹ CLB" 3.450.000 ₫, nút Ẩn/Hiện số dư, tách "Khả dụng chi ngay" 2.780.000 ₫ / "Tạm giữ (Sân tối nay)" 670.000 ₫, thanh tiến độ "Quỹ dự phòng tháng 10: 85%" (3.45M / 4.00M), 3 quick action: Nạp tiền QR / Yêu cầu chi / Chia tiền sân.
  4. Banner cảnh báo: "2 yêu cầu chi chờ duyệt — Tổng 620.000 ₫ (Sân + Nước)" + nút "Duyệt ngay".
  5. Card "Thu & Chi Tháng 10/2024": Tổng thu +5.200.000 ₫ (24 lượt đóng quỹ), Tổng chi -3.850.000 ₫ (11 khoản đã duyệt), thanh cơ cấu chi theo danh mục (Thuê sân 62% / 2.38M, Ống cầu 30% / 1.15M, Nước uống 8% / 320k) + link "Chi tiết báo cáo".
  6. "Lịch sử giao dịch quỹ" (4/28 giao dịch): filter pill Tất cả / Nạp tiền (+) / Chi tiêu (-) / Hoàn tiền; 4 dòng giao dịch mẫu; nút "Xem toàn bộ sao kê & Xuất PDF/Excel".
  7. Card "Thành viên nộp quỹ": "24 thành viên đã đóng định kỳ", avatar stack (+20), nút "Nhắc đóng quỹ", nhãn "100% minh bạch".
  8. Disclaimer: vận hành qua đối tác Napas/VietQR, "xác thực hai lớp (2-Approver)", "không tự ý chiếm giữ vốn người dùng".
  9. Bottom nav 5 tab (tab Ví quỹ active).
- **Component tái sử dụng**:
  - `FundGroupSelector` (dropdown hoặc bottom sheet chọn quỹ).
  - `RoleBadge(role)`, `LiveStatusDot(label)`.
  - `FundBalanceHeroCard` gồm `MaskableAmountText` (ẩn/hiện số dư, lưu preference cục bộ), `BalanceSplitTile`, `GoalProgressBar`, `QuickActionGrid`.
  - `PendingApprovalBanner(count, totalVnd)`.
  - `IncomeExpenseSummaryCard`, `CategoryStackedBar` + `CategoryLegend`.
  - `FilterPillBar<T>`, `LedgerTransactionTile` (icon theo loại, title, subtitle, time, `MoneyText` có dấu, `TxStatusChip`).
  - `MemberAvatarStack(max: 4)`, `TrustDisclaimer`.
  - `MoneyText(amountVnd, signed, style)` dùng chung toàn app.
- **Dữ liệu hiển thị → entity/field**:
  - `Fund`: `id uuid`, `club_id uuid`, `name text` ("CLB Smashers Q7"), `is_primary bool`, `status enum(active, frozen, closed)`, `monthly_target_vnd bigint` (4.000.000), `bank_virtual_account` (xem màn Nạp quỹ).
  - Số dư tính từ ledger, không lưu trực tiếp (có thể cache vào `fund_balance_snapshot`):
    - `balance_total_vnd` (3.450.000) = `available_vnd` (2.780.000) + `held_vnd` (670.000).
    - Khoản tạm giữ: `FundHold`: `id`, `fund_id`, `amount_vnd`, `reason text` ("Sân tối nay"), `ref_type enum(expense_request, session_booking)`, `ref_id`, `status enum(active, released, captured)`, `expires_at`.
  - `ClubMember.role` gồm `member | treasurer | admin | owner`, kèm cờ `can_approve bool`.
  - Báo cáo tháng `GET .../summary?month=2024-10`: `income_vnd` 5.200.000, `income_count` 24, `expense_vnd` 3.850.000, `expense_count` 11, `by_category[]{category, amount_vnd, pct}`.
  - Giao dịch `LedgerTransaction`: `id`, `fund_id`, `type enum(deposit, expense, refund, reimbursement, adjustment, debt_settlement)`, `direction enum(in, out)`, `amount_vnd`, `title` ("Thanh toán tiền sân 25/10"), `counterparty_name` ("Sân Tân Phong - Sân 3&4"), `actor_user_id` (người nạp hoặc đề xuất), `approved_by_user_id` ("Duyệt: Minh Hoàng"), `channel enum(vietqr_auto, manual, wallet)`, `status enum(pending, matched, succeeded, reimbursed, refunded_to_wallet, failed, reversed)`, `occurred_at`, `expense_request_id?`, `payment_intent_id?`.
  - Thành viên đóng quỹ: `contributors_count` (24), `contributors_preview[]{user_id, avatar_url}`.
- **Hành động & điều hướng**:
  - Chọn quỹ: `GET /api/v1/funds?mine=true`, đổi `fundId` trong provider (`selectedFundProvider`). "Tạo quỹ nhóm mới": `/wallet/funds/new`, gọi `POST /api/v1/funds`.
  - Ẩn số dư: chỉ đổi state cục bộ, không gọi API.
  - "Nạp tiền QR" → `/wallet/:fundId/deposit` (màn Nạp quỹ VietQR).
  - "Yêu cầu chi" → `/wallet/:fundId/expenses/new`.
  - "Chia tiền sân" → `/wallet/:fundId/split` (flow chia tiền sân, nằm ngoài nhóm này).
  - "Duyệt ngay" → `/wallet/:fundId/approvals` (chỉ hiện khi user có `can_approve`).
  - "Chi tiết báo cáo" → `/wallet/:fundId/reports?month=`; dữ liệu `GET /api/v1/funds/{id}/summary?month=YYYY-MM`.
  - Filter và danh sách: `GET /api/v1/funds/{id}/transactions?type=&cursor=&limit=20`.
  - Chạm vào giao dịch → `/wallet/:fundId/transactions/:txId`, gọi `GET /api/v1/funds/{id}/transactions/{txId}` (chưa có thiết kế màn chi tiết).
  - Xuất sao kê: `POST /api/v1/funds/{id}/statements/export {format: pdf|xlsx, from, to}`, server trả file hoặc job id.
  - "Nhắc đóng quỹ": `POST /api/v1/funds/{id}/reminders {member_ids?: [], channel: push|zalo_zns}`, giới hạn tần suất.
  - Header: chuông → `/notifications`.
- **Quy tắc nghiệp vụ suy ra**:
  - Số dư có 2 lớp: khả dụng và tạm giữ. Tạm giữ là tiền đã cam kết (sân đã đặt tối nay hoặc yêu cầu chi đã duyệt nhưng chưa giải ngân). Yêu cầu chi chỉ được trừ trên phần khả dụng.
  - Mỗi CLB có thể có nhiều quỹ, một quỹ là "Chính". User có thể thuộc nhiều CLB.
  - Có mục tiêu quỹ dự phòng theo tháng (`monthly_target_vnd`), tiến độ = số dư / mục tiêu.
  - Giao dịch nạp qua VietQR có trạng thái "Khớp lệnh" (đã match với lệnh chuyển ngân hàng). Chi tiêu có "Thành công" (đã giải ngân) hoặc "Đã hoàn ứng" (đã trả lại cho người ứng trước). Hoàn tiền slot có "Đã hoàn ví" (cộng vào ví cá nhân, không chuyển ra ngân hàng).
  - Quy tắc hoàn tiền slot: hủy trước 4 tiếng ("Hủy trước 4 tiếng").
  - Mọi member đều xem được sao kê ("100% minh bạch"). Thao tác duyệt và nhắc nợ dành cho thủ quỹ/admin.
- **Trạng thái còn thiếu**:
  - Loading skeleton cho hero card và danh sách; pull-to-refresh.
  - Empty: CLB chưa có quỹ (CTA tạo quỹ hoặc liên kết tài khoản), quỹ chưa có giao dịch, filter không có kết quả.
  - Error: mất kết nối, lỗi tải số dư (không được hiển thị số dư cũ mà không ghi chú thời điểm cập nhật).
  - Biến thể quyền: member thường (ẩn badge Approver, banner duyệt, "Nhắc đóng quỹ"); quỹ ở trạng thái `frozen`; trạng thái "VietQR Live" khi kết nối ngân hàng bị gián đoạn.
  - Phân trang hoặc infinite scroll cho lịch sử giao dịch (hiện chỉ có 4/28).
  - Cách hiển thị giao dịch `pending` hoặc `failed`.
- **Vấn đề / điểm chưa nhất quán**:
  - Disclaimer ghi "2-Approver", nhưng màn Tạo yêu cầu chi và Trung tâm duyệt đều ghi "1-Approver". Cần chốt một chính sách (khuyến nghị phân tầng theo hạn mức, xem phần Tổng hợp).
  - Banner ghi "620.000 ₫ (Sân + Nước)", nhưng 2 yêu cầu đang chờ là Sân 360k + Cầu 260k (không có Nước).
  - Dòng "Thanh toán tiền sân 25/10" -360.000 đã "Thành công, Duyệt: Minh Hoàng", trong khi phiếu #PC-2510-01 cùng nội dung và số tiền vẫn đang chờ duyệt ở Trung tâm phê duyệt.
  - "Tạm giữ (Sân tối nay)" 670.000 không khớp với tiền sân 360.000 hay tổng chờ duyệt 620.000.
  - Hoàn tiền slot hiển thị **+65.000** trong ledger quỹ. Nhìn từ phía quỹ thì đây là tiền ra (-). Dấu và màu phải theo góc nhìn của ví đang xem.
  - "85%" lệch so với 3.45/4.00 = 86,25%.
  - Danh mục chi không thống nhất: ở đây là Thuê sân / Ống cầu / Nước uống / Khác; ở màn Tạo yêu cầu là Thuê sân / Cầu thi đấu / Nước & Y tế / Liên hoan / Mục khác.
  - "Mua 2 ống cầu Yonex AS40 -520.000 (Bích Phương ứng trước)" trùng chủ đề với phiếu đang chờ của Quốc Huy (1 ống, 260k), dễ gây hiểu nhầm.
  - Câu "không tự ý chiếm giữ vốn người dùng" mâu thuẫn với việc app giữ số dư ví SmashPay (xem rủi ro pháp lý ở cuối file).
  - Tiêu đề header "Ví Quỹ" đi kèm icon `sports_tennis` (icon tennis, không phải cầu lông) giống mọi màn khác.

---

### Nạp quỹ VietQR (`bfe7c77f57884c0abb6a1ccd41b3c98c`)

- **Mục đích & người dùng**: Member nạp tiền vào quỹ CLB (đóng quỹ tháng, trả tiền slot, trả nợ) bằng VietQR hoặc chuyển khoản thủ công. Shell `mobile_stack`, có nút back, không có bottom nav. Người dùng mẫu là "Kiệt" (Tuấn Kiệt).
- **Bố cục**:
  1. Header: back, "Nạp Quỹ Qr", menu ⋮, avatar.
  2. Toast nổi "Đã sao chép…" (xuất hiện khi copy).
  3. Pill đích: "Tài khoản thụ hưởng — Quỹ CLB Smashers Q7" + badge "Tự động 24/7".
  4. Card số tiền: input lớn (65.000 ₫, `inputmode=numeric`, nút xóa), nhãn "Khớp lệnh tức thì", chip chọn nhanh 50.000 / 65.000 "1 Slot cầu" / 100.000 / 200.000 / 500.000 "(Quỹ Tháng / Quý)".
  5. Card VietQR: logo VietQR + napas 247, trạng thái "Chờ chuyển khoản…" (chấm nhấp nháy), QR 256px có logo giữa, đếm ngược "Mã QR có hiệu lực trong 14:32" (tổng 15:00) + progress, ghi chú "45 Ngân hàng và Ví điện tử Napas 247".
  6. Card "Thông tin chuyển khoản thủ công": Ngân hàng (MBBank), Tên TK "QUY CLB SMASHERS Q7 - SMASHPAY" (verified), "Số tài khoản ảo định danh" 9988 2384 102 [Chép], "Số tiền nạp chính xác" 65.000 ₫ [Chép], "Nội dung chuyển khoản (Bắt buộc)" `SMASHQ7 KIET 65K` [Chép] + cảnh báo "giữ nguyên nội dung… bot tự động gạch nợ và duyệt quỹ sau 3 giây".
  7. CTA chính "Mở App Ngân hàng để quét QR", 2 nút phụ "Tải ảnh QR" và "Chia sẻ thông tin".
  8. Card đảm bảo: tiền cộng vào "Số dư khả dụng" khi ngân hàng báo Có, thông báo công khai vào group chat, link "Gặp sự cố chuyển tiền? Liên hệ Thủ quỹ CLB".
- **Component tái sử dụng**:
  - `FundDestinationHeader`.
  - `AmountInputField` (dùng chung với màn Tạo yêu cầu chi): format nghìn khi gõ, min/max, nút clear.
  - `AmountPresetChips(presets: [{amountVnd, caption}])`.
  - `VietQrCard` gồm `QrImage` (render từ chuỗi EMVCo bằng `qr_flutter`, logo giữa), `PaymentStatusPill`, `CountdownProgress(expiresAt)`.
  - `CopyableInfoRow(label, value, copyValue, emphasis)` + `showCopiedToast`.
  - `WarningInlineNote`.
  - `PrimaryCtaButton`, `SecondaryActionButton`, `TrustInfoCard`.
- **Dữ liệu hiển thị → entity/field**:
  - `PaymentIntent` (lệnh nạp):
    - `id uuid`, `fund_id`, `payer_user_id`
    - `purpose enum(fund_contribution, session_slot, debt_payment, wallet_topup)`, `purpose_ref_id?`
    - `amount_vnd bigint` (65.000)
    - `reference_code text` UNIQUE (nội dung CK; mẫu là "SMASHQ7 KIET 65K")
    - `qr_payload text` (chuỗi EMVCo/VietQR, có tag số tiền và addInfo)
    - `status enum`, `expires_at timestamptz` (tạo lúc + 15 phút)
    - `matched_bank_txn_id?`, `paid_amount_vnd?`, `created_at`
  - `FundBankAccount`:
    - `fund_id`, `bank_bin text` (MBBank = 970422), `bank_short_name` ("MB"), `bank_name` ("MBBank (Ngân hàng Quân Đội)")
    - `account_name` ("QUY CLB SMASHERS Q7 - SMASHPAY"), `account_no` (99882384102, tài khoản ảo/VA)
    - `is_virtual bool`, `provider enum(mb_va, casso, sepay, payos, manual)`, `verified_at`
  - `ClubFeePreset`: `club_id`, `amount_vnd`, `label` ("1 Slot cầu", "Quỹ Tháng / Quý"), `sort`.
  - `BankTransaction` (dữ liệu từ webhook ngân hàng): `id`, `provider`, `provider_txn_id` UNIQUE, `account_no`, `amount_vnd`, `description text`, `transacted_at`, `raw jsonb`, `match_status enum(unmatched, matched, ambiguous, ignored)`, `payment_intent_id?`.
- **Hành động & điều hướng**:
  - Vào màn hình hoặc đổi số tiền: `POST /api/v1/funds/{id}/payment-intents {amount_vnd, purpose, purpose_ref_id}` trả về `{id, reference_code, qr_payload, bank_account, expires_at}`. Khi đổi chip cần debounce và hủy intent cũ, hoặc dùng `PATCH /api/v1/payment-intents/{id}`.
  - Theo dõi trạng thái: WebSocket/SSE `/api/v1/payment-intents/{id}/events`, fallback polling `GET /api/v1/payment-intents/{id}` mỗi 3 giây. Khi nhận `succeeded` thì điều hướng sang màn kết quả (chưa có thiết kế) và invalidate `fundBalanceProvider`.
  - "Mở App Ngân hàng": deeplink VietQR (`https://dl.vietqr.io/pay?app=<bank>&...`), cần sheet chọn ngân hàng.
  - "Tải ảnh QR": render widget ra PNG rồi lưu vào thư viện (`image_gallery_saver`, xin quyền Photos).
  - "Chia sẻ thông tin": `share_plus` (ảnh QR + text thông tin CK).
  - Chép: `Clipboard.setData`. Số TK và số tiền chép dạng không dấu chấm ("99882384102", "65000").
  - "Liên hệ Thủ quỹ": mở chat hoặc gọi thủ quỹ, `GET /api/v1/funds/{id}/treasurers`.
  - Hết hạn QR: nút "Tạo mã mới", gọi lại `POST payment-intents`.
  - Webhook phía server: `POST /api/v1/webhooks/bank/{provider}`.
- **Quy tắc nghiệp vụ suy ra**:
  - Đối soát tự động: ngân hàng hoặc đơn vị trung gian (VA của MB, hoặc Casso/SePay/PayOS) bắn webhook "báo Có". Server parse `description` để tìm `reference_code`, đối chiếu `amount_vnd`, rồi match vào `PaymentIntent`. Bước này phải idempotent theo `provider_txn_id`. Sau khi match thì ghi bút toán ledger, cộng vào **khả dụng**, tự "gạch nợ" nếu `purpose=debt_payment` (hoặc tự cấn trừ nợ mở của member), rồi push thông báo vào group chat CLB. Mục tiêu là cập nhật khoảng 3 giây.
  - Tài khoản ảo định danh: có thể cấp VA riêng cho từng quỹ, hoặc cho từng member trong quỹ. VA theo member giúp match mà không phụ thuộc nội dung CK. Khuyến nghị dùng cả VA lẫn mã tham chiếu.
  - QR có hiệu lực 15 phút. Sau hạn, intent chuyển `expired`, nhưng tiền vẫn có thể về muộn. Server vẫn phải nhận (late match theo reference_code còn lưu) hoặc đưa vào hàng chờ đối soát thủ công.
  - Lệch số tiền (thiếu/thừa) hoặc sai/thiếu nội dung → `BankTransaction.match_status=unmatched|ambiguous`, thủ quỹ gán thủ công qua `POST /api/v1/funds/{id}/bank-transactions/{id}/assign {payment_intent_id|user_id}`. Fallback "xác nhận thủ công" (member upload ảnh bill, thủ quỹ duyệt) cần có cho CLB chưa kết nối webhook.
  - Preset mức phí do CLB cấu hình: 65.000 = 1 slot, 500.000 = quỹ tháng/quý.
  - Tên tài khoản chứa "SMASHPAY", tức tiền vào một tài khoản do nền tảng hoặc đối tác đứng tên, không phải tài khoản cá nhân thủ quỹ (xem rủi ro).
- **Trạng thái còn thiếu**:
  - Đang tạo QR (skeleton), lỗi tạo QR, QR hết hạn (overlay mờ + "Tạo mã mới").
  - Thành công (màn hoặc sheet "Đã nhận 65.000 ₫", mã giao dịch), nhận thiếu hoặc thừa tiền, đang chờ đối soát thủ công.
  - Validate input: số tiền 0, dưới mức tối thiểu, vượt hạn mức, số không hợp lệ.
  - Quỹ chưa liên kết tài khoản ngân hàng; webhook/ngân hàng bảo trì (chỉ báo "VietQR Live" chuyển sang offline).
  - Quyền: từ chối quyền lưu ảnh; user không thuộc CLB.
  - Không có ô chọn **mục đích nạp** (quỹ chung / slot / trả nợ / nạp ví cá nhân).
- **Vấn đề / điểm chưa nhất quán**:
  - Nội dung CK `SMASHQ7 KIET 65K` chứa tên viết tắt và số tiền, không duy nhất (2 lần nạp 65k của Kiệt trùng mã) và lộ thông tin. Nên dùng mã ngắn ngẫu nhiên duy nhất, ví dụ `SQ7 8F3K2P`, không dấu, ≤ 25 ký tự để an toàn với giới hạn addInfo của các ngân hàng. Mock JS còn đổi mã khi đổi số tiền (logic `replace('000','K')` sai với 100.000).
  - "Khớp lệnh tức thì", "duyệt quỹ sau 3 giây" là cam kết SLA phụ thuộc nhà cung cấp webhook, nên viết mềm hơn.
  - Tiêu đề "Nạp Quỹ Qr" sai chữ hoa (nên là "Nạp quỹ QR").
  - Chip 65.000 dùng màu `bg-primary-container` (navy) làm trạng thái chọn, khác các màn khác dùng `secondary-container`.
  - Không thấy rõ tiền vào quỹ CLB hay ví SmashPay cá nhân. Màn Gia hạn nợ nói "khi ví cá nhân có giao dịch nạp tiền", tức có cả nạp ví cá nhân.
  - "Hơn 45 ngân hàng" là số liệu marketing, cần xác minh.

---

### Tạo yêu cầu chi quỹ (`3172f9d955ec4232985e23836bc64a4c`)

- **Mục đích & người dùng**: Member, BLL (ban liên lạc) hoặc thủ quỹ đề xuất một khoản chi từ quỹ: trả thẳng cho người thụ hưởng (chủ sân, cửa hàng) hoặc hoàn ứng cho người đã trả trước. Yêu cầu cần người khác duyệt. Shell `mobile_stack`.
- **Bố cục**:
  1. Header: back, tiêu đề "Phê Duyệt Khoản Chi" (sai, xem phần vấn đề), ⋮, avatar.
  2. Hero card nguồn quỹ: "Trích từ nguồn — Quỹ CLB Smashers Q7", badge "Đang hoạt động", "Số dư khả dụng hiện tại 2.780.000 ₫", ghi chú "cần 01 Quản trị viên/Thủ quỹ phê duyệt trước khi giải ngân tự động".
  3. Card số tiền: input lớn 360.000 ₫, đọc bằng chữ "Ba trăm sáu mươi nghìn đồng", chip +50k / +100k / +200k / Tất cả.
  4. Lưới danh mục (bắt buộc): Thuê sân (đang chọn) / Cầu thi đấu / Nước & Y tế / Liên hoan / Mục khác.
  5. "Buổi giao lưu liên quan" (badge "Tự đối soát"): Giao lưu thường kỳ Thứ 4 - 25/10, Sân Tân Phong, 19:30-21:30.
  6. "Thông tin người thụ hưởng": link "Danh bạ lưu sẵn", segmented "Chuyển tới người nhận" / "Hoàn tiền cho tôi (Đã ứng)", box thụ hưởng: Sân Cầu Lông Tân Phong, Chị Lan (Chủ sân), "Đã xác minh", Techcombank 1903 8472 9180 12 [copy].
  7. "Nội dung & Lý do chi": textarea (đếm 74/200), ghi chú "công khai cho tất cả thành viên".
  8. "Chứng từ / Hóa đơn kèm theo" (badge "Minh bạch"): thumbnail hoa_don_san_tanphong.jpg 1.4 MB, "Chụp tại quầy", Xem lại / Đổi ảnh.
  9. Notice "Quy tắc 1-Approver an toàn": Minh Hoàng hoặc Quốc Huy nhận thông báo; không được tự duyệt.
  10. CTA "Gửi yêu cầu phê duyệt (360.000 ₫)" + "Lưu bản nháp".
- **Component tái sử dụng**:
  - `FundSourceHeroCard` (biến thể nhỏ của `FundBalanceHeroCard`).
  - `AmountInputField` + `AmountInWordsText` (hàm `vndToVietnameseWords`), `AmountIncrementChips`.
  - `CategoryGridSelector(categories)`.
  - `LinkedSessionPicker` (bottom sheet chọn buổi từ module Lịch đấu).
  - `PayoutMethodSegmented`, `BeneficiaryCard` (bank logo, tên, badge xác minh, số TK có copy), `BeneficiaryPickerSheet` (danh bạ).
  - `CountedTextArea(max: 200)`.
  - `ReceiptAttachmentTile` (image picker/camera, nén, preview full-screen, hỗ trợ PDF).
  - `ApprovalPolicyNotice(approvers)`, `PrimaryCtaButton` (label động kèm số tiền).
- **Dữ liệu hiển thị → entity/field**:
  - `ExpenseRequest`:
    - `id uuid`, `code text` ("PC-2510-01"), `fund_id`, `requester_user_id`
    - `amount_vnd bigint` (360.000), `category_id` → `ExpenseCategory{id, club_id, key(court|shuttle|medical|party|other), name, icon}`
    - `session_id?` → `Session` (Lịch đấu: "Giao lưu thường kỳ Thứ 4", 25/10 19:30-21:30, venue "Sân Tân Phong")
    - `payout_method enum(direct_to_beneficiary, reimburse_requester)`, `beneficiary_id?`
    - `description text(≤200)`, `is_public bool` (mặc định true)
    - `status enum`, `submitted_at`, `decided_at`, `decided_by`, `reject_reason_code`, `reject_note`, `payout_ref` ("#AP-8841"), `created_at`, `updated_at`
  - `Beneficiary` (danh bạ lưu sẵn):
    - `id`, `club_id`, `display_name` ("Sân Cầu Lông Tân Phong"), `contact_name` ("Chị Lan (Chủ sân)")
    - `bank_bin`, `bank_name` ("Techcombank"), `account_no` ("19038472918012"), `account_name`
    - `verified_at` (xác minh qua API tra cứu tên chủ TK / Napas name inquiry), `venue_id?`
  - `Attachment`: `id`, `owner_type(expense_request)`, `owner_id`, `file_name` ("hoa_don_san_tanphong.jpg"), `mime`, `size_bytes` (1.4 MB), `storage_key`, `sha256`, `uploaded_at`.
  - Hiển thị phụ: `fund.available_vnd` (2.780.000), `approvers[]{user_id, name}` (Minh Hoàng, Quốc Huy).
- **Hành động & điều hướng**:
  - Mở màn: `GET /api/v1/funds/{id}` (số dư khả dụng), `GET /api/v1/clubs/{id}/expense-categories`, `GET /api/v1/funds/{id}/approvers`.
  - Chip "+50k…" cộng dồn vào số tiền. "Tất cả" đặt bằng `available_vnd`.
  - Chọn buổi: `GET /api/v1/clubs/{id}/sessions?from=&status=upcoming|recent`. Gợi ý sẵn số tiền và người thụ hưởng theo sân của buổi ("Tự đối soát").
  - Danh bạ: `GET /api/v1/clubs/{id}/beneficiaries`, thêm mới `POST /api/v1/clubs/{id}/beneficiaries` (server tra cứu tên chủ TK).
  - Đổi sang "Hoàn tiền cho tôi": người thụ hưởng là TK ngân hàng của requester (`GET /api/v1/me/bank-accounts`) hoặc ví SmashPay.
  - Ảnh hóa đơn: `POST /api/v1/uploads/presign` → PUT lên storage → gửi `attachment_ids`.
  - "Lưu bản nháp": `POST /api/v1/funds/{id}/expense-requests {status: draft, ...}` (sau đó `PATCH`).
  - "Gửi yêu cầu phê duyệt": `POST /api/v1/funds/{id}/expense-requests/{id}/submit`, hoặc tạo và submit cùng lúc bằng `POST ... {submit: true}`, kèm header `Idempotency-Key`. Thành công thì về Tổng quan hoặc chi tiết yêu cầu, toast "Đã gửi tới Minh Hoàng, Quốc Huy".
- **Quy tắc nghiệp vụ suy ra**:
  - Một người duyệt (admin/thủ quỹ), **không tự duyệt** yêu cầu do mình tạo. Nếu requester cũng là approver thì cần approver khác. Nếu CLB chỉ có 1 approver thì cần quy tắc dự phòng.
  - Số tiền ≤ số dư khả dụng tại thời điểm submit (server kiểm tra lại khi duyệt và khi giải ngân).
  - Danh mục bắt buộc. Lý do chi công khai với toàn bộ member.
  - Chứng từ gắn nhãn "Minh bạch". Log từ chối ở Trung tâm duyệt ("Thiếu hóa đơn VAT / Phiếu thu hợp lệ") cho thấy chứng từ gần như bắt buộc. Khuyến nghị cấu hình theo CLB: bắt buộc khi > X đồng.
  - Liên kết buổi giao lưu để đối soát tự động chi phí sân/cầu với buổi đó (cơ sở cho "Chia tiền sân": tổng chi buổi / số người).
  - Hai luồng tiền: (a) direct: sau khi duyệt, giải ngân tự động ra TK người thụ hưởng; (b) reimburse: người ứng trước được hoàn lại (trạng thái "Đã hoàn ứng" ở ledger).
  - Người thụ hưởng phải "Đã xác minh" (tên chủ TK khớp) trước khi cho phép giải ngân.
- **Trạng thái còn thiếu**:
  - Validate: số tiền = 0, vượt khả dụng (cảnh báo realtime "Vượt số dư khả dụng"), chưa chọn danh mục, thiếu chứng từ khi bắt buộc, chưa chọn người thụ hưởng.
  - Upload: đang tải (progress), lỗi, file quá lớn, sai định dạng.
  - Danh bạ trống, người thụ hưởng chưa xác minh, tra cứu tên TK thất bại.
  - Không có buổi liên quan (field tùy chọn: thiếu trạng thái "Không liên kết").
  - Gửi đang xử lý (disable nút, chặn double-submit), gửi lỗi.
  - Quyền: member không được tạo yêu cầu (nếu CLB cấu hình), quỹ `frozen`.
  - Chỉnh sửa hoặc rút lại yêu cầu đã gửi; sửa và gửi lại sau khi bị từ chối.
- **Vấn đề / điểm chưa nhất quán**:
  - Header ghi "Phê Duyệt Khoản Chi" (trùng màn Trung tâm duyệt). Nên đổi thành "Tạo yêu cầu chi".
  - "1-Approver" mâu thuẫn với "2-Approver" ở Tổng quan.
  - Số TK Techcombank "1903 8472 9180 12" (4 số cuối 8012) nhưng ở Trung tâm duyệt hiển thị "****9012".
  - Bộ đếm "74/200" không khớp độ dài thực của câu mẫu (~85 ký tự).
  - Chip "Tất cả" dễ nhầm. Nên đổi thành "Toàn bộ khả dụng" hoặc bỏ đi, vì rủi ro rút sạch quỹ.
  - Danh mục "Nước & Y tế" dùng icon `local_hospital`, khác cơ cấu chi ở Tổng quan ("Nước uống").
  - Card thụ hưởng có avatar đỏ "TCB", thực tế nên dùng logo ngân hàng theo `bank_bin`.
  - "Danh bạ lưu sẵn" là text không có affordance của nút.

---

### Trung tâm phê duyệt chi (`4776a71346e34471b7d63116ded7e31c`)

- **Mục đích & người dùng**: Thủ quỹ / admin (approver) xem và xử lý các yêu cầu chi và yêu cầu hoàn tiền slot, kèm nhật ký đối soát. Shell `mobile_stack`.
- **Bố cục**:
  1. Header: back, "Phê Duyệt Khoản Chi", ⋮, avatar.
  2. Segmented tabs sticky: Chờ duyệt (2, badge đỏ) / Đã duyệt (14) / Từ chối (1).
  3. Callout "Quy chế phê duyệt 1 chạm": 01 QTV/Thủ quỹ duyệt là lệnh chuyển khoản tự động thực thi; không duyệt yêu cầu của mình.
  4. Dải tóm tắt "Quỹ hiện khả dụng 2.780.000 ₫" + badge "Tự động đối soát".
  5. Heading "Yêu cầu chi tiêu" + badge "2 CẦN DUYỆT" + nút "Lọc".
  6. Card yêu cầu #PC-2510-01: Bích Phương (BLL, 15 phút trước), -360.000 ₫, chip "Tiền thuê sân", mô tả (2 sân đôi 3 & 4, 19:30-21:30 tối nay), người nhận "Sân Cầu Lông Tân Phong • Techcombank ****9012", buổi "thứ Tư 25/10", chứng từ HoaDon_TanPhong_2510.jpg [Xem], dòng tác động "Quỹ sau khi duyệt: 2.420.000 ₫ ✓ Đủ số dư", nút Từ chối / Phê duyệt ngay.
  7. Card #PC-2510-02: Quốc Huy (1 giờ trước), -260.000 ₫, "Cầu thi đấu", mua 01 ống Yonex AS40, "Cửa hàng VNB Sports • MBBank ****6688", PhieuThu_VNBSports_260k.pdf, Từ chối / Phê duyệt ngay (không có dòng tác động số dư).
  8. Section "Yêu cầu hoàn tiền & cọc slot": card Văn Đức (Slot Thứ 4, báo hủy 13:30), +65.000 ₫ "Hoàn ví SmashPay", "Đúng quy chế nhóm (> 4 tiếng trước giờ đấu)", lý do trích dẫn, nút "Duyệt hoàn ví ngay (65.000 ₫)".
  9. "Nhật ký đối soát minh bạch" [Tất cả]: Minh Hoàng duyệt 52.000 ₫ (Revive 4 chai), "Auto-Payout Techcombank", "Mã lệnh #AP-8841"; Tuấn Kiệt từ chối 150.000 ₫ của Trung Kiên, lý do "Thiếu hóa đơn VAT / Phiếu thu hợp lệ…".
  10. Bottom sheet "Từ chối phiếu chi": thông tin phiếu, 3 lý do chọn nhanh (Thiếu hóa đơn/chứng từ; Số tiền không khớp hóa đơn; Chưa được BLL đồng thuận), textarea ghi chú, Hủy bỏ / Xác nhận từ chối.
  11. Toast kết quả (duyệt, hoàn ví, từ chối).
- **Component tái sử dụng**:
  - `StatusSegmentedTabs(counts)`, `PolicyCallout`, `FundAvailableStrip`.
  - `ExpenseApprovalCard` gồm `RequesterHeader` (avatar, tên, role chip, thời gian tương đối, mã), `MoneyText`, `CategoryChip`, `ExpenseDetailBox`, `AttachmentPreviewTile` (mở `AttachmentViewer` full-screen ảnh/PDF), `BalanceImpactRow`, `ApproveRejectButtons`.
  - `RefundRequestCard` (viền trái màu, `PolicyCheckBadge`).
  - `AuditLogTimeline` + `AuditLogItem`.
  - `RejectReasonSheet(reasons)`, `AppToast`.
  - `ConfirmApproveSheet` (khuyến nghị: xác nhận + sinh trắc học/PIN trước khi giải ngân).
- **Dữ liệu hiển thị → entity/field**:
  - `ExpenseRequest` (như màn trước) + dữ liệu join: `requester{name, avatar_url, club_role_label ("BLL")}`, `category.name`, `beneficiary{display_name, bank_name, account_no_masked}`, `session{title, date}`, `attachments[]{file_name, mime, thumb_url, caption}`, `projected_available_after_vnd` (2.420.000 = 2.780.000 - 360.000), `sufficient_funds bool`.
  - Bộ đếm tab: `GET .../expense-requests/counts` → `{pending: 2, approved: 14, rejected: 1}`.
  - `RefundRequest`:
    - `id`, `fund_id`, `member_user_id` (Văn Đức), `session_id` + `booking_id` (Slot Thứ 4)
    - `amount_vnd` (65.000), `destination enum(member_wallet, bank)` ("Hoàn ví SmashPay")
    - `cancelled_at` (13:30), `hours_before_start numeric` (6), `policy_eligible bool`, `policy_rule` ("> 4 tiếng")
    - `member_note text`, `status`
  - `AuditLog` (bất biến):
    - `id`, `fund_id`, `actor_user_id`, `action enum(expense_approved, expense_rejected, refund_approved, grace_granted, …)`
    - `target_type`, `target_id`, `amount_vnd`, `summary`, `reason_code?`, `note?`
    - `payout_provider` ("Auto-Payout Techcombank"), `payout_ref` ("#AP-8841")
    - `created_at`, `prev_hash`, `hash`
  - `RejectReason`: `code enum(missing_receipt, amount_mismatch, not_agreed_by_committee, other)`, `note text`.
- **Hành động & điều hướng**:
  - Danh sách theo tab: `GET /api/v1/funds/{id}/expense-requests?status=pending|approved|rejected&cursor=`. Lọc: `?category=&requester=&from=&to=`.
  - "Phê duyệt ngay": `POST /api/v1/expense-requests/{id}/approve` (header `Idempotency-Key`, re-auth token). Server khóa hàng (`SELECT … FOR UPDATE`), kiểm tra khả dụng, ghi hold, tạo `Payout`. Response trả về trạng thái `approved/payout_processing`.
  - "Từ chối" mở sheet, "Xác nhận từ chối" gọi `POST /api/v1/expense-requests/{id}/reject {reason_code, note}` (bắt buộc có lý do), gửi thông báo cho requester.
  - "Duyệt hoàn ví": `POST /api/v1/refund-requests/{id}/approve`. Thiếu nút từ chối: cần `POST /api/v1/refund-requests/{id}/reject`.
  - "Xem" chứng từ: `GET /api/v1/attachments/{id}/url` (signed URL ngắn hạn).
  - Nhật ký "Tất cả" → `/wallet/:fundId/audit`, gọi `GET /api/v1/funds/{id}/audit-logs?cursor=`.
  - Danh sách hoàn tiền: `GET /api/v1/funds/{id}/refund-requests?status=pending`.
  - Sau mỗi thao tác: invalidate `fundBalanceProvider`, `pendingCountProvider` (banner ở Tổng quan, badge tab).
- **Quy tắc nghiệp vụ suy ra**:
  - Duyệt 1 cấp ("1 chạm"): một approver duyệt là giải ngân tự động (Auto-Payout chuyển khoản liên ngân hàng). Approver ≠ requester.
  - Kiểm tra đủ số dư trước khi duyệt và hiển thị số dư dự kiến sau duyệt. Khi có nhiều yêu cầu chờ, cần tính số dư sau duyệt theo thứ tự hoặc trừ trên khả dụng thực tế (2 phiếu = 620k → còn 2.160.000).
  - Từ chối bắt buộc có lý do (mã + ghi chú). Requester được sửa và gửi lại.
  - Hoàn tiền slot: hủy > 4 tiếng trước giờ đấu thì đủ điều kiện hoàn vào ví SmashPay cá nhân (không ra ngân hàng). Hệ thống tự đánh giá `policy_eligible`. Nếu đủ điều kiện có thể tự động hoàn, không cần duyệt (cấu hình).
  - Mỗi quyết định sinh audit log bất biến, công khai cho member ("minh bạch"), gắn mã lệnh payout của ngân hàng.
  - Vai trò BLL (ban liên lạc) là một club role riêng, khác thủ quỹ/admin.
- **Trạng thái còn thiếu**:
  - Empty tab "Chờ duyệt" ("Không có yêu cầu nào"), tab Đã duyệt/Từ chối (thiết kế chỉ có toast "Đang tải danh sách…").
  - Card khi **không đủ số dư** (vô hiệu hóa duyệt, cảnh báo đỏ), yêu cầu của chính mình (ẩn nút duyệt, nhãn "Chờ người khác duyệt").
  - Đang giải ngân / giải ngân thất bại (ngân hàng từ chối, sai TK) → retry hoặc hủy và hoàn hold.
  - Xung đột khi 2 approver bấm cùng lúc (409 "Đã được Minh Hoàng duyệt").
  - Loading khi bấm (nút spinner), lỗi mạng, phiên re-auth thất bại.
  - Quyền: user không có `can_approve` truy cập qua deeplink.
  - Từ chối yêu cầu hoàn tiền; hoàn tiền không đủ điều kiện policy.
- **Vấn đề / điểm chưa nhất quán**:
  - Chính sách duyệt "1 chạm" mâu thuẫn với "2-Approver" ở Tổng quan. Duyệt 1 cấp cho mọi số tiền (kể cả chip "Tất cả" = rút sạch quỹ) là rủi ro lớn.
  - "Auto-Payout liên ngân hàng" yêu cầu API chi hộ/disbursement của ngân hàng hoặc đối tác (MB/Techcombank Open API, PayOS payout…). Đây là giả định kỹ thuật/pháp lý lớn. Phương án tối thiểu: thủ quỹ tự chuyển rồi xác nhận "Đã chi" kèm UNC.
  - Toast "Hóa đơn đã được quét chữ ký điện tử và dấu giáp lai" là tính năng không có thật. Không nên đưa vào sản phẩm.
  - Người từ chối trong log là "Tuấn Kiệt", người ở màn Nạp quỹ cũng là "Kiệt", trong khi approver được nêu tên là Minh Hoàng/Quốc Huy. Danh tính approver không nhất quán.
  - Card 2 thiếu dòng "Quỹ sau khi duyệt", card 1 có.
  - Card 1 ghi "tối nay", log ghi 24/10, buổi là 25/10, màn gia hạn ghi "Hôm nay 24/10". Ngày "hôm nay" trong bộ mock không thống nhất.
  - Số TK "****9012" không khớp "1903 8472 9180 12".
  - Lý do "Thiếu hóa đơn VAT … đơn vị bán lưới cước" nghe như dịch máy ("lưới cước"?).
  - Tab "Đã duyệt 14" so với "11 khoản đã duyệt" tháng 10 ở Tổng quan: cần định nghĩa phạm vi đếm (tháng hay toàn thời gian).
  - Hoàn tiền slot nằm chung màn "Phê duyệt khoản chi", hợp lý về luồng nhưng nên đổi tên màn thành "Trung tâm phê duyệt".

---

### Xác nhận gia hạn nợ 7 ngày (Grace Period) - Lê Quốc Anh (`abf980dbf52e4764a92cbbcb50645a8c`)

- **Mục đích & người dùng**: Chủ nhiệm / BQT (admin) kích hoạt 7 ngày ân hạn cho thành viên quá hạn nợ, tự đứng ra bảo lãnh, mở lại một phần quyền đã bị khóa. Dạng bottom sheet modal trên nền mờ.
- **Bố cục**:
  1. Header: back, tiêu đề "Court Split Modal Sheet" (lỗi), help, avatar. Header cao h-14, không phải h-16.
  2. Backdrop mờ + sheet có drag handle.
  3. Header sheet: icon khiên, nhãn "Bảo lãnh BQT SmashClub", tiêu đề "Gia Hạn Nợ (Grace Period)", nút đóng.
  4. Card thành viên nợ: avatar + huy hiệu hạng "ĐỒNG I", Lê Quốc Anh (verified), @quocanh_badminton • Elo 1,180, chip "Quá hạn 18 ngày"; "Khoản nợ T9 & T10 (Sân & Cầu)" 350.000 ₫; "Tình trạng quỹ: Tạm đóng băng".
  5. Card điều khoản (navy): "Cơ chế ân hạn 7 ngày" + chip "+168 Giờ"; Bắt đầu "Hôm nay, 24/10 14:30 PM" và Hạn chót mới "31/10/2024 23:59 Đêm"; box người bảo lãnh Hoàng Nam (CHỦ NHIỆM, @nam_captain, "Đứng ra bảo lãnh").
  6. "Quyền lợi áp dụng trong 7 ngày ân hạn": Mở quyền đặt lịch & giao lưu (tối đa 02 buổi/tuần tại cụm sân Q7) MỞ; Tương tác bảng tin nội bộ MỞ; Bầu cử & nhận quỹ thưởng giải KHÓA đến khi trả 350.000đ; quy tắc "Tự động trích cấn trừ Ví SmashPay khi ví cá nhân có giao dịch nạp".
  7. Input "Ghi chú BQT / Lý do gia hạn" (Nội bộ CLB), mẫu: "việc gia đình đột xuất, hứa chuyển khoản sau khi nhận lương 30/10".
  8. Checkbox cam kết (đang tick sẵn): "Tôi (Hoàng Nam) cam kết chịu trách nhiệm bảo lãnh. Nếu hết 31/10 không nộp, Quỹ Dự Phòng Chủ Nhiệm sẽ tự động trích 350.000đ bù đắp để chốt sổ".
  9. Dòng kiểm toán: "Kiểm toán bất biến: #AUD-2024-8825 • Tự động gửi Zalo ZNS".
  10. CTA sticky: Hủy bỏ / "Kích hoạt ân hạn 7 ngày".
- **Component tái sử dụng**:
  - `AppBottomSheet` (drag handle, header icon + overline + title, close).
  - `MemberDebtCard` (`UserAvatarWithRankBadge`, `OverdueChip(days)`, `MoneyText` màu error, `AccountStatusIndicator`).
  - `GracePeriodTermsCard` (`DateRangeTiles`, `GuarantorTile`).
  - `PrivilegeList` / `PrivilegeRow(icon, title, desc, state: open|locked)`, `AutoOffsetRuleRow`.
  - `LabeledTextField`, `CommitmentCheckbox`, `AuditRefFooter`, `StickyActionBar`.
- **Dữ liệu hiển thị → entity/field**:
  - `MemberDebt` (hoặc tổng hợp từ `Charge`):
    - `Charge{id, fund_id, member_user_id, source_type(session_slot|shuttle|monthly_fee), source_id, period ("2024-09","2024-10"), amount_vnd, due_at, paid_vnd, status(open|partially_paid|paid|waived|guarantor_paid)}`
    - Tổng nợ `outstanding_vnd` (350.000), `overdue_days int` (18, tính từ `min(due_at)` của khoản chưa trả).
  - `MemberStanding`: `club_id`, `user_id`, `status enum(good, restricted, frozen, grace)` ("Tạm đóng băng"), `restrictions jsonb` hoặc bảng `MemberRestriction{capability(booking|feed|voting|prize_payout), allowed bool, limit_per_week?, venue_scope?}`.
  - Hồ sơ user: `display_name`, `username` ("@quocanh_badminton"), `elo int` (1180), `rank_tier` ("ĐỒNG I"), `is_verified`.
  - `GracePeriod`:
    - `id`, `club_id`, `member_user_id`, `debt_amount_vnd_snapshot` (350.000)
    - `starts_at` (24/10 14:30), `ends_at` (31/10 23:59 giờ VN), `duration_days` (7)
    - `guarantor_user_id` (Hoàng Nam), `guarantor_source_account` ("Quỹ Dự Phòng Chủ Nhiệm"), `guarantor_committed_at`
    - `granted_privileges jsonb` (booking ≤ 2/tuần, venue cluster Q7; feed), `locked_privileges` (voting, prize)
    - `internal_note text`, `status enum(active, settled, expired_guarantor_charged, cancelled)`
    - `audit_ref` ("AUD-2024-8825"), `notification_channels` (zalo_zns)
  - `GuarantorReserve` (Quỹ dự phòng chủ nhiệm): một tài khoản ledger riêng gắn với user chủ nhiệm hoặc quỹ phụ của CLB.
- **Hành động & điều hướng**:
  - Mở sheet từ danh sách công nợ hoặc hồ sơ member: `GET /api/v1/clubs/{id}/members/{userId}/debts` + `GET .../standing`.
  - "Kích hoạt ân hạn 7 ngày": `POST /api/v1/clubs/{id}/members/{userId}/grace-periods {duration_days: 7, guarantor_commit: true, note, privileges}`, kèm re-auth và `Idempotency-Key`. Server cập nhật `MemberStanding=grace`, ghi audit, gửi Zalo ZNS + push cho member. Thành công thì đóng sheet, toast, refresh danh sách nợ.
  - "Hủy bỏ" / nút đóng / back: đóng sheet, không gọi API.
  - Help: mở giải thích chính sách ân hạn (`/help/grace-period`).
  - Job nền:
    - Webhook nạp tiền (màn Nạp quỹ) khi member có tiền vào ví → tự cấn trừ (`debt_settlement`).
    - Cron tại `ends_at` (`grace_period_expiry_job`): nếu còn nợ thì trích `GuarantorReserve` và chuyển khoản nợ sang `guarantor_paid`, tạo khoản nợ mới của member với người bảo lãnh (nếu muốn), khóa lại quyền.
- **Quy tắc nghiệp vụ suy ra**:
  - Nợ quá hạn (ở đây 18 ngày) thì member bị "Tạm đóng băng" (khóa đặt lịch, bảng tin, bầu cử, nhận thưởng). Cần ngưỡng cấu hình: quá hạn N ngày thì frozen.
  - Ân hạn cố định 7 ngày (168 giờ), hạn chót làm tròn đến 23:59 của ngày thứ 7.
  - Chỉ chủ nhiệm/BQT được cấp ân hạn và phải đứng ra **bảo lãnh** tài chính. Hết hạn mà chưa trả thì tự động trích quỹ dự phòng của người bảo lãnh để "chốt sổ kế toán".
  - Trong ân hạn chỉ mở một phần quyền: đặt lịch tối đa 2 buổi/tuần trong cụm sân Q7, tương tác bảng tin. Bầu cử và nhận quỹ thưởng vẫn khóa.
  - Nạp tiền vào ví cá nhân thì tự động cấn trừ nợ (ưu tiên khoản cũ nhất, FIFO).
  - Mỗi lần cấp ân hạn sinh mã kiểm toán bất biến và thông báo qua Zalo ZNS.
  - Ghi chú BQT chỉ hiển thị nội bộ (không hiện cho member thường), khác với lý do chi công khai.
- **Trạng thái còn thiếu**:
  - Member đã từng được ân hạn (giới hạn số lần/kỳ? chặn ân hạn chồng nhau).
  - Quỹ dự phòng của người bảo lãnh không đủ 350.000. Người mở sheet không phải chủ nhiệm (không có quyền bảo lãnh).
  - Loading/submit/lỗi, trường ghi chú trống (bắt buộc?), nợ đã được thanh toán trong lúc mở sheet (409).
  - Màn danh sách công nợ (nguồn vào của sheet) và màn trạng thái ân hạn đang chạy (đếm ngược, nút hủy ân hạn) chưa có.
  - Màn phía member: thông báo được ân hạn, nút "Trả nợ ngay" dẫn sang Nạp quỹ VietQR với `purpose=debt_payment`.
- **Vấn đề / điểm chưa nhất quán**:
  - Tiêu đề header "Court Split Modal Sheet" là placeholder tiếng Anh sai ngữ cảnh (có lẽ copy từ màn Chia tiền sân). Màn modal không nên có app header riêng.
  - Header h-14 lệch chuẩn h-16. File HTML lặp 3 lần link font và style.
  - 24/10 14:30 + 168 giờ = 31/10 14:30, không phải 23:59. Chip "+168 Giờ" mâu thuẫn với deadline cuối ngày. "14:30 PM" trộn định dạng 24h và AM/PM.
  - "Tình trạng quỹ: Tạm đóng băng": là trạng thái **tài khoản thành viên**, không phải quỹ. Dễ hiểu nhầm là quỹ CLB bị đóng băng.
  - Checkbox cam kết tick sẵn. Cam kết tài chính phải do người dùng chủ động tick.
  - Mở quyền đặt lịch trong lúc đang nợ sẽ làm phát sinh thêm nợ (2 buổi/tuần × 65k). Cần định nghĩa bảo lãnh chỉ phủ 350.000 hay cả các khoản phát sinh mới.
  - "Quỹ Dự Phòng Chủ Nhiệm" là khái niệm mới, chưa xuất hiện ở Tổng quan (chỉ có "Quỹ dự phòng tháng 10" là mục tiêu số dư). Cần làm rõ đây là tiền cá nhân của chủ nhiệm ký quỹ hay quỹ phụ của CLB.
  - Nợ "T9 & T10" với quá hạn 18 ngày: T10 chưa kết thúc vào 24/10, cần quy tắc tính `due_at` theo từng khoản.
  - Huy hiệu "ĐỒNG I", Elo hiển thị trong ngữ cảnh nợ là không cần thiết và có thể gây kỳ thị. Cân nhắc ẩn.
  - Nhãn "Bảo lãnh BQT SmashClub" ngụ ý nền tảng SmashClub bảo lãnh, trong khi thực tế người bảo lãnh là chủ nhiệm CLB.

---

## Tổng hợp nhóm

### 1. Entity & quan hệ

```
Club 1─* Fund 1─1 FundBankAccount (VA, bank_bin, account_no)
Club 1─* ClubMember (role: member|committee(BLL)|treasurer|admin|owner, can_approve)
Club 1─* ExpenseCategory, ClubFeePreset, Beneficiary, ClubFinancePolicy
Fund 1─* PaymentIntent *─0..1 BankTransaction (webhook)
Fund 1─* ExpenseRequest 1─* Attachment ; ExpenseRequest *─0..1 Session ; *─0..1 Beneficiary
ExpenseRequest 1─* ApprovalDecision (approver_id, decision, level, reason_code, note, at)
ExpenseRequest 1─0..1 Payout (provider, provider_ref "#AP-8841", status)
Fund 1─* FundHold (ref: expense_request | session_booking)
Fund 1─* RefundRequest *─1 SessionBooking
User 1─1 MemberWallet (ví SmashPay cá nhân, theo từng club hoặc toàn hệ thống)
ClubMember 1─* Charge (công nợ: slot, cầu, phí tháng) ; 1─1 MemberStanding ; 1─* GracePeriod (guarantor_user_id)
* ─ LedgerAccount, JournalEntry 1─* Posting
* ─ AuditLog (hash chain)
```

**Ledger double-entry (khuyến nghị bắt buộc):**
- `ledger_accounts(id, owner_type[fund|member_wallet|member_receivable|guarantor_reserve|bank_clearing|payout_clearing|expense:<category>|income:<type>], owner_id, currency='VND')`.
- `journal_entries(id, type, ref_type, ref_id, description, created_by, created_at, idempotency_key UNIQUE)`.
- `postings(id, entry_id, account_id, amount_vnd BIGINT)`: dương là Nợ (debit), âm là Có (credit). Ràng buộc tổng amount trong một entry = 0 (deferred constraint hoặc kiểm tra trong service).
- Số dư = `SUM(postings)` theo account, có snapshot/materialized để đọc nhanh. **Khả dụng = số dư fund − tổng FundHold active.**
- Bút toán mẫu:
  - Nạp VietQR 65.000 vào quỹ: Nợ `bank_clearing` 65.000 / Có `fund` 65.000 (nếu là trả nợ: Có `member_receivable`).
  - Phát sinh phí slot (ghi nợ member): Nợ `member_receivable` / Có `income:session`.
  - Duyệt chi 360.000: tạo `FundHold`. Khi payout thành công: Nợ `expense:court` / Có `fund`, release hold.
  - Hoàn ứng (reimburse): Nợ `expense:<cat>` / Có `fund`, payout cho requester.
  - Hoàn tiền slot vào ví: Nợ `fund` (hoặc `income:session` để đảo doanh thu) / Có `member_wallet`.
  - Cấn trừ nợ từ ví: Nợ `member_wallet` / Có `member_receivable`.
  - Bảo lãnh hết hạn: Nợ `guarantor_reserve` / Có `member_receivable` (và tùy chọn tạo khoản phải thu member → guarantor).
- Không bao giờ UPDATE/DELETE posting. Sửa sai bằng bút toán đảo (`reversal_of`).

### 2. State machine

**PaymentIntent (giao dịch nạp):**
```
created ──(QR hiển thị)──> awaiting_payment
awaiting_payment ──webhook khớp ref+amount──> succeeded ──> (ledger posted)
awaiting_payment ──quá 15'──> expired ──webhook muộn khớp ref──> succeeded
awaiting_payment|expired ──webhook khớp ref, lệch tiền──> needs_review
needs_review ──thủ quỹ xác nhận──> succeeded (paid_amount thực tế) | refunded | rejected
awaiting_payment ──user hủy / đổi số tiền──> cancelled
(manual flow) awaiting_payment ──member upload bill──> pending_manual_confirm ──thủ quỹ──> succeeded|rejected
```
`BankTransaction.match_status`: `unmatched → matched | ambiguous → (assign thủ công) matched | ignored`.

**ExpenseRequest (yêu cầu chi):**
```
draft ──submit──> pending_approval
pending_approval ──requester rút──> cancelled
pending_approval ──reject(reason)──> rejected ──sửa & gửi lại──> pending_approval (revision+1)
pending_approval ──approve (level k < required)──> partially_approved ──approve──> approved
pending_approval ──approve (đủ cấp)──> approved [tạo FundHold]
approved ──payout_method=direct|reimburse──> payout_processing
payout_processing ──bank OK──> paid (direct) | reimbursed (reimburse) [ghi ledger, capture hold]
payout_processing ──bank lỗi──> payout_failed ──retry──> payout_processing | ──hủy──> cancelled [release hold]
approved ──(chế độ chi thủ công) thủ quỹ đánh dấu "Đã chi" + UNC──> paid
```
`partially_approved` chỉ dùng khi bật duyệt nhiều cấp.

**RefundRequest:** `requested → (auto nếu policy_eligible && auto_refund) approved → credited_to_wallet | rejected`.

**Charge / công nợ:** `open → overdue (due_at qua) → partially_paid → paid`; `overdue → (grace) → paid | guarantor_paid`; `→ waived` (admin miễn).
**MemberStanding:** `good → restricted/frozen (quá hạn N ngày) → grace (GracePeriod active) → good (trả hết) | frozen (hết ân hạn nhưng bảo lãnh đã trả: tùy policy)`.
**GracePeriod:** `active → settled (member trả đủ) | expired_guarantor_charged (cron ends_at) | cancelled`.

### 3. Chính sách duyệt chi (đề xuất giải quyết mâu thuẫn 1 vs 2 Approver)

`ClubFinancePolicy{club_id, single_approver_limit_vnd (vd 500.000), dual_approval_above_vnd, max_daily_payout_vnd, require_receipt_above_vnd, allow_self_request bool, auto_refund_hours_before (4), overdue_freeze_days, grace_days (7)}`.
- ≤ hạn mức: 1 approver ≠ requester. > hạn mức: 2 approver khác nhau, đều ≠ requester.
- Nút "Tất cả" (rút toàn bộ khả dụng) luôn phải qua 2 cấp.

### 4. Danh sách endpoint (REST `/api/v1`)

| Nhóm | Method & path |
|---|---|
| Quỹ | `GET /funds?mine=true` · `POST /funds` · `GET /funds/{id}` (balance_total, available, held) · `GET /funds/{id}/summary?month=` · `GET /funds/{id}/approvers` · `GET /funds/{id}/treasurers` |
| Giao dịch | `GET /funds/{id}/transactions?type=&cursor=` · `GET /funds/{id}/transactions/{txId}` · `POST /funds/{id}/statements/export` |
| Nhắc quỹ | `POST /funds/{id}/reminders` |
| Nạp | `POST /funds/{id}/payment-intents` · `GET /payment-intents/{id}` · `PATCH /payment-intents/{id}` · `POST /payment-intents/{id}/cancel` · `GET /payment-intents/{id}/events` (SSE/WS) · `POST /payment-intents/{id}/manual-proof` |
| Webhook & đối soát | `POST /webhooks/bank/{provider}` · `GET /funds/{id}/bank-transactions?match_status=unmatched` · `POST /funds/{id}/bank-transactions/{id}/assign` |
| Cấu hình | `GET /clubs/{id}/expense-categories` · `GET/PUT /clubs/{id}/fee-presets` · `GET/PUT /clubs/{id}/finance-policy` |
| Thụ hưởng | `GET/POST /clubs/{id}/beneficiaries` · `POST /beneficiaries/lookup {bank_bin, account_no}` · `GET /me/bank-accounts` |
| Upload | `POST /uploads/presign` · `GET /attachments/{id}/url` |
| Yêu cầu chi | `POST /funds/{id}/expense-requests` · `PATCH /expense-requests/{id}` · `POST /expense-requests/{id}/submit` · `POST /expense-requests/{id}/cancel` · `GET /funds/{id}/expense-requests?status=` · `GET /funds/{id}/expense-requests/counts` · `GET /expense-requests/{id}` · `POST /expense-requests/{id}/approve` · `POST /expense-requests/{id}/reject` · `POST /expense-requests/{id}/mark-paid` (chi thủ công) |
| Hoàn tiền | `GET /funds/{id}/refund-requests?status=` · `POST /refund-requests/{id}/approve` · `POST /refund-requests/{id}/reject` |
| Ví cá nhân | `GET /me/wallets` · `GET /me/wallets/{id}/transactions` |
| Công nợ | `GET /clubs/{id}/debts?overdue=true` · `GET /clubs/{id}/members/{uid}/debts` · `GET /clubs/{id}/members/{uid}/standing` · `POST /clubs/{id}/members/{uid}/grace-periods` · `POST /grace-periods/{id}/cancel` · `POST /charges/{id}/waive` |
| Kiểm toán | `GET /funds/{id}/audit-logs?cursor=` · `GET /audit-logs/{code}` (tra mã #AUD-…) |

### 5. Component dùng chung (Flutter)

- `MoneyText` / `MaskableAmountText` / `AmountInputField` (TextInputFormatter nghìn) / `AmountInWordsText` / `AmountPresetChips`.
- `FundBalanceHeroCard` (biến thể full/compact/strip).
- `LedgerTransactionTile`, `TxStatusChip` (map status → màu/icon tập trung).
- `CategoryChip`, `CategoryGridSelector`, `CategoryStackedBar`.
- `CopyableInfoRow`, `AppToast`, `AppBottomSheet`, `StickyActionBar`, `PrimaryCtaButton`.
- `StatusSegmentedTabs`, `FilterPillBar`, `PolicyCallout`, `WarningInlineNote`, `TrustInfoCard`.
- `AttachmentPreviewTile` + `AttachmentViewer`, `ReceiptAttachmentTile`.
- `BeneficiaryCard`, `BankLogo(bankBin)`.
- `UserAvatar` (+ rank badge), `MemberAvatarStack`, `RoleBadge`.
- `AuditLogTimeline`, `AuditRefFooter`, `PrivilegeRow`, `CountdownProgress`.
- Provider gợi ý: `selectedFundProvider`, `fundBalanceProvider(fundId)`, `fundTransactionsProvider(fundId, filter)` (AsyncNotifier phân trang), `paymentIntentStreamProvider(id)`, `pendingApprovalsCountProvider`, `financePolicyProvider`, `currentClubRoleProvider` (ẩn/hiện UI theo quyền; server vẫn phải kiểm quyền).

### 6. Rủi ro bảo mật / tài chính

1. **Pháp lý giữ tiền hộ (quan trọng nhất)**: Tài khoản "…- SMASHPAY", "Ví SmashPay" có số dư, hoàn tiền vào ví, Auto-Payout. Mô hình này tương đương dịch vụ ví điện tử hoặc trung gian thanh toán, cần giấy phép NHNN (Nghị định 52/2024). Có 3 hướng: (a) hợp tác đối tác có phép (VA + chi hộ của ngân hàng, PayOS…); (b) MVP chỉ **ghi sổ**: tiền nằm ở TK ngân hàng thật của CLB/thủ quỹ, app chỉ đối soát (webhook đọc biến động qua Casso/SePay) và thủ quỹ chuyển tay; (c) bỏ khái niệm "ví cá nhân có số dư", thay bằng "tín dụng nội bộ CLB". Câu disclaimer "không tự ý chiếm giữ vốn" phải khớp mô hình được chọn.
2. **Đối soát VietQR**: mã tham chiếu phải duy nhất và không đoán được. Webhook phải xác thực chữ ký/HMAC, IP allowlist, idempotent theo `provider_txn_id`, chống replay. Không tin trạng thái từ client. Xử lý tiền về muộn, lệch số tiền, sai nội dung, chuyển trùng. Lưu `raw` payload.
3. **Duyệt chi**: chặn tự duyệt ở server. Chặn race (row lock, `Idempotency-Key`, kiểm tra trạng thái trong transaction). Hạn mức duyệt 1/2 cấp, hạn mức chi/ngày. Re-auth (PIN/biometric) khi duyệt hoặc cấp ân hạn. Chống thông đồng (requester và approver là cùng một nhóm người): yêu cầu chứng từ, công khai log.
4. **Thụ hưởng**: xác minh tên chủ TK trước khi chi. Cảnh báo khi đổi số TK của beneficiary quen (rủi ro thay số TK để chiếm tiền). Có cooldown cho beneficiary mới.
5. **Toàn vẹn sổ sách**: dùng ledger append-only + hash chain cho `AuditLog` ("Kiểm toán bất biến"). Đối soát định kỳ số dư ledger với sao kê ngân hàng thật. Tiền là integer VND, không dùng float.
6. **Quyền riêng tư**: ẩn bớt số TK (****). Signed URL ngắn hạn cho hóa đơn. Ghi chú BQT chỉ nội bộ. Thông báo nạp "công khai vào group chat" và việc lộ danh sách người nợ cần cho member opt-out hoặc cấu hình. Zalo ZNS cần template được duyệt và sự đồng ý của người nhận.
7. **Công nợ & bảo lãnh**: tự động trích "Quỹ Dự Phòng Chủ Nhiệm" cần có sự đồng ý rõ ràng (không tick sẵn) và số dư ký quỹ thực. Tự động cấn trừ ví khi nạp phải minh bạch với member (thông báo, thứ tự FIFO). Mở quyền đặt lịch khi đang nợ có thể làm nợ tăng thêm.
8. **Thời gian**: thống nhất múi giờ `Asia/Ho_Chi_Minh` cho deadline (23:59), cutoff hoàn tiền 4 giờ, hạn QR 15 phút. Tính toán ở server.
