# F09 Bảng tin & media: các quyết định khi spec chưa rõ (09/12/2026)

Nhánh `f09-feed-2026-12-09` (tách từ `f07-booking-2026-12-09`). Mỗi mục ghi chỗ spec (docs/spec/features/F09-feed.md, API-CATALOG, MODULES) để ngỏ hoặc mâu thuẫn, và lựa chọn đã làm.

## Lưu trữ và xử lý media

- **D-09-01 · Lưu trữ cục bộ thay cho S3/MinIO ở dev, test và QA.** `MEDIA_STORAGE=local`: file nằm trong `MEDIA_LOCAL_DIR` (mặc định `badmintonhub-be/var/media`, đã thêm vào `.gitignore`). `POST /media/uploads` trả URL **ký HMAC, hạn 15 phút** do chính API phục vụ (`PUT /api/v1/media/blob/{key}?e=&s=`). Chữ ký trong query là thứ duy nhất cho phép ghi, giống presigned URL của S3. API vẫn không nhận bytes media qua endpoint JSON nào. `BodyLimitMiddleware` chỉ nới giới hạn 1 MB cho đúng đường `PUT …/media/blob/` (tối đa 200 MB). Đọc file qua URL ký `GET …/media/blob/{key}` hạn 1 giờ (NFR-09-03). Playlist HLS được ký theo thư mục và API tự gắn chữ ký vào từng dòng segment. Production cần adapter S3 có cùng giao diện (`url_for`, `size`, `head`, `assemble`…): **chưa làm**.
- **Video multipart:** video được chia phần 8 MB (`upload.parts[]`, mỗi phần một URL `&part=n`). `complete` ghép các phần rồi mới kiểm tra. Ảnh dùng một PUT (`upload.url`).
- **`complete`:** kiểm tra dung lượng khớp (`422 MEDIA_SIZE_MISMATCH`), MIME theo magic bytes (`415 MEDIA_UNSUPPORTED_TYPE`; MP4 và MOV coi là cùng họ). Chưa có file mà URL đã hết hạn thì trả `410 MEDIA_UPLOAD_EXPIRED` (media chuyển `failed`). Chưa có file nhưng URL còn hạn thì trả `409 MEDIA_NOT_UPLOADED`. Gọi lại `complete` khi đã xử lý thì trả trạng thái hiện tại (idempotent). **Không làm** việc xin URL mới mà giữ nguyên `media_id` (EC-01): app tạo upload mới.
- **D-09-02 · Transcode tự host bằng ffmpeg qua job ARQ `media_process`** (theo đề xuất Q-02). `MEDIA_PROCESS=arq` (mặc định) đưa job vào hàng đợi; `inline` xử lý ngay trong request (dùng cho test). `MEDIA_TRANSCODER=auto` dùng ffmpeg nếu có trên PATH, nếu không thì `simulate` (chép file gốc và tin thời lượng client khai, chỉ để dev/test).
  - Ảnh: bỏ metadata (`-map_metadata -1`, mất cả EXIF GPS), bản ≤ 2048 px và bản 1080 px, đều WebP.
  - Video: `ffprobe` đo thời lượng thật, quá 60,5 giây thì `failed` với `MEDIA_DURATION_EXCEEDED` (KB2); MP4 H.264/AAC 720p (faststart), HLS 4 giây/segment chép từ MP4 đó, thumbnail WebP ở giây thứ 1. Chưa làm bản 1080p.
  - HEIC: ffmpeg trên máy dev không giải mã được thì media `failed` (`TRANSCODE_FAILED`), app đề nghị chọn lại ảnh.
- **Kiểm duyệt ảnh và khung hình chưa có nhà cung cấp:** mọi file nhận điểm `MEDIA_MODERATION_STUB_SCORE` (mặc định 0). Ngưỡng ≥ 0,9 làm media `failed` với `CONTENT_BLOCKED` vẫn chạy được (có test).
- **`POST /webhooks/media/{provider}`** đã có: kiểm chữ ký `X-Signature: sha256=<HMAC-SHA256(body, MEDIA_WEBHOOK_SECRET)>`, sai thì `401 WEBHOOK_SIGNATURE_INVALID`, chưa cấu hình khoá thì `503`. Nhận `{media_id, status, display_key, hls_key, thumbnail_key, width, height, duration_ms, moderation_score, failure_reason}`. Với ffmpeg tự host thì webhook không được gọi.
- Upload cho bài **bắt buộc có `club_id`** để kiểm `feed.post` ngay lúc xin URL. Khoá lưu trữ là `uploads/{user_id}/{yyyy}/{mm}/{media_id}.{ext}` (lúc upload chưa biết bài).
- **Dọn rác:** cron `media_sweep` hằng giờ (phút 40) xoá media bài chưa gắn bài sau 24 giờ (BR-09-11) và media của bài đã xoá quá 30 ngày (NFR-09-04).
- **D-09-03 · Ảnh đại diện F02 dùng chung luồng upload:** `post_media.purpose = 'avatar'`, tối đa 5 MB, chỉ ảnh, worker cắt vuông 512×512 WebP. `POST /me/avatar:upload-url` (đúng tên trong F02) là bí danh của `POST /media/uploads` với `purpose='avatar'`. `PUT /me/avatar {media_id}` chép bản 512 px sang `avatars/{user_id}/{media_id}.webp` và ghi `player_profiles.avatar_key`. `DELETE /me/avatar` gỡ ảnh. Ảnh đại diện đọc công khai qua `GET /api/v1/media/public/{avatar_key}` (thay cho bucket `media-public`). Biên lai F08 **chưa** chuyển sang media mới.

## Bài viết và bảng tin

- **Quyền theo ma trận F04 §2.2 (đã có trong `app/core/permissions.py`).** F04 ghi `feed.post` và `feed.comment` "HC: mặc định bật", còn F09 BR-09-26/Q-05 đề xuất mặc định chặn thành viên bị hạn chế. Theo yêu cầu, làm theo F04: thành viên `restricted` **vẫn** đăng bài và bình luận được, nên `403 MEMBER_RESTRICTED_DEBT` không bao giờ xảy ra. Cấu hình chặn theo CLB chưa làm.
- `report.create` không có trong bảng quyền CLB (F04 ghi đây là quyền mức người dùng). Ai **thấy** được nội dung thì báo cáo được: thành viên với bài `club`, mọi người đã đăng nhập với bài `public`.
- Bảng tin trang đầu: tối đa 3 bài ghim (`pinned_at` giảm dần) rồi tới bài thường theo `(created_at, id)` giảm dần. Bài đang ghim **không lặp lại** trong phần theo thời gian. Lọc theo loại thì bài ghim chỉ hiện khi cùng loại (KB2). Cursor sai trả `400 INVALID_CURSOR` (khác quy ước chung `422 CURSOR_INVALID`, theo F09).
- Không phải thành viên: `GET /clubs/{id}/feed` trả `403 FEED_FORBIDDEN` (KB3). Xem chi tiết bài `club` cũng trả `403 FEED_FORBIDDEN`. Bài bị ẩn, đã xoá, có media chưa sẵn sàng, hoặc của người chặn / bị chặn thì trả `404 POST_NOT_FOUND` để không lộ sự tồn tại của bài.
- `GET /feed/public` cần đăng nhập, chỉ bài `public` + `published` + media đã `ready`. Bản xem trước tối thiểu cho khách chưa đăng nhập (BR-09-02) chưa làm.
- **Giới hạn số lượng:** `POST_BODY_TOO_LONG` > 1.000 ký tự, `MEDIA_TOO_MANY` > 10 ảnh hoặc > 1 video (kiểm trước khi đọc media để 11 ảnh luôn ra `MEDIA_TOO_MANY`, KB4). Media phải của chính tác giả, chưa gắn bài, cùng CLB, nếu không thì `422 MEDIA_INVALID`. Media đang `uploading` thì `409 MEDIA_NOT_READY` (EC-02), đã `failed` thì `422 MEDIA_FAILED`. Đang `processing` thì vẫn đăng được và bài chỉ tác giả thấy (BR-09-12).
- Rate limit đếm trong DB: 10 bài/giờ/người, 3 bài thông báo có `notify_members`/ngày/CLB, 20 báo cáo/ngày/người. Cảm xúc 30/phút và bình luận 20/phút đếm bằng Redis (sliding window). Lỗi đều là `429 RATE_LIMITED`.
- `notify_members` chỉ có tác dụng với bài `announcement`, các loại khác thì lặng lẽ bỏ qua (không báo lỗi).
- **Nhắc tên `@Tên`:** so khớp cả tên hiển thị lẫn họ tên của thành viên đang hoạt động, ưu tiên tên dài hơn. Trả lời một trả lời thì server chèn `@<tên hiển thị>` của người được trả lời (ví dụ "@Phương"), không phải họ tên đầy đủ.
- Gắn bạn: tối đa 10, phải là thành viên đang hoạt động, không chặn nhau, nếu không thì `422 TAG_INVALID`. Tự gắn mình bị bỏ qua. Gắn trận: trận `confirmed` mà tác giả có trong `match_participants` (không bắt buộc cùng CLB), nếu không thì `422 MATCH_TAG_FORBIDDEN`. Thẻ trận vẫn hiện khi trận chuyển `disputed`/`void` (EC-03, trả `status`).
- **Sửa bài:** chỉ tác giả **còn là thành viên** (A5). Đổi bất kỳ trường nào cũng đặt `edited_at`. Không đổi media.
- **Ẩn bài:** chỉ `feed.moderate` (Chủ nhiệm), bắt buộc `reason_code`. Ẩn thì **tự bỏ ghim**; hiện lại không ghim lại. Báo cáo mở trên bài chuyển `actioned`. Audit `post.hide` / `post.unhide`. Xoá bài của người khác ghi audit `post.delete`. Ghim / bỏ ghim ghi `post.pin` / `post.unpin` (BR-09-19).
- Ghim khi đã đủ 3 bài: `409 PIN_LIMIT_REACHED`, `details.oldest_pinned_id` là bài ghim cũ nhất để app gợi ý bỏ ghim. Ghim lại bài đang ghim chỉ cập nhật `pinned_until`. Cron `feed_unpin_expired` chạy mỗi phút (giây 35).

## Cảm xúc và bình luận

- `kind` sai trả `422 REACTION_KIND_INVALID` (không phải `VALIDATION_ERROR`). Upsert theo PK, đổi loại không đổi tổng. `reaction_count`/`comment_count`/`reply_count` cập nhật trong cùng transaction bằng `UPDATE … ± 1`, không dùng trigger. Job đối chiếu hằng đêm (BR-09-16) **chưa làm**.
- Người ngoài CLB đọc được bài `public` nhưng không thả cảm xúc / bình luận được (`403 NOT_A_MEMBER`).
- **Sắp xếp "Nổi bật":** `reaction_count + 2 × reply_count` giảm dần, rồi mới nhất. Phân trang bình luận gốc bằng cursor dạng offset (CLB nhỏ, thứ tự "Nổi bật" thay đổi liên tục). Mỗi bình luận gốc kèm 2 trả lời **cũ nhất** và `more_replies`.
- Xoá bình luận còn trả lời: giữ dòng "Bình luận đã bị xoá" (`deleted=true`, `body=null`); không còn trả lời thì ẩn hẳn. `comment_count` giảm 1 (BR-09-18). Bình luận bị ẩn không làm giảm `comment_count`.
- `comment.hide` không gửi thông báo cho tác giả bình luận (F09 §8 chỉ có `post_hidden`).

## Báo cáo và kiểm duyệt

- Bảng `reports` (ERD §2, chung với F02) do migration 0020 tạo. `reporter_id` nullable cho báo cáo `auto` của bộ lọc văn bản (vùng 0,5–0,9 của BR-09-20, ví dụ SĐT hoặc link lạ trong bài `public`, EC-06). Unique `(reporter_id, target_type, target_id)` (`409 REPORT_DUPLICATE`).
- **Bộ lọc văn bản:** danh sách ngắn các từ tục nặng tiếng Việt, so trên chữ đã bỏ dấu, theo nguyên từ. Gặp thì `422 CONTENT_BLOCKED` kèm `details.spans` (vị trí trong chuỗi gốc). Link `smashclub.app` không bị coi là link lạ.
- **Tự ẩn tạm (BR-09-24):** ≥ 3 người báo cáo khác nhau đang `open/reviewed`, hoặc báo cáo "Nội dung nhạy cảm" trên bài có điểm kiểm duyệt media ≥ 0,5. Bài được đánh dấu `auto_hidden`, lý do `auto_reports`, audit bởi hệ thống. "Giữ nguyên" (`dismiss`) bác **mọi** báo cáo mở trên cùng đối tượng và hiện lại bài bị tự ẩn; "Ẩn" chuyển chúng sang `actioned`.
- Hàng chờ `GET /clubs/{id}/reports?status=open|reviewed|actioned|dismissed|all` (`open` gồm cả `reviewed`) chỉ cho `feed.moderate`. **Danh tính người báo cáo không trả về cho ai**, kể cả Chủ nhiệm; chỉ có số người báo cáo (BR-09-25). Người báo cáo nhận `suggest_block_user_id` để app gợi ý chặn (UC-09-07 bước 3) và `report_count = 0`. Trạng thái `reviewed` không được tự đặt khi mở hàng chờ (GET không ghi).
- **Chưa làm:** chuyển báo cáo bài `public` / báo cáo chính Chủ nhiệm cho quản trị hệ thống (A1), nhắc sau 72 giờ và chuyển sau 7 ngày (A2). Báo cáo người dùng (`target_type='user'`) được lưu với `club_id = NULL` và chưa có hàng chờ nền tảng.

## Thông báo và realtime

- Loại thông báo mới (category `social`, riêng `report_received` là `club`): `post_tagged`, `post_mentioned`, `comment_mentioned`, `club_announcement`, `post_reacted` (collapse `post:{id}:reacted` khi chưa đọc, nội dung "X và N người khác…"; thay cho "tối đa 1 lần/giờ"), `post_commented`, `comment_replied`, `media_ready` / `media_failed` (chỉ video đã gắn bài), `post_hidden`, `post_pinned`, `report_received`. Route `/clubs/:id/reports` được thêm vào whitelist.
- Sự kiện realtime `feed.post_created` / `post.counts_changed` **chưa làm**: app kéo để làm mới.

## Dữ liệu mẫu

- `seed_canon` thêm bảng tin CANON của Smashers Q7 (`app/scripts/seed_feed.py`): bài ghim của Minh Hoàng (18 cảm xúc, 1 bình luận), video 9 giây của Bích Phương gắn trận 18/11 và gắn Tuấn Kiệt (24 cảm xúc 12·7·4·1, 6 bình luận = 3 gốc + 3 trả lời), "Tìm kèo" của Tuấn Kiệt gắn buổi tối nay, "Hỏi đáp" của Văn Đức. Video mẫu **không có file phát được**: chỉ có ảnh poster PNG sinh bằng Python làm thumbnail.

## Số endpoint

API-CATALOG có 19 dòng F09; bảng F09 §7 thực ra có 23 endpoint (generator bỏ các dòng gộp method "POST / DELETE `/posts/{id}/pin`", "`/hide` · `/unhide`", "PATCH / DELETE `/comments/{id}`", còn `POST /reports` được xếp vào F02). Đã làm **cả 23**, cộng `POST /me/avatar:upload-url`, `PUT /me/avatar`, `DELETE /me/avatar` của F02 và 3 đường dev (`PUT/GET /media/blob/…`, `GET /media/public/…`).

## App Flutter

- `feed_mock.dart` bị xoá. Bảng tin, Tạo bài, Chi tiết bài, bình luận/trả lời, cảm xúc, báo cáo và hàng chờ kiểm duyệt (`/clubs/:id/reports`, mở từ biểu tượng cờ trên thanh tiêu đề Bảng tin của người có `feed.moderate`) đều gọi API thật qua `feed_api.dart` + `feed_providers.dart`. Widget không gọi API trực tiếp.
- **Tạo bài có ảnh:** chọn ảnh bằng `image_picker` → `POST /media/uploads` → `PUT` byte lên URL ký → `complete` → đăng bài với `media_ids`. Trên web, byte được gửi nguyên khối (trình duyệt không cho script đặt `Content-Length`, XHR không gửi được stream).
- **Đăng video trong app: "Sắp có".** API đã làm xong (upload theo phần, HLS/MP4), nhưng trình soạn bài P1 chỉ mở ảnh: chọn/cắt video và theo dõi tiến độ xử lý để bản sau. Video mẫu trong seed vẫn hiện thẻ video có poster.
- **Nháp** lưu cục bộ theo CLB (`shared_preferences`), không lưu trên server (UC-09-02 A1). Story 24h và "Đo tốc độ smash" vẫn là nhãn "Sắp có" như thiết kế.
- **Cảm xúc:** nhấn = Thích/bỏ; nhấn giữ mở thanh 4 cảm xúc phía trên nút. Ở trang chi tiết là 4 chip có số đếm. Cập nhật lạc quan, lỗi thì trả về trạng thái cũ.
- **Avatar (F02, UC-02-02):** ở màn Sửa hồ sơ (`/me/edit`), khi đã đăng nhập, nút camera chọn 1 ảnh → `POST /me/avatar:upload-url` → `PUT` byte → `complete` (chờ tối đa 10 giây cho bản WebP vuông 512 px) → `PUT /me/avatar` → tải lại `/me`. Ảnh hiển thị qua `GET /media/public/{key}`. Bản xem trước khi chưa đăng nhập vẫn báo "Sắp có". **Chưa làm:** xoá ảnh đại diện trên UI (API `DELETE /me/avatar` đã có), và hiện ảnh ở các chỗ khác (Hồ sơ, bảng tin, xếp hạng vẫn dùng chữ viết tắt vì `RallyAvatar` chưa nhận ảnh).

## QA (390×844, stack QA bh_qa)

Kịch bản `harness/f09.mjs` (Playwright trên bản web): 20/20 bước đạt, không có lỗi console hay API. Ảnh `01`–`24` gồm bảng tin, lọc "Hỏi đáp", nhấn giữ cảm xúc, chi tiết bài, bình luận + trả lời, menu + báo cáo, trình soạn bài có ảnh thật đã upload, bài ảnh mới trên bảng tin, hàng chờ báo cáo, menu kiểm duyệt và sheet "Ẩn bài vi phạm" của Chủ nhiệm. Ảnh `25`–`27` (`harness/avatar.mjs`): đổi ảnh đại diện ở Sửa hồ sơ (trước, toast thành công, sau khi tải lại).

Lỗi tìm ra khi chạy và đã sửa:
- **URL upload bị tương đối nên `PUT` ảnh đi nhầm sang web server (501).** `set_origin` là dependency đồng bộ, FastAPI chạy nó trong threadpool nên giá trị `ContextVar` không về tới request. Đã đổi thành `async` và thêm kiểm tra URL tuyệt đối vào test.
- Upload ảnh trên web không gửi được (xem mục trên).
- Dòng "Bạn đã xem hết bài trong tuần" bị nút "Viết bài" che: thêm 72 px đệm cuối danh sách khi có nút.
- Thẻ trận ghi "Sân Sân Thần Sơn": chỉ thêm "Sân " khi tên sân chưa bắt đầu bằng chữ đó.

Ghi chú: dữ liệu bh_qa do các lần chạy thử tạo ra (bình luận, báo cáo, bài ảnh của Tuấn Kiệt) đã được dọn trước lần chụp cuối, và bộ đếm đã được tính lại theo seed. Mỗi lần chạy kịch bản sẽ thêm 1 bình luận, 1 trả lời, 1 báo cáo và 1 bài ảnh; chạy lại bước báo cáo sẽ ra `409` "Bạn đã báo cáo nội dung này rồi".
