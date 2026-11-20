# F09 · Bảng tin & cộng đồng

> **Ưu tiên:** P1 (toàn bộ module).
> Liên kết: [README](../README.md) · [USE-CASES §F09](../USE-CASES.md#f09--bảng-tin--cộng-đồng) · [ERD §9 Cộng đồng](../ERD.md#9-cộng-đồng-mời-thông-báo-gói-pro-kiểm-toán) · [CANON · Bảng tin](../../design/CANON.md) · [IA](../../design/IA.md) · [Phân tích màn 03-court-feed](../../design/screens/03-court-feed.md)
> Số liệu ví dụ lấy theo CANON (CLB Smashers Q7, Thứ Năm 19/11/2026).

---

## 1. Mục tiêu & phạm vi

**Mục tiêu.** Mỗi CLB có một bảng tin riêng để thay nhóm chat Zalo:
- chia sẻ khoảnh khắc (ảnh, video pha cầu) gắn với trận đã xác nhận Elo;
- đăng thông báo chính thức và ghim lên đầu;
- tìm kèo, hỏi đáp;
- tương tác bằng 4 cảm xúc thống nhất (👍 Thích · 🔥 Cháy · 🏸 Đỉnh · 😂 Haha) và bình luận 2 cấp.

**Trong phạm vi:**
- xem và lọc bảng tin theo loại bài (`moment`, `announcement`, `find_partner`, `qa`);
- đăng bài có ảnh hoặc video (upload trực tiếp lên object storage qua presigned URL, transcode HLS);
- gắn trận, gắn sân, gắn bạn;
- cảm xúc, bình luận, ghim bài;
- sửa, xoá, ẩn bài;
- báo cáo nội dung và kiểm duyệt.

**Ngoài phạm vi (theo README và CANON):**
- Story 24h (P2, prototype ghi "Sắp có");
- đo tốc độ smash bằng AI (prototype ghi "Ngoài phạm vi bản đầu");
- chat;
- theo dõi (follow) cá nhân ngoài CLB;
- tải video gốc;
- bình chọn (poll) trong bài Hỏi đáp (xem Q-03).

**Phụ thuộc:**
- F03: thành viên CLB;
- F04: quyền và kiểm duyệt;
- F06: trận đã `confirmed` để gắn vào bài;
- F07: sân;
- F08: `standing` của thành viên;
- F11: thông báo;
- F02: chặn người dùng (`user_blocks`) và báo cáo (`reports`).

---

## 2. Actor & quyền

| Permission key | Mô tả | Khách | Thành viên | Ban chuyên môn | Thủ quỹ | Chủ nhiệm |
|---|---|:-:|:-:|:-:|:-:|:-:|
| `feed.view` | Xem bảng tin CLB (bài `club` và `public`) | ✗ (chỉ bài `public` qua Khám phá) | ✓ | ✓ | ✓ | ✓ |
| `feed.post` | Đăng bài `moment`, `find_partner`, `qa` | ✗ | ✓ | ✓ | ✓ | ✓ |
| `feed.announce` | Đăng bài `announcement`, gửi push "Báo cho thành viên" | ✗ | ✗ | ✓ | ✗ | ✓ |
| `feed.react` | Thả cảm xúc | ✗ | ✓ | ✓ | ✓ | ✓ |
| `feed.comment` | Bình luận và trả lời | ✗ | ✓ | ✓ | ✓ | ✓ |
| `feed.pin` | Ghim hoặc bỏ ghim bài | ✗ | ✗ | ✓ | ✗ | ✓ |
| `feed.moderate` | Ẩn hoặc hiện bài và bình luận vi phạm, xử lý báo cáo | ✗ | ✗ | ✗ | ✗ | ✓ |
| `report.create` | Báo cáo bài, bình luận, người dùng | ✗ | ✓ | ✓ | ✓ | ✓ |

**Ghi chú:**
- Tác giả luôn được sửa và xoá bài, bình luận của chính mình. Đây là quyền sở hữu, không cần permission key.
- Thành viên đang `restricted` (F08 BR-08-32) mặc định bị tắt `feed.post` và `feed.comment`. Họ vẫn xem được và vẫn thả cảm xúc được. Trong thời gian ân hạn, hai quyền này được mở lại (theo prototype `debt-grace`).
- Ngoài các actor trên còn có **Hệ thống kiểm duyệt**: quét tự động văn bản và ảnh, cùng **Worker media**: transcode video, tạo thumbnail.

---

## 3. Use case chi tiết

### UC-09-01 · Xem bảng tin CLB (lọc theo loại) (P1)
- **Mô tả:** Thành viên xem các bài của CLB. Bài ghim nằm trên cùng, các bài còn lại xếp mới nhất trước. Có thể lọc theo loại bài.
- **Actor:** Thành viên (`feed.view`).
- **Tiền điều kiện:** là thành viên `active` của CLB.
- **Kích hoạt:** CLB → tab con "Bảng tin".
- **Luồng chính:**
  1. App gọi `GET /clubs/{club_id}/feed?type=all&cursor=&limit=20`.
  2. Server trả về:
     - tối đa 3 bài ghim (`pinned=true`), xếp theo thời điểm ghim giảm dần, nằm ở trang đầu;
     - sau đó là các bài `published` của CLB, xếp theo `created_at` giảm dần, phân trang bằng cursor `(created_at, id)`.
  3. Mỗi bài gồm:
     - tác giả, kèm vai trò và hạng Elo;
     - loại bài, nội dung;
     - media (thumbnail, HLS URL);
     - thẻ trận (nếu có);
     - tổng cảm xúc và cảm xúc của tôi;
     - số bình luận.
     Ví dụ (CANON): bài ghim của Minh Hoàng "Giải nội bộ tháng 12: đăng ký trước 30/11"; bài video 9 giây của Bích Phương gắn trận 18/11 với **24 lượt thích** (👍 12 · 🔥 7 · 🏸 4 · 😂 1) và **6 bình luận**.
  4. Bộ lọc: Tất cả · Khoảnh khắc · Thông báo · Tìm kèo · Hỏi đáp. Bộ lọc tương ứng `type=moment|announcement|find_partner|qa`. Khi lọc, bài ghim chỉ hiện nếu cùng loại.
  5. Video tự phát không tiếng khi hiện ≥ 60% trên màn hình. Nếu thiết bị bật tiết kiệm dữ liệu thì không tự phát.
  6. Khi cuộn hết các bài trong 7 ngày, app hiện "Bạn đã xem hết bài trong tuần" và vẫn cho tải tiếp các bài cũ hơn.
- **Luồng thay thế / ngoại lệ:**
  - A1. Không có bài ở mục đang lọc: hiện empty state "Chưa có bài ở mục này" với nút "Viết bài đầu tiên".
  - A2. Bài của người mà tôi chặn, hoặc người đã chặn tôi (`user_blocks`): server lọc bỏ.
  - A3. Bài có video chưa `ready`: chỉ tác giả thấy, kèm nhãn "Đang xử lý video". Người khác chưa thấy bài cho tới khi media `ready` (BR-09-12).
  - A4. Bài đang `hidden`: chỉ tác giả và người có `feed.moderate` thấy, kèm nhãn "Đã bị ẩn".
  - A5. Khách hoặc người ngoài CLB xem bài `public` qua Khám phá: `GET /feed/public?club_id=`. Họ không được bình luận hay thả cảm xúc nếu chưa là thành viên.
  - E1. Không phải thành viên mà gọi feed CLB: `403 FEED_FORBIDDEN`.
  - E2. Cursor sai: `400 INVALID_CURSOR`.
- **Hậu điều kiện:** không đổi dữ liệu.
- **Quy tắc:** BR-09-01 … BR-09-04, BR-09-12.
- **Màn hình:** `pages/club/feed.html` (`/clubs/:id/feed`).
- **API:** `GET /clubs/{club_id}/feed`, `GET /feed/public`.

### UC-09-02 · Đăng bài (ảnh / video, gắn trận / sân / bạn) (P1)
- **Mô tả:** Thành viên soạn bài, chọn loại bài, đính kèm tối đa 10 ảnh **hoặc** 1 video, gắn trận, sân hoặc bạn, chọn phạm vi hiển thị rồi đăng.
- **Actor:** Thành viên (`feed.post`). Riêng bài `announcement` cần `feed.announce`.
- **Tiền điều kiện:** `standing='good'` hoặc đang trong ân hạn.
- **Kích hoạt:**
  - nút "Viết bài" hoặc ô "Chia sẻ khoảnh khắc, tìm kèo…";
  - shortcut "Video", "Gắn trận", "Tìm kèo".
- **Luồng chính:**
  1. Chọn loại bài. Mặc định là `moment`. Nhập nội dung tối đa 1.000 ký tự, có hỗ trợ `@nhắc tên` và `#hashtag`.
  2. Chọn media:
     - **Video:** tối đa 60 giây, tối đa 200 MB, định dạng MP4 hoặc MOV (H.264 hoặc HEVC).
     - **Ảnh:** tối đa 10 ảnh, mỗi ảnh tối đa 10 MB, định dạng JPEG, PNG, HEIC hoặc WebP.
     App kiểm tra thời lượng, dung lượng và định dạng ngay trên máy trước khi upload.
  3. Với mỗi file, app gọi `POST /media/uploads` với `{kind, mime, size_bytes, duration_ms, sha256}`. Server tạo `post_media(status='uploading')` (chưa gắn bài) và trả về:
     - ảnh: 1 presigned PUT URL;
     - video: presigned URL cho **multipart upload**, mỗi phần 8 MB.
     URL hết hạn sau 15 phút.
  4. App upload thẳng lên object storage, không đi qua API. App hiện tiến độ % và hỗ trợ tải lại từng phần khi mất mạng.
  5. Upload xong, app gọi `POST /media/uploads/{id}/complete`. Server làm các bước sau:
     - kiểm tra object bằng HEAD: dung lượng phải khớp, MIME lấy từ magic bytes;
     - chuyển `status='processing'` và đưa vào hàng đợi worker.
  6. Worker xử lý:
     - **Ảnh:** xoá EXIF (bao gồm GPS), resize về cạnh dài 2048 px và tạo bản 1080 px ở định dạng WebP.
     - **Video:** chạy `ffprobe` để đo thời lượng thật (≤ 60,5 giây). Transcode ra HLS 720p (và 1080p nếu nguồn ≥ 1080p), mã hoá H.264/AAC. Tạo thumbnail và ghi `width`, `height`, `duration_ms`.
     - Chạy kiểm duyệt tự động (BR-09-20).
     - Xong thì chuyển `status='ready'`.
  7. Gắn kèm (không bắt buộc):
     - **Trận:** chỉ trận `confirmed` mà tác giả tham gia (ví dụ "Kiệt & Quân 2–1 Đức & Hải Nam · 18/11 · +18 Elo").
     - **Sân:** chọn từ danh sách sân gần nhất.
     - **Bạn:** tối đa 10 thành viên cùng CLB.
  8. Chọn phạm vi: "Thành viên CLB" (24 người, mặc định) hoặc "Công khai" (hiện cả ở Khám phá). Bật hoặc tắt "Cho phép bình luận". Với bài thông báo, có thể bật "Báo cho thành viên".
  9. Bấm "Đăng". App gọi `POST /clubs/{club_id}/posts` với `{type, body, media_ids, match_id, venue_id, tagged_user_ids, visibility, allow_comments, notify_members}` và `Idempotency-Key`.
  10. Server kiểm tra quyền, chạy bộ lọc văn bản, rồi tạo `posts(status='published')`, `post_tags` và gắn `post_media.post_id`. Server gửi thông báo cho người được gắn, người được @nhắc, và toàn CLB nếu `notify_members`.
  11. App quay về feed, chèn bài lên đầu. Nếu video còn `processing` thì hiện nhãn "Đang xử lý video", rồi báo "Video đã sẵn sàng" khi worker xong.
- **Luồng thay thế / ngoại lệ:**
  - A1. Lưu nháp: nháp được lưu cục bộ trên máy, hiện "Đã lưu nháp". Server không lưu nháp ở P1.
  - A2. Upload hoặc transcode thất bại (`failed`): tác giả nhận thông báo và có nút "Thử lại" hoặc "Bỏ video". Bài không hiện với người khác.
  - A3. Video quá 60 giây: app mở công cụ cắt đoạn trên máy trước khi upload (không bắt buộc ở P1). Nếu không cắt thì chặn upload.
  - A4. Bài `find_partner` có thể gắn buổi giao lưu còn slot. Thẻ buổi hiện số slot trực tiếp, ví dụ "7/8 · 65.000 ₫" (Đề xuất ERD P-05).
  - E1. Không có nội dung và không có media: `422 POST_EMPTY`.
  - E2. Nội dung quá 1.000 ký tự: `422 POST_BODY_TOO_LONG`.
  - E3. Lỗi media:
    - `413 MEDIA_TOO_LARGE`: quá dung lượng;
    - `422 MEDIA_DURATION_EXCEEDED`: video quá 60 giây (server đo lại bằng `ffprobe`);
    - `415 MEDIA_UNSUPPORTED_TYPE`: sai định dạng;
    - `422 MEDIA_TOO_MANY`: quá 10 ảnh;
    - `422 MEDIA_MIXED_NOT_ALLOWED`: vừa có ảnh vừa có video.
  - E4. Presigned URL hết hạn: `410 MEDIA_UPLOAD_EXPIRED`. App xin URL mới và tiếp tục từ phần đang dở.
  - E5. Thành viên thường đăng `announcement`: `403 POST_TYPE_FORBIDDEN`.
  - E6. Gắn trận không đủ điều kiện (chưa `confirmed` hoặc tác giả không tham gia): `422 MATCH_TAG_FORBIDDEN`.
  - E7. Gắn quá 10 người, hoặc gắn người ngoài CLB, hoặc gắn người đã chặn tôi: `422 TAG_INVALID`.
  - E8. Văn bản vi phạm bộ lọc mức cao: `422 CONTENT_BLOCKED`, kèm vị trí đoạn vi phạm.
  - E9. Thành viên bị hạn chế: `403 MEMBER_RESTRICTED_DEBT`.
  - E10. Rate limit: 10 bài/giờ/người, 3 thông báo có push mỗi ngày mỗi CLB: `429 RATE_LIMITED`.
- **Hậu điều kiện:** có `posts` `published` và `post_media` ở `processing` hoặc `ready`.
- **Quy tắc:** BR-09-05 … BR-09-14, BR-09-20, BR-09-21.
- **Màn hình:** `pages/club/post-create.html` (`/clubs/:id/posts/new`).
- **API:** `POST /media/uploads`, `POST /media/uploads/{id}/complete`, `GET /media/{id}`, `POST /clubs/{club_id}/posts`.

### UC-09-03 · Thả cảm xúc (P1)
- **Mô tả:** Thành viên thả 1 trong 4 cảm xúc lên bài hoặc bình luận. Có thể đổi sang cảm xúc khác hoặc gỡ cảm xúc.
- **Actor:** Thành viên (`feed.react`).
- **Kích hoạt:**
  - chạm nút cảm xúc: mặc định là 👍;
  - nhấn giữ: mở bảng chọn 👍🔥🏸😂.
- **Luồng chính:**
  1. App cập nhật giao diện ngay (optimistic update), rồi gọi `PUT /reactions` với `{target_type: 'post'|'comment', target_id, kind: 'like'|'fire'|'shuttle'|'haha'}`.
  2. Server upsert vào `reactions`. PK là `(user_id, target_type, target_id)` (I-11), nên mỗi người chỉ có 1 cảm xúc trên mỗi đối tượng. Server cập nhật `reaction_count` trong cùng transaction.
  3. Chạm lại đúng cảm xúc đang chọn thì app gọi `DELETE /reactions?target_type=&target_id=` để gỡ.
  4. Server gửi thông báo gộp cho tác giả, mỗi bài tối đa 1 thông báo trong 1 giờ (ví dụ "Minh Quân và 3 người khác đã thả cảm xúc").
- **Luồng thay thế / ngoại lệ:**
  - A1. Đổi từ 👍 sang 🔥: chỉ cập nhật `kind`, `reaction_count` không đổi.
  - E1. `kind` ngoài enum: `422 REACTION_KIND_INVALID`.
  - E2. Bài `hidden` hoặc `deleted`: `404 POST_NOT_FOUND`.
  - E3. Gọi quá nhanh (hơn 30 lần/phút): `429 RATE_LIMITED`. App hoàn tác optimistic update.
- **Hậu điều kiện:** tổng cảm xúc trên bài = số dòng `reactions` của bài.
- **Quy tắc:** BR-09-15, BR-09-16.
- **Màn hình:** `pages/club/feed.html`, `pages/club/post-detail.html`.
- **API:** `PUT /reactions`, `DELETE /reactions`, `GET /posts/{id}/reactions?kind=`.

### UC-09-04 · Bình luận / trả lời (2 cấp) (P1)
- **Mô tả:** Thành viên bình luận bài, hoặc trả lời một bình luận. Chỉ có 2 cấp: bình luận gốc và trả lời.
- **Actor:** Thành viên (`feed.comment`).
- **Tiền điều kiện:** bài có `allow_comments=true` (Đề xuất ERD P-02).
- **Kích hoạt:** ô "Viết bình luận", hoặc nút "Trả lời" dưới một bình luận.
- **Luồng chính:**
  1. `GET /posts/{id}/comments?sort=top|new&cursor=` trả các bình luận gốc, mỗi bình luận kèm tối đa 2 trả lời đầu tiên và số trả lời còn lại. Kiểu "Nổi bật" xếp theo số cảm xúc, số trả lời và độ mới. Kiểu "Mới nhất" xếp theo `created_at`.
  2. Bấm "Trả lời" thì app hiện "Đang trả lời <tên>" và đặt `parent_id`.
  3. App gọi `POST /posts/{id}/comments` với `{body, parent_id?}`. Nội dung tối đa 500 ký tự.
  4. Server kiểm tra độ sâu theo BR-09-17, chạy bộ lọc văn bản, tạo `comments`, tăng `comment_count`, rồi báo cho tác giả bài, tác giả bình luận cha và người được @nhắc.
- **Luồng thay thế / ngoại lệ:**
  - A1. Trả lời một **trả lời**: server gắn vào bình luận gốc (`parent_id` = gốc), tự chèn `@tên` vào đầu nội dung và trả `201` như bình thường. Client không bao giờ tạo được cấp 3.
  - A2. Sửa bình luận: `PATCH /comments/{id}`. Hiện nhãn "đã sửa".
  - A3. Xoá bình luận: xoá mềm (`deleted_at`).
    - Nếu còn trả lời: hiện "Bình luận đã bị xoá" và giữ các trả lời.
    - Nếu không còn trả lời: ẩn hẳn.
    - `comment_count` giảm.
  - A4. Thả cảm xúc lên bình luận: dùng UC-09-03 với `target_type='comment'`. Giao diện hiện "Thích · 5".
  - E1. Bài tắt bình luận: `403 COMMENTS_DISABLED`.
  - E2. Lỗi nội dung: rỗng hoặc quá 500 ký tự trả `422 COMMENT_BODY_INVALID`; vi phạm bộ lọc trả `422 CONTENT_BLOCKED`.
  - E3. `parent_id` thuộc bài khác: `422 COMMENT_PARENT_INVALID`.
  - E4. Thành viên bị hạn chế: `403 MEMBER_RESTRICTED_DEBT`.
  - E5. Rate limit 20 bình luận/phút: `429 RATE_LIMITED`.
- **Hậu điều kiện:** `posts.comment_count` = số bình luận chưa xoá của bài, tính cả trả lời.
- **Quy tắc:** BR-09-17, BR-09-18, BR-09-20.
- **Màn hình:** `pages/club/post-detail.html` (`/posts/:id`).
- **API:** `GET /posts/{id}/comments`, `GET /comments/{id}/replies`, `POST /posts/{id}/comments`, `PATCH /comments/{id}`, `DELETE /comments/{id}`.

### UC-09-05 · Ghim bài / thông báo CLB (P1)
- **Mô tả:** Chủ nhiệm hoặc Ban chuyên môn ghim một bài lên đầu bảng tin.
- **Actor:** Chủ nhiệm, Ban chuyên môn (`feed.pin`).
- **Tiền điều kiện:** bài `published` thuộc CLB.
- **Kích hoạt:** menu "⋯" → "Ghim bài".
- **Luồng chính:**
  1. App gọi `POST /posts/{id}/pin` với `{pinned_until?}`. Ví dụ ghim đến hết 30/11 cho bài "Giải nội bộ tháng 12".
  2. Server đặt `pinned=true`, `pinned_at=now` và `pinned_by` (Đề xuất ERD P-03), rồi ghi `audit_logs(action='post.pin')`.
  3. Bài hiện ở đầu feed với nhãn "Bài ghim · Thông báo".
  4. Đến `pinned_until`, job tự bỏ ghim.
- **Luồng thay thế / ngoại lệ:**
  - A1. Bỏ ghim: `DELETE /posts/{id}/pin`.
  - A2. Ghim bài của người khác (loại `moment`, ví dụ clip tổng kết tháng): được phép. Tác giả nhận thông báo.
  - E1. Đã có 3 bài ghim: `409 PIN_LIMIT_REACHED`. App gợi ý bỏ ghim bài cũ nhất.
  - E2. Bài `hidden`: `409 POST_HIDDEN`.
- **Hậu điều kiện:** mỗi CLB có tối đa 3 bài ghim.
- **Quy tắc:** BR-09-19.
- **Màn hình:** `pages/club/feed.html`.
- **API:** `POST /posts/{id}/pin`, `DELETE /posts/{id}/pin`.

### UC-09-06 · Sửa / xoá bài; ẩn bài vi phạm (P1)
- **Mô tả:** Tác giả sửa hoặc xoá bài của mình. Chủ nhiệm ẩn bài vi phạm, có thể hiện lại sau.
- **Actor:**
  - Tác giả: sửa, xoá;
  - Chủ nhiệm: ẩn, hiện (`feed.moderate`), và xoá bài của người khác.
- **Kích hoạt:** menu "⋯" trên bài.
- **Luồng chính (tác giả sửa):**
  1. App gọi `PATCH /posts/{id}` với `{body, tagged_user_ids, venue_id, allow_comments, visibility}`.
  2. Chỉ được sửa nội dung và các trường gắn kèm. **Không thay được media**: muốn đổi thì xoá bài và đăng lại.
  3. Server chạy lại bộ lọc văn bản, lưu `edited_at` (Đề xuất ERD P-01) và hiện nhãn "đã chỉnh sửa".
- **Luồng thay thế / ngoại lệ:**
  - A1. **Xoá bài** (tác giả, hoặc Chủ nhiệm xoá bài người khác): `DELETE /posts/{id}`.
    - Bài chuyển `status='deleted'`, có `deleted_at`.
    - Bình luận và cảm xúc ẩn theo bài.
    - Media bị xoá khỏi storage sau 30 ngày.
    - Nếu bài đang ghim thì tự bỏ ghim.
  - A2. **Ẩn bài vi phạm** (Chủ nhiệm): `POST /posts/{id}/hide` với `{reason_code, note}`.
    - Bài chuyển `status='hidden'`.
    - Tác giả nhận thông báo kèm lý do.
    - Các báo cáo liên quan chuyển `actioned`.
    - Ghi audit `post.hide`.
  - A3. **Hiện lại bài:** `POST /posts/{id}/unhide`, bài về `published`.
  - A4. Ẩn hoặc xoá bình luận vi phạm: `POST /comments/{id}/hide` (Chủ nhiệm).
  - A5. Tác giả rời CLB: bài vẫn giữ. Tác giả không sửa được nữa, nhưng vẫn xoá được qua "Dữ liệu của tôi".
  - A6. Tác giả xoá tài khoản (UC-02-08): bài và bình luận đổi tên hiển thị thành "Người dùng đã xoá". Media do tác giả đăng bị xoá sau 30 ngày, theo NĐ 13/2023.
  - E1. Không phải tác giả và không có `feed.moderate`: `403 PERMISSION_DENIED`.
  - E2. Bài đã xoá: `404 POST_NOT_FOUND`.
  - E3. Chủ nhiệm ẩn bài mà không có lý do: `422 REASON_REQUIRED`.
- **Hậu điều kiện:** mọi lần ẩn, hiện hay xoá do người khác tác giả thực hiện đều có audit.
- **Quy tắc:** BR-09-22, BR-09-23.
- **Màn hình:** `pages/club/post-detail.html`, `pages/club/feed.html`.
- **API:** `PATCH /posts/{id}`, `DELETE /posts/{id}`, `POST /posts/{id}/hide`, `POST /posts/{id}/unhide`, `POST /comments/{id}/hide`.

### UC-09-07 · Báo cáo nội dung (P1)
- **Mô tả:** Thành viên báo cáo bài, bình luận hoặc người dùng vi phạm.
- **Actor:** Thành viên (`report.create`). Xử lý báo cáo: Chủ nhiệm (`feed.moderate`); với bài `public` thì thêm quản trị hệ thống.
- **Kích hoạt:** menu "⋯" → "Báo cáo".
- **Luồng chính:**
  1. Người báo cáo chọn lý do: Spam / quảng cáo · Quấy rối, xúc phạm · Nội dung nhạy cảm · Bạo lực · Thông tin sai · Khác. Có thể ghi chú tối đa 300 ký tự.
  2. App gọi `POST /reports` với `{target_type: 'post'|'comment'|'user', target_id, reason, note}`.
  3. Server tạo `reports(status='open')` và báo cho Chủ nhiệm. Người báo cáo được hỏi thêm có muốn chặn tác giả không (UC-02-07).
  4. Nếu có **từ 3 người báo cáo khác nhau** trên cùng một đối tượng, **hoặc** có 1 báo cáo "Nội dung nhạy cảm" mà điểm kiểm duyệt tự động ≥ 0,5: hệ thống tự ẩn tạm đối tượng (`hidden`) để chờ xem xét.
  5. Chủ nhiệm xem hàng chờ `GET /clubs/{club_id}/reports?status=open` và quyết định:
     - "Giữ nguyên": báo cáo chuyển `dismissed`. Bài bị tự ẩn ở bước 4 thì được hiện lại.
     - "Ẩn": báo cáo chuyển `actioned`, kèm UC-09-06 A2.
- **Luồng thay thế / ngoại lệ:**
  - A1. Báo cáo chính Chủ nhiệm, hoặc báo cáo bài `public`: chuyển cho quản trị hệ thống.
  - A2. Sau 72 giờ báo cáo vẫn `open`: nhắc Chủ nhiệm. Sau 7 ngày: chuyển cho quản trị hệ thống.
  - E1. Một người báo cáo cùng một đối tượng 2 lần: `409 REPORT_DUPLICATE`.
  - E2. Tự báo cáo bài của mình: `422 REPORT_SELF`.
  - E3. Quá 20 báo cáo/ngày/người: `429 RATE_LIMITED`.
- **Hậu điều kiện:** người báo cáo không thấy danh tính người khác báo cáo. Tác giả không biết ai đã báo cáo mình.
- **Quy tắc:** BR-09-20, BR-09-24, BR-09-25.
- **Màn hình:** `pages/club/post-detail.html` (sheet báo cáo).
- **API:** `POST /reports`, `GET /clubs/{club_id}/reports`, `POST /reports/{id}/resolve`.

---

## 4. Quy tắc nghiệp vụ

| ID | Quy tắc | Lý do |
|---|---|---|
| BR-09-01 | Mỗi bài thuộc đúng 1 CLB (`posts.club_id` bắt buộc). Không có bài cá nhân ngoài CLB | IA: Bảng tin là tab con của CLB |
| BR-09-02 | Phạm vi hiển thị: `club` (mặc định, chỉ thành viên `active`) hoặc `public` (hiện thêm ở Khám phá cho người đã đăng nhập). Khách chưa đăng nhập chỉ thấy bản xem trước tối thiểu: tên CLB, ảnh bìa, không có bình luận | Prototype "Ai xem được bài này?" |
| BR-09-03 | Feed xếp: bài ghim (tối đa 3) trước, sau đó theo thời gian giảm dần. Không dùng thuật toán xếp hạng ở P1 | CLB nhỏ (~24 người), cần dễ đoán |
| BR-09-04 | Server lọc bài và bình luận của người trong `user_blocks` theo cả hai chiều | Quyền riêng tư |
| BR-09-05 | Loại bài theo enum `post_type`: `moment`, `announcement`, `find_partner`, `qa`. Chỉ người có `feed.announce` được đăng `announcement` | CANON, ERD §10 |
| BR-09-06 | Nội dung bài tối đa 1.000 ký tự. Bài phải có nội dung hoặc ít nhất 1 media | Prototype "0/1000" |
| BR-09-07 | Mỗi bài có **hoặc** tối đa 10 ảnh **hoặc** đúng 1 video, không trộn hai loại | Đơn giản hoá giao diện và transcode |
| BR-09-08 | Video: tối đa 60 giây (server đo bằng `ffprobe`, dung sai 0,5 giây), tối đa 200 MB, MP4 hoặc MOV với H.264 hoặc HEVC. Video đầu vào 4K60 được nhận, nhưng chỉ phát tối đa 1080p | Prototype "Video tối đa 60 giây · tối đa 200 MB" |
| BR-09-09 | Ảnh: tối đa 10 MB mỗi ảnh, JPEG, PNG, HEIC hoặc WebP. Server luôn xoá EXIF, kể cả GPS | NFR-06, không lưu GPS |
| BR-09-10 | Upload media đi thẳng lên object storage qua presigned URL (hiệu lực 15 phút). Video dùng multipart, mỗi phần 8 MB. API không nhận bytes media. Server xác minh dung lượng và MIME (theo magic bytes) khi `complete` | Hiệu năng, chống giả MIME |
| BR-09-11 | Media chưa gắn bài sau 24 giờ thì bị xoá (job dọn rác) | Tiết kiệm storage |
| BR-09-12 | Bài chỉ hiện với người khác khi **mọi** media của bài đã `ready`. Media `failed` thì bài chỉ hiện với tác giả | Không hiện khung video hỏng |
| BR-09-13 | Chỉ gắn được trận `confirmed` mà tác giả là người tham gia. Gắn bạn tối đa 10 người, phải là thành viên cùng CLB | Chống mạo nhận kết quả |
| BR-09-14 | "Báo cho thành viên" chỉ áp dụng cho bài `announcement`, tối đa 3 lần mỗi ngày mỗi CLB. Push tôn trọng cài đặt thông báo của từng người (UC-02-05) | Không spam |
| BR-09-15 | Cảm xúc theo enum `reaction_kind`: `like` 👍, `fire` 🔥, `shuttle` 🏸, `haha` 😂. Mỗi người có tối đa 1 cảm xúc trên mỗi bài hoặc bình luận (I-11). Giao diện gọi tổng là "lượt thích" | CANON: "Reaction dùng thống nhất ở mọi màn" |
| BR-09-16 | `reaction_count` và `comment_count` là cache, cập nhật trong cùng transaction. Job đối chiếu hằng đêm sửa lệch | Hiển thị nhanh |
| BR-09-17 | Bình luận tối đa 2 cấp. `parent_id` nếu có phải trỏ tới bình luận gốc (`parent_id IS NULL`) của cùng bài. Trả lời một trả lời thì được gắn vào bình luận gốc, kèm `@tên` | ERD "trả lời 1 cấp", USE-CASES "2 cấp" |
| BR-09-18 | Bình luận tối đa 500 ký tự. Xoá mềm. Còn trả lời thì để lại dòng "Bình luận đã bị xoá" | Giữ ngữ cảnh cuộc trò chuyện |
| BR-09-19 | Tối đa 3 bài ghim mỗi CLB. Có thể đặt `pinned_until`. Ghim hoặc bỏ ghim đều ghi audit | Feed không bị lấp |
| BR-09-20 | Kiểm duyệt tự động. **Văn bản:** bộ từ cấm tiếng Việt có và không dấu, cùng nhận diện SĐT hoặc link lạ trong bài `public`. **Ảnh và khung hình video** (1 khung mỗi 2 giây): dịch vụ moderation. Điểm ≥ 0,9 thì chặn (`CONTENT_BLOCKED` hoặc media `failed`). Điểm 0,5–0,9 thì vẫn đăng nhưng vào hàng chờ xem xét | Cân bằng giữa an toàn và trải nghiệm |
| BR-09-21 | Rate limit: 10 bài/giờ, 20 bình luận/phút, 30 cảm xúc/phút, 20 báo cáo/ngày mỗi người | Chống spam |
| BR-09-22 | Tác giả sửa được nội dung và các trường gắn kèm bất cứ lúc nào, nhưng không thay được media. Bài có `edited_at` thì hiện "đã chỉnh sửa" | Minh bạch |
| BR-09-23 | Ẩn bài hay bình luận của người khác bắt buộc có lý do và ghi audit. Tác giả luôn được báo | Công bằng |
| BR-09-24 | Tự ẩn tạm khi có từ 3 người báo cáo khác nhau, hoặc khi báo cáo "nhạy cảm" có điểm kiểm duyệt ≥ 0,5 | Phản ứng nhanh khi Chủ nhiệm vắng |
| BR-09-25 | Danh tính người báo cáo được giữ kín với tác giả và với những người báo cáo khác | Bảo vệ người báo cáo |
| BR-09-26 | Thành viên `restricted` không đăng bài và bình luận được (mặc định, cấu hình theo CLB). Trong ân hạn thì mở lại. Thả cảm xúc luôn được | F08 BR-08-32, prototype `debt-grace` |

---

## 5. Trạng thái & luồng

### 5.1 `post_media.status`
```mermaid
stateDiagram-v2
  [*] --> uploading: Cấp presigned URL
  uploading --> processing: Client gọi complete, server xác minh object
  uploading --> failed: URL hết hạn hoặc sai dung lượng
  processing --> ready: Transcode xong và qua kiểm duyệt
  processing --> failed: Lỗi transcode, quá 60 giây, hoặc bị chặn kiểm duyệt
  failed --> uploading: Tác giả thử lại
  ready --> [*]
  failed --> [*]
```

### 5.2 `posts.status`
```mermaid
stateDiagram-v2
  [*] --> published: Đăng bài
  published --> hidden: Chủ nhiệm ẩn hoặc tự ẩn khi đủ 3 báo cáo
  hidden --> published: Hiện lại hoặc báo cáo bị bác
  published --> deleted: Tác giả hoặc Chủ nhiệm xoá
  hidden --> deleted: Xoá
  deleted --> [*]
```

### 5.3 `reports.status`
```mermaid
stateDiagram-v2
  [*] --> open: Thành viên báo cáo
  open --> reviewed: Chủ nhiệm đã mở xem
  open --> actioned: Ẩn hoặc xoá nội dung
  reviewed --> actioned: Ẩn hoặc xoá nội dung
  open --> dismissed: Giữ nguyên
  reviewed --> dismissed: Giữ nguyên
  actioned --> [*]
  dismissed --> [*]
```

### 5.4 Sequence: đăng bài có video
```mermaid
sequenceDiagram
  autonumber
  actor BP as Bích Phương
  participant App
  participant API
  participant S3 as Object storage
  participant W as Worker media
  participant Mod as Dịch vụ kiểm duyệt
  BP->>App: Chọn video 9 giây, 18 MB
  App->>App: Kiểm tra thời lượng, dung lượng, định dạng
  App->>API: POST /media/uploads kind video
  API-->>App: media_id, presigned multipart URL hết hạn sau 15 phút
  App->>S3: PUT từng phần 8 MB
  App->>API: POST /media/uploads/{id}/complete
  API->>S3: HEAD object, kiểm tra dung lượng và magic bytes
  API->>W: Đưa job transcode vào hàng đợi
  App->>API: POST /clubs/{id}/posts kèm media_id và match_id
  API-->>App: 201 bài published, media processing
  W->>S3: ffprobe, transcode HLS 720p, tạo thumbnail
  W->>Mod: Gửi khung hình để kiểm duyệt
  alt Điểm dưới 0,5
    W->>API: media ready
    API-->>BP: Push Video đã sẵn sàng
  else Điểm từ 0,9 trở lên
    W->>API: media failed, content blocked
    API-->>BP: Push video không được đăng, kèm lý do
  else Điểm từ 0,5 đến 0,9
    W->>API: media ready, đưa vào hàng chờ xem xét
  end
```

---

## 6. Dữ liệu

**Bảng dùng (ERD §9):** `posts`, `post_media`, `post_tags`, `comments`, `reactions`, `reports`, `user_blocks`, `notifications`, `audit_logs`.

**Ánh xạ dữ liệu CANON:**

| Dữ liệu mẫu | Bảng và giá trị |
|---|---|
| Bài ghim của Minh Hoàng | `posts(type='announcement', pinned=true, body='Giải nội bộ tháng 12: đăng ký trước 30/11…')` |
| Video smash của Bích Phương | `posts(type='moment', match_id=<trận 18/11>)` · `post_media(kind='video', duration_ms=9000, status='ready')` · `post_tags(user_id=Tuấn Kiệt)` |
| 24 lượt thích | 24 dòng `reactions(target_type='post')`: `like` 12 · `fire` 7 · `shuttle` 4 · `haha` 1 |
| 6 bình luận | 6 dòng `comments(parent_id IS NULL)` |

### 6.1 Đề xuất bổ sung ERD
| ID | Đề xuất | Lý do |
|---|---|---|
| P-01 | `posts`: thêm `visibility text CHECK IN ('club','public') DEFAULT 'club'` và `edited_at timestamptz` | Prototype có lựa chọn "Thành viên CLB / Công khai" (BR-09-02) và nhãn "đã chỉnh sửa" |
| P-02 | `posts`: thêm `allow_comments bool DEFAULT true` và `notify_members bool` | Prototype có "Cho phép bình luận" và "Báo cho thành viên" |
| P-03 | `posts`: thêm `pinned_at`, `pinned_by FK`, `pinned_until`. Thêm partial index `(club_id, pinned_at DESC) WHERE pinned` | BR-09-19 |
| P-04 | `post_media`: thêm `uploader_id`, `mime`, `size_bytes`, `sha256`, `hls_key`, `thumbnail_key`, `moderation_score numeric`, `failure_reason`, `sort_order`. Cho phép `post_id` NULL khi chưa gắn bài | Upload trước khi tạo bài, kiểm duyệt, sắp thứ tự ảnh |
| P-05 | `posts`: thêm `session_id FK NULL` | Bài "Tìm kèo" gắn buổi còn slot ("7/8 · 65.000 ₫") |
| P-06 | `comments`: thêm `status text ('published','hidden')`, `edited_at`, `reaction_count` | Ẩn bình luận vi phạm, nhãn "đã sửa", hiện "Thích · 5" |
| P-07 | `reports`: thêm `club_id`, `note`, `resolved_by`, `resolved_at`, `resolution`, và `UNIQUE (reporter_id, target_type, target_id)` | Hàng chờ theo CLB, chặn báo cáo trùng (`REPORT_DUPLICATE`) |
| P-08 | Index `posts (club_id, status, created_at DESC, id)` và `comments (post_id, parent_id, created_at)` | Phân trang theo cursor |

---

## 7. API

| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/clubs/{club_id}/feed?type=&cursor=&limit=` | `feed.view` | Bảng tin CLB, bài ghim trước | `FEED_FORBIDDEN`, `INVALID_CURSOR` |
| GET | `/feed/public?club_id=&cursor=` | đã đăng nhập | Các bài `public` | |
| POST | `/media/uploads` | `feed.post` | Cấp presigned URL (PUT hoặc multipart) | `MEDIA_TOO_LARGE`, `MEDIA_UNSUPPORTED_TYPE`, `MEDIA_DURATION_EXCEEDED` |
| POST | `/media/uploads/{id}/complete` | người upload | Xác minh object, đưa vào hàng đợi transcode | `MEDIA_UPLOAD_EXPIRED`, `MEDIA_SIZE_MISMATCH` |
| GET | `/media/{id}` | người upload | Trạng thái xử lý media | `NOT_FOUND` |
| POST | `/clubs/{club_id}/posts` | `feed.post` (`feed.announce` với thông báo) | Đăng bài | `POST_EMPTY`, `POST_BODY_TOO_LONG`, `MEDIA_TOO_MANY`, `MEDIA_MIXED_NOT_ALLOWED`, `POST_TYPE_FORBIDDEN`, `MATCH_TAG_FORBIDDEN`, `TAG_INVALID`, `CONTENT_BLOCKED`, `MEMBER_RESTRICTED_DEBT`, `RATE_LIMITED` |
| GET | `/posts/{id}` | `feed.view` hoặc bài `public` | Chi tiết bài | `POST_NOT_FOUND` |
| PATCH | `/posts/{id}` | tác giả | Sửa nội dung và các trường gắn kèm | `PERMISSION_DENIED`, `CONTENT_BLOCKED` |
| DELETE | `/posts/{id}` | tác giả, `feed.moderate` | Xoá mềm | `POST_NOT_FOUND` |
| POST | `/posts/{id}/hide` · `/unhide` | `feed.moderate` | Ẩn hoặc hiện bài | `REASON_REQUIRED` |
| POST / DELETE | `/posts/{id}/pin` | `feed.pin` | Ghim hoặc bỏ ghim | `PIN_LIMIT_REACHED`, `POST_HIDDEN` |
| PUT | `/reactions` | `feed.react` | Thả hoặc đổi cảm xúc | `REACTION_KIND_INVALID`, `POST_NOT_FOUND` |
| DELETE | `/reactions?target_type=&target_id=` | `feed.react` | Gỡ cảm xúc | |
| GET | `/posts/{id}/reactions?kind=` | `feed.view` | Danh sách người thả cảm xúc | |
| GET | `/posts/{id}/comments?sort=&cursor=` | `feed.view` | Bình luận gốc, kèm 2 trả lời đầu | |
| GET | `/comments/{id}/replies?cursor=` | `feed.view` | Các trả lời còn lại | |
| POST | `/posts/{id}/comments` | `feed.comment` | Bình luận hoặc trả lời | `COMMENTS_DISABLED`, `COMMENT_BODY_INVALID`, `COMMENT_PARENT_INVALID`, `CONTENT_BLOCKED` |
| PATCH / DELETE | `/comments/{id}` | tác giả (DELETE thêm `feed.moderate`) | Sửa hoặc xoá bình luận | `PERMISSION_DENIED` |
| POST | `/comments/{id}/hide` | `feed.moderate` | Ẩn bình luận vi phạm | `REASON_REQUIRED` |
| POST | `/reports` | `report.create` | Báo cáo | `REPORT_DUPLICATE`, `REPORT_SELF`, `RATE_LIMITED` |
| GET | `/clubs/{club_id}/reports?status=` | `feed.moderate` | Hàng chờ báo cáo | |
| POST | `/reports/{id}/resolve` | `feed.moderate` | Xử lý báo cáo: `dismiss` hoặc `hide` | `REPORT_ALREADY_RESOLVED` |
| POST | `/webhooks/media/{provider}` | **Chữ ký HMAC** (nếu dùng dịch vụ transcode hoặc kiểm duyệt managed) | Nhận kết quả transcode và kiểm duyệt | `WEBHOOK_SIGNATURE_INVALID` |

---

## 8. Thông báo & sự kiện

| Sự kiện (`notifications.type`, category `social`) | Người nhận | Nội dung mẫu |
|---|---|---|
| `post_tagged` | Người được gắn | "Bích Phương nhắc bạn trong bài video pha smash" (CANON) |
| `post_mentioned`, `comment_mentioned` | Người được @nhắc | "Hải Nam nhắc bạn trong một bình luận" |
| `club_announcement` | Mọi thành viên (khi bật `notify_members`) | "Minh Hoàng: Giải nội bộ tháng 12, đăng ký trước 30/11" |
| `post_reacted` (gộp tối đa 1 lần mỗi giờ) | Tác giả | "Minh Quân và 3 người khác thả cảm xúc bài của bạn" |
| `post_commented`, `comment_replied` | Tác giả bài, tác giả bình luận cha | "Văn Đức đã bình luận: Đứng ngay đường cầu…" |
| `media_ready` / `media_failed` | Tác giả | "Video đã sẵn sàng" / "Video chưa đăng được: quá 60 giây" |
| `post_hidden` | Tác giả | "Bài của bạn đã bị ẩn: Spam / quảng cáo" |
| `report_received` | Chủ nhiệm | "Có 1 báo cáo mới trên Bảng tin" |
| `post_pinned` | Tác giả (khi người khác ghim) | "Minh Hoàng đã ghim bài của bạn" |

**Sự kiện realtime:**
- `feed.post_created`: hiện pill "Có 2 bài mới" để chạm tải lại.
- `post.counts_changed`: cập nhật số cảm xúc và bình luận trên màn chi tiết.

---

## 9. Trường hợp biên & NFR riêng

| # | Tình huống | Xử lý |
|---|---|---|
| EC-01 | Mất mạng giữa lúc upload video | Multipart tiếp tục từ phần đang dở. URL hết hạn thì xin URL mới, `media_id` giữ nguyên |
| EC-02 | Đăng bài khi video còn `uploading` | App chặn nút Đăng cho tới khi đã gọi `complete` xong. Giai đoạn `processing` thì được đăng |
| EC-03 | Trận đã gắn chuyển sang `void` hoặc `disputed` (F06) | Thẻ trận hiện "Kết quả đang khiếu nại" hoặc "Trận đã huỷ". Bài không bị xoá |
| EC-04 | Hai người cùng thả cảm xúc trong cùng mili giây | Upsert theo PK, `reaction_count` cập nhật bằng `UPDATE … SET reaction_count = reaction_count + 1` |
| EC-05 | Người được gắn rời CLB | Thẻ gắn vẫn giữ nhưng không thành liên kết hồ sơ |
| EC-06 | Bài `public` có số điện thoại | Bộ lọc gợi ý ẩn. Không chặn bài `club` |
| EC-07 | Video HEVC trên Android cũ không phát được | Luôn phát bản HLS H.264, không phát file gốc |

**NFR riêng:**
- **NFR-09-01:** feed trang đầu có p95 dưới 300 ms. Thumbnail được trả qua CDN.
- **NFR-09-02:** transcode video 60 giây xong trong vòng 2 phút ở p95.
- **NFR-09-03:** URL phát media là signed URL CDN có hạn 1 giờ. Bài `club` không truy cập được khi không có token.
- **NFR-09-04:** storage có lifecycle rule xoá các object chưa gắn bài sau 24 giờ và object của bài đã xoá sau 30 ngày.

---

## 10. Tiêu chí chấp nhận
F09 không có UC P0. Dưới đây là tiêu chí cho từng UC P1.

**UC-09-01 Xem bảng tin**
- *KB1:* **Given** CLB có 1 bài ghim của Minh Hoàng và 3 bài khác **When** Tuấn Kiệt mở Bảng tin **Then** bài ghim nằm đầu, các bài còn lại xếp theo thời gian giảm dần.
- *KB2:* **Given** bộ lọc "Hỏi đáp" **When** áp dụng **Then** chỉ còn bài `type='qa'` (bài của Văn Đức), và bài ghim thông báo không hiện.
- *KB3:* **Given** Phúc An không phải thành viên **When** gọi feed CLB **Then** nhận `403 FEED_FORBIDDEN`.

**UC-09-02 Đăng bài**
- *KB1:* **Given** video 9 giây, 18 MB, MP4 **When** Bích Phương đăng kèm trận 18/11 **Then** bài `published`, media chuyển `processing` rồi `ready`, và Tuấn Kiệt nhận thông báo được gắn.
- *KB2:* **Given** video 75 giây **When** gọi `complete` **Then** media chuyển `failed` với lý do `MEDIA_DURATION_EXCEEDED`, và bài không hiện với người khác.
- *KB3:* **Given** Văn Đức là thành viên thường **When** đăng bài `announcement` **Then** nhận `403 POST_TYPE_FORBIDDEN`.
- *KB4:* **Given** 11 ảnh **When** đăng **Then** nhận `422 MEDIA_TOO_MANY`.

**UC-09-03 Cảm xúc**
- *KB1:* **Given** bài có 24 cảm xúc và Hải Nam chưa thả **When** Hải Nam thả 🔥 **Then** tổng thành 25, và `fire` từ 7 thành 8.
- *KB2:* **Given** Hải Nam đã thả 🔥 **When** đổi sang 😂 **Then** tổng vẫn 25, `fire` 7, `haha` 2.

**UC-09-04 Bình luận**
- *KB1:* **Given** bình luận gốc của Tuấn Kiệt **When** Bích Phương trả lời **Then** trả lời có `parent_id` là bình luận gốc, `comment_count` từ 6 thành 7.
- *KB2:* **Given** một trả lời R của Bích Phương **When** Văn Đức trả lời R **Then** bình luận mới có `parent_id` là bình luận gốc (không phải R), nội dung bắt đầu bằng "@Bích Phương".
- *KB3:* **Given** bài tắt bình luận **When** gửi bình luận **Then** nhận `403 COMMENTS_DISABLED`.

**UC-09-05 Ghim**
- *KB1:* **Given** CLB đang có 3 bài ghim **When** Ban chuyên môn ghim bài thứ 4 **Then** nhận `409 PIN_LIMIT_REACHED`.
- *KB2:* **Given** bài ghim có `pinned_until` là 30/11 23:59 **When** job chạy lúc 00:00 01/12 **Then** bài hết ghim.

**UC-09-06 Sửa / xoá / ẩn**
- *KB1:* **Given** Minh Hoàng ẩn một bài kèm lý do "Spam" **When** thành viên khác mở feed **Then** không thấy bài, tác giả nhận thông báo, và có audit `post.hide`.
- *KB2:* **Given** tác giả sửa nội dung **When** lưu **Then** bài hiện "đã chỉnh sửa" và media giữ nguyên.

**UC-09-07 Báo cáo**
- *KB1:* **Given** 2 người đã báo cáo một bài **When** người thứ 3 báo cáo **Then** bài tự chuyển `hidden`, Chủ nhiệm nhận thông báo.
- *KB2:* **Given** Văn Đức đã báo cáo bài X **When** báo cáo lại **Then** nhận `409 REPORT_DUPLICATE`.

---

## 11. Câu hỏi mở

| ID | Câu hỏi | Đề xuất tạm |
|---|---|---|
| Q-01 | ERD `posts` chưa có cột phạm vi hiển thị (`visibility`), nhưng prototype cho chọn "Công khai". Bài `public` có cần quản trị hệ thống kiểm duyệt trước khi hiện ở Khám phá không? | Thêm cột (P-01). Bài `public` phải qua kiểm duyệt tự động. Quản trị hệ thống chỉ xử lý khi có báo cáo |
| Q-02 | Chọn dịch vụ transcode và kiểm duyệt: tự host ffmpeg với worker ARQ, hay dùng dịch vụ managed (Cloudflare Stream, Mux)? | MVP tự host ffmpeg. Kiểm duyệt ảnh dùng API bên thứ ba |
| Q-03 | Prototype feed có **bình chọn** trong bài Hỏi đáp ("BG80 62% · 8 phiếu") nhưng ERD chưa có bảng poll | Ngoài phạm vi P1. Nếu giữ thì thêm `post_polls` và `post_poll_votes` |
| Q-04 | Bài ghim trong prototype có nút "Đăng ký" giải (14/24 đã đăng ký). Module giải đấu là P2 | Ở P1, nút này mở link tới buổi hoặc trang giải. Chưa có logic đăng ký riêng |
| Q-05 | Có cho thành viên `restricted` đăng bài không? Tài liệu 05-member-role-audit ghi "◐ (switch)", còn prototype `debt-grace` coi bảng tin là quyền được "mở lại" | Mặc định chặn, có cấu hình theo CLB (BR-09-26) |
| Q-06 | Bình luận có đính kèm ảnh không? (Phân tích màn có nút camera) | Không ở P1 |
| Q-07 | Có nút chia sẻ (share count) không? Phân tích màn có "6 chia sẻ" nhưng ERD không có cột | Chia sẻ qua deep link của hệ điều hành, không đếm ở P1 |
