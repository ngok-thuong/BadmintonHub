# F06 · Trận đấu, ghi điểm & xếp hạng

> **Ưu tiên:** P0 (MVP). Riêng UC-06-03, UC-06-05 và UC-06-07 là P1.
> **Liên kết:** [README](../README.md) · [USE-CASES §F06](../USE-CASES.md#f06--trận-đấu-ghi-điểm--xếp-hạng) · [ERD §3 Elo](../ERD.md#3-elo-mùa-giải--huy-hiệu) · [ERD §7 Trận](../ERD.md#7-trận-đấu--ghi-điểm) · [ERD §12](../ERD.md#12-số-liệu-dẫn-xuất-không-lưu-hoặc-chỉ-lưu-cache)
> **Liên quan:** [F05 Buổi giao lưu](F05-sessions.md) (người đã check-in) · F02 Hồ sơ & Elo · F09 Bảng tin (gắn trận).
> **Logic tham chiếu:** `badmintonhub-fe/prototype/pages/matches/match-live.html` (engine ghi điểm), `match-setup.html` (ghép cặp), `club/leaderboard.html`.

---

## 1. Mục tiêu & phạm vi
**Mục tiêu:** ghép cặp nhanh và cân bằng, ghi điểm đúng luật BWF ngay tại sân, kể cả khi mất mạng. Kết quả chỉ được tính Elo khi cả hai đội đã xác nhận, và BXH CLB phải minh bạch.

**Trong phạm vi:**
- Tạo trận từ buổi, gồm ghép cặp thủ công, tự động cân bằng Elo hoặc bốc thăm ngẫu nhiên.
- Ghi điểm trực tiếp theo mô hình sự kiện, có hoàn tác (undo), sửa quyền giao cầu, nghỉ và chạy offline.
- Livescore cho người xem.
- Xác nhận hai đội, khiếu nại và huỷ trận.
- Tính Elo (K = 32), chỉnh Elo thủ công, mùa giải, bảng xếp hạng.
- Nhập kết quả trận đã đấu.

**Ngoài phạm vi:**
- Giải đấu và nhánh đấu (P2).
- Thống kê kỹ thuật từng rally như smash hay lỗi.
- Đo tốc độ cầu.
- Elo tách theo nội dung thi đấu. MVP dùng **một Elo toàn cục mỗi mùa** (README §5), xem câu hỏi mở.

## 2. Actor & quyền
| Actor | Permission key | Ghi chú |
|---|---|---|
| Ban chuyên môn | `match.create`, `match.score`, `match.void` *(mới)* | Tạo trận, chỉ định người ghi điểm, nhập kết quả, xử lý khiếu nại |
| Người ghi điểm | Là `matches.scorer_id` | Có thể là một người chơi trong trận hoặc người do BCM chỉ định. Mỗi lúc chỉ có 1 thiết bị được ghi (BR-06-14) |
| Đại diện đội | `match.confirm` | Bất kỳ người chơi nào của đội đó |
| Thành viên | `match.ranked.play`, `leaderboard.view` *(mới)* | Thành viên bị hạn chế có thể mất `match.ranked.play` (F04) |
| BCM có quyền chỉnh Elo | `elo.adjust` (`scope.can_adjust_elo = true`) | Bắt buộc step-up và biên bản |
| Hệ thống | — | Tính Elo, tự xác nhận khi hết hạn, chốt mùa, làm mới BXH |

## 3. Use case chi tiết

### UC-06-01 · Tạo trận và ghép cặp (thủ công / tự động cân bằng Elo) — P0
- **Mô tả:** chọn nội dung, tính chất và thể thức, rồi ghép 2 đội từ những người đã check-in và đang rảnh.
- **Actor:** Ban chuyên môn. **Tiền điều kiện:** buổi `ongoing` (hoặc `closed` trong vòng 30 phút trước giờ bắt đầu); có ít nhất 2 người (đơn) hoặc 4 người (đôi) đủ điều kiện. **Kích hoạt:** "Ghép cặp & tạo trận" trong `session-detail`.
- **Luồng chính:**
  1. `GET /sessions/{id}/bench` trả danh sách người `checked_in`, không ở trận `live|paused` nào. Mỗi người có Elo, giới tính, `waited_turns` và cờ phù hợp với nội dung.
  2. Chọn nội dung: `MD` (đôi nam), `XD` (đôi nam nữ), `WD` (đôi nữ), `MS`, `WS`. Chọn sân (`court_label` = "Sân 3").
  3. Chọn tính chất: "Xếp hạng Elo · K = 32" (`is_ranked = true`), hoặc "Giao hữu". Chọn thể thức: 3 game, chạm 21, deuce +2, tối đa 30 (`best_of = 3`, `points_to_win = 21`, `point_cap = 30`).
  4. Ghép cặp bằng một trong ba cách:
     - Chạm từng người vào các ô A1, A2, B1, B2.
     - Bấm "Ghép cặp tự động": `POST /sessions/{id}/pairing/suggest`, chạy thuật toán ở §3.1.
     - Bấm "Bốc thăm ngẫu nhiên".
  5. App hiển thị dự báo:
     - Tổng và trung bình Elo mỗi đội: A 2.792 (TB 1.396), B 2.886 (TB 1.443).
     - Khả năng thắng: 43% / 57%.
     - Nhãn chênh lệch: "Chênh 47 Elo TB · khá cân, B nhỉnh hơn".
     - Δ dự kiến: A thắng thì +18 / −18; B thắng thì +14 / −14 (UC-06-06).
  6. Bấm "Bắt đầu trận & ghi điểm" → `POST /sessions/{id}/matches`. Server tạo:
     - `matches` với `status = 'scheduled'`, `k_factor = 32`, `scorer_id` = người tạo.
     - 4 dòng `match_participants` (`team`, `position`, `rating_before` = Elo hiện tại).
  7. App điều hướng sang `match-live` và gửi `start`. Trận chuyển `live`, ghi `started_at`.
- **Thay thế / ngoại lệ:**
  - A1. Chỉ định người ghi điểm khác: chọn một thành viên có mặt; `scorer_id` đổi theo.
  - A2. Trận "Giao hữu": ẩn thẻ Elo, `is_ranked = false`.
  - A3. Lưu đội hình chờ (bookmark): tạo trận `scheduled` mà chưa bắt đầu, để xếp lượt kế tiếp cho sân.
  - E1. Người chưa check-in → `409 PLAYER_NOT_CHECKED_IN`.
  - E2. Người đang ở trận khác → `409 PLAYER_BUSY`.
  - E3. Sai nội dung (ví dụ chọn Bích Phương vào đôi nam, hoặc đội XD không đủ 1 nam và 1 nữ) → `422 EVENT_TYPE_MISMATCH`.
  - E4. Sân đang có trận `live|paused` trong cùng buổi → `409 COURT_BUSY`.
  - E5. Chưa đủ người → `422 NOT_ENOUGH_PLAYERS`. Ví dụ app báo "Mới có 2 nữ check-in, cần 4 người cho đôi nữ".
  - E6. Trận xếp hạng có người thiếu `match.ranked.play`, hoặc là khách không có tài khoản → `422 PLAYER_NOT_RANKED_ELIGIBLE`. Gợi ý chuyển sang giao hữu.
- **Hậu điều kiện:** trận `scheduled` hoặc `live`; người chơi trong trận không còn trên băng ghế chờ.
- **Quy tắc:** BR-06-01 … BR-06-04, BR-06-20, BR-06-21. **Màn hình:** `pages/matches/match-setup.html` (`/sessions/:id/matches/new`). **API:** `GET /sessions/{id}/bench`, `POST /sessions/{id}/pairing/suggest`, `POST /ratings/preview`, `POST /sessions/{id}/matches`, `POST /matches/{id}/start`.

#### 3.1 Thuật toán ghép cặp cân bằng (đánh đôi)
Đầu vào gồm:
- `locked`: những người BCM đã chọn sẵn, từ 0 đến 4 người.
- `pool`: những người còn lại, đủ điều kiện và đang rảnh.

Các bước:
1. Sắp `pool` theo `waited_turns` giảm dần, rồi Elo tăng dần. `waited_turns` là số trận đã bắt đầu trong buổi kể từ trận gần nhất của người đó; ai chưa đánh trận nào thì tính bằng tổng số trận đã bắt đầu.
2. Với mỗi tổ hợp `c` gồm `4 − |locked|` người lấy từ `pool`, xét bộ 4 người `F = locked ∪ c`. Bộ 4 người chỉ có 3 cách chia đội; lấy cách có `d = |TB_A − TB_B|` nhỏ nhất.
3. Điểm của tổ hợp: `score = d − 8 × Σ waited_turns(c)`. Chọn tổ hợp có `score` nhỏ nhất. Hệ số 8 nghĩa là chờ thêm 1 lượt "đáng giá" 8 Elo chênh lệch.
4. Với `XD`, chỉ xét các cách chia mà mỗi đội có 1 nam và 1 nữ.
5. Hoà điểm thì ưu tiên giữ người dùng hiện tại ở đội A (chỉ để hiển thị), rồi chọn ngẫu nhiên có seed để tái lập được.

**Ví dụ với bộ 4 người của tối nay** (TK 1.420, MQ 1.372, VĐ 1.338, HN 1.548):

| Cách chia | TB A | TB B | d |
|---|---|---|---|
| **TK + MQ vs VĐ + HN** | 1.396 | 1.443 | **47** ← chọn |
| TK + VĐ vs MQ + HN | 1.379 | 1.460 | 81 |
| TK + HN vs MQ + VĐ | 1.484 | 1.355 | 129 |

Nhãn cân bằng: d ≤ 25 là "rất cân tài cân sức"; 26 – 60 là "khá cân, X nhỉnh hơn"; trên 60 là "lệch, X mạnh hơn rõ". Với đánh đơn, thuật toán chọn 2 người có Elo gần nhau nhất, có tính `waited_turns`.

### UC-06-02 · Ghi điểm trực tiếp (có undo, đổi giao cầu, nghỉ, offline) — P0
- **Actor:** Người ghi điểm. **Tiền điều kiện:** trận `live`; thiết bị đang giữ khoá ghi điểm (BR-06-14). **Kích hoạt:** mở `match-live`.
- **Luồng chính:**
  1. App tải `GET /matches/{id}`: snapshot trạng thái và `last_seq`. App lưu engine cục bộ (bản sao của engine server).
  2. Người ghi điểm bấm "+1 Đội A" hoặc "+1 Đội B". Engine cục bộ áp luật ở §3.2 và tạo sự kiện `point` gồm:
     - `client_event_id` (UUIDv7) và `seq = last_seq + 1`.
     - `team`, `score_a_after`, `score_b_after`, `server_team`, `server_side`, `occurred_at`.
  3. App ghi sự kiện vào hàng đợi cục bộ (SQLite) trước, cập nhật UI ngay, rồi gửi `POST /matches/{id}/events`. Có thể gửi theo lô.
  4. Server kiểm tra idempotent và thứ tự (BR-06-15), chạy lại engine để đối chiếu điểm, rồi ghi `score_events` và phát `match.score` qua WebSocket.
  5. Khi một game kết thúc, server ghi `game_end` và tạo hoặc cập nhật `match_games`. App báo "Đội A thắng game 2 · 21–17. Đổi sân!"; game sau, đội thắng giao trước.
  6. Khi một đội thắng 2 game, server ghi `match_end`. Trận chuyển `finished`, có `winner_team` và `ended_at`, rồi mở sheet "Kết quả" (UC-06-04).
- **Thay thế:**
  - A1. **Hoàn tác:** nút "Hoàn tác" gửi `undo` với `reverts_seq` (đề xuất ERD). Undo huỷ sự kiện `point` hoặc `serve_change` gần nhất **chưa bị huỷ**, theo kiểu ngăn xếp nên undo nhiều lần sẽ lùi dần. Nếu điểm bị huỷ là điểm kết thúc game, game đó mở lại và `match_games` của game được xoá. Chỉ có **một nút undo chung**, không undo theo từng đội.
  - A2. **Đổi giao cầu:** gửi `serve_change` để sửa đội đang giao khi người ghi bấm nhầm. Sự kiện này không đổi tỉ số và cũng undo được.
  - A3. **Nghỉ:**
    - Engine tự bật đồng hồ 60 giây khi đội dẫn chạm 11 điểm, và 120 giây giữa các game.
    - Nút "Nghỉ 60s" gửi `pause`, sau đó `resume`. Trận chuyển `paused` rồi về `live`.
    - Có thể bấm "Bỏ qua" để dừng đếm.
  - A4. **Offline:** khi mất mạng, sự kiện vẫn được ghi vào hàng đợi cục bộ và màn hiện nhãn "Đang offline · N điểm chờ đồng bộ". Khi có mạng lại, app gửi lần lượt theo `seq` (§9).
  - A5. **Kết thúc sớm:** bấm "Kết thúc trận" khi chưa đội nào thắng 2 game. Sheet "Trận chưa kết thúc" có 3 lựa chọn: tiếp tục ghi, mô phỏng (chỉ có ở prototype), hoặc "Hủy trận (không tính Elo)". Chọn huỷ thì trận chuyển `void` và sân được trả lại.
  - A6. **Giữ màn hình sáng:** bật wakelock (xử lý ở client).
  - A7. **Đổi thiết bị ghi:** `POST /matches/{id}/scorer` chuyển khoá cho thiết bị hoặc người khác. Thiết bị cũ nhận `SCORER_CONFLICT` ở lần gửi tiếp theo.
- **Ngoại lệ:**
  - E1. Không phải người ghi điểm, hoặc khoá ghi điểm đang ở thiết bị khác → `403 NOT_SCORER` hoặc `409 SCORER_CONFLICT`.
  - E2. `seq` nhảy cóc → `409 SEQ_GAP`, `details: { last_seq }`. Client gửi lại phần còn thiếu.
  - E3. Trùng `seq` nhưng khác `client_event_id` → `409 SEQ_CONFLICT`.
  - E4. Điểm sau sự kiện không khớp kết quả engine server → `422 SCORE_STATE_MISMATCH`, trả kèm snapshot đúng. Client thay trạng thái cục bộ bằng snapshot này.
  - E5. Ghi điểm khi trận đã `finished` → `409 MATCH_FINISHED`. Undo khi không còn gì → `409 NOTHING_TO_UNDO`.
- **Hậu điều kiện:** nhật ký `score_events` đầy đủ, chạy lại từ đầu sẽ ra đúng `match_games`.
- **Quy tắc:** BR-06-05 … BR-06-16. **Màn hình:** `pages/matches/match-live.html` (`/matches/:id/live`). **API:** `GET /matches/{id}`, `POST /matches/{id}/events`, `POST /matches/{id}/scorer`, WebSocket `match:{id}`.

#### 3.2 Luật ghi điểm BWF (engine dùng chung client và server)
| # | Luật | Cài đặt trong engine (`match-live.html`) |
|---|---|---|
| 1 | Tính điểm rally: mỗi pha cầu cộng 1 điểm cho đội thắng pha đó | `rally(w)`: `sc[w]++` |
| 2 | Thắng game khi đạt `points_to_win` (21) và hơn đối thủ ít nhất 2 điểm, **hoặc** chạm `point_cap` (30) | `gameOver = (sc[t] ≥ 21 && sc[t] − sc[o] ≥ 2) \|\| sc[t] === 30` |
| 3 | Deuce từ 20–20: phải hơn 2 điểm. Ở 29–29, ai được điểm thứ 30 thì thắng | Trạng thái "DEUCE · phải hơn 2 điểm", "ĐIỂM VÀNG · AI CHẠM 30 THẮNG" |
| 4 | Đội thắng pha cầu sẽ giao pha kế tiếp | `if (srv !== w) srv = w` |
| 5 | Điểm của đội giao là **chẵn** thì giao từ **ô phải**; **lẻ** thì giao từ **ô trái** | `sideOf = sc[srv] % 2 === 0 ? 'R' : 'L'` |
| 6 | Đội đang giao thắng pha cầu thì người giao **đổi ô** (phải ↔ trái). Đội nhận không đổi vị trí. Đội nhận thắng thì giành quyền giao, **không ai đổi ô** | `if (srv === w) right[w] = 1 − right[w]` |
| 7 | Người giao là người đang đứng ở ô tương ứng với tính chẵn lẻ điểm của đội mình | `serverOf()` |
| 8 | Thắng `⌈best_of/2⌉` game (2/3) thì thắng trận | `games.filter(w).length === 2` |
| 9 | Đội thắng game giao trước ở game sau; điểm về 0–0 | `srv = w; sc = {A:0,B:0}` |
| 10 | Nghỉ 60 giây khi điểm của đội dẫn chạm 11 lần đầu trong game; nghỉ 120 giây giữa hai game | Prototype mới có nghỉ ở mốc 11; mốc 120 giây cần bổ sung |
| 11 | Đổi sân sau game 1, sau game 2, và trong game 3 khi đội dẫn chạm 11 | Prototype mới báo "Đổi sân!" sau mỗi game; cần thêm mốc 11 ở game 3 |
| 12 | Trận đã có kết quả thì không nhận thêm điểm | Nút +1 bị tắt khi `done` |

**Ví dụ (CANON):**
- Game 1: A thắng 21–18, nên A giao trước ở game 2.
- Game 2 đang 14–12, A giao từ ô phải vì 14 là số chẵn.
- Nếu A thắng pha kế tiếp: 15–12, A vẫn giao, người giao chuyển sang **ô trái** (15 lẻ).
- Nếu B thắng pha kế tiếp: 14–13, B giành quyền giao từ **ô trái** (13 lẻ), và vị trí của cả hai đội giữ nguyên.

**Tỉ số kết thúc hợp lệ của một game** (dùng cho UC-06-09 và để kiểm tra phía server), với P = `points_to_win`, C = `point_cap` và w > l:
- w = P và l ≤ P − 2 (ví dụ 21–18, 21–0);
- hoặc P < w ≤ C và w − l = 2 (ví dụ 22–20, 30–28);
- hoặc w = C và l = C − 1 (30–29).
- Tỉ số không hợp lệ, ví dụ 21–20, 23–20, 31–29.

### UC-06-03 · Theo dõi tỉ số trực tiếp — P1
- **Actor:** Thành viên. **Kích hoạt:** chạm thẻ "Đang đấu · Sân 3" trong `session-detail`, hoặc mở link "Chia sẻ livescore".
- **Luồng chính:**
  1. `GET /matches/{id}` lấy snapshot, rồi `subscribe match:{id}`.
  2. Mỗi sự kiện `match.score` mang `{ seq, game_no, score_a, score_b, server_team, server_side, games:[…], status }` để cập nhật bảng điểm, dòng diễn biến và sơ đồ giao cầu.
  3. Danh sách trận của buổi nhận `session:{id}:matches` để biết các trận đang đấu, đã xong, hoặc đang chờ sân.
- **Thay thế / ngoại lệ:**
  - A1. Mạng yếu: chuyển sang SSE `GET /matches/{id}/stream`, hoặc tự gọi lại mỗi 5 giây.
  - A2. Thấy thiếu `seq`: gọi `GET /matches/{id}/events?after_seq=n`.
  - E1. Link livescore công khai đã bị thu hồi hoặc trận đã `void` → `410 LIVESCORE_UNAVAILABLE`.
- **Quy tắc:** BR-06-17. **Màn hình:** `match-live` (chế độ chỉ xem), `session-detail`. **API:** `GET /matches/{id}`, WS `match:{id}`, `POST /matches/{id}/share-link`.

### UC-06-04 · Kết thúc trận và xác nhận kết quả (2 đội) — P0
- **Actor:** Đại diện 2 đội. **Tiền điều kiện:** trận `finished`. **Kích hoạt:** sheet "Kết quả" mở tự động khi `match_end`, hoặc thông báo "Xác nhận kết quả trận Sân 3".
- **Luồng chính:**
  1. Sheet hiển thị:
     - "Đội A thắng 2–0", kèm điểm từng game (G1 21–18, G2 21–17).
     - Elo **dự kiến** của từng người, theo `expected_a` tính tại thời điểm `finished`.
     - Dòng "Tuấn Kiệt đã xác nhận · đang chờ Văn Đức (đội B)".
  2. Mỗi đội cần **một** người trong đội xác nhận:
     - `tap`: người đó tự bấm trên app của mình → `POST /matches/{id}/confirmations { team, decision: "confirm", method: "tap" }`.
     - `qr`: người ghi điểm mở "Mã xác nhận"; đại diện đội kia quét bằng app của mình → `POST … { method: "qr", qr_token }`.
  3. Server ghi `match_confirmations` với PK `(match_id, team)` (I-14).
  4. Khi đủ A và B cùng `confirm`, trận chuyển `confirmed`. Nếu `is_ranked`, chạy UC-06-06.
  5. App hiển thị Elo thực nhận, ví dụ 1.420 → **1.438 (+18)**, kèm huy hiệu "Bạn lên hạng Vàng I!", rồi nút "Xem BXH".
- **Thay thế / ngoại lệ:**
  - A1. Một đội chọn `dispute` kèm ghi chú → trận `disputed`, sang UC-06-05.
  - A2. Hết 24 giờ mà mới có một đội xác nhận, và đội kia không khiếu nại → hệ thống **tự xác nhận** (BR-06-19). Hết 24 giờ mà chưa đội nào xác nhận → nhắc BCM. BCM có thể xác nhận thay, việc này được ghi audit.
  - A3. Trận giao hữu: vẫn cần xác nhận để lưu lịch sử, nhưng không có bước Elo.
  - E1. Người bấm không thuộc đội được khai báo → `403 NOT_PARTICIPANT`.
  - E2. Đội đã xác nhận rồi → `409 ALREADY_CONFIRMED`.
  - E3. QR sai hoặc hết hạn (hạn 5 phút) → `422 CONFIRM_QR_INVALID`.
  - E4. Trận chưa `finished` → `409 MATCH_NOT_FINISHED`.
- **Hậu điều kiện:** trận `confirmed` (và đã tính Elo nếu là trận xếp hạng), hoặc `disputed`.
- **Quy tắc:** BR-06-18, BR-06-19. **Màn hình:** `match-live` (sheet `#result`). **API:** `POST /matches/{id}/confirmations`, `GET /matches/{id}/confirm-qr`.

### UC-06-05 · Khiếu nại / huỷ kết quả trận — P1
- **Actor:** Thành viên trong trận (khiếu nại); Ban chuyên môn (xử lý, huỷ).
- **Luồng chính:**
  1. Người chơi chọn "Khiếu nại" trong vòng 24 giờ sau `finished` và nhập lý do, ví dụ "game 2 thực tế 19–21".
  2. Trận chuyển `disputed`. BCM nhận thông báo kèm toàn bộ `score_events`.
  3. BCM xử lý bằng `POST /matches/{id}/resolve`, theo một trong hai cách:
     - **Giữ kết quả, hoặc sửa điểm game** (nhập lại `match_games`, phải hợp lệ theo §3.2). Trận chuyển `confirmed`, rồi tính Elo.
     - **Huỷ trận.** Trận chuyển `void` và không tính Elo.
- **Thay thế / ngoại lệ:**
  - A1. Huỷ trận đã `confirmed` và đã tính Elo: BCM có `match.void` được huỷ trong vòng 7 ngày, có step-up. Hệ thống tạo `rating_events` đảo ngược cho từng người (`delta = −delta cũ`) và cập nhật lại `player_ratings`, gồm cả `games_played`, `wins` và `provisional_left`.
  - A2. Người khiếu nại là BCM và cũng là người xử lý → `403 SELF_RESOLVE_FORBIDDEN`. Cần một BCM khác hoặc Chủ nhiệm.
  - E1. Quá hạn khiếu nại → `409 DISPUTE_WINDOW_CLOSED`.
  - E2. Điểm sửa không hợp lệ → `422 INVALID_GAME_SCORE`.
- **Quy tắc:** BR-06-19, BR-06-26. **Màn hình:** `match-live` (sheet), `system/notifications`. **API:** `POST /matches/{id}/confirmations` (`decision = dispute`), `POST /matches/{id}/resolve`, `POST /matches/{id}/void`.

### UC-06-06 · Tính và cập nhật Elo sau trận xếp hạng — P0
- **Actor:** Hệ thống. **Kích hoạt:** trận chuyển `confirmed` và `is_ranked = true`.
- **Luồng chính:** chạy trong một transaction (job idempotent theo `match_id`).
  1. Lấy `seasons.is_current`. Khoá `player_ratings` của 4 người bằng `FOR UPDATE`, theo thứ tự `user_id` để tránh deadlock.
  2. Tính `R̄_A` và `R̄_B` là trung bình Elo **hiện tại** của từng đội. Tính `E_A = 1 / (1 + 10^((R̄_B − R̄_A)/400))` và `E_B = 1 − E_A`.
  3. Đặt `S_A = 1` nếu A thắng, ngược lại 0. Tính `Δ_A = round_half_away(32 × (S_A − E_A))` và `Δ_B = −Δ_A`. Mọi người trong cùng đội nhận cùng Δ (ERD §12).
  4. Cập nhật từng người:
     - `rating += Δ`; `peak_rating = max(peak_rating, rating)`; `games_played += 1`; `wins += S`.
     - `provisional_left = max(0, provisional_left − 1)`.
  5. Ghi `rating_events` (`reason = 'match'`, `rating_before`, `rating_after`, `delta`). Ghi `match_participants.rating_after` và `delta`, cùng `matches.expected_a`.
  6. Phát sự kiện `rating.updated`. F02 cập nhật hồ sơ, F09 có thể gợi ý đăng bài, BXH được làm mới.
- **Ví dụ số (CANON, trận 18/11 và trận mẫu tối nay):**

| Bước | Giá trị |
|---|---|
| R̄_A = (1.420 + 1.372) / 2 | **1.396** |
| R̄_B = (1.338 + 1.548) / 2 | **1.443** |
| (R̄_B − R̄_A) / 400 = 47 / 400 | 0,1175 |
| 10^0,1175 | 1,3104 |
| E_A = 1 / 2,3104 | **0,4328 ≈ 43%**, E_B ≈ **57%** |
| A thắng: 32 × (1 − 0,4328) = 18,15 | **Δ = +18** cho TK và MQ, **−18** cho VĐ và HN |
| B thắng: 32 × (0 − 0,4328) = −13,85 | **Δ = −14** cho TK và MQ, **+14** cho VĐ và HN |

| Người | Elo trước | Nếu A thắng | Hạng sau | Nếu B thắng | Hạng sau |
|---|---|---|---|---|---|
| Tuấn Kiệt | 1.420 (Vàng II) | 1.438 | **Vàng I** (lên hạng) | 1.406 | Vàng II |
| Minh Quân | 1.372 (Vàng II) | 1.390 | Vàng II | 1.358 | **Vàng III** (xuống) |
| Văn Đức | 1.338 (Vàng III) | 1.320 | Vàng III | 1.352 | Vàng III |
| Hải Nam | 1.548 (Bạch Kim III) | 1.530 | Bạch Kim III | 1.562 | Bạch Kim III |

- **Ngoại lệ:**
  - E1. Job chạy lại → không làm gì, vì đã tồn tại `rating_events` có `match_id` này và `reason = 'match'`.
  - E2. Người chơi chưa có `player_ratings` trong mùa hiện tại → tạo bản ghi với `rating` lấy từ mùa trước (hoặc `self_assessed_rating` nếu chưa từng có) và `provisional_left = 5` nếu chưa từng có.
- **Quy tắc:** BR-06-22 … BR-06-25. **API:** nội bộ (worker). Kết quả đọc qua `GET /matches/{id}` và `GET /users/{id}/rating-events`.

### UC-06-07 · Chỉnh Elo thủ công kèm biên bản — P1
- **Actor:** BCM có `elo.adjust` (`scope.can_adjust_elo = true`).
- **Luồng chính:**
  1. Vào `admin/member-access?tab=pro` → "Chỉnh Elo". Nhập `delta` (ví dụ −30) và biên bản `note` (tối thiểu 20 ký tự, kèm liên kết trận nếu có).
  2. Xác thực lại (UC-04-05).
  3. `POST /clubs/{id}/members/{uid}/rating-adjustments`. Server ghi `rating_events` (`reason = 'manual_adjust'`, `adjusted_by`, `note`, `match_id` có thể null), cập nhật `player_ratings` và ghi `audit_logs` (`action = 'rating.adjust'`).
- **Ngoại lệ:**
  - E1. Tự chỉnh Elo cho chính mình → `403 SELF_ADJUST_FORBIDDEN`.
  - E2. |delta| > 200 trong một lần, hoặc tổng chỉnh trong 30 ngày vượt 300 → `422 RATING_ADJUST_LIMIT`.
  - E3. Thiếu step-up → `401 STEP_UP_REQUIRED`. Thiếu biên bản → `422 NOTE_REQUIRED`.
- **Quy tắc:** BR-06-27. **Màn hình:** `pages/admin/member-access.html?tab=pro`.

### UC-06-08 · Xem bảng xếp hạng CLB (tháng / mùa / tất cả) — P0
- **Actor:** Thành viên. **Kích hoạt:** tab CLB → "Xếp hạng".
- **Luồng chính:**
  1. `GET /clubs/{id}/leaderboard?period=month|season|all&cursor=`.
  2. Server lấy thành viên `active` của CLB, ghép với `player_ratings` của mùa hiện tại, và **loại** người có `provisional_left > 0` (BR-06-25). Sắp xếp theo `rating` giảm dần; hoà thì người có `wins` nhiều hơn đứng trên, tiếp theo là người đạt mức Elo đó sớm hơn (`rating_events.created_at` gần nhất cũ hơn).
  3. Mỗi dòng gồm: hạng, mũi tên thay đổi so với snapshot đầu kỳ (▲2), avatar, tên, hạng Elo, số trận T–B và tỉ lệ thắng, Elo, Δ trong kỳ.
  4. Thẻ "Vị trí của bạn" của Tuấn Kiệt: #4, Vàng II, 16 trận · 11T – 5B · thắng 69%, "+18 hôm qua", "Chuỗi 4", 1.420 Elo.
  5. Top 3 (podium): Minh Hoàng 1.612, Hải Nam 1.548, Bích Phương 1.486.
  6. Thang hạng: "Vàng II → Vàng I còn 14 Elo" (1.434 − 1.420).
- **Kỳ xem:**

| Kỳ | Cách tính cột phụ | Ví dụ (Tuấn Kiệt) |
|---|---|---|
| Tháng | Σ `rating_events.delta` trong tháng; số trận và số thắng trong tháng | Tháng 11/2026: +82, 16 trận, 11 thắng |
| Mùa | Σ delta từ `seasons.starts_on`; hạng tính theo Elo mùa | Mùa hiện tại: +104 |
| Tất cả | Tổng số trận xếp hạng từ khi vào CLB; vẫn xếp theo Elo hiện tại | 128 trận |

- **Thay thế / ngoại lệ:**
  - A1. "Quy tắc Elo": sheet tĩnh trình bày E, Δ và ví dụ 18/11 (+18).
  - A2. Chạm một dòng → mở `profile/player?p=HN`.
  - A3. Người chơi đặt `user_settings.elo_visibility = 'private'`: vẫn xếp hạng nhưng hiện "Ẩn" thay cho số Elo (xem câu hỏi mở).
  - A4. Dữ liệu đọc từ cache được làm mới tối đa 15 phút một lần, và làm mới ngay khi có `rating.updated`. App hiện "cập nhật 15 phút trước".
- **Quy tắc:** BR-06-25, BR-06-28, BR-06-29. **Màn hình:** `pages/club/leaderboard.html` (`/clubs/:id/leaderboard`). **API:** `GET /clubs/{id}/leaderboard`, `GET /seasons/current`, `GET /tiers`.

### UC-06-09 · Nhập kết quả trận đã đấu (không ghi điểm trực tiếp) — P0
- **Actor:** Ban chuyên môn. **Tiền điều kiện:** người chơi đã check-in buổi đó; buổi chưa `settled` quá 7 ngày.
- **Luồng chính:**
  1. Ở `match-setup` chọn "Nhập kết quả" → chọn đội hình như UC-06-01 → nhập điểm từng game, ví dụ 21–18, 19–21, 21–15.
  2. App và server kiểm tra từng game theo §3.2 và kiểm tra số game: trận dừng ngay khi một đội thắng đủ 2 game, và không có game thừa.
  3. `POST /sessions/{id}/matches/results`. Server tạo `matches` với `status = 'finished'`, `scorer_id` = BCM, kèm `match_games`, `started_at` và `ended_at` theo giờ người nhập khai. **Không có** `score_events`.
  4. Gửi yêu cầu xác nhận cho 2 đội (UC-06-04). Ví dụ trận 18/11 A thắng 2–1, Tuấn Kiệt +18.
- **Ngoại lệ:**
  - E1. Điểm game không hợp lệ (21–20, 31–29) → `422 INVALID_GAME_SCORE`, `details: { game_no }`.
  - E2. Thừa game (ví dụ nhập game 3 khi A đã thắng 2–0) → `422 INVALID_MATCH_SCORE`.
  - E3. Người chơi không có mặt ở buổi → `409 PLAYER_NOT_CHECKED_IN`.
- **Quy tắc:** BR-06-07, BR-06-18, BR-06-30. **Màn hình:** `pages/matches/match-setup.html`. **API:** `POST /sessions/{id}/matches/results`.

## 4. Quy tắc nghiệp vụ
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-06-01 | Chỉ người `checked_in` của buổi và không ở trận `live`/`paused` nào mới được xếp vào trận | Ghép đúng người có mặt |
| BR-06-02 | Nội dung: `MD` gồm 4 nam, `WD` gồm 4 nữ, `XD` mỗi đội 1 nam và 1 nữ, `MS`/`WS` gồm 2 người cùng giới. Giới tính lấy từ `player_profiles.gender` | Luật nội dung |
| BR-06-03 | Mỗi `court_label` trong một buổi chỉ có tối đa 1 trận `live`/`paused` | Một sân một trận |
| BR-06-04 | Ghép tự động theo §3.1: tối thiểu `d − 8·Σ waited_turns`; với 4 người thì xét đủ 3 cách chia | Cân bằng và công bằng lượt chờ |
| BR-06-05 | Mặc định thể thức là `best_of = 3`, `points_to_win = 21`, `point_cap = 30`. Có thể chọn 1 game hoặc chạm 11/15 (`point_cap` mặc định = `points_to_win + 9`, tối đa 30) | BWF và prototype `match-setup` |
| BR-06-06 | Engine ghi điểm tuân theo bảng §3.2. Server là nguồn đúng, client chạy bản sao để phản hồi tức thì | Chống sai lệch |
| BR-06-07 | Một game chỉ kết thúc ở tỉ số hợp lệ (§3.2); trận kết thúc khi một đội thắng `⌈best_of/2⌉` game | Không cho "kết thúc" ở 18–16 như bản Stitch |
| BR-06-08 | Undo là ngăn xếp chung cho cả trận, chỉ huỷ `point` và `serve_change`. Không xoá bản ghi: undo là một sự kiện mới | Nhật ký chỉ ghi thêm, đồng bộ offline an toàn |
| BR-06-09 | Undo vượt qua ranh giới game thì mở lại game đó. Sau `match_end`, undo chỉ được khi chưa đội nào xác nhận; trận quay về `live` | Sửa bấm nhầm điểm cuối |
| BR-06-10 | Nghỉ 60 giây khi đội dẫn chạm 11; nghỉ 120 giây giữa các game. Trong lúc `paused` không nhận `point` | BWF |
| BR-06-11 | Đổi sân sau mỗi game và ở game quyết định khi đội dẫn chạm 11 | BWF |
| BR-06-12 | Đội thắng game sẽ giao trước ở game kế tiếp | BWF |
| BR-06-13 | Mỗi `score_events` lưu đủ trạng thái sau sự kiện (`score_a_after`, `score_b_after`, `server_team`, `server_side`) để livescore không phải chạy lại cả nhật ký | Đọc nhanh, dưới 2 giây |
| BR-06-14 | Tại một thời điểm chỉ một thiết bị giữ khoá ghi điểm của trận. Chuyển khoá phải gọi API, và thiết bị cũ bị từ chối | Tránh hai chuỗi `seq` song song |
| BR-06-15 | Mỗi sự kiện có `client_event_id` (UUIDv7) và `seq` liên tục. Server nhận khi `seq = last_seq + 1`; trùng `client_event_id` thì trả ack cũ; nhảy cóc thì báo `SEQ_GAP` | I-09 |
| BR-06-16 | `occurred_at` do client gửi chỉ dùng để hiển thị và thống kê. Thứ tự sự kiện **chỉ theo `seq`**. Server kẹp `occurred_at` trong khoảng [`started_at`, giờ nhận + 2 phút] | Lệch đồng hồ thiết bị |
| BR-06-17 | Livescore cho thành viên CLB. Link công khai là token có thể thu hồi, hết hạn sau `ended_at + 24h` | Quyền riêng tư |
| BR-06-18 | Kết quả được ghi nhận khi **mỗi đội có một người trong đội** xác nhận (`tap` trên app của chính mình, hoặc `qr` quét bằng app của mình). Không ai được xác nhận thay đội kia | Chống gian lận |
| BR-06-19 | Thời hạn xác nhận hoặc khiếu nại là 24 giờ sau `finished`. Một đội đã xác nhận và đội kia im lặng thì tự xác nhận. Không đội nào xác nhận thì BCM quyết định | Không treo Elo |
| BR-06-20 | Trận xếp hạng yêu cầu mọi người chơi có tài khoản và có `match.ranked.play`. Khách không có tài khoản chỉ được đánh giao hữu | Elo gắn với user |
| BR-06-21 | Giá trị mặc định của `is_ranked` lấy từ cài đặt buổi ("Tính Elo cho các trận"); BCM đổi được theo từng trận | Prototype `session-create` |
| BR-06-22 | Elo chỉ được tính khi trận `confirmed` **và** `is_ranked`. Mỗi trận chỉ tính một lần | ERD §10 |
| BR-06-23 | `E_A = 1/(1+10^((R̄_B − R̄_A)/400))`, với R̄ là trung bình Elo của đội; `Δ = round_half_away(32·(S − E))`; cả đội nhận cùng Δ; tổng Δ của hai đội bằng 0 | ERD §12, CANON |
| BR-06-24 | Elo dùng để tính là Elo **tại lúc xác nhận**, xử lý tuần tự theo thứ tự xác nhận. Số dự kiến ở `match-setup` có thể lệch 1–2 điểm nếu người chơi có trận khác được xác nhận xen giữa | Nhất quán khi nhiều trận song song |
| BR-06-25 | 5 trận xếp hạng đầu (`provisional_left > 0`) gắn nhãn Elo "tạm" và không hiện trên BXH. Elo khởi điểm lấy theo `self_assessed_rating` (1.000 / 1.200 / 1.350 / 1.500) | ERD §12, CANON |
| BR-06-26 | Huỷ một trận đã tính Elo thì phải có bút toán Elo đảo ngược cho từng người, không sửa `rating_events` cũ | Lịch sử chỉ ghi thêm |
| BR-06-27 | Chỉnh tay: có step-up, có biên bản, không tự chỉnh cho mình, \|Δ\| ≤ 200 mỗi lần, tổng ≤ 300 trong 30 ngày, ghi audit | F04, chống lạm quyền |
| BR-06-28 | Hạng (tier) suy ra từ `tier_definitions` theo Elo: Đồng < 1.100; Bạc, Vàng, Bạch Kim mỗi hạng 200 Elo chia 3 bậc III → I; Kim Cương ≥ 1.700. Không lưu tier vào hồ sơ | CANON thang hạng |
| BR-06-29 | Tại một thời điểm có đúng 1 mùa `is_current`. Đầu mùa mới, Elo được chuyển tiếp nguyên (mặc định); có thể chọn reset mềm qua `rating_events.reason = 'season_reset'` | ERD §3 |
| BR-06-30 | Chỉ được nhập kết quả trận đã đấu trong vòng 7 ngày kể từ buổi; vẫn cần xác nhận 2 đội | Hạn chế nhập bù tuỳ tiện |

## 5. Trạng thái & luồng

### 5.1 Trạng thái trận (`matches.status`)
```mermaid
stateDiagram-v2
  [*] --> scheduled: Tạo trận
  [*] --> finished: Nhập kết quả UC-06-09
  scheduled --> live: Bắt đầu
  live --> paused: Nghỉ
  paused --> live: Tiếp tục
  live --> finished: match_end
  finished --> live: Undo điểm cuối, chưa ai xác nhận
  finished --> confirmed: Hai đội xác nhận hoặc hết hạn 24h
  finished --> disputed: Một đội khiếu nại
  disputed --> confirmed: BCM giữ hoặc sửa điểm
  disputed --> void: BCM huỷ
  scheduled --> void: Huỷ
  live --> void: Huỷ trận, không tính Elo
  paused --> void: Huỷ trận
  confirmed --> void: BCM huỷ trong 7 ngày, đảo Elo
  confirmed --> [*]
  void --> [*]
```

### 5.2 Ghi điểm offline và đồng bộ
```mermaid
sequenceDiagram
  autonumber
  actor SC as Người ghi điểm
  participant App as App và engine cục bộ
  participant Q as Hàng đợi SQLite
  participant API
  participant WS as Realtime
  SC->>App: +1 Đội A, tỉ số 15-12
  App->>Q: Lưu event seq 27, client_event_id e27
  App->>API: POST events seq 27
  API-->>App: ack 27
  API->>WS: match.score 15-12
  Note over App,API: Mất mạng
  SC->>App: +1 B, +1 A, Hoàn tác
  App->>Q: seq 28 point B, seq 29 point A, seq 30 undo reverts 29
  App-->>SC: Offline, 3 điểm chờ đồng bộ
  Note over App,API: Có mạng lại
  App->>API: POST events batch 28 đến 30
  API->>API: Replay engine, kiểm tra tỉ số
  API-->>App: ack 28, 29, 30, last_seq 30
  API->>WS: match.score 15-13
  App->>API: Gửi lại seq 28 do timeout
  API-->>App: Trùng client_event_id, trả ack cũ
```

### 5.3 Xác nhận và tính Elo
```mermaid
sequenceDiagram
  autonumber
  actor TK as Tuấn Kiệt, đội A
  actor VD as Văn Đức, đội B
  participant API
  participant W as Worker Elo
  participant DB as PostgreSQL
  API-->>TK: match finished, A thắng 2-0
  TK->>API: POST confirmations team A, tap
  API->>DB: INSERT match_confirmations A
  VD->>API: Quét QR, POST confirmations team B, qr
  API->>DB: INSERT match_confirmations B, status confirmed
  API->>W: enqueue rating match_id
  W->>DB: BEGIN, khoá 4 player_ratings theo user_id
  W->>W: E_A 0,4328, delta +18 và -18
  W->>DB: UPDATE ratings, INSERT rating_events, COMMIT
  W-->>TK: Push, 1.420 lên 1.438, Vàng I
```

## 6. Dữ liệu
| Bảng | Cột chính | Ghi chú |
|---|---|---|
| `matches` | `session_id`, `club_id`, `event_type`, `is_ranked`, `best_of`, `points_to_win`, `point_cap`, `court_label`, `scorer_id`, `status`, `winner_team`, `started_at`, `ended_at`, `k_factor` (32), `expected_a` | Trạng thái theo ERD §10 |
| `match_participants` | `team`, `position`, `rating_before`, `rating_after`, `delta` | 2 hoặc 4 dòng mỗi trận |
| `match_games` | `game_no`, `score_a`, `score_b`, `winner_team` | Dẫn xuất từ `score_events`, hoặc nhập tay |
| `score_events` | `seq`, `game_no`, `kind`, `team`, `score_a_after`, `score_b_after`, `server_team`, `server_side`, `client_event_id`, `occurred_at`, `recorded_by` | I-09 |
| `match_confirmations` | `team`, `user_id`, `method`, `decision`, `note` | I-14 |
| `player_ratings` | `rating`, `peak_rating`, `games_played`, `wins`, `provisional_left` | I-13 |
| `rating_events` | `rating_before`, `rating_after`, `delta`, `reason`, `adjusted_by`, `note` | Chỉ ghi thêm |
| `seasons`, `tier_definitions` | `is_current`, `starts_on`, `ends_on`; `min_rating`, `max_rating` | Tra hạng |

**Đề xuất bổ sung ERD:**
| # | Đề xuất | Lý do |
|---|---|---|
| D-06-01 | `score_events.reverts_seq bigint` (null nếu không phải `undo`) | Undo dạng ngăn xếp cần trỏ tới sự kiện bị huỷ (BR-06-08) |
| D-06-02 | `score_events.received_at timestamptz` (giờ server) và `device_id uuid` | Phân biệt giờ client và giờ server; truy vết thiết bị ghi |
| D-06-03 | `matches.scorer_device_id uuid` (khoá ghi điểm) | BR-06-14 |
| D-06-04 | `matches.end_reason text` (`completed\|retired\|walkover\|cancelled`) và `matches.confirm_deadline_at timestamptz` | Phân biệt bỏ cuộc với huỷ; phục vụ job tự xác nhận |
| D-06-05 | `rating_events.reason` thêm giá trị `match_void` | Đảo Elo khi huỷ trận (BR-06-26), tách khỏi `manual_adjust` |
| D-06-06 | `score_events.kind` thêm `switch_ends`, hoặc ghi rõ `pause` kèm `data.reason = interval_11\|between_games\|manual` | Diễn biến nghỉ và đổi sân |
| D-06-07 | Bảng `leaderboard_snapshots (club_id, period, period_key, user_id, rank, rating, taken_at)` | Tính mũi tên ▲▼ thay đổi hạng và cache 15 phút |
| D-06-08 | `sessions.ranked_default bool` (trùng với D-05-02) | BR-06-21 |

## 7. API

### 7.1 REST (`/api/v1`)
| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| GET | `/sessions/{id}/bench` | `match.create` | Người đã check-in và đang rảnh, kèm `waited_turns` | — |
| POST | `/sessions/{id}/pairing/suggest` | `match.create` | Gợi ý đội hình cân bằng (§3.1) | `NOT_ENOUGH_PLAYERS` |
| POST | `/ratings/preview` | Thành viên | `{team_a:[ids], team_b:[ids]}` → `E_A`, Δ khi thắng và khi thua | — |
| POST | `/sessions/{id}/matches` | `match.create` | Tạo trận | `PLAYER_NOT_CHECKED_IN`, `PLAYER_BUSY`, `EVENT_TYPE_MISMATCH`, `COURT_BUSY`, `PLAYER_NOT_RANKED_ELIGIBLE` |
| POST | `/matches/{id}/start` | Người ghi điểm | `scheduled → live`, nhận khoá ghi điểm | `COURT_BUSY` |
| GET | `/sessions/{id}/matches` | Thành viên | Danh sách trận của buổi (đang đấu, chờ sân, đã xong) | — |
| GET | `/matches/{id}` | Thành viên | Snapshot trạng thái, `last_seq`, xác nhận | — |
| POST | `/matches/{id}/events` | Người ghi điểm | Gửi 1..200 sự kiện (`point`, `undo`, `serve_change`, `pause`, `resume`) | `NOT_SCORER`, `SCORER_CONFLICT`, `SEQ_GAP`, `SEQ_CONFLICT`, `SCORE_STATE_MISMATCH`, `MATCH_FINISHED`, `NOTHING_TO_UNDO`, `MATCH_PAUSED`, `MATCH_NOT_STARTED` |
| GET | `/matches/{id}/events?after_seq=` | Thành viên | Lấy bù sự kiện | — |
| POST | `/matches/{id}/scorer` | Người ghi điểm hoặc BCM | Chuyển khoá ghi điểm | — |
| GET | `/matches/{id}/confirm-qr` | Người ghi điểm | Token QR xác nhận (5 phút) | — |
| POST | `/matches/{id}/confirmations` | `match.confirm` (người trong đội) | Xác nhận hoặc khiếu nại | `NOT_PARTICIPANT`, `ALREADY_CONFIRMED`, `CONFIRM_QR_INVALID`, `MATCH_NOT_FINISHED`, `DISPUTE_WINDOW_CLOSED` |
| POST | `/matches/{id}/resolve` | `match.score` | Xử lý khiếu nại | `INVALID_GAME_SCORE`, `SELF_RESOLVE_FORBIDDEN` |
| POST | `/matches/{id}/void` | `match.void` | Huỷ trận (đảo Elo nếu đã tính) | `STEP_UP_REQUIRED`, `VOID_WINDOW_CLOSED` |
| POST | `/sessions/{id}/matches/results` | `match.score` | Nhập kết quả đã đấu | `INVALID_GAME_SCORE`, `INVALID_MATCH_SCORE` |
| POST | `/matches/{id}/share-link` | Thành viên trong trận | Tạo hoặc thu hồi link livescore | — |
| POST | `/clubs/{id}/members/{uid}/rating-adjustments` | `elo.adjust` | Chỉnh Elo tay | `SELF_ADJUST_FORBIDDEN`, `RATING_ADJUST_LIMIT`, `NOTE_REQUIRED`, `STEP_UP_REQUIRED` |
| GET | `/clubs/{id}/leaderboard?period=&cursor=` | Thành viên | BXH | — |
| GET | `/users/{id}/rating-events?cursor=` | Theo `elo_visibility` | Lịch sử Elo (F02) | — |
| GET | `/seasons/current` · `/tiers` | Đăng nhập | Mùa hiện tại, thang hạng | — |

Ví dụ phản hồi `POST /matches/{id}/events` khi một phần lô bị từ chối:
```json
{ "accepted": [28, 29], "duplicates": [], "rejected": [{ "seq": 30, "code": "SCORE_STATE_MISMATCH" }],
  "last_seq": 29, "state": { "game_no": 2, "score_a": 15, "score_b": 13, "server_team": "B", "server_side": "left" } }
```

### 7.2 Realtime (livescore)
- **Kênh:**
  - WebSocket `match:{id}` (sự kiện `match.score`, `match.status_changed`, `match.confirmation`).
  - `session:{id}:matches` (danh sách trận của buổi).
  - `club:{id}:leaderboard` (sự kiện `leaderboard.updated`).
- **Dự phòng:** SSE `GET /matches/{id}/stream`, gửi `Last-Event-ID = seq` để nối lại.
- **Payload `match.score`:** `{ seq, game_no, score_a, score_b, server_team, server_side, games: [{no, a, b, w}], status, interval_until? }`. Độ trễ dưới 2 giây (NFR-04).

## 8. Thông báo & sự kiện
| Sự kiện | Người nhận | `notifications.type` | Nội dung mẫu |
|---|---|---|---|
| Được xếp vào trận | 4 người chơi | `match_assigned` | "Bạn vào Sân 3 · đôi nam · xếp hạng" |
| Cần xác nhận | Đội chưa xác nhận | `match_confirm_request` | "Xác nhận kết quả Sân 3: A thắng 2–0" |
| Trận bị khiếu nại | BCM | `match_disputed` | "Văn Đức khiếu nại trận Sân 3" |
| Elo cập nhật | 4 người chơi | `rating_updated` | "+18 Elo · thắng 2–1 trước Văn Đức và Hải Nam" |
| Lên hoặc xuống hạng | Người chơi | `tier_changed` | "Bạn lên hạng Vàng I!" |
| Elo bị chỉnh tay | Người bị chỉnh | `rating_adjusted` | "BCM chỉnh −30 Elo · lý do: …" |
| Mùa giải kết thúc | Thành viên | `season_ended` | "Mùa Thu 2026 kết thúc 30/11 · bạn hạng #4" |

Sự kiện miền: `match.created`, `match.finished`, `match.confirmed`, `match.voided`, `rating.updated`. F09 dùng `match.confirmed` để gắn trận vào bài viết.

## 9. Trường hợp biên & NFR riêng
| Tình huống | Xử lý |
|---|---|
| **Mất mạng giữa trận** | Engine cục bộ vẫn ghi điểm và hàng đợi lưu bền. Khi app bị tắt rồi mở lại, trạng thái được khôi phục từ SQLite. Người xem livescore thấy "Mất kết nối với người ghi điểm" sau 10 giây không có sự kiện |
| **Offline lâu, server đã đổi trạng thái** (BCM huỷ trận) | Lô gửi lên nhận `MATCH_FINISHED` hoặc `void`. App báo cho người ghi, giữ bản ghi cục bộ để đối chiếu và không ép ghi lên server |
| **Hai thiết bị cùng ghi** | Khoá ghi điểm (BR-06-14). Thiết bị không giữ khoá gửi sự kiện thì nhận `SCORER_CONFLICT`; `UNIQUE (match_id, seq)` là chốt chặn cuối |
| **Gửi lại do timeout** | Trùng `client_event_id` thì server trả ack cũ, không tạo bản ghi mới (I-09) |
| **Lệch đồng hồ thiết bị** (ví dụ chậm 7 phút) | Thứ tự chỉ dựa trên `seq`; `occurred_at` bị kẹp lại (BR-06-16). Đồng hồ trận trên UI tính theo `started_at` của server cộng với độ lệch đo được từ header `Date` |
| **Undo sau khi đã đồng bộ** | Gửi sự kiện `undo` như bình thường; không bao giờ xoá `score_events` |
| **Hai trận của cùng một người được xác nhận cùng lúc** | Khoá `player_ratings` theo thứ tự `user_id`, xử lý tuần tự, mỗi trận dùng Elo mới nhất (BR-06-24) |
| **Người chơi rời CLB** | Giữ lịch sử trận và Elo; không hiện trên BXH CLB khi `status <> 'active'` |
| **Pin yếu hoặc chạm nhầm** | Nút +1 cao 72 pt, tách xa nút undo; rung nhẹ 12 ms; wakelock |
| **Trận đơn** | Mỗi đội 1 người; Elo đội bằng Elo cá nhân. Sơ đồ giao cầu dùng ô đơn (giữ quy tắc chẵn phải, lẻ trái) |
| **Hiệu năng** | `POST /events` p95 dưới 150 ms. Replay engine ở server chỉ chạy từ `game_end` gần nhất (snapshot mỗi game) |

## 10. Tiêu chí chấp nhận
**UC-06-01**
- *Given* 7 người đã check-in (5 nam phù hợp đôi nam), *When* bấm "Ghép cặp tự động" và cả 5 có cùng `waited_turns`, *Then* đội hình gợi ý có chênh TB nhỏ nhất. Với bộ {TK, MQ, VĐ, HN}, cách chia là TK + MQ vs VĐ + HN, d = 47, và UI hiện 43% / 57%.
- *Given* chọn "Đôi nam" và chạm Bích Phương, *When* thêm vào đội, *Then* bị chặn với thông báo "không phù hợp nội dung", và server trả `EVENT_TYPE_MISMATCH` nếu vẫn gửi lên.
- *Given* Sân 3 đang có trận `live`, *When* tạo trận mới ở Sân 3, *Then* nhận `409 COURT_BUSY`.

**UC-06-02**
- *Given* game 2 đang 14–12 và A giao từ ô phải, *When* bấm +1 A, *Then* tỉ số 15–12, A vẫn giao, người giao chuyển sang ô trái.
- *Given* 14–12 và A giao, *When* bấm +1 B, *Then* tỉ số 14–13, B giao từ ô trái, vị trí các người chơi không đổi.
- *Given* 20–20, *When* A được điểm, *Then* 21–20 chưa kết thúc game. *Given* 29–29, *When* B được điểm, *Then* B thắng game 30–29.
- *Given* vừa bấm nhầm +1 A làm A thắng game 2 với tỉ số 21–19, *When* bấm "Hoàn tác", *Then* game 2 mở lại ở 20–19, `match_games` của game 2 bị xoá, và có một sự kiện `undo` với `reverts_seq` trỏ đúng sự kiện.
- *Given* máy ở chế độ máy bay và ghi thêm 3 điểm, *When* bật mạng, *Then* server nhận đủ 3 sự kiện theo đúng `seq`, livescore khớp tỉ số trên máy người ghi, và không có sự kiện trùng.
- *Given* một thiết bị thứ hai của BCM gửi sự kiện, *When* khoá đang ở thiết bị của Tuấn Kiệt, *Then* nhận `409 SCORER_CONFLICT`.

**UC-06-04**
- *Given* trận `finished` A thắng 2–0, *When* Tuấn Kiệt (A) bấm xác nhận và Văn Đức (B) quét QR, *Then* trận `confirmed`, có 2 dòng `match_confirmations`, và Elo được tính đúng một lần.
- *Given* Tuấn Kiệt đã xác nhận cho đội A, *When* Minh Quân (cũng đội A) xác nhận, *Then* nhận `409 ALREADY_CONFIRMED`.
- *Given* chỉ đội A xác nhận và đã qua 24 giờ không có khiếu nại, *When* job chạy, *Then* trận tự `confirmed`.

**UC-06-06**
- *Given* A (TB 1.396) thắng B (TB 1.443) trong trận xếp hạng, *When* tính Elo, *Then* `expected_a ≈ 0,4328`, TK 1.420 → 1.438, MQ 1.372 → 1.390, VĐ 1.338 → 1.320, HN 1.548 → 1.530. Có 4 `rating_events` với `delta` ±18 và tổng bằng 0.
- *Given* B thắng, *When* tính Elo, *Then* mỗi người A −14, mỗi người B +14, và Minh Quân xuống Vàng III (1.358).
- *Given* job Elo chạy lại cho cùng trận, *When* xử lý, *Then* không có thay đổi nào.
- *Given* trận giao hữu đã `confirmed`, *When* xử lý, *Then* không tạo `rating_events`.

**UC-06-08**
- *Given* BXH tháng 11 của Smashers Q7, *When* mở, *Then* top 3 là Minh Hoàng 1.612, Hải Nam 1.548, Bích Phương 1.486; Tuấn Kiệt ở #4 với "11T – 5B · 69%" và dòng "Vàng II → Vàng I còn 14 Elo".
- *Given* một thành viên có `provisional_left = 2`, *When* mở BXH, *Then* người đó không có trong bảng, và hồ sơ của họ hiện nhãn "Elo tạm".
- *Given* một trận vừa được xác nhận, *When* sau dưới 2 giây, *Then* kênh `club:{id}:leaderboard` phát `leaderboard.updated`.

**UC-06-09**
- *Given* BCM nhập 21–18, 19–21, 21–15, *When* lưu, *Then* trận `finished` với 3 `match_games`, `winner_team = 'A'`, và 2 đội nhận yêu cầu xác nhận.
- *Given* nhập game 21–20, *When* lưu, *Then* nhận `422 INVALID_GAME_SCORE` với `details.game_no = 1`.
- *Given* nhập 21–10, 21–12, 21–5, *When* lưu, *Then* nhận `422 INVALID_MATCH_SCORE` (thừa game 3).

## 11. Câu hỏi mở
1. **Elo theo nội dung:** README chốt một Elo toàn cục mỗi mùa, nhưng prototype BXH bản Stitch có tab "Đơn nam / Đôi nam / Đôi nam nữ". Có cần tách Elo theo nội dung ở P1 không?
2. **Tên và độ dài mùa:** ERD ví dụ "Mùa 2026" (theo năm); `leaderboard.html` ghi "Mùa Thu 2026 · 09–11, kết thúc 30/11" (theo quý). Cần chốt chu kỳ mùa và quy tắc chuyển Elo sang mùa mới (giữ nguyên, hay reset mềm).
3. **Tự xác nhận sau 24 giờ** (BR-06-19): PO có chấp nhận không, hay phải có đủ 2 đội?
4. **Bỏ cuộc hoặc chấn thương giữa trận:** tính thắng cho đội còn lại (`retired`) và có tính Elo không? Hiện chỉ có lựa chọn huỷ (`void`).
5. **Trận xếp hạng với thể thức 1 game hoặc chạm 11/15:** vẫn dùng K = 32? Đề xuất: chỉ cho xếp hạng khi `best_of = 3` và `points_to_win = 21`.
6. **`elo_visibility = 'private'`:** vẫn đứng trong BXH CLB (ẩn số) hay bị loại khỏi BXH?
7. **Mốc nghỉ 120 giây giữa game và đổi sân ở mốc 11 của game 3:** prototype chưa có. Xác nhận cần bổ sung vào engine.
8. **Khoá quyền mới** `match.void`, `leaderboard.view`: cần F04 bổ sung.
9. Số liệu trong `leaderboard.html` (TK: tháng +82, mùa +104, tổng 128 trận) chưa có trong CANON. Đề xuất đưa vào CANON để làm seed.
