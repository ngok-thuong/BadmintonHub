# F08 · Quỹ CLB & tài chính

> **Ưu tiên:** P0 (MVP), trừ UC-08-10, UC-08-11, UC-08-13 (P1) và UC-08-14 (P1, Pro).
> Liên kết: [README](../README.md) · [USE-CASES §F08](../USE-CASES.md#f08--quỹ-clb--tài-chính) · [ERD §8 Quỹ, §12 công thức](../ERD.md#8-quỹ-clb-sổ-kép) · [CANON](../../design/CANON.md) · [IA](../../design/IA.md) · [Phân tích màn 04-wallet](../../design/screens/04-wallet.md)
> Đây là module cần độ chính xác cao nhất. Mọi số liệu ví dụ lấy theo CANON (hôm nay là Thứ Năm 19/11/2026, CLB Smashers Q7).

---

## 1. Mục tiêu & phạm vi

**Mục tiêu.** Thay sổ Excel và tin nhắn Zalo của Thủ quỹ bằng một sổ quỹ minh bạch:
1. Thành viên đóng quỹ tháng và phí buổi bằng VietQR. Hệ thống tự khớp tiền về với từng người.
2. Mọi khoản chi phải có phiếu chi, được duyệt đúng quy chế và có biên lai.
3. Công nợ của từng thành viên được tính đúng, có nhắc nợ, có hạn chế quyền khi nợ nhiều, có ân hạn kèm bảo lãnh.
4. Sổ kép (double-entry). Không sửa hay xoá bút toán, chỉ đảo bút toán (NFR-07).

**Nguyên tắc pháp lý (bắt buộc).** App **chỉ ghi sổ và đối soát, không giữ tiền**.
- Tiền nằm trong **tài khoản ngân hàng thật của CLB** (CANON: VietinBank `•••• 8012`, chủ TK **CLB SMASHERS Q7**).
- App không có ví điện tử, không có "số dư ví cá nhân" có thể rút. App không chi hộ, không chuyển tiền thay ai, và không trừ tiền của bất kỳ ai.
- Mọi khoản chi do Thủ quỹ **tự chuyển khoản** bằng app ngân hàng, sau đó ghi nhận vào sổ kèm biên lai (UC-08-07).
- Lý do: tránh phải xin phép làm trung gian thanh toán hay ví điện tử (Nghị định 52/2024/NĐ-CP về thanh toán không dùng tiền mặt).
- Không dùng các tên "SmashPay", "Ví cá nhân", "Auto-Payout" (CANON, mục *Không dùng*). Phần tiền thành viên trả dư gọi là **"tiền trả trước trong quỹ"** (tài khoản `member_credit`). Đây là khoản CLB đang nợ lại thành viên, không phải ví.

**Trong phạm vi:** tổng quan quỹ, nạp VietQR, webhook đối soát, xác nhận thủ công, phiếu chi và duyệt chi, ghi nhận đã chi, quỹ tháng định kỳ, công nợ và nhắc nợ, ân hạn và bảo lãnh, miễn hoặc giảm khoản phải thu, sổ quỹ, hoàn tiền, đảo bút toán, xuất báo cáo.

**Ngoài phạm vi:** chi hộ hay giải ngân tự động qua API ngân hàng; nhiều quỹ trên một CLB (ERD: `funds.club_id` là UK, nên mỗi CLB có 1 quỹ); đổi tài khoản nhận tiền của CLB qua biểu quyết (xem §11); hoá đơn VAT.

**Phụ thuộc:** F03 (thành viên, `club_finance_policies`), F04 (quyền, hạn mức duyệt, step-up, audit), F05 (chi phí buổi, tất toán UC-05-10, tạm giữ), F11 (thông báo), F12 (tính năng Pro).

---

## 2. Actor & quyền

Quy ước khoá quyền: `fund.<đối tượng>.<hành động>`. Quyền mặc định đi theo vai trò (`club_member_roles.role`). Có thể ghi đè từng quyền qua `member_permission_overrides` (F04).

| Permission key | Mô tả | Thành viên | Ban chuyên môn | Thủ quỹ | Chủ nhiệm | Step-up |
|---|---|:-:|:-:|:-:|:-:|:-:|
| `fund.view` | Xem tổng quan, sổ quỹ công khai | ✓ | ✓ | ✓ | ✓ | |
| `fund.topup` | Tạo lệnh nạp VietQR cho chính mình | ✓ | ✓ | ✓ | ✓ | |
| `members.view_debt` | Xem công nợ của **mọi** thành viên | ✗ (chỉ của mình) | ✗ | ✓ | ✓ | |
| `fund.payment.confirm` | Xác nhận thủ công khoản đã nhận, gán giao dịch ngân hàng | ✗ | ✗ | ✓ | ✓ | ✓ |
| `fund.expense.create` | Tạo phiếu chi | ✗ (bật bằng override) | ✓ | ✓ | ✓ | |
| `fund.expense.approve` | Duyệt / từ chối phiếu chi | ✗ | ✗ | ✓ (trong `scope.approval_limit`) | ✓ | ✓ khi duyệt |
| `fund.expense.pay` | Ghi nhận đã chi kèm biên lai | ✗ | ✗ | ✓ | ✓ | ✓ |
| `fund.charge.remind` | Gửi nhắc nợ thủ công | ✗ | ✗ | ✓ | ✓ | |
| `fund.grace.grant` | Cấp ân hạn 7 ngày và đứng bảo lãnh | ✗ | ✗ | ✗ | ✓ | ✓ |
| `fund.charge.waive` | Miễn hoặc giảm khoản phải thu | ✗ | ✗ | ✗ | ✓ | ✓ |
| `fund.refund` | Ghi nhận hoàn tiền | ✗ | ✗ | ✓ | ✓ | ✓ |
| `fund.entry.reverse` | Đảo bút toán | ✗ | ✗ | ✓ | ✓ | ✓ |
| `fund.report.export` | Xuất báo cáo thu chi (Pro) | ✗ | ✗ | ✓ | ✓ | |
| `fund.policy.update` | Sửa quy chế quỹ (`club_finance_policies`, `clubs.monthly_dues`) | ✗ | ✗ | ✗ | ✓ | ✓ |

**Actor hệ thống**

| Actor | Vai trò trong F08 | Xác thực |
|---|---|---|
| Ngân hàng / dịch vụ đối soát | Gửi webhook "báo Có" và "báo Nợ" của tài khoản CLB | Chữ ký HMAC, timestamp, IP allowlist (BR-08-14) |
| Hệ thống (scheduler) | Hết hạn mã nạp, phát sinh quỹ tháng, tính `standing`, nhắc nợ, xử lý hết ân hạn | Job nội bộ, chạy idempotent |

---

## 3. Use case chi tiết

### UC-08-01 · Xem tổng quan quỹ (P0)
- **Mô tả:** Màn tab Quỹ hiển thị số dư, khả dụng, tạm giữ, biểu đồ thu chi 6 tháng, cơ cấu chi, công nợ, tiến độ đóng quỹ tháng và sổ giao dịch gần nhất.
- **Actor:** Thành viên (`fund.view`). **Tiền điều kiện:** là thành viên `active` của CLB, quỹ đã liên kết tài khoản ngân hàng. **Kích hoạt:** mở CLB → tab Quỹ, hoặc chạm pill số dư ở Trang chủ.
- **Luồng chính:**
  1. App gọi `GET /clubs/{club_id}/fund`.
  2. Server trả số dư = tổng `postings` của tài khoản `bank` (cache `funds.balance_cache`), tạm giữ = Σ `fund_holds.amount` với `status='active'`, và khả dụng = số dư − tạm giữ (ERD §12). Ví dụ CANON: **3.450.000 ₫ = 2.780.000 ₫ khả dụng + 670.000 ₫ tạm giữ** (chi phí buổi tối nay).
  3. Server trả kèm `last_reconciled_at`. App hiển thị "Đối soát với VietinBank lúc 09:12 hôm nay".
  4. App gọi `GET /funds/{id}/summary?months=6` để vẽ biểu đồ. Tháng 11 (đến 19/11): Thu 2.250.000 ₫, Chi 1.640.000 ₫, chênh lệch +610.000 ₫.
  5. Banner phiếu chờ duyệt chỉ hiện với người có `fund.expense.approve`: "2 yêu cầu chi đang chờ duyệt · 3.640.000 ₫" (#EXP-1042 1.240.000 + #EXP-1043 2.400.000).
  6. Khối công nợ: người có `members.view_debt` thấy danh sách (ví dụ "Lê Quốc Anh · Hạn chế quyền · 350.000 ₫"). Thành viên thường chỉ thấy khoản nợ của chính mình và tiến độ chung "Quỹ tháng 11 · 19/24 đã đóng".
- **Luồng thay thế / ngoại lệ:**
  - A1. Quỹ chưa liên kết ngân hàng: hiện empty state, Chủ nhiệm thấy CTA "Liên kết tài khoản CLB". API trả `FUND_BANK_NOT_LINKED`.
  - A2. Kết nối webhook gián đoạn quá 6 giờ (không nhận sự kiện nào trong khi giờ hành chính): hiện nhãn "Đối soát chậm, cập nhật lần cuối 09:12", không ẩn số dư.
  - A3. Có giao dịch ngân hàng chưa khớp: Thủ quỹ thấy dòng "1 khoản tiền về chưa đối soát · 200.000 ₫" dẫn tới hàng chờ (UC-08-04).
  - E1. Mất mạng: hiện số dư từ cache kèm thời điểm, không hiện số dư cũ mà thiếu thời điểm.
  - E2. Không phải thành viên: `403 PERMISSION_DENIED`.
- **Hậu điều kiện:** không thay đổi dữ liệu. Ẩn/hiện số dư chỉ là tuỳ chọn cục bộ.
- **Quy tắc:** BR-08-01, BR-08-02, BR-08-03, BR-08-40. **Màn hình:** `pages/wallet/wallet.html` (`/clubs/:id/fund`). **API:** `GET /clubs/{club_id}/fund`, `GET /funds/{id}/summary`.

### UC-08-02 · Nạp quỹ bằng VietQR (P0)
- **Mô tả:** Thành viên chọn khoản cần trả. App sinh mã QR VietQR có số tiền và nội dung `SMQ7 <mã>`. Thành viên quét QR bằng app ngân hàng bất kỳ để chuyển thẳng vào tài khoản CLB.
- **Actor:** Thành viên (`fund.topup`). **Tiền điều kiện:** là thành viên `active`; quỹ đã liên kết ngân hàng. **Kích hoạt:** nút "Nạp quỹ" ở tab Quỹ, nút "Trả nợ ngay" trong thông báo nhắc nợ, hoặc "Trả qua VietQR" sau khi tất toán buổi.
- **Luồng chính:**
  1. App hiện các khoản gợi ý: các `charges` đang mở của người dùng (ví dụ "150.000 · Quỹ tháng 11") và phí buổi sắp tất toán ("65.000 · Buổi tối nay"). Người dùng cũng có thể nhập số tiền tuỳ chọn.
  2. App gọi `POST /funds/{id}/payment-intents` với `{amount, allocations: {charge_id: amount}}` và header `Idempotency-Key`.
  3. Server kiểm tra 10.000 ₫ ≤ amount ≤ 50.000.000 ₫, rồi sinh mã 6 ký tự từ bảng 32 ký tự `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`. Server ghép `transfer_content = funds.transfer_prefix + " " + mã`, ví dụ `SMQ7 K7P2QX`, đặt `expires_at = now + 15 phút` và `status='pending'`.
  4. Server trả chuỗi VietQR (chuẩn EMVCo/NAPAS: BIN ngân hàng, số TK, số tiền, `addInfo` = nội dung CK), thông tin chuyển khoản thủ công (VietinBank, `1088 2246 8012`, CLB SMASHERS Q7) và `expires_at`.
  5. App hiện QR, đồng hồ đếm ngược 15:00 và các nút Chép (số TK chép dạng không dấu chấm, số tiền chép dạng `150000`).
  6. App lắng nghe `GET /payment-intents/{id}/events` (SSE). Nếu SSE không dùng được thì poll mỗi 3 giây.
  7. Khi UC-08-03 khớp tiền, app nhận `paid`, hiện "Đã nhận 150.000 ₫ · Quỹ tháng 11 · khớp nội dung SMQ7 K7P2QX" rồi quay về tab Quỹ.
- **Luồng thay thế / ngoại lệ:**
  - A1. Đổi số tiền hoặc khoản: app huỷ intent cũ (`POST /payment-intents/{id}/cancel`) rồi tạo intent mới với mã mới. Không tái dùng mã.
  - A2. Mã hết hạn khi chưa có tiền về: QR mờ đi, hiện nút "Tạo mã mới". Tiền về muộn vẫn được xử lý theo UC-08-03 (A3).
  - A3. Nạp trả trước khi chưa có khoản phải thu (ví dụ 65.000 cho buổi tối nay, buổi chưa tất toán): `allocations` rỗng. Tiền vào `member_credit` và được tự cấn trừ khi tất toán (BR-08-12).
  - A4. Thành viên đang bị hạn chế quyền: vẫn được nạp quỹ. Khoản gợi ý mặc định là tổng nợ (350.000 ₫ với Lê Quốc Anh).
  - E1. Số tiền ngoài khoảng: `422 PAYMENT_AMOUNT_INVALID`.
  - E2. Allocation trỏ tới khoản đã trả hoặc của người khác: `422 CHARGE_NOT_OPEN`.
  - E3. Quá 5 intent `pending` cùng lúc trên một người: `429 PAYMENT_INTENT_LIMIT`.
  - E4. Quỹ chưa liên kết ngân hàng: `409 FUND_BANK_NOT_LINKED`.
- **Hậu điều kiện:** có 1 `payment_intents` ở trạng thái `pending`. Chưa có bút toán nào.
- **Quy tắc:** BR-08-08 … BR-08-13. **Màn hình:** `pages/wallet/topup.html` (`/clubs/:id/fund/topup`). **API:** `POST /funds/{id}/payment-intents`, `GET /payment-intents/{id}`, `GET /payment-intents/{id}/events`, `POST /payment-intents/{id}/cancel`.

### UC-08-03 · Đối soát tiền về (webhook báo Có → khớp mã → ghi sổ) (P0)
- **Mô tả:** Dịch vụ đối soát ngân hàng gửi webhook khi tài khoản CLB có biến động. Hệ thống khớp nội dung với `payment_intents`, ghi bút toán `topup`, cập nhật `charges` rồi thông báo.
- **Actor:** Ngân hàng / dịch vụ đối soát, Hệ thống. **Tiền điều kiện:** webhook đã cấu hình secret cho quỹ. **Kích hoạt:** `POST /webhooks/bank/{provider}`.
- **Luồng chính:**
  1. Server xác thực chữ ký HMAC-SHA256 trên raw body, kiểm tra `X-Timestamp` lệch không quá 300 giây và IP thuộc allowlist. Nếu sai thì trả `401 WEBHOOK_SIGNATURE_INVALID`.
  2. Server `INSERT` vào `bank_transactions` (`provider_txn_id`, `amount`, `content`, `booked_at`, `raw`). Nếu trùng `provider_txn_id` (I-07) thì trả `200 {"duplicate": true}` và dừng (idempotent).
  3. Server trả `200` ngay. Phần xử lý khớp chạy trong job (ARQ) với khoá theo `fund_id`.
  4. Server chuẩn hoá nội dung: chuyển chữ hoa, bỏ dấu, bỏ ký tự không phải chữ hoặc số. Sau đó tìm theo regex `SMQ7([A-HJ-NP-Z2-9]{6})`. Cách này bắt được cả các biến thể như `MBVCB.123.SMQ7 K7P2QX.CT tu...` hay `smq7k7p2qx`.
  5. Có đúng 1 intent khớp mã, trạng thái `pending` và số tiền đúng: trong cùng một transaction DB, server
     - ghi `journal_entries(kind='topup', ref_type='payment_intent')` cùng các postings (§6.2, bút toán T1);
     - cộng `charges.paid_amount` theo `allocations` và đổi `status` sang `paid` hoặc `partially_paid`;
     - đặt `payment_intents.status='paid'`, `bank_transaction_id`, và `bank_transactions.match_status='matched'`.
  6. Server tính lại `club_members.standing` (BR-08-31), đẩy SSE `paid` cho app người nạp, gửi push cho người nạp và cập nhật số dư cho người xem tab Quỹ.
- **Luồng thay thế / ngoại lệ:**

  | Mã | Tình huống | Xử lý | `payment_intents.status` | Mã sự kiện / lỗi ghi nhận |
  |---|---|---|---|---|
  | A1 | **Lệch số tiền, về thiếu** (intent 150.000, về 100.000) | Ghi nhận đúng số tiền thực nhận. Phân bổ FIFO vào các allocation, khoản còn thiếu chuyển `partially_paid`. Báo người nạp số còn thiếu (50.000 ₫) | `mismatch` | `PAYMENT_AMOUNT_MISMATCH` |
  | A2 | **Lệch số tiền, về thừa** (intent 150.000, về 200.000) | Trả đủ các allocation. Phần thừa 50.000 ghi vào `member_credit`, rồi tự cấn trừ vào khoản mở cũ nhất (BR-08-12). Nếu không còn khoản mở thì giữ là tiền trả trước | `mismatch` | `PAYMENT_AMOUNT_MISMATCH` |
  | A3 | **Trễ hạn**: tiền về sau `expires_at` nhưng đúng mã | Mã là duy nhất vĩnh viễn (I-06), nên vẫn khớp được. Nếu số tiền đúng thì xử lý như luồng chính và gắn cờ `late`. Allocation trỏ tới khoản đã được trả bằng cách khác thì phần đó vào `member_credit` | `expired → paid` | `PAYMENT_LATE` (chỉ để thông tin) |
  | A4 | **Sai hoặc thiếu nội dung** (không tìm thấy mã, mã không tồn tại, sai prefix) | `match_status='unmatched'`. **Chưa ghi sổ** (BR-08-15). Đưa vào hàng chờ đối soát của Thủ quỹ (UC-08-04), push cho Thủ quỹ | không đổi | `PAYMENT_CONTENT_UNMATCHED` |
  | A5 | **Trùng tiền**: intent đã `paid`, có giao dịch thứ hai cùng mã (người dùng chuyển 2 lần) | Ghi `topup` vào `member_credit` của người đó, gắn cờ cho Thủ quỹ xem có cần hoàn tiền không (UC-08-13). Ví dụ CANON: Hồng Đào nộp quỹ T11 hai lần, đã hoàn 150.000 ngày 16/11 | giữ `paid` | `PAYMENT_DUPLICATE` |
  | A6 | Một nội dung chứa 2 mã khác nhau | Coi như A4 (mơ hồ), Thủ quỹ gán tay | không đổi | `PAYMENT_CONTENT_AMBIGUOUS` |
  | A7 | Giao dịch **báo Nợ** (tiền ra, `amount < 0`) | Lưu `unmatched`, gợi ý khớp với phiếu chi đã duyệt có cùng số tiền trong vòng 3 ngày (UC-08-07 A2). Không tự ghi sổ | — | — |
  | A8 | Intent đã `cancelled` (người dùng đổi số tiền nhưng vẫn chuyển theo QR cũ) | Mã vẫn xác định được người nạp. Ghi `topup` vào `member_credit` rồi tự cấn trừ FIFO | `cancelled` (giữ nguyên) | `PAYMENT_INTENT_CANCELLED_PAID` |
  | E1 | Chữ ký sai, timestamp lệch quá 300 giây | `401`, không lưu, có cảnh báo bảo mật (log + alert) | — | `WEBHOOK_SIGNATURE_INVALID`, `WEBHOOK_TIMESTAMP_SKEW` |
  | E2 | Lỗi DB khi xử lý | Job retry theo backoff (1, 5, 30 phút). Bản ghi `bank_transactions` đã lưu nên không mất sự kiện | — | — |
- **Hậu điều kiện:** mỗi `provider_txn_id` có đúng 1 bản ghi. Mỗi giao dịch đã khớp có đúng 1 bút toán `topup` cân bằng.
- **Quy tắc:** BR-08-08 … BR-08-17. **Màn hình:** không có (kết quả hiện ở `topup.html`, `wallet.html`). **API:** `POST /webhooks/bank/{provider}`.

### UC-08-04 · Xác nhận thủ công một khoản đã nhận (P0)
- **Mô tả:** Thủ quỹ xử lý hàng chờ đối soát: gán một giao dịch ngân hàng chưa khớp cho đúng người và khoản, hoặc ghi nhận khoản thu không đi qua webhook (CLB chưa kết nối dịch vụ đối soát, hoặc thành viên nộp tiền mặt rồi Thủ quỹ nộp vào tài khoản CLB).
- **Actor:** Thủ quỹ, Chủ nhiệm (`fund.payment.confirm`). **Tiền điều kiện:** step-up còn hiệu lực. **Kích hoạt:** dòng "khoản tiền về chưa đối soát" ở tab Quỹ, hoặc thông báo `PAYMENT_CONTENT_UNMATCHED`.
- **Luồng chính (gán giao dịch chưa khớp):**
  1. Thủ quỹ mở hàng chờ: `GET /funds/{id}/bank-transactions?match_status=unmatched`. Mỗi dòng có số tiền, nội dung gốc, thời điểm và gợi ý người nạp (theo tên trong nội dung, hoặc intent `pending`/`expired` cùng số tiền trong 24 giờ).
  2. Thủ quỹ chọn thành viên và các khoản phải thu (hoặc chọn "tiền trả trước"), nhập ghi chú, rồi bấm Xác nhận.
  3. App yêu cầu step-up (FaceID hoặc OTP, UC-04-05) và gọi `POST /bank-transactions/{id}/assign` với `{user_id, allocations, note, step_up_id}`.
  4. Server khoá dòng `bank_transactions` (`FOR UPDATE`), kiểm tra `match_status='unmatched'`, ghi bút toán `topup` giống UC-08-03 bước 5, rồi đặt `match_status='manual'`.
  5. Server ghi `audit_logs(action='payment.manual_confirm')` và báo cho thành viên được gán.
- **Luồng thay thế / ngoại lệ:**
  - A1. **Ghi nhận không qua webhook** (P0 cho CLB chưa kết nối): `POST /funds/{id}/manual-receipts` với `{user_id, amount, booked_at, allocations, proof_media_id}`. Bắt buộc có ảnh biên lai hoặc sao kê. Server tạo một `bank_transactions` với `provider_txn_id = 'manual:<uuid>'`, `match_status='manual'`, rồi ghi sổ.
  - A2. Thành viên tự gửi bằng chứng ("Chuyển sai nội dung? Báo Thủ quỹ"): `POST /payment-intents/{id}/proof`. Thủ quỹ thấy bằng chứng cạnh giao dịch gợi ý.
  - A3. Giao dịch không phải tiền của thành viên (lãi ngân hàng, tài trợ): Thủ quỹ chọn "Thu khác". Cần tài khoản `income_other` (xem Đề xuất ERD P-01). Chỉ khi giao dịch hoàn toàn không ảnh hưởng tài khoản CLB (webhook test, sai tài khoản) mới được đánh `ignored`, và phải kèm lý do.
  - E1. Giao dịch đã được người khác gán trước: `409 BANK_TXN_ALREADY_MATCHED`.
  - E2. Allocation vượt số tiền giao dịch: `422 ALLOCATION_EXCEEDS_AMOUNT`.
  - E3. Step-up thiếu hoặc hết hạn: `401 STEP_UP_REQUIRED` / `STEP_UP_EXPIRED`.
  - E4. Tự xác nhận khoản thu tiền mặt của chính mình (Thủ quỹ là người nộp): `403 SELF_CONFIRM_FORBIDDEN`. Cần người có quyền khác xác nhận.
- **Hậu điều kiện:** giao dịch rời hàng chờ, sổ có bút toán `topup`, audit có bản ghi.
- **Quy tắc:** BR-08-15, BR-08-16, BR-08-18. **Màn hình:** `pages/wallet/wallet.html` (sheet hàng chờ đối soát, chưa có thiết kế riêng). **API:** `GET /funds/{id}/bank-transactions`, `POST /bank-transactions/{id}/assign`, `POST /bank-transactions/{id}/ignore`, `POST /funds/{id}/manual-receipts`.

### UC-08-05 · Tạo phiếu chi (P0)
- **Mô tả:** Người có quyền đề xuất một khoản chi từ quỹ, chuyển thẳng cho bên bán (`payout_mode='direct_payee'`) hoặc hoàn ứng cho người đã trả trước (`reimburse`).
- **Actor:** Ban chuyên môn, Thủ quỹ, Chủ nhiệm, hoặc Thành viên được cấp quyền (`fund.expense.create`). **Tiền điều kiện:** `standing='good'`. **Kích hoạt:** nút "Yêu cầu chi" ở tab Quỹ.
- **Luồng chính:**
  1. App hiện khả dụng hiện tại (2.780.000 ₫) và tạm giữ (670.000 ₫).
  2. Người dùng nhập số tiền (app đọc thành chữ, ví dụ "Một triệu hai trăm bốn mươi nghìn đồng"), chọn hạng mục `court | shuttle | water | other`, nhập tiêu đề (≤ 80 ký tự) và lý do (≤ 200 ký tự, công khai trong CLB). Có thể gắn buổi giao lưu (không bắt buộc).
  3. Người dùng chọn người nhận. Nếu chuyển cho bên bán thì nhập tên, ngân hàng, số TK; app chỉ hiện số TK đã che (`Vietcombank •••• 3391`). Nếu hoàn ứng thì dùng TK của chính người tạo.
  4. Người dùng đính kèm hoá đơn hoặc báo giá (ảnh hoặc PDF, ≤ 10 MB), upload bằng presigned URL.
  5. App hiện luồng duyệt dự kiến theo BR-08-20 … BR-08-23. Ví dụ #EXP-1042 1.240.000 ₫ do Tuấn Kiệt tạo → "1 người duyệt · Lan Ngọc (Thủ quỹ)". #EXP-1043 2.400.000 ₫ → "2 người duyệt · Lan Ngọc + Minh Hoàng".
  6. Người dùng bấm "Gửi · 1.240.000 ₫". App gọi `POST /funds/{id}/expense-requests` với `{..., submit: true}` và `Idempotency-Key`.
  7. Server cấp `code` tăng dần theo quỹ (`EXP-1044`), chốt `required_approvals` tại thời điểm gửi, đặt `status='pending'`, rồi báo cho những người duyệt hợp lệ.
- **Luồng thay thế / ngoại lệ:**
  - A1. "Lưu nháp": `status='draft'`, chỉ người tạo thấy, sửa được bằng `PATCH`.
  - A2. Số tiền vượt khả dụng: app cảnh báo "Vượt số dư khả dụng. Thủ quỹ chỉ chi được khi quỹ đủ tiền", nhưng **vẫn cho gửi**. Việc kiểm tra chặn nằm ở bước chi (BR-08-26).
  - A3. Người tạo là Chủ nhiệm và số tiền ≥ 2.000.000 ₫: cần 2 người duyệt khác Chủ nhiệm (BR-08-23). Nếu CLB không có đủ 2 người như vậy thì trả `422 EXPENSE_APPROVERS_UNAVAILABLE`.
  - A4. Người tạo huỷ phiếu khi còn `pending`: `POST /expense-requests/{id}/cancel`, chuyển `cancelled`.
  - E1. Số tiền ≤ 0 hoặc > 100.000.000 ₫: `422 EXPENSE_AMOUNT_INVALID`.
  - E2. Thiếu hạng mục hoặc tiêu đề: `422 VALIDATION_ERROR`.
  - E3. Người tạo đang bị hạn chế quyền: `403 MEMBER_RESTRICTED_DEBT`.
  - E4. Gửi trùng (double tap, cùng `Idempotency-Key`): trả lại kết quả cũ. Cùng key nhưng khác nội dung: `409 IDEMPOTENCY_CONFLICT`.
- **Hậu điều kiện:** `expense_requests.status='pending'`, `required_approvals ∈ {1,2}`. Chưa có tạm giữ, chưa có bút toán.
- **Quy tắc:** BR-08-20 … BR-08-27. **Màn hình:** `pages/wallet/expense-create.html` (`/clubs/:id/fund/expenses/new`). **API:** `POST /funds/{id}/expense-requests`, `PATCH /expense-requests/{id}`, `POST /expense-requests/{id}/submit`, `POST /expense-requests/{id}/cancel`.

### UC-08-06 · Duyệt / từ chối phiếu chi (P0)
- **Mô tả:** Người duyệt xem phiếu, kiểm tra chứng từ, rồi duyệt (cần step-up) hoặc từ chối (bắt buộc có lý do).
- **Actor:** Thủ quỹ, Chủ nhiệm (`fund.expense.approve`). **Tiền điều kiện:** phiếu `pending`; người duyệt khác người tạo. **Kích hoạt:** banner "Duyệt chi", thông báo, hoặc màn Trung tâm phê duyệt.
- **Luồng chính (duyệt):**
  1. Trung tâm phê duyệt liệt kê các phiếu `pending` mà người dùng được duyệt, kèm tiến độ bước (ví dụ #EXP-1043: "Minh Hoàng · Bước 1/2 · đã duyệt 08:40", "Lan Ngọc · Bước 2/2 · chờ duyệt").
  2. Mỗi phiếu có dòng tác động: "Khả dụng sau khi chi: 1.540.000 ₫" (2.780.000 − 1.240.000). Nếu không đủ thì hiện "Không đủ khả dụng".
  3. Người duyệt bấm Duyệt (hoặc vuốt phải). App mở step-up với `purpose='expense.approve:<id>'`.
  4. App gọi `POST /expense-requests/{id}/approve` với `{step_up_id}` và `Idempotency-Key`.
  5. Server khoá phiếu (`SELECT … FOR UPDATE`) và kiểm tra BR-08-21 … BR-08-23. Sau đó ghi `expense_approvals(step, decision='approve', step_up_id)`.
  6. Nếu đã đủ `required_approvals` thì server đổi phiếu sang `status='approved'` và tạo tạm giữ cho phiếu (BR-08-26). Trường hợp chưa đủ, phiếu giữ `pending` và báo cho người duyệt còn lại.
  7. Server ghi `audit_logs(action='expense.approve')` và báo cho người tạo.
- **Luồng thay thế / ngoại lệ:**
  - A1. **Từ chối:** chọn lý do nhanh (Thiếu hoá đơn / chứng từ; Số tiền không khớp hoá đơn; Chưa được Ban chủ nhiệm đồng ý; Khác), có thể ghi chú. App gọi `POST /expense-requests/{id}/reject`. Chỉ cần **1 người từ chối** là phiếu chuyển `rejected`, kể cả khi đã có 1 người duyệt. Từ chối không cần step-up.
  - A2. Người tạo muốn sửa sau khi bị từ chối: dùng "Sao chép thành yêu cầu mới". Hệ thống cấp mã mới và các lượt duyệt tính lại từ đầu.
  - A3. Hai người duyệt cùng bấm một lúc khi phiếu chỉ cần 1 người: người đến sau nhận `409 EXPENSE_ALREADY_DECIDED` kèm tên người đã duyệt.
  - E1. Người duyệt là người tạo: `403 EXPENSE_SELF_APPROVAL_FORBIDDEN` (I-08). Trên giao diện, nút duyệt bị ẩn và hiện nhãn "Chờ người khác duyệt".
  - E2. Thủ quỹ duyệt một mình khoản vượt `scope.approval_limit`: `403 EXPENSE_APPROVER_LIMIT_EXCEEDED`.
  - E3. Khoản ≥ 2.000.000 ₫ đã có 1 lượt duyệt của người không phải Chủ nhiệm, và người duyệt thứ hai cũng không phải Chủ nhiệm: `403 EXPENSE_CHAIRMAN_REQUIRED`.
  - E4. Cùng một người duyệt 2 bước: `409 EXPENSE_DUPLICATE_APPROVER`.
  - E5. Thiếu hoặc hết hạn step-up: `401 STEP_UP_REQUIRED`.
  - E6. Phiếu không còn `pending`: `409 EXPENSE_NOT_PENDING`.
- **Hậu điều kiện:** phiếu ở `approved` (kèm tạm giữ) hoặc `rejected`, hoặc vẫn `pending` nếu mới đủ 1/2 lượt duyệt.
- **Quy tắc:** BR-08-20 … BR-08-26, BR-08-41. **Màn hình:** `pages/wallet/approvals.html` (`/clubs/:id/fund/approvals`). **API:** `GET /funds/{id}/expense-requests?status=`, `POST /expense-requests/{id}/approve`, `POST /expense-requests/{id}/reject`.

### UC-08-07 · Ghi nhận đã chi kèm biên lai (P0)
- **Mô tả:** Sau khi phiếu được duyệt, Thủ quỹ **tự chuyển khoản** từ tài khoản CLB bằng app ngân hàng, rồi ghi nhận vào sổ kèm ảnh biên lai (UNC).
- **Actor:** Thủ quỹ, Chủ nhiệm (`fund.expense.pay`). **Tiền điều kiện:** phiếu `approved`. **Kích hoạt:** nút "Ghi nhận đã chi" trên phiếu đã duyệt.
- **Luồng chính:**
  1. Thủ quỹ chuyển khoản ngoài app (app hiện số TK người nhận, số tiền, nội dung gợi ý `SMQ7 EXP-1042`).
  2. Thủ quỹ chụp hoặc chọn ảnh biên lai, nhập thời điểm chuyển, rồi bấm "Đã chi".
  3. App yêu cầu step-up, rồi gọi `POST /expense-requests/{id}/mark-paid` với `{receipt_media_id, paid_at, step_up_id}`.
  4. Server khoá quỹ và kiểm tra **số tiền phiếu ≤ khả dụng + tạm giữ của chính phiếu đó**. Server ghi bút toán `expense_payout` (§6.2, bút toán T7), đặt tạm giữ của phiếu `consumed`, rồi cập nhật `status='paid'`, `paid_at`, `paid_entry_id`.
  5. Server ghi audit và báo cho người tạo cùng những người đã duyệt.
- **Luồng thay thế / ngoại lệ:**
  - A1. Phiếu gắn buổi giao lưu có tạm giữ đang hoạt động: dùng luôn tạm giữ của buổi (không tạo thêm), rồi đặt `consumed`.
  - A2. Có giao dịch báo Nợ đã về qua webhook với cùng số tiền trong vòng 3 ngày: app gợi ý "Khớp với giao dịch −1.240.000 lúc 15:02". Thủ quỹ xác nhận, `bank_transactions.match_status='matched'`.
  - A3. Số tiền thực chi khác số tiền đã duyệt: **không cho ghi** (`422 EXPENSE_PAID_AMOUNT_MISMATCH`). Phần chênh phải tạo phiếu mới, hoặc huỷ phiếu và tạo lại.
  - A4. Phiếu đã duyệt nhưng 7 ngày chưa chi: nhắc Thủ quỹ. Sau 30 ngày, hệ thống tự huỷ (`cancelled`) và giải phóng tạm giữ.
  - E1. Quỹ không đủ: `409 FUND_INSUFFICIENT_AVAILABLE`. Ví dụ: sau khi chi #EXP-1042, khả dụng còn 1.540.000 ₫ nên không chi được #EXP-1043 2.400.000 ₫.
  - E2. Thiếu biên lai: `422 EXPENSE_RECEIPT_REQUIRED`.
  - E3. Phiếu đã `paid`: `409 EXPENSE_NOT_APPROVED`.
- **Hậu điều kiện:** số dư giảm đúng bằng số tiền phiếu. Phiếu ở `paid`. Sổ có dòng "−1.240.000 ₫ · #EXP-1042 · Lan Ngọc duyệt · có biên lai".
- **Quy tắc:** BR-08-26, BR-08-27, BR-08-28. **Màn hình:** `pages/wallet/approvals.html` (tab Đã duyệt). **API:** `POST /expense-requests/{id}/mark-paid`.

### UC-08-08 · Phát sinh quỹ tháng định kỳ (P0)
- **Mô tả:** Hệ thống tự tạo khoản phải thu quỹ tháng cho mọi thành viên `active`.
- **Actor:** Hệ thống. **Tiền điều kiện:** `clubs.monthly_dues > 0` (CANON: 150.000 ₫). **Kích hoạt:** job `dues_monthly` chạy lúc 00:05 (giờ VN) ngày `club_finance_policies.dues_day_of_month` (mặc định ngày 1).
- **Luồng chính:**
  1. Job lấy danh sách `club_members` có `status='active'` tại thời điểm chạy.
  2. Với mỗi người, job tạo `charges(kind='monthly_dues', period='2026-12', amount=150000, due_date=2026-12-25)`, kèm bút toán `dues_charge` (§6.2, bút toán T4). Mỗi khoản phải thu có 1 bút toán riêng, `ref_id` trỏ về khoản đó.
  3. Job tự cấn trừ tiền trả trước (`member_credit`) theo BR-08-12.
  4. Job tính lại `standing` cho từng người, rồi gửi push "Quỹ tháng 12 · 150.000 ₫ · hạn 25/12" kèm nút "Trả qua VietQR".
- **Luồng thay thế / ngoại lệ:**
  - A1. Job chạy lại (retry, hoặc chạy tay): không tạo trùng nhờ ràng buộc duy nhất `(fund_id, user_id, kind, period)` (Đề xuất ERD P-06).
  - A2. Thành viên vào CLB sau ngày phát sinh: khoản tháng hiện tại **không** tự tạo. Thủ quỹ có thể tạo tay (`POST /funds/{id}/charges`, `kind='monthly_dues'`). Có tính theo tỉ lệ ngày hay không là câu hỏi mở Q-05.
  - A3. Chủ nhiệm đổi mức quỹ giữa tháng: chỉ áp dụng từ kỳ sau. Các khoản đã phát sinh không đổi.
  - E1. Job lỗi giữa chừng: mỗi thành viên xử lý trong transaction riêng, nên lần chạy lại chỉ bù những người còn thiếu.
- **Hậu điều kiện:** 24 khoản `open` với tổng 3.600.000 ₫ (24 × 150.000) cho Smashers Q7. Số dư ngân hàng **không đổi** (đây là ghi nhận phải thu, chưa có tiền).
- **Quy tắc:** BR-08-12, BR-08-30, BR-08-31. **Màn hình:** không có (kết quả hiện ở `wallet.html`, thông báo). **API:** job nội bộ; `POST /funds/{id}/charges` (tạo tay).

### UC-08-09 · Theo dõi công nợ thành viên và nhắc nợ (P0)
- **Mô tả:** Thủ quỹ xem ai đang nợ bao nhiêu và gửi nhắc nợ. Hệ thống tự nhắc theo lịch và tự áp dụng hạn chế quyền.
- **Actor:** Thủ quỹ (`members.view_debt`, `fund.charge.remind`), Hệ thống. **Kích hoạt:** khối "Công nợ thành viên" ở tab Quỹ, badge nợ ở `club/members`, hoặc job nhắc nợ.
- **Luồng chính:**
  1. `GET /funds/{id}/debts` trả mỗi người: tổng nợ (ERD §12: Σ `amount − paid_amount` của các khoản `open`/`partially_paid`), khoản quá hạn lâu nhất, `standing`, và ân hạn nếu có. Ví dụ: **Lê Quốc Anh 350.000 ₫** = Quỹ T10 150.000 + Quỹ T11 150.000 + buổi 12/11 50.000 → `restricted` (vì 350.000 > 300.000).
  2. Thủ quỹ bấm "Nhắc đóng quỹ" cho một người hoặc nhiều người: `POST /funds/{id}/reminders` với `{user_ids}`. Server gửi push và thông báo trong app có nút "Trả qua VietQR" (deep link `topup` đã điền sẵn tổng nợ).
  3. Hệ thống tự nhắc: 3 ngày trước hạn (22/11), đúng ngày hạn (25/11), sau đó mỗi 7 ngày khi còn quá hạn.
  4. Mỗi khi khoản phải thu, thanh toán hoặc ân hạn thay đổi, và hằng đêm lúc 00:10, hệ thống tính lại `standing` (BR-08-31). Khi chuyển sang `restricted`, hệ thống báo cho thành viên kèm lý do và số tiền cần trả.
- **Luồng thay thế / ngoại lệ:**
  - A1. Thành viên thường xem nợ của mình: `GET /funds/{id}/debts/me`.
  - E1. Nhắc cùng một người quá 1 lần trong 24 giờ: `429 REMINDER_RATE_LIMITED` (người đó bị bỏ qua, những người còn lại vẫn được gửi).
  - E2. Không có `members.view_debt` mà gọi danh sách chung: `403 PERMISSION_DENIED`.
- **Hậu điều kiện:** `club_members.standing` luôn khớp với công thức. Mọi lần nhắc đều có bản ghi `notifications`.
- **Quy tắc:** BR-08-30 … BR-08-34. **Màn hình:** `pages/wallet/wallet.html`, `pages/club/members.html`, `pages/admin/member-access.html?tab=finance`. **API:** `GET /funds/{id}/debts`, `GET /funds/{id}/debts/me`, `POST /funds/{id}/reminders`.

### UC-08-10 · Gia hạn nợ 7 ngày kèm bảo lãnh (P1)
- **Mô tả:** Chủ nhiệm cho một thành viên đang bị hạn chế quyền thêm 7 ngày ân hạn, và tự đứng ra bảo lãnh khoản nợ.
- **Actor:** Chủ nhiệm (`fund.grace.grant`). **Tiền điều kiện:** thành viên có `standing='restricted'`, không có ân hạn `active`. Chủ nhiệm không phải là người nợ. **Kích hoạt:** nút "Gia hạn" ở khối công nợ, hoặc ở `member-access?tab=finance`.
- **Luồng chính:**
  1. Sheet hiện người nợ, tổng nợ 350.000 ₫ và từng khoản. Thời gian: bắt đầu "Hôm nay · 19/11", hạn chót **23:59 · 26/11/2026** (ngày bắt đầu + 7 ngày, lúc 23:59 giờ VN).
  2. Sheet hiện quyền trong ân hạn: Đăng ký buổi **mở**, tối đa 2 buổi/tuần (phí buổi mới không nằm trong bảo lãnh). Bảng tin **mở**. Đăng ký giải nội bộ **khoá** cho đến khi trả đủ.
  3. Chủ nhiệm nhập lý do (chỉ Ban chủ nhiệm và Thủ quỹ thấy), rồi **tự tick** ô cam kết: "Tôi, Minh Hoàng (Chủ nhiệm), bảo lãnh khoản nợ 350.000 ₫ … App không tự trừ tiền của ai." Ô này không được tick sẵn.
  4. App yêu cầu step-up, rồi gọi `POST /clubs/{club_id}/members/{member_id}/grace-periods` với `{commit: true, note, step_up_id}`.
  5. Server tạo `grace_periods(status='active', guarantor_id=<Chủ nhiệm>, starts_at, ends_at)` và chốt số tiền được bảo lãnh (`covered_amount = 350.000`, Đề xuất ERD P-04). Server tính lại `standing` thành `good` (kèm giới hạn ân hạn), ghi audit, rồi báo cho người nợ.
  6. **Hết ân hạn** (job chạy mỗi 5 phút, xét các bản ghi có `ends_at < now`):
     - Nếu người nợ đã trả đủ phần được bảo lãnh thì `status='settled'` (thực tế đã chuyển ngay lúc khoản cuối được trả).
     - Nếu chưa trả đủ thì **chuyển phần còn lại sang người bảo lãnh**: ghi bút toán `adjust` (§6.2, bút toán T11), tạo khoản phải thu mới `kind='other'` cho Chủ nhiệm với hạn 3 ngày, đóng các khoản của người nợ, rồi đặt `status='expired_guarantor_charged'`. Việc này đúng với giá trị enum trong ERD và với cam kết trên màn: "tôi sẽ tự chuyển 350.000 ₫ vào tài khoản CLB … ghi là Quốc Anh nợ tôi".
     - Ghi audit và báo cho cả hai bên.
- **Luồng thay thế / ngoại lệ:**
  - A1. Trả một phần trong ân hạn: tiền được phân bổ FIFO vào các khoản được bảo lãnh trước. Khi hết ân hạn, chỉ phần còn lại được chuyển.
  - A2. Chủ nhiệm huỷ ân hạn trước hạn: `POST /grace-periods/{id}/cancel`, `status='cancelled'`, tính lại `standing`.
  - A3. Trường hợp chỉ khoá lại quyền thay vì chuyển nợ: xem câu hỏi mở Q-01.
  - E1. Đã có ân hạn đang chạy: `409 GRACE_ALREADY_ACTIVE`.
  - E2. Thành viên không bị hạn chế: `422 GRACE_NOT_ELIGIBLE`.
  - E3. Không tick cam kết: `422 GRACE_COMMIT_REQUIRED`.
  - E4. Người gọi không phải Chủ nhiệm, hoặc Chủ nhiệm tự bảo lãnh cho mình: `403 GUARANTOR_MUST_BE_CHAIRMAN`.
  - E5. Nợ đã được trả hết trong lúc mở sheet: `409 DEBT_ALREADY_SETTLED`.
- **Hậu điều kiện:** có ân hạn `active`, thành viên đăng ký buổi lại được trong giới hạn.
- **Quy tắc:** BR-08-35 … BR-08-39. **Màn hình:** `pages/wallet/debt-grace.html` (`/clubs/:id/members/:mid/grace`). **API:** `POST /clubs/{club_id}/members/{member_id}/grace-periods`, `POST /grace-periods/{id}/cancel`.

### UC-08-11 · Miễn / giảm khoản phải thu (P1)
- **Mô tả:** Chủ nhiệm miễn toàn bộ hoặc giảm một phần một khoản phải thu (ví dụ thành viên chấn thương nghỉ cả tháng).
- **Actor:** Chủ nhiệm (`fund.charge.waive`). **Tiền điều kiện:** khoản ở `open` hoặc `partially_paid`. **Kích hoạt:** `member-access?tab=finance` → chọn khoản → "Miễn / giảm".
- **Luồng chính:**
  1. Chủ nhiệm chọn khoản (ví dụ Quỹ T10 của Lê Quốc Anh, 150.000 ₫), chọn miễn toàn bộ hoặc nhập số tiền giảm, rồi nhập lý do (bắt buộc, ≥ 10 ký tự).
  2. App yêu cầu step-up, rồi gọi `POST /charges/{id}/waive` với `{amount, reason, step_up_id}`.
  3. Server ghi bút toán `waiver` (§6.2, bút toán T9). Miễn toàn bộ thì `status='waived'`; giảm một phần thì cộng `waived_amount` (Đề xuất ERD P-07). Server tính lại `standing` (350.000 → 200.000 nên không còn `restricted`), rồi ghi audit.
- **Luồng thay thế / ngoại lệ:**
  - E1. Số tiền miễn vượt phần còn nợ: `422 WAIVER_EXCEEDS_OUTSTANDING`. Phần đã trả không miễn được (muốn trả lại thì dùng UC-08-13).
  - E2. Chủ nhiệm miễn khoản của chính mình: `403 WAIVER_SELF_FORBIDDEN`.
  - E3. Khoản đã `paid` hoặc `waived`: `409 CHARGE_NOT_OPEN`.
- **Hậu điều kiện:** phải thu và doanh thu của kỳ đó giảm tương ứng. Số dư ngân hàng không đổi.
- **Quy tắc:** BR-08-05, BR-08-41. **Màn hình:** `pages/admin/member-access.html?tab=finance`. **API:** `POST /charges/{id}/waive`.

### UC-08-12 · Xem sổ quỹ và chi tiết giao dịch (P0)
- **Mô tả:** Mọi thành viên xem được sổ giao dịch của quỹ: thu, chi, hoàn tiền, tạm giữ. Đây là yêu cầu "minh bạch".
- **Actor:** Thành viên (`fund.view`). **Kích hoạt:** mục "Sổ giao dịch" ở tab Quỹ.
- **Luồng chính:**
  1. `GET /funds/{id}/ledger?type=all|in|out|refund&cursor=&limit=20` trả các bút toán có chạm tài khoản `bank`, nhóm theo ngày. Các dòng tạm giữ đang hoạt động lấy từ `fund_holds`, hiển thị riêng với nhãn "Tạm giữ".
  2. Mỗi dòng có tiêu đề, người liên quan, mã tham chiếu (`SMQ7 R4M8TD`, `#EXP-1041`), số tiền có dấu theo góc nhìn quỹ (thu `+`, chi `−`) và trạng thái ("Đã khớp", "Có biên lai", "Hoàn tiền", "Đã đảo").
  3. Chạm một dòng mở sheet chi tiết (`GET /journal-entries/{id}`): thời điểm, nguồn ghi sổ ("Hệ thống đối soát" hoặc tên Thủ quỹ), tài khoản CLB, biên lai (URL ký ngắn hạn 5 phút) và bút toán đảo nếu có. Có nút "Báo sai lệch".
- **Luồng thay thế / ngoại lệ:**
  - A1. "Báo sai lệch": tạo `reports(target_type='fund_entry')` (Đề xuất ERD P-10), gửi cho Thủ quỹ và Chủ nhiệm.
  - A2. Bút toán đã bị đảo: cả bút toán gốc và bút toán đảo đều hiện, gạch nối với nhau. Số dư chỉ tính tổng.
  - E1. Cursor không hợp lệ: `400 INVALID_CURSOR`.
- **Hậu điều kiện:** không đổi dữ liệu.
- **Quy tắc:** BR-08-01, BR-08-40. **Màn hình:** `pages/wallet/wallet.html` (sổ giao dịch, sheet `tx-sheet`). **API:** `GET /funds/{id}/ledger`, `GET /journal-entries/{id}`.

### UC-08-13 · Hoàn tiền (huỷ buổi, chuyển nhầm) (P1)
- **Mô tả:** Thủ quỹ trả lại tiền cho thành viên (chuyển trùng, chuyển thừa, phí buổi tính sai, buổi bị huỷ sau khi tất toán) hoặc cho người ngoài chuyển nhầm.
- **Actor:** Thủ quỹ (`fund.refund`). **Tiền điều kiện:** có số dư `member_credit` dương, hoặc có khoản thu cần trả lại. **Kích hoạt:** cờ `PAYMENT_DUPLICATE`, hoặc nút "Hoàn tiền" trên chi tiết giao dịch hay chi tiết thành viên.
- **Luồng chính (chuyển trùng):**
  1. Hệ thống gắn cờ: Hồng Đào nộp quỹ T11 hai lần. Lần thứ hai 150.000 ₫ đã vào `member_credit`.
  2. Thủ quỹ tự chuyển trả 150.000 ₫ từ tài khoản CLB, rồi ghi nhận: `POST /funds/{id}/refunds` với `{user_id, amount, reason, receipt_media_id, step_up_id}`.
  3. Server kiểm tra amount ≤ số dư `member_credit` của người đó, rồi ghi bút toán `refund` (§6.2, bút toán T8b) và ghi audit.
- **Luồng thay thế / ngoại lệ:**
  - A1. **Phí buổi tính sai hoặc buổi bị huỷ sau tất toán:** trước tiên ghi bút toán `refund` chuyển phí từ `income_session` sang `member_credit` (T8a). Thành viên chọn giữ làm tiền trả trước (mặc định, tự cấn trừ kỳ sau) hoặc nhận lại bằng chuyển khoản (thực hiện tiếp T8b).
  - A2. **Người ngoài chuyển nhầm** (giao dịch đang trong hàng chờ `unmatched`): vì chưa ghi sổ (BR-08-15), Thủ quỹ chuyển trả rồi đánh `ignored` kèm biên lai hoàn. Không phát sinh bút toán.
  - A3. Huỷ đăng ký trước 4 giờ (`cancel_free_hours`): **không phát sinh phí**, nên không cần hoàn (F05). Chỉ khi thành viên đã trả trước thì tiền nằm sẵn ở `member_credit`.
  - E1. Số tiền vượt số dư trả trước: `422 REFUND_EXCEEDS_CREDIT`.
  - E2. Thiếu biên lai chuyển trả: `422 REFUND_RECEIPT_REQUIRED`.
- **Hậu điều kiện:** sổ có dòng "−150.000 ₫ · Hoàn tiền chuyển trùng · Hồng Đào".
- **Quy tắc:** BR-08-12, BR-08-28, BR-08-41. **Màn hình:** `pages/wallet/wallet.html`. **API:** `POST /funds/{id}/refunds`.

### UC-08-14 · Xuất báo cáo thu chi (P1, Pro)
- **Mô tả:** Xuất sao kê sổ quỹ và báo cáo thu chi theo hạng mục ra Excel hoặc PDF.
- **Actor:** Thủ quỹ, Chủ nhiệm (`fund.report.export`). **Tiền điều kiện:** CLB có entitlement Pro (F12). **Kích hoạt:** nút "Xuất sao kê".
- **Luồng chính:**
  1. Người dùng chọn khoảng thời gian (tối đa 12 tháng) và định dạng `xlsx | pdf`.
  2. App gọi `POST /funds/{id}/exports`. Server tạo job, trả `202 {job_id}`.
  3. Job tạo file gồm: số dư đầu kỳ, các dòng sổ, tổng thu và chi theo hạng mục, công nợ cuối kỳ, danh sách phiếu chi kèm người duyệt. Số TK được che, không có số điện thoại.
  4. Khi xong, hệ thống gửi push kèm link tải (URL ký, hết hạn sau 24 giờ), rồi ghi audit `fund.export`.
- **Luồng thay thế / ngoại lệ:**
  - E1. CLB đang dùng gói Miễn phí: `402 PLAN_PRO_REQUIRED`, app mở paywall.
  - E2. Khoảng thời gian quá 12 tháng: `422 EXPORT_RANGE_TOO_LARGE`.
  - E3. Đang có job xuất chạy cho cùng quỹ: `409 EXPORT_IN_PROGRESS`.
- **Hậu điều kiện:** file tồn tại trong storage tối đa 7 ngày.
- **Quy tắc:** BR-08-42. **Màn hình:** `pages/wallet/wallet.html`. **API:** `POST /funds/{id}/exports`, `GET /exports/{job_id}`.

---

## 4. Quy tắc nghiệp vụ

| ID | Quy tắc | Lý do |
|---|---|---|
| BR-08-01 | Số dư quỹ = Σ `postings.amount` của tài khoản `type='bank'`. Tạm giữ = Σ `fund_holds.amount` với `status='active'`. Khả dụng = số dư − tạm giữ. Các giá trị cache (`balance_cache`, `held_cache`) cập nhật trong cùng transaction với bút toán | ERD §12. CANON 3.450.000 = 2.780.000 + 670.000 |
| BR-08-02 | Tạm giữ là **cam kết ngoài sổ**: không ghi bút toán vào tài khoản ngân hàng. Tiền vẫn ở ngân hàng nên vẫn nằm trong "Tổng quỹ" | Nếu ghi `bank → holds` thì số dư giảm, sai với cách CANON trình bày |
| BR-08-03 | Số liệu "Thu/Chi" trên biểu đồ tính theo **dòng tiền**: Thu = Σ postings dương trên `bank`, Chi = Σ postings âm trên `bank`. Cặp bút toán gốc và bút toán đảo được triệt tiêu trong cùng tháng | Khớp với sao kê ngân hàng mà Thủ quỹ đối chiếu |
| BR-08-04 | Mọi bút toán có ít nhất 2 postings và tổng bằng 0 (I-05). Dương = Nợ, âm = Có | NFR-07 |
| BR-08-05 | `journal_entries` và `postings` chỉ ghi thêm. Sửa sai bằng bút toán `reversal` có `reverses_id`, với postings đối dấu. Mỗi bút toán bị đảo tối đa 1 lần (`ENTRY_ALREADY_REVERSED`). Không đảo một bút toán đảo (`ENTRY_NOT_REVERSIBLE`), muốn sửa thì ghi bút toán mới | Dấu vết kiểm toán |
| BR-08-06 | Đảo bút toán cần `fund.entry.reverse` và step-up, lý do ≥ 10 ký tự. Khi đảo bút toán `topup`, hệ thống trừ lại `charges.paid_amount` tương ứng và trả `payment_intent` về trạng thái cũ | Giữ khớp giữa sổ và khoản phải thu |
| BR-08-07 | Tiền là `bigint` VND. Không có số lẻ, không dùng float | ERD §0 |
| BR-08-08 | Nội dung chuyển khoản = `transfer_prefix` + dấu cách + mã 6 ký tự, ví dụ `SMQ7 K7P2QX`. Mã lấy từ bảng 32 ký tự, sinh ngẫu nhiên bằng CSPRNG, **duy nhất vĩnh viễn** (I-06), không tái dùng | Khớp được cả khi tiền về muộn. Không đoán được |
| BR-08-09 | Mã nạp hết hạn sau **15 phút** (`expires_at`). Job chuyển `pending → expired` mỗi phút | CANON |
| BR-08-10 | Số tiền nạp từ 10.000 ₫ đến 50.000.000 ₫. Mỗi người tối đa 5 intent `pending` cùng lúc | Chống lạm dụng. Prototype ghi "Tối thiểu 10.000 ₫" |
| BR-08-11 | Khi tiền về, **luôn ghi nhận đúng số tiền thực nhận** cho người xác định được qua mã, kể cả khi lệch, trễ hay trùng. Không bao giờ từ chối hay bỏ qua tiền đã vào tài khoản CLB mà đã xác định được người nạp | Tiền đã ở ngân hàng thật. Sổ phải phản ánh đúng |
| BR-08-12 | Thứ tự phân bổ tiền về: (1) theo `allocations` của intent, (2) phần dư vào `member_credit`, (3) tự cấn trừ `member_credit` vào các khoản `open` theo `due_date` tăng dần (FIFO). Bước cấn trừ cũng chạy khi phát sinh khoản mới (quỹ tháng, phí buổi) | CANON: "trừ vào số dư cá nhân trong quỹ" |
| BR-08-13 | Intent ở `mismatch` là trạng thái cuối. Tiền đã được ghi theo BR-08-11, và phần còn thiếu vẫn nằm trong khoản phải thu | Không treo tiền |
| BR-08-14 | Webhook: HMAC-SHA256 trên raw body với secret riêng của từng quỹ, header `X-Signature` và `X-Timestamp`, lệch tối đa 300 giây, IP allowlist. Secret được xoay vòng, chấp nhận song song 2 secret trong 24 giờ | Chống giả mạo và replay |
| BR-08-15 | Giao dịch chưa khớp (`unmatched`) **chưa được ghi sổ**. Tab Quỹ hiện riêng dòng "Chờ đối soát" để Thủ quỹ thấy chênh lệch giữa "Tổng quỹ đã ghi sổ" và số dư thật của ngân hàng | Không ghi sai người. Nhãn trên prototype là "Tổng quỹ đã ghi sổ" |
| BR-08-16 | Mỗi `provider_txn_id` chỉ được xử lý một lần (I-07). Việc khớp và ghi sổ chạy trong 1 transaction, khoá theo `fund_id` | NFR-08 |
| BR-08-17 | Mục tiêu thời gian: p95 dưới 10 giây từ lúc nhận webhook tới lúc ghi sổ. App không hứa "tức thì" hay "3 giây" | Phụ thuộc nhà cung cấp |
| BR-08-18 | Xác nhận thủ công bắt buộc có step-up và ghi chú. Ghi nhận không qua webhook bắt buộc có ảnh bằng chứng. Người ghi nhận không được tự xác nhận khoản của chính mình | Chống ghi khống |
| BR-08-20 | `required_approvals` = 1 nếu amount < `dual_approval_threshold` (2.000.000 ₫), = 2 nếu amount ≥ 2.000.000 ₫. Giá trị được chốt lúc gửi phiếu | CANON. "Từ 2 triệu trở lên" nghĩa là đúng 2.000.000 ₫ cũng cần 2 người |
| BR-08-21 | Người tạo phiếu không được duyệt phiếu của mình (`creator_cannot_approve=true`, I-08) | CANON |
| BR-08-22 | Phiếu cần 1 người: người duyệt là Chủ nhiệm, hoặc Thủ quỹ có `scope.approval_limit ≥ amount` (Lan Ngọc: 2.000.000 ₫). Nếu không có Thủ quỹ nào đủ hạn mức thì Chủ nhiệm duyệt | Hạn mức theo F04 UC-04-02 |
| BR-08-23 | Phiếu cần 2 người: 2 người **khác nhau**, đều khác người tạo, và **một trong hai là Chủ nhiệm**. Người còn lại có `fund.expense.approve` (Thủ quỹ hoặc Thủ quỹ dự phòng). Thứ tự duyệt tuỳ ý (#EXP-1043: Minh Hoàng duyệt trước, Lan Ngọc duyệt sau). Nếu Chủ nhiệm là người tạo thì cần Thủ quỹ chính và Thủ quỹ dự phòng | CANON "Thủ quỹ + Chủ nhiệm" |
| BR-08-24 | Một lượt từ chối là đủ để phiếu chuyển `rejected`. Từ chối bắt buộc có mã lý do | Bảo thủ với tiền chung |
| BR-08-25 | Duyệt và ghi nhận đã chi bắt buộc step-up (FaceID/vân tay hoặc OTP). Token dùng 1 lần, hết hạn sau 5 phút, gắn với `purpose='expense.approve:<id>'` | NFR-05, UC-04-05 |
| BR-08-26 | Khi phiếu đủ lượt duyệt (`approved`), hệ thống tạo `fund_holds` cho phiếu (Đề xuất ERD P-03). Khi ghi đã chi, hold chuyển `consumed`. Khi huỷ, hold chuyển `released`. Ghi đã chi chỉ được khi amount ≤ khả dụng + hold của chính phiếu (`FUND_INSUFFICIENT_AVAILABLE`). Duyệt **không** bị chặn khi thiếu tiền, chỉ có cảnh báo | Hai phiếu đang chờ (3.640.000) lớn hơn khả dụng (2.780.000). Không để chi lố |
| BR-08-27 | Số tiền phiếu từ 1.000 ₫ đến 100.000.000 ₫. Không sửa số tiền sau khi gửi | Lượt duyệt gắn với một số tiền cụ thể |
| BR-08-28 | Mọi khoản tiền ra (chi, hoàn) đều phải có biên lai chuyển khoản. Số tiền ghi sổ phải bằng số tiền đã duyệt | Minh bạch |
| BR-08-30 | Quỹ tháng: mỗi thành viên `active` có 1 khoản cho mỗi `period`. `due_date` = ngày 25 của tháng (CANON: "hạn 25/11"). Ngày này hiện chưa có cột cấu hình (Đề xuất ERD P-05) | CANON |
| BR-08-31 | `standing='restricted'` khi (**khoản mở có `due_date` cũ nhất đã quá hạn hơn 2 tháng** HOẶC **tổng nợ > 300.000 ₫**) VÀ không có `grace_periods` đang `active`. Ngược lại thì `good`. Tổng nợ tính theo ERD §12, gồm **cả các khoản chưa đến hạn**. Ví dụ: Lê Quốc Anh 350.000 > 300.000 nên bị `restricted`. Đúng 300.000 thì **không** bị hạn chế | ERD §12, `club_finance_policies` |
| BR-08-32 | Khi `restricted`, hệ thống **chặn**: đăng ký buổi mới (`MEMBER_RESTRICTED_DEBT`, `invite_redemptions.result='rejected_debt'`), đăng ký giải, nhận vai trò quản trị, tạo phiếu chi, đăng bài và bình luận (bật hay tắt theo cấu hình, mặc định chặn). Hệ thống **không chặn**: xem quỹ, nạp quỹ, xem lịch, check-in các buổi đã đăng ký trước đó | Hạn chế vừa đủ, vẫn để thành viên trả nợ được |
| BR-08-33 | Nhắc nợ tự động: D−3, D0, rồi mỗi 7 ngày. Nhắc tay: tối đa 1 lần/người/24 giờ | Không làm phiền |
| BR-08-34 | Danh sách công nợ của người khác chỉ người có `members.view_debt` xem được. Thành viên thường chỉ thấy số tổng ("19/24 đã đóng") | NĐ 13/2023, tránh gây kỳ thị |
| BR-08-35 | Ân hạn dài 7 ngày (`grace_days`): `ends_at` = 23:59:59 (giờ VN) của ngày `starts_at` + 7. Ví dụ 19/11 → 23:59 26/11/2026 | ERD "+7 ngày 23:59" |
| BR-08-36 | Chỉ Chủ nhiệm đương nhiệm được cấp ân hạn và đứng bảo lãnh (`guarantor_id`). Không được tự bảo lãnh cho mình. Ô cam kết phải do người dùng tự tick | Cam kết tài chính phải là chủ ý |
| BR-08-37 | Mỗi thành viên có tối đa 1 ân hạn `active`. Bảo lãnh chỉ phủ số nợ chốt lúc cấp. Các khoản phát sinh trong ân hạn không được bảo lãnh | Prototype: "Phí buổi mới tính riêng, không nằm trong bảo lãnh" |
| BR-08-38 | Trong ân hạn: đăng ký tối đa 2 buổi mỗi tuần ISO, bảng tin mở, giải nội bộ khoá cho tới khi trả đủ | Prototype `debt-grace` |
| BR-08-39 | Hết ân hạn mà còn nợ: phần còn lại chuyển thành khoản phải thu của người bảo lãnh, có hạn 3 ngày (`expired_guarantor_charged`). Món nợ giữa người nợ và người bảo lãnh là chuyện cá nhân, không nằm trong sổ quỹ (xem Q-01) | App không trừ tiền của ai. Sổ quỹ chỉ theo dõi khoản CLB được nhận |
| BR-08-40 | Sổ quỹ công khai với mọi thành viên. Không hiện số TK đầy đủ hay số điện thoại. Biên lai mở bằng URL ký, hết hạn sau 5 phút | "100% minh bạch" nhưng vẫn giữ riêng tư |
| BR-08-41 | Mọi hành động sau đều ghi `audit_logs`: duyệt hoặc từ chối chi, ghi đã chi, xác nhận thủ công, miễn giảm, hoàn tiền, đảo bút toán, cấp hoặc huỷ ân hạn, đổi quy chế | NFR-05 |
| BR-08-42 | Xuất báo cáo chỉ dành cho gói Pro, tối đa 12 tháng mỗi lần, link tải hết hạn sau 24 giờ | CANON, gói Pro |
| BR-08-43 | Phí buổi mỗi người = ⌈(Σ `session_expenses` − `fund_subsidy`) / số người tính phí / 1.000⌉ × 1.000. Phần làm tròn dư ghi vào `income_session`. Ví dụ 8 người check-in: (670.000 − 150.000)/8 = 65.000 ₫. Ví dụ 7 người: 74.285,7 → 75.000 ₫, dư 5.000 ₫ | ERD §12, CANON |

---

## 5. Trạng thái & luồng

### 5.1 `payment_intents.status`
```mermaid
stateDiagram-v2
  [*] --> pending: Tạo lệnh nạp, mã hết hạn sau 15 phút
  pending --> paid: Webhook khớp mã và đúng số tiền
  pending --> mismatch: Khớp mã nhưng lệch số tiền
  pending --> expired: Quá 15 phút chưa có tiền
  pending --> cancelled: Người dùng đổi số tiền hoặc huỷ
  expired --> paid: Tiền về trễ, đúng mã và đúng số tiền
  expired --> mismatch: Tiền về trễ, lệch số tiền
  paid --> [*]
  mismatch --> [*]
  expired --> [*]
  cancelled --> [*]
```
Ghi chú: một intent `cancelled` mà vẫn có tiền về thì giữ nguyên trạng thái, tiền vào `member_credit` (UC-08-03 A8). Khi đảo bút toán `topup`, intent `paid` quay về `expired` (BR-08-06).

### 5.2 `bank_transactions.match_status`
```mermaid
stateDiagram-v2
  [*] --> matched: Tự khớp mã
  [*] --> unmatched: Không khớp hoặc mơ hồ
  unmatched --> manual: Thủ quỹ gán người và khoản
  unmatched --> ignored: Không ảnh hưởng quỹ hoặc đã trả lại người ngoài
  matched --> [*]
  manual --> [*]
  ignored --> [*]
```

### 5.3 `charges.status`
```mermaid
stateDiagram-v2
  [*] --> open: Phát sinh quỹ tháng hoặc phí buổi
  open --> partially_paid: Trả một phần
  open --> paid: Trả đủ
  partially_paid --> paid: Trả phần còn lại
  open --> waived: Chủ nhiệm miễn toàn bộ
  partially_paid --> waived: Miễn phần còn lại
  open --> written_off: Hết ân hạn, chuyển cho người bảo lãnh hoặc xoá nợ
  partially_paid --> written_off: Hết ân hạn, chuyển phần còn lại
  paid --> partially_paid: Đảo bút toán thanh toán
  paid --> [*]
  waived --> [*]
  written_off --> [*]
```

### 5.4 `expense_requests.status`
```mermaid
stateDiagram-v2
  [*] --> draft: Lưu nháp
  [*] --> pending: Gửi ngay
  draft --> pending: Gửi, chốt số người duyệt
  pending --> pending: Duyệt bước 1 của 2
  pending --> approved: Đủ số người duyệt, tạo tạm giữ
  pending --> rejected: Một người từ chối
  pending --> cancelled: Người tạo huỷ hoặc quá 14 ngày
  approved --> paid: Thủ quỹ ghi đã chi kèm biên lai
  approved --> cancelled: Quá 30 ngày chưa chi, giải phóng tạm giữ
  paid --> [*]
  rejected --> [*]
  cancelled --> [*]
```

### 5.5 `grace_periods.status`
```mermaid
stateDiagram-v2
  [*] --> active: Chủ nhiệm cam kết và xác thực lại
  active --> settled: Người nợ trả đủ phần bảo lãnh
  active --> expired_guarantor_charged: Hết 23h59 ngày thứ 7 mà còn nợ
  active --> cancelled: Chủ nhiệm huỷ
  settled --> [*]
  expired_guarantor_charged --> [*]
  cancelled --> [*]
```

### 5.6 Sequence: nạp quỹ VietQR và đối soát
```mermaid
sequenceDiagram
  autonumber
  actor TV as Tuấn Kiệt
  participant App
  participant API
  participant DB as PostgreSQL
  participant Bank as App ngân hàng
  participant Rec as Dịch vụ đối soát
  participant Job as Worker ARQ
  TV->>App: Chọn Quỹ tháng 11 - 150.000
  App->>API: POST /funds/{id}/payment-intents
  API->>DB: INSERT payment_intents SMQ7 K7P2QX, hết hạn sau 15 phút
  API-->>App: Chuỗi VietQR, thông tin chuyển khoản, expires_at
  App->>API: GET /payment-intents/{id}/events (SSE)
  TV->>Bank: Quét QR và chuyển 150.000 vào VietinBank 8012
  Bank-->>Rec: Biến động báo Có
  Rec->>API: POST /webhooks/bank/{provider} có chữ ký HMAC
  API->>API: Kiểm tra chữ ký, timestamp, IP
  API->>DB: INSERT bank_transactions, UNIQUE provider_txn_id
  alt provider_txn_id đã tồn tại
    API-->>Rec: 200 duplicate
  else giao dịch mới
    API-->>Rec: 200 accepted
    API->>Job: Đưa việc khớp vào hàng đợi
    Job->>DB: Khoá theo fund, tìm intent theo mã
    alt Đúng mã và đúng số tiền
      Job->>DB: journal_entries topup, Nợ bank, Có member_receivable
      Job->>DB: charges paid, intent paid, giao dịch matched
      Job-->>App: SSE paid
      App-->>TV: Đã nhận 150.000
    else Lệch số tiền
      Job->>DB: Ghi đúng số tiền nhận, intent mismatch
      Job-->>TV: Push báo số còn thiếu hoặc phần thừa
    else Không tìm thấy mã
      Job->>DB: match_status unmatched, chưa ghi sổ
      Job-->>App: Push cho Thủ quỹ xử lý hàng chờ
    end
  end
```

### 5.7 Sequence: duyệt 2 cấp và ghi đã chi (#EXP-1043)
```mermaid
sequenceDiagram
  autonumber
  actor BP as Bích Phương
  actor MH as Minh Hoàng
  actor LN as Lan Ngọc
  participant API
  BP->>API: POST expense-requests 2.400.000, submit
  API-->>BP: EXP-1043 pending, cần 2 người
  MH->>API: Step-up FaceID, rồi approve
  API-->>MH: Bước 1 của 2 đã duyệt
  LN->>API: Step-up FaceID, rồi approve
  API->>API: Đủ 2 người, có Chủ nhiệm, đều khác người tạo
  API-->>LN: approved, tạo tạm giữ 2.400.000
  LN->>LN: Chuyển khoản thật bằng app ngân hàng
  LN->>API: mark-paid kèm biên lai và step-up
  alt Khả dụng cộng tạm giữ của phiếu đủ tiền
    API-->>LN: paid, Nợ expense court, Có bank
  else Không đủ
    API-->>LN: 409 FUND_INSUFFICIENT_AVAILABLE
  end
```

---

## 6. Dữ liệu

### 6.1 Danh mục tài khoản sổ (`ledger_accounts.type`)
Mỗi quỹ có một bộ tài khoản. Quy ước dấu của `postings.amount`: **dương = Nợ (debit), âm = Có (credit)**.

| `type` | Bản chất | Số dư bình thường | Số lượng | Ví dụ |
|---|---|---|---|---|
| `bank` | Tài sản: tiền trong tài khoản ngân hàng thật của CLB | Nợ (dương) | 1 / quỹ | VietinBank •••• 8012: 3.450.000 |
| `member_receivable` | Tài sản: thành viên còn phải nộp | Nợ | 1 / thành viên (`user_id`) | Lê Quốc Anh: 350.000 |
| `member_credit` | Nợ phải trả: tiền thành viên trả trước hoặc trả thừa, CLB đang nợ lại | Có (âm) | 1 / thành viên | Hồng Đào −150.000 (trước khi hoàn) |
| `income_dues` | Thu nhập: quỹ tháng | Có | 1 / quỹ | T11: −3.600.000 |
| `income_session` | Thu nhập: thu hồi chi phí buổi (phí người chơi cộng phần quỹ bù) | Có | 1 / quỹ | Buổi 19/11: −670.000 |
| `subsidy` | Chi phí: phần quỹ bù cho buổi (`sessions.fund_subsidy`) | Nợ | 1 / quỹ | Buổi 19/11: 150.000 |
| `expense` | Chi phí theo hạng mục (`category`: `court`, `shuttle`, `water`, `other`) | Nợ | 1 / hạng mục | `court`: 480.000 |
| `holds` | Dự trữ trong ERD. **Không ghi bút toán ở v1** (BR-08-02). Tạm giữ dùng `fund_holds` | — | — | — |

Đề xuất bổ sung: `equity` (số dư đầu kỳ, P-02), `income_other` (thu khác, P-01).

### 6.2 Bảng bút toán mẫu
Ví dụ theo CANON. **Nợ** là `amount` dương, **Có** là `amount` âm. Mỗi bút toán tổng bằng 0.

| # | Nghiệp vụ (`journal_entries.kind`) | Ví dụ | Tài khoản | Nợ | Có |
|---|---|---|---|---:|---:|
| T1 | **Nạp quỹ, khớp đủ** (`topup`) | Tuấn Kiệt nạp 150.000, mã `SMQ7 K7P2QX`, trả Quỹ T11 | `bank` | 150.000 | |
| | | | `member_receivable` (TK) | | 150.000 |
| T2 | **Nạp thừa** (`topup`, intent `mismatch`) | Hải Nam chuyển 200.000 cho intent 150.000 | `bank` | 200.000 | |
| | | | `member_receivable` (HN) | | 150.000 |
| | | | `member_credit` (HN) | | 50.000 |
| T3 | **Nạp trả trước** (`topup`, không có allocation) | Tuấn Kiệt nạp 65.000 "Buổi tối nay" trước khi tất toán | `bank` | 65.000 | |
| | | | `member_credit` (TK) | | 65.000 |
| T4 | **Phát sinh quỹ tháng** (`dues_charge`, 1 bút toán cho mỗi khoản) | 01/12: Quỹ T12 của Lê Quốc Anh | `member_receivable` (QA) | 150.000 | |
| | | | `income_dues` | | 150.000 |
| T5 | **Phí buổi kèm quỹ bù** (`session_charge`, `ref_type='session'`) | Tất toán buổi 19/11: 8 người check-in × 65.000, quỹ bù 150.000, tổng chi phí 670.000 | `member_receivable` (mỗi người, 8 dòng) | 8 × 65.000 = 520.000 | |
| | | | `subsidy` | 150.000 | |
| | | | `income_session` | | 670.000 |
| T5' | Như T5 nhưng **7 người** check-in (làm tròn lên, BR-08-43) | 7 × 75.000 = 525.000, dư 5.000 | `member_receivable` (7 dòng) | 525.000 | |
| | | | `subsidy` | 150.000 | |
| | | | `income_session` | | 675.000 |
| T6 | **Cấn trừ tiền trả trước** (`adjust`, memo `credit_apply`, xem P-08) | Sau T5: 65.000 trả trước của Tuấn Kiệt trừ vào phí buổi | `member_credit` (TK) | 65.000 | |
| | | | `member_receivable` (TK) | | 65.000 |
| T7 | **Chi trả phiếu chi** (`expense_payout`) | #EXP-1042 mua 2 hộp cầu AS40 | `expense` (shuttle) | 1.240.000 | |
| | | | `bank` | | 1.240.000 |
| T7' | **Chi phí buổi** (`expense_payout`, phiếu gắn buổi, dùng tạm giữ của buổi) | Buổi 19/11: sân 480.000, cầu 150.000, nước 40.000 | `expense` (court) | 480.000 | |
| | | | `expense` (shuttle) | 150.000 | |
| | | | `expense` (water) | 40.000 | |
| | | | `bank` | | 670.000 |
| T8a | **Hoàn phí buổi về tiền trả trước** (`refund`) | Phí buổi tính nhầm cho Văn Đức (không check-in) | `income_session` | 65.000 | |
| | | | `member_credit` (VĐ) | | 65.000 |
| T8b | **Hoàn tiền ra ngân hàng** (`refund`) | Trả lại Hồng Đào 150.000 nộp trùng (ngày 16/11) | `member_credit` (HĐ) | 150.000 | |
| | | | `bank` | | 150.000 |
| T9 | **Miễn nợ** (`waiver`) | Chủ nhiệm miễn Quỹ T10 cho Lê Quốc Anh | `income_dues` | 150.000 | |
| | | | `member_receivable` (QA) | | 150.000 |
| T10 | **Đảo bút toán** (`reversal`, `reverses_id` = bút toán gốc) | Gán nhầm 150.000 của Minh Quân cho Văn Đức. Gốc: Nợ `bank` / Có `member_receivable`(VĐ). Đảo: | `member_receivable` (VĐ) | 150.000 | |
| | | | `bank` | | 150.000 |
| | | Sau đó ghi lại đúng người (`topup`) | `bank` | 150.000 | |
| | | | `member_receivable` (MQ) | | 150.000 |
| T11 | **Chuyển nợ sang người bảo lãnh** (`adjust`, memo `guarantee_transfer`) | Hết ân hạn 26/11, Lê Quốc Anh còn nợ 350.000 | `member_receivable` (MH) | 350.000 | |
| | | | `member_receivable` (QA) | | 350.000 |
| T12 | **Người bảo lãnh trả** (`topup`) | Minh Hoàng chuyển 350.000 vào TK CLB | `bank` | 350.000 | |
| | | | `member_receivable` (MH) | | 350.000 |
| T13 | **Số dư đầu kỳ** khi CLB bắt đầu dùng app (`adjust`, cần P-02) | Ví dụ 2.000.000 có sẵn trong TK | `bank` | 2.000.000 | |
| | | | `equity` (đề xuất) | | 2.000.000 |

**Kiểm tra chéo với CANON (buổi tối 19/11):**

| Thời điểm | Số dư (`bank`) | Tạm giữ | Khả dụng |
|---|---:|---:|---:|
| 07:00, tạo tạm giữ buổi tối nay | 3.300.000 | 670.000 | 2.630.000 |
| 09:12, Thu Hà nạp 150.000 | **3.450.000** | **670.000** | **2.780.000** |
| Sau T5 (tất toán, không đổi `bank`) | 3.450.000 | 670.000 | 2.780.000 |
| Sau T7' (chi phí buổi, tạm giữ `consumed`) | 2.780.000 | 0 | 2.780.000 |
| Sau T7 (#EXP-1042 đã chi) | 1.540.000 | 0 | 1.540.000 |
| #EXP-1043 2.400.000 | không chi được, `FUND_INSUFFICIENT_AVAILABLE` | | |

### 6.3 Bảng dùng (ERD §8)
`funds`, `ledger_accounts`, `journal_entries`, `postings`, `charges`, `grace_periods`, `payment_intents`, `bank_transactions`, `expense_requests`, `expense_approvals`, `fund_holds`, `club_finance_policies`, `audit_logs`, `step_up_challenges`.

### 6.4 Đề xuất bổ sung ERD
| ID | Đề xuất | Lý do |
|---|---|---|
| P-01 | Thêm `ledger_accounts.type = 'income_other'` | Ghi tiền tài trợ, lãi ngân hàng, tiền phạt. Hiện không có tài khoản phù hợp (UC-08-04 A3) |
| P-02 | Thêm `ledger_accounts.type = 'equity'` | Ghi số dư đầu kỳ khi CLB có sẵn tiền lúc bắt đầu dùng app (T13). Không có tài khoản này thì không thể cân bằng sổ |
| P-03 | `fund_holds`: thêm `expense_request_id uuid FK NULL`, `reason text`, và CHECK chỉ một trong (`session_id`, `expense_request_id`) | Tạm giữ cho phiếu đã duyệt (BR-08-26). ERD hiện chỉ có `session_id` |
| P-04 | `grace_periods`: thêm `covered_amount bigint`. Cho phép ân hạn phủ **nhiều khoản**: bỏ `charge_id`, thêm bảng `grace_period_charges(grace_period_id, charge_id)` | Prototype bảo lãnh tổng 350.000 gồm 3 khoản. ERD hiện gắn 1 `charge_id` |
| P-05 | `club_finance_policies`: thêm `dues_due_day int DEFAULT 25`, `require_receipt_above bigint`, `expense_pending_ttl_days int DEFAULT 14`, `feed_blocked_when_restricted bool DEFAULT true` | CANON "hạn 25/11"; các quy tắc BR-08-30, BR-08-32 |
| P-06 | `UNIQUE (fund_id, user_id, kind, period) WHERE kind='monthly_dues'` trên `charges` | Job quỹ tháng idempotent |
| P-07 | `charges`: thêm `waived_amount bigint DEFAULT 0`, công thức nợ thành `amount − paid_amount − waived_amount` | Giảm một phần (UC-08-11) |
| P-08 | `journal_entries.kind`: thêm `credit_apply`, `guarantee_transfer`, `write_off` (hiện phải dùng `adjust` kèm memo) | Truy vấn báo cáo rõ ràng hơn |
| P-09 | `payment_intents`: thêm `paid_amount bigint`, `paid_late bool`, `proof_media_id uuid`. `bank_transactions`: thêm `direction in/out`, `assigned_by`, `note` | UC-08-03 A1, A3, UC-08-04 |
| P-10 | `reports.target_type`: thêm `fund_entry` | "Báo sai lệch" trên giao dịch (UC-08-12 A1) |
| P-11 | `expense_requests`: thêm `receipt_media_ids uuid[]`, `payout_receipt_media_id`, `session_id FK`, `reject_reason_code`, `copied_from_id` | Chứng từ, gắn buổi, sao chép phiếu bị từ chối |
| P-12 | `funds`: thêm `webhook_provider`, `webhook_secret_enc`, `last_reconciled_at` | Đối soát và hiện "Đối soát lúc 09:12" |

---

## 7. API

Mọi endpoint ghi tiền bắt buộc header `Idempotency-Key` (lưu 24 giờ). Lỗi theo dạng `{code, message, details}`.

| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/clubs/{club_id}/fund` | `fund.view` | Số dư, khả dụng, tạm giữ, thời điểm đối soát | `FUND_BANK_NOT_LINKED`, `PERMISSION_DENIED` |
| GET | `/funds/{id}/summary?months=6` | `fund.view` | Thu chi theo tháng, cơ cấu chi | |
| GET | `/funds/{id}/ledger?type=&cursor=` | `fund.view` | Sổ giao dịch, phân trang theo cursor | `INVALID_CURSOR` |
| GET | `/journal-entries/{id}` | `fund.view` | Chi tiết bút toán, postings, biên lai | `NOT_FOUND` |
| POST | `/funds/{id}/payment-intents` | `fund.topup` | Tạo lệnh nạp VietQR | `PAYMENT_AMOUNT_INVALID`, `CHARGE_NOT_OPEN`, `PAYMENT_INTENT_LIMIT` |
| GET | `/payment-intents/{id}` · `/events` (SSE) | chủ intent | Trạng thái lệnh nạp | |
| POST | `/payment-intents/{id}/cancel` | chủ intent | Huỷ lệnh | `PAYMENT_INTENT_NOT_PENDING` |
| POST | `/payment-intents/{id}/proof` | chủ intent | Gửi ảnh bằng chứng chuyển khoản | `MEDIA_NOT_READY` |
| POST | `/webhooks/bank/{provider}` | **Chữ ký HMAC** + IP allowlist | Nhận biến động. Luôn trả 200 nếu chữ ký đúng | `WEBHOOK_SIGNATURE_INVALID`, `WEBHOOK_TIMESTAMP_SKEW` |
| GET | `/funds/{id}/bank-transactions?match_status=` | `fund.payment.confirm` | Hàng chờ đối soát | |
| POST | `/bank-transactions/{id}/assign` | `fund.payment.confirm` + step-up | Gán người và khoản | `BANK_TXN_ALREADY_MATCHED`, `ALLOCATION_EXCEEDS_AMOUNT`, `STEP_UP_REQUIRED` |
| POST | `/bank-transactions/{id}/ignore` | `fund.payment.confirm` + step-up | Đánh dấu không thuộc quỹ | `BANK_TXN_ALREADY_MATCHED` |
| POST | `/funds/{id}/manual-receipts` | `fund.payment.confirm` + step-up | Ghi khoản thu không qua webhook | `PROOF_REQUIRED`, `SELF_CONFIRM_FORBIDDEN` |
| POST | `/funds/{id}/charges` | `fund.payment.confirm` | Tạo khoản phải thu thủ công | `CHARGE_ALREADY_EXISTS` |
| POST | `/funds/{id}/expense-requests` | `fund.expense.create` | Tạo hoặc gửi phiếu chi | `EXPENSE_AMOUNT_INVALID`, `EXPENSE_APPROVERS_UNAVAILABLE`, `MEMBER_RESTRICTED_DEBT` |
| PATCH | `/expense-requests/{id}` | người tạo, khi `draft` | Sửa nháp | `EXPENSE_NOT_DRAFT` |
| POST | `/expense-requests/{id}/submit` · `/cancel` | người tạo | Gửi / huỷ | `EXPENSE_NOT_PENDING` |
| GET | `/funds/{id}/expense-requests?status=` | `fund.view` | Danh sách phiếu (công khai) | |
| POST | `/expense-requests/{id}/approve` | `fund.expense.approve` + step-up | Duyệt một bước | `EXPENSE_SELF_APPROVAL_FORBIDDEN`, `EXPENSE_APPROVER_LIMIT_EXCEEDED`, `EXPENSE_CHAIRMAN_REQUIRED`, `EXPENSE_DUPLICATE_APPROVER`, `EXPENSE_ALREADY_DECIDED` |
| POST | `/expense-requests/{id}/reject` | `fund.expense.approve` | Từ chối có lý do | `REJECT_REASON_REQUIRED`, `EXPENSE_NOT_PENDING` |
| POST | `/expense-requests/{id}/mark-paid` | `fund.expense.pay` + step-up | Ghi đã chi kèm biên lai | `FUND_INSUFFICIENT_AVAILABLE`, `EXPENSE_RECEIPT_REQUIRED`, `EXPENSE_PAID_AMOUNT_MISMATCH` |
| GET | `/funds/{id}/debts` · `/debts/me` | `members.view_debt` / bản thân | Công nợ | `PERMISSION_DENIED` |
| POST | `/funds/{id}/reminders` | `fund.charge.remind` | Nhắc nợ | `REMINDER_RATE_LIMITED` |
| POST | `/clubs/{club_id}/members/{member_id}/grace-periods` | `fund.grace.grant` + step-up | Cấp ân hạn | `GRACE_ALREADY_ACTIVE`, `GRACE_NOT_ELIGIBLE`, `GRACE_COMMIT_REQUIRED`, `GUARANTOR_MUST_BE_CHAIRMAN` |
| POST | `/grace-periods/{id}/cancel` | `fund.grace.grant` | Huỷ ân hạn | `GRACE_NOT_ACTIVE` |
| POST | `/charges/{id}/waive` | `fund.charge.waive` + step-up | Miễn / giảm | `WAIVER_EXCEEDS_OUTSTANDING`, `WAIVER_SELF_FORBIDDEN`, `CHARGE_NOT_OPEN` |
| POST | `/funds/{id}/refunds` | `fund.refund` + step-up | Ghi hoàn tiền | `REFUND_EXCEEDS_CREDIT`, `REFUND_RECEIPT_REQUIRED` |
| POST | `/journal-entries/{id}/reverse` | `fund.entry.reverse` + step-up | Đảo bút toán | `ENTRY_ALREADY_REVERSED`, `ENTRY_NOT_REVERSIBLE` |
| POST | `/funds/{id}/exports` · GET `/exports/{job_id}` | `fund.report.export` | Xuất báo cáo (Pro) | `PLAN_PRO_REQUIRED`, `EXPORT_RANGE_TOO_LARGE`, `EXPORT_IN_PROGRESS` |
| PUT | `/clubs/{club_id}/fund/bank-account` | `fund.account.update` + step-up | Liên kết TK ngân hàng của CLB, bật webhook (trả secret 1 lần). `rotate_webhook_secret: true` cấp secret mới cho cùng nhà cung cấp, secret cũ còn nhận 24 giờ (BR-08-14) | `BANK_NOT_SUPPORTED`, `BANK_ACCOUNT_IN_USE` |
| POST | `/funds/{id}/opening-balance` | `fund.account.update` + step-up | Ghi số dư đầu kỳ (T13), 1 lần | `OPENING_BALANCE_ALREADY_SET`, `FUND_BANK_NOT_LINKED` |
| GET | `/clubs/{club_id}/finance-policy` | `fund.view` | Xem quy chế quỹ | |
| GET | `/funds/{id}/holds` | `fund.view` | Các khoản tạm giữ đang hoạt động | |
| GET | `/funds/{id}/charges?user_id=&open_only=` | `fund.view` (của mình) / `members.view_debt` | Khoản phải thu | `PERMISSION_DENIED` |
| GET | `/funds/{id}/topup-suggestions` | `fund.topup` | Khoản mở của mình, tổng nợ, số tiền gợi ý | |
| GET | `/expense-requests/{id}` | `fund.view` | Chi tiết phiếu, tiến độ duyệt, khả dụng sau chi | `EXPENSE_NOT_FOUND` |
| POST | `/expense-requests/{id}/copy` | người tạo | Sao chép phiếu bị từ chối thành nháp mới | `EXPENSE_NOT_REJECTED` |
| POST | `/sessions/{id}/settle` | `session.settle` + step-up | Tất toán buổi (F05 UC-05-10) | `SESSION_NOT_FINISHED`, `SESSION_ALREADY_SETTLED`, `SETTLE_CHAIRMAN_REQUIRED`, `FUND_BANK_NOT_LINKED` |
| PUT | `/clubs/{club_id}/finance-policy` | `fund.policy.update` + step-up | Sửa quy chế quỹ | `VALIDATION_ERROR` |

**Webhook ngân hàng (đặc tả):**
- Header: `X-Signature: sha256=<hex(HMAC_SHA256(secret, raw_body))>`, `X-Timestamp: <unix giây>`. So sánh chữ ký bằng hàm constant-time.
- Body chuẩn hoá (adapter cho từng provider như Casso, SePay, hay API ngân hàng): `{provider_txn_id, account_no, amount, content, booked_at}`. `raw` lưu nguyên văn.
- Mã trả về: `200` (đã nhận hoặc trùng), `401` (chữ ký sai), `400` (body sai schema). Không trả `5xx` khi đã lưu được `bank_transactions`.

---

## 8. Thông báo & sự kiện

| Sự kiện (`notifications.type`) | Người nhận | Kênh | Nội dung mẫu |
|---|---|---|---|
| `fund_topup_matched` | Người nạp | push + in-app | "Đã nhận 150.000 ₫ · Quỹ tháng 11 · SMQ7 K7P2QX" |
| `fund_topup_mismatch` | Người nạp, Thủ quỹ | push | "Nhận 100.000 ₫, còn thiếu 50.000 ₫ cho Quỹ tháng 11" |
| `fund_txn_unmatched` | Thủ quỹ | push | "1 khoản 200.000 ₫ về chưa rõ người nộp" |
| `fund_topup_duplicate` | Thủ quỹ, người nạp | push | "Hồng Đào đã nộp Quỹ T11 lần 2, có 150.000 ₫ trả trước" |
| `expense_submitted` | Người duyệt hợp lệ | push + action Duyệt/Xem | "Tuấn Kiệt đề nghị chi 1.240.000 ₫ · #EXP-1042" |
| `expense_step_approved` | Người tạo, người duyệt còn lại | push | "Minh Hoàng đã duyệt bước 1/2 · #EXP-1043" |
| `expense_approved` / `expense_rejected` | Người tạo | push | "Lan Ngọc đã duyệt #EXP-1041 · 120.000 ₫" (CANON) |
| `expense_paid` | Người tạo, người duyệt | in-app | "#EXP-1042 đã chi, có biên lai" |
| `dues_issued` | Thành viên | push | "Quỹ tháng 12 · 150.000 ₫ · hạn 25/12" |
| `debt_reminder` | Người nợ | push + nút "Trả qua VietQR" | "Nhắc đóng quỹ tháng 11 (150.000 ₫, hạn 25/11)" |
| `member_restricted` / `member_unrestricted` | Người nợ, Thủ quỹ | push | "Tài khoản bị hạn chế do nợ 350.000 ₫" |
| `grace_granted` / `grace_expiring` (D−1) / `grace_expired` | Người nợ, người bảo lãnh | push | "Ân hạn tới 23:59 26/11. Còn nợ 350.000 ₫" |
| `guarantor_charged` | Người bảo lãnh | push | "Khoản 350.000 ₫ đã chuyển sang bạn, hạn 29/11" |

**Sự kiện realtime (WebSocket/SSE, NFR-04):** `fund.balance_changed`, `payment_intent.updated`, `expense.updated`. Dùng để cập nhật tab Quỹ, Trung tâm phê duyệt và badge số phiếu chờ.

---

## 9. Trường hợp biên & NFR riêng

| # | Tình huống | Xử lý |
|---|---|---|
| EC-01 | Webhook về **trước** khi transaction tạo intent commit (race) | Job khớp retry sau 5 giây, tối đa 3 lần, trước khi đánh `unmatched` |
| EC-02 | Ngân hàng gửi lại cùng giao dịch nhưng `provider_txn_id` khác | Phát hiện mềm: cùng số tiền, cùng nội dung, `booked_at` lệch dưới 60 giây → gắn cờ "nghi trùng" cho Thủ quỹ, không tự bỏ qua |
| EC-03 | Thành viên rời CLB khi còn nợ hoặc còn tiền trả trước | Không chặn việc rời CLB. Khoản nợ vẫn mở, Thủ quỹ thấy trong mục "Đã rời CLB". Tiền trả trước dương thì nhắc Thủ quỹ hoàn lại (UC-08-13) |
| EC-04 | Chủ nhiệm chuyển giao (UC-03-12) khi đang có ân hạn | Ân hạn giữ nguyên người bảo lãnh cũ. Ân hạn mới do Chủ nhiệm mới cấp |
| EC-05 | Người bảo lãnh không trả khoản được chuyển sang | Người bảo lãnh cũng bị tính `standing` như mọi thành viên (có thể bị `restricted`). Không có ngoại lệ cho Chủ nhiệm |
| EC-06 | Buổi bị huỷ khi đang có tạm giữ | Tạm giữ chuyển `released`, khả dụng tăng lại |
| EC-07 | Thủ quỹ duyệt xong thì mất vai trò trước khi ghi đã chi | Lượt duyệt đã ghi vẫn có hiệu lực. Ghi đã chi kiểm tra quyền tại thời điểm gọi |
| EC-08 | Đồng hồ máy khách sai giờ | Mọi mốc thời gian (hết hạn QR, 23:59, D−3) tính ở server theo `Asia/Ho_Chi_Minh` |
| EC-09 | Số dư sổ khác số dư ngân hàng do dịch vụ đối soát có báo số dư | Job đối chiếu hằng ngày lúc 06:00. Lệch mà không giải thích được bằng hàng chờ thì báo Thủ quỹ và Chủ nhiệm |

**NFR riêng:**
- **NFR-08-01:** Mọi thao tác ghi tiền chạy trong 1 transaction `SERIALIZABLE` hoặc dùng `SELECT … FOR UPDATE` trên `funds`. Trigger kiểm tra tổng postings bằng 0 là deferred constraint (I-05).
- **NFR-08-02:** p95 từ webhook tới SSE `paid` dưới 10 giây. Webhook phản hồi dưới 500 ms.
- **NFR-08-03:** `account_no_enc` mã hoá bằng KMS. Log không ghi số TK đầy đủ hay nội dung `raw`.
- **NFR-08-04:** Job đối soát và quỹ tháng idempotent, chạy lại an toàn.
- **NFR-08-05:** Kiểm thử bất biến: sinh ngẫu nhiên 10.000 nghiệp vụ, khẳng định Σ postings = 0 và `balance_cache` = Σ postings của `bank`.

---

## 10. Tiêu chí chấp nhận

**UC-08-01 Tổng quan quỹ**
- *KB1:* **Given** quỹ có postings `bank` tổng 3.450.000 và `fund_holds` active 670.000 **When** Tuấn Kiệt mở tab Quỹ **Then** thấy Tổng 3.450.000 ₫, Khả dụng 2.780.000 ₫, Tạm giữ 670.000 ₫.
- *KB2:* **Given** Văn Đức là thành viên thường **When** mở tab Quỹ **Then** không thấy banner duyệt chi, không thấy danh sách nợ của Lê Quốc Anh, chỉ thấy "Quỹ tháng 11 · 19/24".

**UC-08-02 Nạp quỹ VietQR**
- *KB1:* **Given** Tuấn Kiệt có khoản Quỹ T11 150.000 đang mở **When** chọn khoản đó **Then** server tạo intent có `transfer_content` dạng `SMQ7 XXXXXX` (6 ký tự thuộc bảng 32 ký tự), `expires_at` = now + 15 phút, và QR chứa số tiền 150.000.
- *KB2:* **Given** intent đang chạy **When** người dùng đổi sang 65.000 **Then** intent cũ chuyển `cancelled` và intent mới có mã khác.
- *KB3:* **Given** người dùng nhập 5.000 **When** tạo intent **Then** nhận `422 PAYMENT_AMOUNT_INVALID`.

**UC-08-03 Đối soát webhook**
- *KB1:* **Given** intent `SMQ7 K7P2QX` 150.000 đang `pending` **When** webhook báo Có 150.000, nội dung "CT SMQ7 K7P2QX TUAN KIET" **Then** có 1 bút toán `topup` (Nợ `bank` 150.000 / Có `member_receivable` 150.000), khoản T11 `paid`, intent `paid`, số dư +150.000.
- *KB2:* **Given** cùng webhook gửi lại lần 2 (cùng `provider_txn_id`) **When** server nhận **Then** trả 200 `duplicate`, không tạo bút toán mới.
- *KB3:* **Given** intent 150.000 **When** tiền về 100.000 **Then** intent `mismatch`, khoản `partially_paid` với `paid_amount` 100.000, người nạp nhận thông báo còn thiếu 50.000.
- *KB4:* **Given** intent đã `expired` lúc 09:15 **When** tiền đúng mã về lúc 09:40 **Then** intent `paid`, gắn cờ `late`.
- *KB5:* **Given** chữ ký HMAC sai **When** gọi webhook **Then** `401 WEBHOOK_SIGNATURE_INVALID`, không có bản ghi `bank_transactions`.
- *KB6:* **Given** nội dung "chuyen tien quy" không có mã **When** xử lý **Then** `match_status='unmatched'`, số dư đã ghi sổ không đổi, Thủ quỹ nhận push.

**UC-08-04 Xác nhận thủ công**
- *KB1:* **Given** giao dịch 200.000 `unmatched` **When** Lan Ngọc gán cho Minh Quân kèm step-up hợp lệ **Then** `match_status='manual'`, có bút toán `topup`, có audit `payment.manual_confirm`.
- *KB2:* **Given** giao dịch đã được Chủ nhiệm gán **When** Lan Ngọc gán lại **Then** `409 BANK_TXN_ALREADY_MATCHED`.

**UC-08-05 Tạo phiếu chi**
- *KB1:* **Given** Tuấn Kiệt (Ban chuyên môn) **When** gửi phiếu 1.240.000 hạng mục `shuttle` **Then** phiếu `pending`, `required_approvals=1`, Lan Ngọc và Minh Hoàng nhận thông báo.
- *KB2:* **Given** Bích Phương **When** gửi phiếu đúng 2.000.000 **Then** `required_approvals=2`.
- *KB3:* **Given** Lê Quốc Anh đang `restricted` và được cấp quyền tạo phiếu **When** gửi phiếu **Then** `403 MEMBER_RESTRICTED_DEBT`.

**UC-08-06 Duyệt / từ chối**
- *KB1:* **Given** #EXP-1042 do Tuấn Kiệt tạo **When** Tuấn Kiệt gọi approve **Then** `403 EXPENSE_SELF_APPROVAL_FORBIDDEN`.
- *KB2:* **Given** #EXP-1043 (2.400.000) Minh Hoàng đã duyệt bước 1 **When** Lan Ngọc duyệt kèm step-up **Then** phiếu `approved` và có `fund_holds` 2.400.000.
- *KB3:* **Given** phiếu 2.400.000 đã có Lan Ngọc duyệt **When** Thủ quỹ dự phòng (không phải Chủ nhiệm) duyệt **Then** `403 EXPENSE_CHAIRMAN_REQUIRED`.
- *KB4:* **Given** #EXP-1043 đã có 1 lượt duyệt **When** Lan Ngọc từ chối với lý do "Thiếu hoá đơn" **Then** phiếu `rejected`, Bích Phương nhận thông báo.
- *KB5:* **Given** không có step-up **When** gọi approve **Then** `401 STEP_UP_REQUIRED`.

**UC-08-07 Ghi nhận đã chi**
- *KB1:* **Given** #EXP-1042 `approved`, khả dụng 2.780.000 **When** Lan Ngọc mark-paid kèm biên lai **Then** có bút toán Nợ `expense(shuttle)` 1.240.000 / Có `bank` 1.240.000, số dư 1.540.000, hold `consumed`.
- *KB2:* **Given** khả dụng 1.540.000 và #EXP-1043 2.400.000 `approved` nhưng chưa có hold (dữ liệu cũ) **When** mark-paid **Then** `409 FUND_INSUFFICIENT_AVAILABLE`.
- *KB3:* **Given** không đính kèm biên lai **When** mark-paid **Then** `422 EXPENSE_RECEIPT_REQUIRED`.

**UC-08-08 Quỹ tháng**
- *KB1:* **Given** 24 thành viên `active`, `monthly_dues=150000` **When** job chạy 00:05 ngày 01/12/2026 **Then** có 24 khoản `monthly_dues` period `2026-12`, hạn 25/12, tổng 3.600.000, số dư `bank` không đổi.
- *KB2:* **Given** job đã chạy **When** chạy lại **Then** không phát sinh khoản trùng.
- *KB3:* **Given** Tuấn Kiệt có 65.000 tiền trả trước **When** job phát sinh Quỹ T12 **Then** khoản T12 `partially_paid` 65.000, còn nợ 85.000.

**UC-08-09 Công nợ & nhắc nợ**
- *KB1:* **Given** Lê Quốc Anh có các khoản mở 150.000 + 150.000 + 50.000 **When** tính `standing` **Then** `restricted` (350.000 > 300.000), và đăng ký buổi mới trả `MEMBER_RESTRICTED_DEBT`.
- *KB2:* **Given** một thành viên nợ đúng 300.000, khoản cũ nhất quá hạn 20 ngày **When** tính **Then** `good`.
- *KB3:* **Given** Lan Ngọc vừa nhắc Lê Quốc Anh lúc 10:00 **When** nhắc lại lúc 15:00 cùng ngày **Then** `429 REMINDER_RATE_LIMITED`.

**UC-08-12 Sổ quỹ**
- *KB1:* **Given** bút toán `topup` của Lê Mai Trang lúc 09:12 **When** thành viên mở sổ **Then** thấy dòng "+150.000 ₫ · SMQ7 R4M8TD · Đã khớp" trong nhóm "Hôm nay · 19/11".
- *KB2:* **Given** bút toán T10 bị đảo **When** xem sổ **Then** thấy cả 2 dòng, gắn nhãn "Đã đảo", và số dư chỉ tính phần chênh.

---

## 11. Câu hỏi mở

| ID | Câu hỏi | Đề xuất tạm |
|---|---|---|
| Q-01 | Hết ân hạn: **chuyển nợ sang người bảo lãnh** (theo enum ERD và câu cam kết trong prototype) hay chỉ khoá lại quyền? Nếu chuyển thì người nợ có còn bị hạn chế không, và app có theo dõi món nợ cá nhân giữa hai người không? | Chuyển nợ (BR-08-39). Món nợ cá nhân không đưa vào sổ quỹ. Thêm cờ hiển thị "đã được bảo lãnh 1 lần" để Chủ nhiệm cân nhắc lần sau |
| Q-02 | **Mâu thuẫn gói Miễn phí và MVP:** paywall và CANON liệt kê "Quỹ & VietQR tự đối soát" và "Duyệt chi nhiều cấp" là tính năng **Pro**. Nhưng README và USE-CASES xếp UC-08-03 và UC-08-06 (1 hoặc 2 cấp) vào **P0 MVP**, và Smashers Q7 đang dùng gói Miễn phí vẫn có tự đối soát và duyệt 2 người | Gói Miễn phí: có QR VietQR và xác nhận thủ công (UC-08-04). **Quy tắc ≥ 2.000.000 cần 2 người áp dụng cho mọi gói** vì đây là quy tắc an toàn. Pro: webhook tự đối soát, tuỳ chỉnh ngưỡng và hạn mức. Cần PO chốt |
| Q-03 | CANON: **Lê Mai Trang đang chờ duyệt vào CLB** nhưng lại "nạp 150.000 hôm nay 09:12" vào quỹ Smashers Q7 | Người chưa là thành viên không tạo được intent. Đề nghị sửa CANON (ví dụ đổi người nạp thành Thu Hà) |
| Q-04 | CANON tính phí buổi tối nay là (670.000 − 150.000)/**8** = 65.000, nhưng mới có **7** người đăng ký và cách chia là theo người check-in | Giữ 65.000 cho trường hợp đủ 8 người. Với 7 người thì 75.000 (BR-08-43) |
| Q-05 | Thành viên vào giữa tháng có phải đóng đủ quỹ tháng không? | Không tự phát sinh. Thủ quỹ tạo tay |
| Q-06 | Prototype `debt-grace` ghi "Quỹ tháng 11 · **Quá hạn**", trong khi CANON ghi hạn 25/11 (chưa tới) | Hiển thị "Chưa đến hạn" cho T11. Tổng nợ vẫn tính để xét hạn chế (BR-08-31) |
| Q-07 | Tổng nợ để xét hạn chế có tính **cả khoản chưa đến hạn** không? Nếu chỉ tính khoản quá hạn thì Lê Quốc Anh còn 200.000 và **không** bị hạn chế, trái với CANON | Tính tất cả (theo ERD §12) |
| Q-08 | Ai được đổi tài khoản nhận tiền của CLB? Prototype ghi "Cần biểu quyết của CLB" | Ngoài phạm vi MVP. Chỉ đội hỗ trợ đổi, sau khi xác minh Chủ nhiệm và Thủ quỹ |
| Q-09 | Khi Chủ nhiệm là người tạo phiếu ≥ 2.000.000 mà CLB chỉ có 1 Thủ quỹ thì xử lý thế nào? | Chặn (`EXPENSE_APPROVERS_UNAVAILABLE`), gợi ý cử Thủ quỹ dự phòng |
| Q-10 | Chọn nhà cung cấp đối soát nào (Casso, SePay, hay API VietinBank)? Có ký hợp đồng thay CLB được không? | Thiết kế adapter theo provider. Chốt ở giai đoạn kỹ thuật |
| Q-11 | Tên khoá quyền: tài liệu 05-member-role-audit dùng `finance.*`, ERD dùng `fund.expense.create` | Thống nhất theo `fund.*` như file này. F04 cần cập nhật |
| Q-12 | Tổng thu tháng 11 trên prototype (2.250.000 ₫ = 15 lượt × 150.000) lệch với "19/24 đã đóng Quỹ T11" (2.850.000) | Có thể có người đóng trước từ tháng 10. Cần thống nhất số liệu mẫu |
