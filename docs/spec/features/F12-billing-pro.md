# F12 · Gói Pro & thanh toán

> **Ưu tiên:** P1 (toàn bộ module).
> Liên kết: [README](../README.md) · [USE-CASES §F12](../USE-CASES.md#f12--gói-pro--thanh-toán) · [ERD §9 `subscriptions`, `billing_events`](../ERD.md#9-cộng-đồng-mời-thông-báo-gói-pro-kiểm-toán) · [CANON · Gói CLB Pro](../../design/CANON.md) · [IA (J14 Nâng cấp)](../../design/IA.md)
> Ngày tham chiếu: 19/11/2026. Ví dụ dùng CLB Smashers Q7 (24 thành viên, gói Miễn phí) và người mua là Chủ nhiệm Minh Hoàng.

---

## 1. Mục tiêu & phạm vi

**Mục tiêu.** Kiếm tiền từ CLB, không thu tiền người chơi. Chủ nhiệm mua gói **CLB Pro** cho CLB của mình thông qua thanh toán trong ứng dụng của store.

**Giá theo CANON (giá thử nghiệm):**

| Gói | Giá | Ghi chú |
|---|---|---|
| **Miễn phí** | 0 ₫, không giới hạn thời gian | Tối đa 20 thành viên. Có lịch, điểm danh, ghi điểm, BXH cơ bản |
| **Pro theo tháng** | 149.000 ₫/tháng | |
| **Pro theo năm** | 1.490.000 ₫/năm | Khoảng 124.000 ₫/tháng, tiết kiệm 298.000 ₫ (2 tháng). Với 24 thành viên: 1.490.000 / 12 / 24 ≈ 5.200 ₫/người/tháng |
| **Dùng thử** | 30 ngày miễn phí | Áp dụng cho cả gói tháng và gói năm. Bắt đầu 19/11/2026 thì lần trừ tiền đầu tiên là 19/12/2026 |

**Tính năng Pro (CANON):**
- không giới hạn thành viên;
- quỹ và VietQR tự đối soát;
- duyệt chi nhiều cấp;
- nhật ký kiểm toán;
- giải nội bộ;
- mã QR mời không giới hạn;
- xuất Excel/PDF;
- BXH Elo đầy đủ;
- hỗ trợ ưu tiên.

**Nguyên tắc cốt lõi:**
- **Entitlement gắn với CLB, không gắn với người mua.** Một subscription cấp Pro cho đúng một CLB. Người mua là người đang trả tiền trên store.
- Gói Pro là hàng hoá số dùng trong app, nên **bắt buộc** thanh toán qua Google Play Billing (Android) và App Store In-App Purchase (iOS). App không bán gói Pro qua VietQR. VietQR chỉ dùng cho quỹ CLB (F08), và app không giữ tiền.
- Server là nguồn sự thật cho entitlement. Client không tự cấp Pro.

**Trong phạm vi:** paywall, mua và dùng thử, xác thực giao dịch, RTDN và App Store Server Notifications v2, gia hạn, ân hạn thanh toán (grace), account hold, huỷ, hết hạn, hoàn tiền và thu hồi, khôi phục giao dịch, giới hạn gói Miễn phí, xử lý khi người mua rời CLB hoặc khi chuyển giao Chủ nhiệm.

**Ngoài phạm vi:**
- mã khuyến mãi (promo code);
- đổi giá cho người đang dùng;
- thanh toán qua web;
- hoá đơn VAT;
- gói theo người chơi;
- tạm dừng gói (pause) trên Google Play (tắt ở P1, xem Q-04).

---

## 2. Actor & quyền

| Permission key | Mô tả | Thành viên | Ban chuyên môn / Thủ quỹ | Chủ nhiệm |
|---|---|:-:|:-:|:-:|
| `billing.view` | Xem gói hiện tại của CLB, ngày gia hạn | ✓ (chỉ thấy tên gói) | ✓ | ✓ |
| `billing.subscribe` | Mua hoặc dùng thử Pro cho CLB | ✗ | ✗ | ✓ |
| `billing.subscribe` | Khôi phục giao dịch | ✗ | ✗ | ✓ (và người mua cũ) |
| `billing.manage` | Mở trang quản lý gói trên store | ✗ | ✗ | chỉ **người mua** |

**Actor hệ thống**

| Actor | Vai trò | Xác thực |
|---|---|---|
| Google Play | Gửi RTDN qua Cloud Pub/Sub. Trả lời Google Play Developer API (`purchases.subscriptionsv2.get`, `purchases.subscriptions.acknowledge`) | Pub/Sub push kèm OIDC token (JWT do Google ký). Server gọi API bằng service account |
| App Store | Gửi App Store Server Notifications v2 (`signedPayload` dạng JWS). Trả lời App Store Server API | Kiểm tra chuỗi chứng chỉ x5c tới Apple Root CA G3. Server gọi API bằng JWT ES256 |
| Hệ thống | Tính `clubs.plan`, áp giới hạn gói Miễn phí, đối soát định kỳ với store | Job nội bộ |

---

## 3. Use case chi tiết

### UC-12-01 · Xem paywall và so sánh gói (P1)
- **Mô tả:** Màn so sánh Miễn phí và Pro. Giá lấy theo store và tiền tệ của người dùng. Có lựa chọn tháng hoặc năm và CTA dùng thử.
- **Actor:** Chủ nhiệm. Người khác vẫn xem được nhưng CTA đổi thành "Đề nghị Chủ nhiệm nâng cấp".
- **Kích hoạt:**
  - banner "24/20 thành viên" ở `club/members` và `club/club`;
  - chạm một tính năng Pro (lỗi `402 PLAN_PRO_REQUIRED`);
  - mục Cài đặt CLB.
- **Luồng chính:**
  1. App gọi `GET /clubs/{club_id}/billing` để lấy: `plan`, `member_count` (24), `member_limit` (20), `trial_eligible` (đủ điều kiện dùng thử hay không), trạng thái subscription, người mua.
  2. App truy vấn giá từ store:
     - Android: `queryProductDetailsAsync` cho product `club_pro`, base plan `monthly` hoặc `yearly`, offer `trial-30d`;
     - iOS: `Product.products(for:)` với `club_pro_monthly`, `club_pro_yearly`.
  3. App hiện:
     - giá do store trả về (`formattedPrice`), không hard-code;
     - CANON chỉ là giá cấu hình mong muốn trên Console;
     - gói năm được chọn mặc định với nhãn "Khuyên dùng";
     - dòng "Sau đó 1.490.000 ₫/năm từ 19/12/2026. Huỷ bất cứ lúc nào."
  4. Bảng so sánh lấy từ cấu hình `plan_features` phía server, để đổi tính năng không cần ra bản app mới.
- **Luồng thay thế / ngoại lệ:**
  - A1. CLB đã có Pro: thay CTA bằng thẻ "Pro · gia hạn 19/12/2027 · thanh toán bởi Minh Hoàng". Nếu người xem là người mua thì có thêm nút "Quản lý trong Google Play".
  - A2. CLB hoặc người mua đã dùng thử trước đó (`trial_eligible=false`): ẩn chữ dùng thử, CTA đổi thành "Nâng cấp".
  - A3. Không lấy được giá từ store (mạng, hoặc chưa đăng nhập tài khoản store): hiện giá theo CANON với nhãn "Giá tham khảo" và khoá nút mua.
  - E1. Thiết bị không hỗ trợ billing (ví dụ Android không có Google Play): `BILLING_UNAVAILABLE`, hiện hướng dẫn mua trên thiết bị khác.
- **Hậu điều kiện:** ghi sự kiện analytics `paywall_viewed` kèm nguồn mở paywall. Không đổi dữ liệu nghiệp vụ.
- **Quy tắc:** BR-12-01, BR-12-02, BR-12-20.
- **Màn hình:** `pages/billing/paywall.html` (`/clubs/:id/upgrade`).
- **API:** `GET /clubs/{club_id}/billing`.

### UC-12-02 · Đăng ký dùng thử / mua gói Pro (P1)
- **Mô tả:** Chủ nhiệm chọn gói rồi mở hộp thoại thanh toán của store. Store xử lý thanh toán. App gửi bằng chứng mua về server.
- **Actor:** Chủ nhiệm (`billing.subscribe`).
- **Tiền điều kiện:**
  - CLB chưa có subscription còn hiệu lực (`trialing`, `active`, `grace`, `on_hold`);
  - người mua đã đăng nhập tài khoản store.
- **Kích hoạt:** nút "Dùng thử miễn phí 30 ngày" hoặc "Nâng cấp".
- **Luồng chính:**
  1. App gọi `POST /clubs/{club_id}/billing/checkout` với `{store, product, base_plan, offer}`. Server làm các bước sau:
     - kiểm tra quyền và kiểm tra CLB chưa có Pro;
     - tạo `subscriptions(status='pending')` (Đề xuất ERD P-01);
     - trả `obfuscated_account_id = HMAC(user_id)` và `obfuscated_profile_id = club_id` (Android), hoặc `app_account_token` là UUID ánh xạ tới `(club_id, user_id)` (iOS).
  2. **Android:** `launchBillingFlow` với `ProductDetailsParams(club_pro, offerToken của trial-30d hoặc của base plan)`, kèm `setObfuscatedAccountId` và `setObfuscatedProfileId`.
     **iOS:** `product.purchase(options: [.appAccountToken(uuid)])`.
  3. Store xử lý thanh toán. Với dùng thử: người mua thêm phương thức thanh toán, chưa bị trừ tiền.
  4. App nhận kết quả:
     - Android: `onPurchasesUpdated` trả `purchaseToken`;
     - iOS: `VerificationResult<Transaction>`, lấy `jwsRepresentation`.
  5. App gọi `POST /billing/google/verify` với `{purchase_token, club_id}`, hoặc `POST /billing/apple/verify` với `{signed_transaction, club_id}`. Server xử lý theo UC-12-03.
  6. Server trả `{plan: 'pro', status: 'trialing', trial_ends_at: '2026-12-19T…'}`. App hiện "CLB Smashers Q7 đã lên Pro", mở khoá tính năng, rồi về `club/club`.
  7. **iOS:** app gọi `transaction.finish()` sau khi server xác nhận. **Android:** server acknowledge (UC-12-03 bước 5). Client không tự acknowledge, trừ khi dùng đường dự phòng ở BR-12-07.
- **Luồng thay thế / ngoại lệ:**
  - A1. Thanh toán ở trạng thái **pending** (ví dụ thanh toán tại cửa hàng tiện lợi): server giữ `subscriptions.status='pending'`, chưa cấp Pro. Khi có RTDN `SUBSCRIPTION_PURCHASED` thì cập nhật. Nếu nhận `SUBSCRIPTION_PENDING_PURCHASE_CANCELED` thì chuyển `expired`.
  - A2. Người dùng huỷ hộp thoại (`USER_CANCELED`): xoá bản `pending`, không báo lỗi.
  - A3. Mất mạng sau khi store đã thu tiền nhưng trước khi gọi verify: lần mở app sau, `queryPurchasesAsync` hoặc `Transaction.updates` trả lại giao dịch, app gọi verify lại. RTDN cũng tự cấp Pro.
  - A4. Người mua dùng tài khoản store đã từng dùng thử: store tự bỏ offer dùng thử và tính tiền ngay. Paywall phải hiện đúng điều này nhờ `trial_eligible` (BR-12-03).
  - E1. CLB đã có Pro: `409 SUBSCRIPTION_ALREADY_ACTIVE`, không mở hộp thoại store.
  - E2. Không phải Chủ nhiệm: `403 PERMISSION_DENIED`.
  - E3. Verify thất bại vì `obfuscatedExternalProfileId` hoặc `appAccountToken` không khớp CLB đang mua: `422 PURCHASE_CLUB_MISMATCH`.
  - E4. Lỗi store (`ITEM_ALREADY_OWNED`): chạy khôi phục giao dịch (UC-12-05).
- **Hậu điều kiện:** `subscriptions` ở `trialing` hoặc `active`, `clubs.plan='pro'`, có audit `billing.subscribe`.
- **Quy tắc:** BR-12-01 … BR-12-08.
- **Màn hình:** `pages/billing/paywall.html` (sheet Google Play mô phỏng).
- **API:** `POST /clubs/{club_id}/billing/checkout`, `POST /billing/google/verify`, `POST /billing/apple/verify`.

### UC-12-03 · Xác thực giao dịch và cấp entitlement (P1)
- **Mô tả:** Server xác minh giao dịch với store rồi mới cấp Pro cho CLB. Bước này idempotent và an toàn với thứ tự sự kiện đến không đúng trình tự.
- **Actor:** Hệ thống, Store.
- **Kích hoạt:** verify từ app, RTDN hoặc ASN, hoặc job đối soát.
- **Luồng chính (Google Play):**
  1. Server gọi `GET purchases.subscriptionsv2.get(packageName, token)`.
  2. Server kiểm tra:
     - `lineItems[0].productId = 'club_pro'`;
     - `externalAccountIdentifiers.obfuscatedExternalProfileId = club_id`;
     - `obfuscatedExternalAccountId = HMAC(user_id)` của người gọi verify (với RTDN thì bỏ qua bước này);
     - `testPurchase` chỉ được chấp nhận ở môi trường staging.
  3. Server ánh xạ `subscriptionState` sang `subscriptions.status` theo bảng §6.1. Server lấy `expiryTime` cho `current_period_end`, `lineItems[0].autoRenewingPlan.autoRenewEnabled` cho `auto_renew`, và kiểm tra `offerDetails.offerId = 'trial-30d'` để xác định `trialing`.
  4. Server upsert `subscriptions` theo `purchase_token_hash = sha256(purchaseToken)` (UK). Nếu có `linkedPurchaseToken` (nâng hoặc hạ gói, mua lại) thì đóng bản ghi cũ.
  5. Nếu `acknowledgementState = ACKNOWLEDGEMENT_STATE_PENDING` thì server gọi `purchases.subscriptions.acknowledge`. Việc này **bắt buộc trong vòng 3 ngày**, quá hạn thì Google tự hoàn tiền và thu hồi.
  6. Server ghi `billing_events(source='verify', event_type, payload)`, tính lại `clubs.plan` (BR-12-10), ghi audit, rồi báo cho Chủ nhiệm và Thủ quỹ.
- **Luồng chính (App Store):**
  1. Server kiểm tra JWS `signedTransactionInfo`:
     - chuỗi x5c dẫn tới Apple Root CA G3;
     - `bundleId` đúng;
     - `productId ∈ {club_pro_monthly, club_pro_yearly}`;
     - `appAccountToken` ánh xạ đúng `club_id`.
  2. Server gọi App Store Server API `GET /inApps/v1/subscriptions/{originalTransactionId}` để lấy trạng thái nhóm gói (`status` 1 active, 2 expired, 3 billing retry, 4 grace, 5 revoked) và `renewalInfo`.
  3. Server upsert theo `original_transaction_id` (Đề xuất ERD P-02). Ánh xạ trạng thái theo §6.1. Dùng thử là `offerType = 1` (introductory offer).
  4. Không có bước acknowledge. App gọi `finish()` sau khi server trả 200.
- **Luồng thay thế / ngoại lệ:**
  - A1. Sự kiện đến sai thứ tự (ví dụ RTDN `RENEWED` đến trước `PURCHASED`): luôn lấy trạng thái mới nhất từ API của store, không áp delta theo từng sự kiện.
  - A2. Một purchase token được gửi cho CLB khác: `409 PURCHASE_TOKEN_IN_USE`.
  - A3. Acknowledge lỗi: job retry với backoff mỗi 15 phút. Nếu sau 48 giờ vẫn chưa acknowledge được thì cảnh báo vận hành.
  - E1. Store trả `404` hoặc token không hợp lệ: `422 PURCHASE_INVALID`, không cấp Pro.
  - E2. Chữ ký JWS sai: `422 SIGNATURE_INVALID`.
  - E3. Google API lỗi `5xx`: trả `503 STORE_UNAVAILABLE` cho app để app thử lại. RTDN sẽ bổ sung sau.
- **Hậu điều kiện:** mỗi CLB có tối đa 1 subscription còn hiệu lực (Đề xuất ERD P-03). `clubs.plan` khớp với subscription.
- **Quy tắc:** BR-12-05 … BR-12-12.
- **Màn hình:** không có. **API:** `POST /billing/google/verify`, `POST /billing/apple/verify`.

### UC-12-04 · Gia hạn, huỷ, hết hạn, ân hạn thanh toán (thông báo realtime từ store) (P1)
- **Mô tả:** Store báo các thay đổi vòng đời gói. Server cập nhật trạng thái và entitlement.
- **Actor:** Store, Hệ thống.
- **Kích hoạt:**
  - `POST /webhooks/google-play/rtdn` (Pub/Sub push);
  - `POST /webhooks/app-store/asn` (ASN v2).
- **Luồng chính:**
  1. **Xác thực:**
     - RTDN: header `Authorization: Bearer <OIDC JWT>`, kiểm tra chữ ký Google, `aud` = URL endpoint, `email` = service account Pub/Sub đã cấu hình.
     - ASN: kiểm tra JWS `signedPayload` bằng chuỗi x5c.
     - Sai thì trả `401`.
  2. **Khử trùng lặp:** theo `message.messageId` (RTDN) hoặc `notificationUUID` (ASN), lưu trong `billing_events.external_id` có ràng buộc UNIQUE (Đề xuất ERD P-04). Sự kiện trùng thì trả `200` và bỏ qua.
  3. **Giải mã:**
     - RTDN: `message.data` dạng base64, chứa `subscriptionNotification {notificationType, purchaseToken}`, hoặc `voidedPurchaseNotification`, hoặc `testNotification`.
     - ASN: `notificationType` và `subtype`.
  4. Server **gọi lại API của store** (như UC-12-03) để lấy trạng thái đầy đủ, rồi upsert. Server trả `200` trong vòng 10 giây (nếu chậm hơn, Pub/Sub sẽ gửi lại).
  5. Server tính lại `clubs.plan` và gửi thông báo theo bảng §8.
- **Bảng sự kiện → hành động:**

  | Google RTDN (`notificationType`) | App Store ASN v2 | `subscriptions.status` | Entitlement |
  |---|---|---|---|
  | `SUBSCRIPTION_PURCHASED` (4) | `SUBSCRIBED` (`INITIAL_BUY`, `RESUBSCRIBE`) | `trialing` hoặc `active` | Có |
  | `SUBSCRIPTION_RENEWED` (2) | `DID_RENEW` | `active`, đẩy `current_period_end` | Có |
  | `SUBSCRIPTION_RECOVERED` (1) | `DID_RENEW` (`BILLING_RECOVERY`) | `active` | Có lại |
  | `SUBSCRIPTION_IN_GRACE_PERIOD` (6) | `DID_FAIL_TO_RENEW` (`GRACE_PERIOD`) | `grace` | **Vẫn có**, kèm banner "Cập nhật phương thức thanh toán" |
  | `SUBSCRIPTION_ON_HOLD` (5) | `DID_FAIL_TO_RENEW` (không có subtype, đang billing retry) hoặc `GRACE_PERIOD_EXPIRED` | `on_hold` | **Mất** (xuống gói Miễn phí, dữ liệu giữ nguyên) |
  | `SUBSCRIPTION_CANCELED` (3) | `DID_CHANGE_RENEWAL_STATUS` (`AUTO_RENEW_DISABLED`) | `canceled`, `auto_renew=false` | Có tới `current_period_end` |
  | `SUBSCRIPTION_RESTARTED` (7) | `DID_CHANGE_RENEWAL_STATUS` (`AUTO_RENEW_ENABLED`) | quay về `active` hoặc `trialing` | Có |
  | `SUBSCRIPTION_EXPIRED` (13) | `EXPIRED` | `expired` | Mất |
  | `SUBSCRIPTION_REVOKED` (12), `voidedPurchaseNotification` | `REFUND`, `REVOKE` | `expired` (kèm cờ `revoked`) | Mất **ngay** |
  | `SUBSCRIPTION_PAUSED` (10) | (không có) | `paused` | Mất (P1 tắt tính năng pause) |
  | `SUBSCRIPTION_DEFERRED` (9) | `RENEWAL_EXTENDED` | giữ trạng thái, đẩy `current_period_end` | Có |
  | `SUBSCRIPTION_PENDING_PURCHASE_CANCELED` (20) | (không có) | `expired` | Không |
  | (gói năm thay gói tháng, có `linkedPurchaseToken`) | `DID_CHANGE_RENEWAL_PREF` | bản ghi cũ đóng, bản ghi mới `active` | Có |

- **Cấu hình store:**
  - Google Play: grace period 7 ngày, account hold 30 ngày.
  - App Store: bật Billing Grace Period 16 ngày.
- **Luồng thay thế / ngoại lệ:**
  - A1. Nhận sự kiện của token chưa có trong DB (verify từ app chưa chạy): tạo bản ghi từ dữ liệu store, map CLB qua `obfuscatedExternalProfileId` hoặc `appAccountToken`.
  - A2. `testNotification` hoặc ASN `TEST`: ghi `billing_events`, trả `200`, không xử lý tiếp.
  - E1. OIDC hoặc JWS sai: `401 WEBHOOK_SIGNATURE_INVALID`.
  - E2. Lỗi xử lý: trả `500` để Pub/Sub gửi lại (Google retry tối đa 7 ngày). Job đối soát hằng ngày bù các sự kiện bị lỡ.
- **Hậu điều kiện:** mỗi lần trạng thái đổi đều có 1 dòng `billing_events` và audit `billing.status_change`.
- **Quy tắc:** BR-12-09 … BR-12-14.
- **Màn hình:** banner ở `club/club`, `billing/paywall`. **API:** `POST /webhooks/google-play/rtdn`, `POST /webhooks/app-store/asn`.

### UC-12-05 · Khôi phục giao dịch (P1)
- **Mô tả:** Người mua cài lại app, đổi máy, hoặc thấy CLB không lên Pro dù đã trả tiền. Họ bấm "Khôi phục giao dịch" để server xác minh lại.
- **Actor:** Chủ nhiệm, hoặc người mua cũ (`billing.subscribe`).
- **Kích hoạt:** link "Khôi phục giao dịch" ở paywall.
- **Luồng chính:**
  1. **Android:** `queryPurchasesAsync(SUBS)` lấy các `purchaseToken` của tài khoản Google đang đăng nhập. **iOS:** `AppStore.sync()` rồi duyệt `Transaction.currentEntitlements`.
  2. App gửi từng token hoặc transaction tới `POST /billing/restore` với `{store, tokens[]}`.
  3. Server xác minh từng cái theo UC-12-03, xác định CLB qua `obfuscatedExternalProfileId` hoặc `appAccountToken`, upsert, rồi acknowledge nếu còn thiếu.
  4. Server trả danh sách `{club_id, club_name, status, current_period_end}`. App hiện "Đã khôi phục Pro cho CLB Smashers Q7 · hết hạn 19/12/2027".
- **Luồng thay thế / ngoại lệ:**
  - A1. Không tìm thấy giao dịch nào: hiện "Không có gói nào trên tài khoản Google Play này", kèm gợi ý kiểm tra đúng tài khoản store.
  - A2. Giao dịch thuộc CLB mà người dùng không còn là thành viên: vẫn khôi phục cho CLB đó, nhưng chỉ trả tên CLB, không trả dữ liệu nội bộ.
  - A3. Giao dịch cũ không có `obfuscatedExternalProfileId` (mua ngoài luồng app): trả `needs_club_selection`. Người dùng chọn CLB mình là Chủ nhiệm và CLB đó chưa có Pro, server gắn vào CLB này (một lần duy nhất).
  - E1. Token đã gắn với CLB khác: `409 PURCHASE_TOKEN_IN_USE`.
  - E2. Gọi quá 5 lần/giờ: `429 RATE_LIMITED`.
- **Hậu điều kiện:** `clubs.plan` đúng với trạng thái thực trên store.
- **Quy tắc:** BR-12-06, BR-12-08. **Màn hình:** `pages/billing/paywall.html`. **API:** `POST /billing/restore`.

### UC-12-06 · Giới hạn gói Miễn phí (20 thành viên, các tính năng Pro) (P1)
- **Mô tả:** Hệ thống áp giới hạn cho CLB gói Miễn phí và hiện banner nâng cấp.
- **Actor:** Hệ thống.
- **Kích hoạt:** mọi thao tác thêm thành viên, và mọi lần gọi API tính năng Pro.
- **Luồng chính:**
  1. **Đếm thành viên:** `member_count` = số `club_members` có `status='active'`, kể cả Chủ nhiệm. Không tính yêu cầu tham gia đang `pending`, khách vãng lai của buổi giao lưu, hay người đã rời CLB.
  2. **Chặn khi vượt giới hạn:** nếu CLB gói Miễn phí có `member_count ≥ 20`, mọi đường vào CLB đều bị chặn với `402 PLAN_MEMBER_LIMIT_REACHED`:
     - duyệt yêu cầu tham gia (UC-03-05);
     - chấp nhận lời mời trực tiếp;
     - vào CLB qua mã QR ở chế độ Mở (UC-10-04);
     - CLB ở chế độ Mở tự duyệt.
     Ví dụ Smashers Q7: 24/20, nên **không duyệt được Lê Mai Trang** cho tới khi nâng cấp.
  3. **Banner:** hiện "Gói Miễn phí đang dùng 24/20 thành viên. Đã vượt mức 4 người: thành viên mới không thể vào CLB cho tới khi nâng cấp." ở `club/members` và `club/club`. Chủ nhiệm có CTA dẫn tới paywall. Người khác chỉ thấy thông tin.
  4. **Tính năng Pro:** API tính năng Pro trả `402 PLAN_PRO_REQUIRED` kèm `details.feature`. App mở paywall. Các tính năng và hành vi khi CLB ở gói Miễn phí:

     | Tính năng | Hành vi trên gói Miễn phí |
     |---|---|
     | Thành viên | Tối đa 20 người |
     | Quỹ & VietQR tự đối soát (webhook) | Chỉ có QR và xác nhận thủ công. Xem F08 Q-02 |
     | Duyệt chi nhiều cấp (tuỳ chỉnh ngưỡng, hạn mức) | Áp quy tắc mặc định của CANON |
     | Nhật ký kiểm toán (xem, F04 UC-04-06 và UC-04-07) | Audit **vẫn ghi đầy đủ** (NFR-05). Chỉ màn xem bị khoá |
     | Giải nội bộ | Khoá |
     | Mã QR mời | Tối đa 2 mã còn hiệu lực cho mỗi CLB (xem Q-03) |
     | Xuất Excel/PDF (UC-08-14, UC-04-08) | Khoá |
     | BXH Elo | Chỉ có BXH tháng. Mùa và tất cả thời gian là Pro |

- **Luồng thay thế / ngoại lệ:**
  - A1. **Hạ cấp** (Pro → `expired` hoặc `on_hold`) khi CLB đang có hơn 20 người:
    - **không** xoá hay khoá thành viên hiện có;
    - chỉ chặn thành viên mới;
    - dữ liệu Pro (audit, giải đã tạo) được giữ ở chế độ chỉ đọc;
    - giải nội bộ đang diễn ra được chạy tiếp tới khi kết thúc;
    - mã QR vượt giới hạn bị tạm vô hiệu, mã mới nhất được giữ lại.
  - A2. CLB đã có hơn 20 người từ trước khi áp giới hạn (như Smashers Q7, 24 người): giữ nguyên các thành viên đó.
  - E1. Nhiều người duyệt đồng thời khi CLB có 19 người: khoá hàng `clubs` (`FOR UPDATE`) khi duyệt. Người thứ 21 nhận `402 PLAN_MEMBER_LIMIT_REACHED`.
- **Hậu điều kiện:** gói Miễn phí không bao giờ có thêm thành viên khi đã đạt 20.
- **Quy tắc:** BR-12-15 … BR-12-19.
- **Màn hình:** banner ở `pages/club/members.html`, `pages/club/club.html`. Paywall `pages/billing/paywall.html`.
- **API:** áp dụng chung (middleware `require_plan('pro', feature)`), `GET /clubs/{club_id}/billing`.

---

## 4. Quy tắc nghiệp vụ

| ID | Quy tắc | Lý do |
|---|---|---|
| BR-12-01 | Giá và tính năng theo CANON: 149.000 ₫/tháng, 1.490.000 ₫/năm, dùng thử 30 ngày. Giá hiển thị luôn lấy từ store (`formattedPrice`) | Store quyết định giá theo quốc gia và thuế |
| BR-12-02 | Chỉ Chủ nhiệm đương nhiệm được mua cho CLB. Mỗi CLB có **tối đa 1 subscription còn hiệu lực** (`trialing`, `active`, `grace`, `on_hold`, `paused`). Thử mua thêm trả `SUBSCRIPTION_ALREADY_ACTIVE` | Tránh một CLB bị trả tiền 2 lần |
| BR-12-03 | Mỗi CLB được dùng thử **1 lần**. Server tính `trial_eligible = false` nếu CLB từng có subscription ở `trialing`. Store còn giới hạn thêm theo tài khoản người mua (Google: mỗi tài khoản được dùng offer 1 lần) | Chống lạm dụng bằng cách tạo CLB mới để dùng thử tiếp |
| BR-12-04 | Google Play: 1 subscription product `club_pro` gồm 2 base plan `monthly` (P1M, tự gia hạn) và `yearly` (P1Y), mỗi base plan có offer `trial-30d` (giai đoạn miễn phí P30D, điều kiện "chưa từng dùng"). App Store: subscription group "CLB Pro" gồm `club_pro_monthly` và `club_pro_yearly`, introductory offer miễn phí 1 tháng | Theo mô hình Play Billing Library 5+ và StoreKit 2 |
| BR-12-05 | Mọi giao dịch đều được xác minh ở server: Google `purchases.subscriptionsv2.get`, Apple JWS và App Store Server API. Server không tin trạng thái do client gửi | Chống giả giao dịch |
| BR-12-06 | Liên kết giao dịch với CLB: Android dùng `obfuscatedAccountId = HMAC-SHA256(server_secret, user_id)` và `obfuscatedProfileId = club_id`. iOS dùng `appAccountToken` là UUID lưu ở `subscriptions`. Không gửi số điện thoại hay email lên store | NĐ 13/2023, Play policy không cho PII |
| BR-12-07 | Android: subscription phải được **acknowledge trong 3 ngày**, nếu không Google tự hoàn tiền. Server acknowledge ngay khi xác minh xong. Nếu server lỗi liên tục quá 48 giờ, client được phép acknowledge làm đường dự phòng | Yêu cầu của Play Billing |
| BR-12-08 | Một `purchaseToken` hoặc `originalTransactionId` chỉ gắn với 1 CLB (`purchase_token_hash` UK). Sau khi gắn thì không chuyển sang CLB khác | Entitlement theo CLB |
| BR-12-09 | Webhook store xác thực bắt buộc: RTDN dùng OIDC JWT (`aud`, `email` của service account), ASN dùng chuỗi x5c tới Apple Root CA G3. Khử trùng lặp theo `messageId` hoặc `notificationUUID` | Chống giả mạo, idempotent |
| BR-12-10 | `clubs.plan = 'pro'` khi có subscription với `status ∈ {trialing, active, grace}`, **hoặc** `status='canceled'` và `current_period_end > now`. Các trường hợp còn lại là `'free'`. Giá trị này được tính lại sau mỗi sự kiện và mỗi giờ (cho trường hợp `canceled` hết hạn) | ERD: `clubs.plan` là cache từ `subscriptions` |
| BR-12-11 | RTDN và ASN chỉ là tín hiệu. Trạng thái cuối luôn lấy từ API store tại thời điểm xử lý | Sự kiện có thể đến sai thứ tự |
| BR-12-12 | Ân hạn thanh toán (`grace`) vẫn giữ Pro. Account hold (`on_hold`) mất Pro nhưng giữ toàn bộ dữ liệu. Khi `RECOVERED` thì có Pro lại ngay | Hướng dẫn của Google: grace giữ quyền, hold thì không |
| BR-12-13 | Hoàn tiền hoặc thu hồi (`REVOKED`, `REFUND`, voided purchase) làm mất Pro **ngay lập tức** và ghi audit | Tiền đã được trả lại |
| BR-12-14 | Job đối soát hằng ngày gọi API store cho mọi subscription chưa `expired`. Trạng thái lệch thì sửa và ghi `billing_events(source='verify')` | Bù sự kiện bị lỡ |
| BR-12-15 | Gói Miễn phí: tối đa 20 thành viên `active`. Chặn ở **mọi** đường thêm thành viên | CANON |
| BR-12-16 | Không bao giờ tự xoá hay khoá thành viên khi CLB vượt giới hạn hoặc hạ cấp. Chỉ chặn thành viên mới | Prototype: "thành viên mới không thể vào CLB" |
| BR-12-17 | Hạ cấp: dữ liệu Pro chuyển sang chỉ đọc hoặc khoá. Không xoá dữ liệu. Nâng cấp lại thì dùng được ngay | Giữ niềm tin |
| BR-12-18 | Audit log luôn được ghi trên mọi gói. Gói Pro chỉ mở màn xem và xuất | NFR-05 là yêu cầu an ninh, không phải tính năng bán |
| BR-12-19 | Danh sách tính năng Pro do server cấu hình (`plan_features`). Client không hard-code | Đổi gói không cần ra bản app mới |
| BR-12-20 | Paywall phải hiện rõ: giá sau thời gian dùng thử, ngày bắt đầu trừ tiền (19/12/2026), "Huỷ bất cứ lúc nào", và link điều khoản cùng chính sách quyền riêng tư | Play Subscriptions policy, App Store 3.1.2 |
| BR-12-21 | **Người mua rời CLB, bị mời ra, hoặc xoá tài khoản:** entitlement của CLB **giữ tới `current_period_end`** vì đã được trả tiền. Trước khi rời, app cảnh báo: "Bạn đang trả gói Pro cho CLB Smashers Q7. Gói sẽ tiếp tục gia hạn trên tài khoản Google Play của bạn." Người mua chọn một trong hai: (a) huỷ gia hạn (Android: server gọi `purchases.subscriptions.cancel`; iOS: mở trang Manage Subscriptions), hoặc (b) vẫn tiếp tục trả. Khi gói hết hạn, Chủ nhiệm hiện tại mua gói mới | Store subscription gắn với tài khoản store, không chuyển nhượng được |
| BR-12-22 | **Chuyển giao Chủ nhiệm (UC-03-12):** subscription và người mua giữ nguyên. Chủ nhiệm mới thấy "Pro · thanh toán bởi Minh Hoàng · gia hạn 19/12/2027" nhưng không quản lý được gói. Khi gói ở `canceled`, `on_hold` hoặc `expired`, Chủ nhiệm mới được mua gói mới (BR-12-23). Trong luồng chuyển giao, cả hai bên đều được thông báo về gói | Không chuyển được token store giữa các tài khoản |
| BR-12-23 | Được mua gói mới khi gói cũ của CLB đang `canceled` mà còn thời hạn. Gói mới bắt đầu ngay, không cộng dồn thời gian còn lại. Paywall cảnh báo "Gói hiện tại còn 42 ngày, sẽ không được cộng dồn" | Store không hỗ trợ chuyển thời hạn còn lại giữa 2 tài khoản |
| BR-12-24 | Xoá tài khoản (UC-02-08) khi đang là người mua: bắt buộc qua màn cảnh báo BR-12-21. Store **không** tự huỷ gia hạn khi tài khoản app bị xoá | Tránh người dùng vẫn bị trừ tiền ngoài ý muốn |

---

## 5. Trạng thái & luồng

### 5.1 `subscriptions.status`
```mermaid
stateDiagram-v2
  [*] --> pending: Tạo checkout hoặc thanh toán đang chờ
  pending --> trialing: Mua kèm offer dùng thử 30 ngày
  pending --> active: Mua không dùng thử
  pending --> expired: Huỷ thanh toán đang chờ
  trialing --> active: Hết dùng thử, trừ tiền thành công
  trialing --> canceled: Tắt tự gia hạn trong thời gian dùng thử
  active --> active: Gia hạn kỳ mới
  active --> grace: Trừ tiền thất bại
  grace --> active: Khôi phục thanh toán
  grace --> on_hold: Hết grace 7 ngày
  on_hold --> active: Khôi phục thanh toán
  on_hold --> expired: Hết account hold 30 ngày
  active --> canceled: Người mua tắt tự gia hạn
  canceled --> active: Bật lại tự gia hạn
  canceled --> expired: Tới current_period_end
  active --> paused: Tạm dừng, tắt ở P1
  paused --> active: Hết tạm dừng
  active --> expired: Hoàn tiền hoặc thu hồi
  trialing --> expired: Hoàn tiền hoặc thu hồi
  expired --> [*]
```
Entitlement Pro có ở các trạng thái `trialing`, `active`, `grace`, và `canceled` khi còn thời hạn (BR-12-10).

### 5.2 Sequence: mua qua Google Play Billing
```mermaid
sequenceDiagram
  autonumber
  actor MH as Minh Hoàng
  participant App
  participant API
  participant GP as Google Play
  participant PS as Cloud Pub/Sub
  MH->>App: Chọn gói năm, dùng thử 30 ngày
  App->>API: POST /clubs/{id}/billing/checkout
  API-->>App: obfuscatedAccountId, obfuscatedProfileId bằng club_id
  App->>GP: launchBillingFlow club_pro yearly offer trial-30d
  GP-->>MH: Hộp thoại Google Play, trừ tiền từ 19/12/2026
  MH->>GP: Xác nhận đăng ký
  GP-->>App: onPurchasesUpdated purchaseToken
  App->>API: POST /billing/google/verify
  API->>GP: purchases.subscriptionsv2.get
  GP-->>API: ACTIVE, offerId trial-30d, ACKNOWLEDGEMENT_STATE_PENDING
  API->>API: Kiểm tra productId, club_id, upsert subscriptions trialing
  API->>GP: purchases.subscriptions.acknowledge
  API-->>App: plan pro, trial_ends_at 19/12/2026
  App-->>MH: CLB Smashers Q7 đã lên Pro
  GP->>PS: RTDN SUBSCRIPTION_PURCHASED
  PS->>API: POST /webhooks/google-play/rtdn kèm OIDC token
  API->>API: Xác thực OIDC, khử trùng lặp theo messageId
  API->>GP: subscriptionsv2.get để lấy trạng thái mới nhất
  API-->>PS: 200
  Note over GP,API: 19/12/2026 trừ tiền thất bại thì RTDN IN_GRACE_PERIOD, Pro vẫn giữ
```

### 5.3 Sequence: App Store (StoreKit 2 và ASN v2)
```mermaid
sequenceDiagram
  autonumber
  actor MH as Chủ nhiệm
  participant App
  participant API
  participant AS as App Store
  App->>API: POST /clubs/{id}/billing/checkout store app_store
  API-->>App: appAccountToken UUID
  App->>AS: product.purchase với appAccountToken
  AS-->>App: Transaction JWS đã xác minh
  App->>API: POST /billing/apple/verify signed_transaction
  API->>API: Kiểm tra chuỗi x5c, bundleId, productId, token
  API->>AS: GET /inApps/v1/subscriptions/{originalTransactionId}
  AS-->>API: status 1 active, renewalInfo
  API-->>App: plan pro
  App->>App: transaction.finish
  AS->>API: POST /webhooks/app-store/asn signedPayload DID_RENEW
  API->>API: Kiểm tra JWS, khử trùng lặp theo notificationUUID
  API-->>AS: 200
```

---

## 6. Dữ liệu

### 6.1 Ánh xạ trạng thái store → `subscription_status`
| Google `subscriptionState` | Apple `status` (Server API) | `subscriptions.status` |
|---|---|---|
| `SUBSCRIPTION_STATE_PENDING` | — | `pending` (Đề xuất ERD P-01) |
| `SUBSCRIPTION_STATE_ACTIVE` + offer `trial-30d` đang trong giai đoạn miễn phí | 1 + `offerType=1` | `trialing` |
| `SUBSCRIPTION_STATE_ACTIVE` | 1 | `active` |
| `SUBSCRIPTION_STATE_IN_GRACE_PERIOD` | 4 | `grace` |
| `SUBSCRIPTION_STATE_ON_HOLD` | 3 (billing retry) | `on_hold` |
| `SUBSCRIPTION_STATE_PAUSED` | — | `paused` |
| `SUBSCRIPTION_STATE_CANCELED` | 1 + `autoRenewStatus=0` | `canceled` |
| `SUBSCRIPTION_STATE_EXPIRED`, `SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED` | 2, 5 | `expired` |

### 6.2 Ví dụ bản ghi (CANON)
| Cột | Giá trị |
|---|---|
| `subscriptions.club_id` | CLB Smashers Q7 |
| `purchaser_id` | Minh Hoàng |
| `store` | `google_play` |
| `product_id` | `club_pro` (base plan `yearly`, offer `trial-30d`, xem P-02) |
| `status` | `trialing` |
| `trial_ends_at` | 2026-12-19 |
| `current_period_end` | 2026-12-19, sau lần gia hạn đầu là 2027-12-19 |
| `auto_renew` | `true` |
| `clubs.plan` | `pro` |

### 6.3 Đề xuất bổ sung ERD
| ID | Đề xuất | Lý do |
|---|---|---|
| P-01 | Thêm `pending` vào enum `subscription_status` | Google có `SUBSCRIPTION_STATE_PENDING`. Checkout tạo bản ghi trước khi mua |
| P-02 | `subscriptions`: thêm `base_plan_id`, `offer_id`, `original_transaction_id` (Apple, UK theo store), `app_account_token uuid`, `obfuscated_account_id`, `linked_purchase_token_hash`, `acknowledged_at`, `revoked_at`, `canceled_reason`, `price_amount_micros`, `currency` | ERD có `product_id 'club_pro_yearly'` là mô hình cũ. Play Billing 5+ dùng 1 product kèm các base plan |
| P-03 | Partial unique `subscriptions(club_id) WHERE status IN ('pending','trialing','active','grace','on_hold','paused')` | BR-12-02 |
| P-04 | `billing_events`: thêm `external_id text` (`messageId` hoặc `notificationUUID`), `UNIQUE(source, external_id)`, `processed_at`, `error`. Cho phép `subscription_id` NULL (sự kiện đến trước verify) | Khử trùng lặp |
| P-05 | Bảng `plan_features(plan, feature_key, limit_value)` | BR-12-19, ví dụ `members.max = 20`, `invites.active_max = 2` |
| P-06 | `clubs`: thêm `trial_used_at timestamptz` | BR-12-03, không phải quét lịch sử |

---

## 7. API

| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/clubs/{club_id}/billing` | `billing.view` | Gói, số thành viên và giới hạn, `trial_eligible`, subscription, người mua | `PERMISSION_DENIED` |
| POST | `/clubs/{club_id}/billing/checkout` | `billing.subscribe` | Tạo `pending`, trả ID ẩn danh để gắn vào giao dịch | `SUBSCRIPTION_ALREADY_ACTIVE`, `PERMISSION_DENIED` |
| POST | `/billing/google/verify` | đã đăng nhập (người mua) | Xác minh `purchaseToken`, cấp Pro, acknowledge | `PURCHASE_INVALID`, `PURCHASE_CLUB_MISMATCH`, `PURCHASE_TOKEN_IN_USE`, `STORE_UNAVAILABLE` |
| POST | `/billing/apple/verify` | đã đăng nhập (người mua) | Xác minh JWS transaction | `SIGNATURE_INVALID`, `PURCHASE_CLUB_MISMATCH`, `PURCHASE_TOKEN_IN_USE` |
| POST | `/billing/restore` | `billing.subscribe` | Khôi phục danh sách giao dịch | `PURCHASE_TOKEN_IN_USE`, `RATE_LIMITED` |
| POST | `/clubs/{club_id}/billing/cancel-renewal` | **người mua** | Android: gọi `purchases.subscriptions.cancel`. iOS: trả link Manage Subscriptions | `NOT_PURCHASER`, `STORE_UNAVAILABLE` |
| POST | `/webhooks/google-play/rtdn` | **OIDC JWT** của Pub/Sub (`aud`, `email`) | Nhận RTDN | `401 WEBHOOK_SIGNATURE_INVALID` |
| POST | `/webhooks/app-store/asn` | **JWS x5c** (Apple Root CA G3) | Nhận ASN v2 | `401 WEBHOOK_SIGNATURE_INVALID` |
| (chung) | mọi API tính năng Pro | middleware `require_plan` | Chặn khi CLB gói Miễn phí | `402 PLAN_PRO_REQUIRED` (`details.feature`), `402 PLAN_MEMBER_LIMIT_REACHED` (`details.limit=20`, `details.count=24`) |

---

## 8. Thông báo & sự kiện

| Sự kiện (`notifications.type`, category `system`) | Người nhận | Nội dung mẫu |
|---|---|---|
| `pro_activated` | Chủ nhiệm, Thủ quỹ, Ban chuyên môn | "CLB Smashers Q7 đã lên Pro. Dùng thử tới 19/12/2026" |
| `trial_ending` (D−3) | Người mua | "Dùng thử kết thúc 19/12. Sau đó 1.490.000 ₫/năm" |
| `payment_grace` | Người mua, Chủ nhiệm | "Google Play chưa trừ được tiền. Cập nhật phương thức thanh toán trong 7 ngày để giữ Pro" |
| `pro_on_hold` / `pro_expired` | Người mua, Chủ nhiệm | "CLB đã về gói Miễn phí. Dữ liệu vẫn được giữ" |
| `pro_canceled` | Chủ nhiệm (nếu không phải người mua) | "Gói Pro sẽ dừng vào 19/12/2027 vì đã tắt tự gia hạn" |
| `pro_revoked` | Người mua, Chủ nhiệm | "Gói Pro đã bị thu hồi do hoàn tiền" |
| `member_limit_blocked` | Chủ nhiệm | "Lê Mai Trang chưa vào được CLB: đã đủ 20 thành viên của gói Miễn phí" |
| `purchaser_leaving` | Người mua | Cảnh báo theo BR-12-21 |

**Sự kiện realtime:** `club.plan_changed`. App mở hoặc khoá tính năng ngay, không cần khởi động lại.

---

## 9. Trường hợp biên & NFR riêng

| # | Tình huống | Xử lý |
|---|---|---|
| EC-01 | Hai Chủ nhiệm (trước và sau chuyển giao) cùng bấm mua | Partial unique (P-03) và khoá theo `club_id` khi checkout. Người đến sau nhận `SUBSCRIPTION_ALREADY_ACTIVE` |
| EC-02 | Người mua đổi tài khoản Google trên máy | Khôi phục giao dịch bằng tài khoản cũ mới thấy gói. App giải thích rõ điều này |
| EC-03 | CLB bị xoá mềm (`clubs.deleted_at`) khi đang có Pro | Chặn xoá CLB cho tới khi người mua tắt tự gia hạn. Hoặc server gọi cancel (Android) sau khi người mua xác nhận |
| EC-04 | Đổi gói tháng sang gói năm | Android: `SubscriptionUpdateParams` với chế độ `CHARGE_PRORATED_PRICE`, có `linkedPurchaseToken`. iOS: cùng subscription group nên Apple tự xử lý. Server đóng bản ghi cũ |
| EC-05 | Người mua dùng thử ở CLB A, sau đó mua cho CLB B | Google không cho tài khoản đó dùng thử lần nữa, nên CLB B bị tính tiền ngay. Paywall của CLB B phải hiện giá thật, không hiện "Dùng thử" |
| EC-06 | Đồng hồ thiết bị sai giờ | Entitlement tính ở server theo `current_period_end` |
| EC-07 | Sandbox hoặc test purchase lọt vào production | Từ chối `testPurchase` và môi trường `Sandbox` ở production. Chỉ chấp nhận ở staging |

**NFR riêng:**
- **NFR-12-01:** webhook phản hồi dưới 2 giây ở p95. Pub/Sub cần dưới 10 giây.
- **NFR-12-02:** service account Google và khoá App Store API lưu trong secret manager, không đưa vào repo (CLAUDE.md).
- **NFR-12-03:** từ lúc mua thành công đến lúc mở khoá Pro dưới 5 giây ở p95.
- **NFR-12-04:** mọi thay đổi `clubs.plan` đều có audit, kèm nguồn thay đổi (`verify`, `rtdn`, `asn`, `reconcile`).

---

## 10. Tiêu chí chấp nhận
F12 không có UC P0. Dưới đây là tiêu chí cho từng UC P1.

**UC-12-01 Paywall**
- *KB1:* **Given** Smashers Q7 dùng gói Miễn phí, có 24 thành viên, chưa từng dùng thử **When** Minh Hoàng mở paywall **Then** thấy "24/20 thành viên", gói năm được chọn sẵn, CTA "Dùng thử miễn phí 30 ngày", và dòng "Sau đó 1.490.000 ₫/năm từ 19/12/2026".
- *KB2:* **Given** Tuấn Kiệt (Ban chuyên môn) **When** mở paywall **Then** không có nút mua, chỉ có "Đề nghị Chủ nhiệm nâng cấp".

**UC-12-02 Mua / dùng thử**
- *KB1:* **Given** Minh Hoàng hoàn tất mua gói năm có dùng thử **When** app gọi verify **Then** `subscriptions.status='trialing'`, `trial_ends_at` = 19/12/2026, `clubs.plan='pro'`, và Lê Mai Trang duyệt vào được.
- *KB2:* **Given** CLB đã có Pro `active` **When** gọi checkout **Then** nhận `409 SUBSCRIPTION_ALREADY_ACTIVE` và không mở hộp thoại store.
- *KB3:* **Given** người dùng huỷ hộp thoại store **When** quay về app **Then** gói vẫn Miễn phí, không có thông báo lỗi.

**UC-12-03 Xác thực & cấp entitlement**
- *KB1:* **Given** `purchaseToken` hợp lệ có `obfuscatedExternalProfileId` = Smashers Q7 **When** verify **Then** server acknowledge thành công và `acknowledged_at` có giá trị.
- *KB2:* **Given** token hợp lệ nhưng `obfuscatedExternalProfileId` là CLB Phú Mỹ Hưng **When** verify cho Smashers Q7 **Then** nhận `422 PURCHASE_CLUB_MISMATCH` và không cấp Pro.
- *KB3:* **Given** token đã gắn với Smashers Q7 **When** gửi verify cho CLB khác **Then** nhận `409 PURCHASE_TOKEN_IN_USE`.

**UC-12-04 Vòng đời gói**
- *KB1:* **Given** subscription `active` **When** nhận RTDN `SUBSCRIPTION_IN_GRACE_PERIOD` **Then** `status='grace'`, `clubs.plan` vẫn là `pro`, người mua nhận `payment_grace`.
- *KB2:* **Given** subscription `grace` **When** nhận `SUBSCRIPTION_ON_HOLD` **Then** `clubs.plan='free'`, và màn audit trả `402 PLAN_PRO_REQUIRED`.
- *KB3:* **Given** cùng một `messageId` được gửi 2 lần **When** xử lý **Then** chỉ có 1 dòng `billing_events`, cả 2 lần đều trả 200.
- *KB4:* **Given** OIDC token có `aud` sai **When** gọi webhook **Then** nhận `401` và không có `billing_events`.
- *KB5:* **Given** `canceled` với `current_period_end` = 19/12/2027 **When** hôm nay là 01/12/2027 **Then** vẫn là `pro`. Sau 19/12/2027 thì là `free`.

**UC-12-05 Khôi phục**
- *KB1:* **Given** Minh Hoàng cài lại app, gói năm còn hạn **When** bấm "Khôi phục giao dịch" **Then** thấy "Đã khôi phục Pro cho CLB Smashers Q7".
- *KB2:* **Given** tài khoản Google không có gói nào **When** khôi phục **Then** thấy thông báo không tìm thấy, `clubs.plan` không đổi.

**UC-12-06 Giới hạn gói Miễn phí**
- *KB1:* **Given** Smashers Q7 dùng gói Miễn phí có 24 thành viên **When** Minh Hoàng duyệt Lê Mai Trang **Then** nhận `402 PLAN_MEMBER_LIMIT_REACHED`, 24 thành viên hiện có không bị ảnh hưởng.
- *KB2:* **Given** Phú Mỹ Hưng dùng gói Miễn phí có 12 thành viên **When** duyệt 1 người **Then** thành công, còn 13/20.
- *KB3:* **Given** CLB đang Pro có 24 người **When** gói chuyển `expired` **Then** không ai bị xoá, và banner 24/20 hiện lại.

---

## 11. Câu hỏi mở

| ID | Câu hỏi | Đề xuất tạm |
|---|---|---|
| Q-01 | **Mâu thuẫn với F08 và README:** paywall xếp "Quỹ & VietQR tự đối soát" và "Duyệt chi nhiều cấp" vào Pro, trong khi đây là P0 MVP (UC-08-03, UC-08-06). CLB Smashers Q7 đang ở gói Miễn phí nhưng vẫn dùng các tính năng này | Gói Miễn phí: QR và xác nhận thủ công, cùng quy tắc ≥ 2.000.000 cần 2 người (vì là quy tắc an toàn). Pro: webhook tự đối soát, tuỳ chỉnh ngưỡng. Cần PO chốt (F08 Q-02) |
| Q-02 | CANON chỉ nói "thanh toán qua Google Play Billing", nhưng USE-CASES UC-12-02 có cả App Store. iOS có phát hành cùng đợt P1 không? Apple không có giá đúng 149.000 ₫ hay 1.490.000 ₫, và introductory offer của Apple là "1 tháng" chứ không phải "30 ngày" | Chọn price point gần nhất trên App Store, ghi chú chênh lệch. Thời gian dùng thử trên iOS là 1 tháng |
| Q-03 | "Mã QR mời: giới hạn" trên gói Miễn phí là bao nhiêu? | 2 mã còn hiệu lực mỗi CLB, không giới hạn số lượt dùng |
| Q-04 | Có bật tạm dừng (pause) gói trên Google Play không? | Tắt ở P1 |
| Q-05 | Ngưỡng 20 thành viên tính cả Chủ nhiệm, và có tính khách vãng lai không? | Tính Chủ nhiệm, không tính khách |
| Q-06 | Smashers Q7 đang ở gói Miễn phí với 24 người (vượt 20). Đây là dữ liệu cũ, hay là quy tắc "giữ nguyên thành viên khi vượt giới hạn"? | Giữ nguyên (BR-12-16) |
| Q-07 | Khi người mua rời CLB, server có **tự** huỷ gia hạn (Android) không, hay phải hỏi người mua? | Bắt buộc hỏi người mua (BR-12-21). Không tự huỷ |
| Q-08 | BXH "Cơ bản" và "Đầy đủ" khác nhau thế nào? | Cơ bản: BXH tháng. Đầy đủ: thêm mùa, tất cả thời gian, lịch sử |
