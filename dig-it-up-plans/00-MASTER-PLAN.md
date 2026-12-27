# 00 — Master Plan: Dig It Up (tích hợp vào Godot 4.3 & Relay hiện tại)

> **Trạng thái:** Bản v2.0 (đã cập nhật khớp với `godot_project/` + `relay/`)  
> **Thư mục tài liệu:** `dig-it-up-plans/`  
> **Bộ tài liệu liên quan:**
> - [01-MODE-SELECTION-ARCH.md](./01-MODE-SELECTION-ARCH.md) — Kiến trúc chọn chế độ chơi trên `Lobby.gd`, `GameState.gd`, `NetworkManager.gd` & `relay/server.mjs`
> - [02-DIG-IT-UP-SPEC.md](./02-DIG-IT-UP-SPEC.md) — Đặc tả chi tiết gameplay, cân bằng số liệu, nâng cấp tăng giá & quy chuẩn pixel art
> - [03-TDD-PLAN.md](./03-TDD-PLAN.md) — Kế hoạch TDD cho GDScript headless (`godot_project/tests/`) và Relay (`relay/`)

---

## 1. Mục tiêu sản phẩm & phạm vi tích hợp

Tích hợp chế độ chơi **Dig It Up** (lấy cảm hứng từ Gimkit) **trực tiếp vào dự án hiện tại** (`godot_project/` — Godot 4.3 HTML5 single-threaded + `relay/server.mjs` WebSocket 2–4 người chơi), giữ nguyên toàn bộ chế độ **Don't Look Down** sẵn có:

1. **Chọn chế độ ngay tại Lobby:** Cả khi chơi **Solo** lẫn khi **Tạo phòng multiplayer**, người chơi/Host chọn rõ giữa **`Don't Look Down`** và **`Dig It Up`** (không đổi khi ván đã bắt đầu).
2. **Không có trả lời câu hỏi trắc nghiệm** để lấy năng lượng. Người chơi đào trực tiếp bằng cuốc.
3. **Quay về Home mọi lúc** bằng cách **nhấn giữ phím `H` liên tục 3 giây** để bán khối lấy Cash, đổi cuốc mới và mua nâng cấp sức mạnh.
4. **Progression rõ ràng theo quy tắc `×5`:** 8 bậc cuốc (Gỗ → Netherite) và 8 bậc khối (Đất → Netherite).
5. **Kinh tế có chiều sâu:** 5 nâng cấp dùng Cash có **giá tăng dần tương ứng với từng cấp độ**, buộc người chơi cân nhắc giữa đầu tư sớm hay giữ tiền để thắng.
6. **Điều kiện chiến thắng:** Khi hết thời gian ván đấu, **người chơi có nhiều Cash nhất sẽ chiến thắng** (dùng chung thời lượng phòng do Host chọn).
7. **Thống nhất đồ họa:** Tuân thủ đúng style **Cozy Pixel Art** (*Celeste / Stardew Valley*) trong [AGENTS.md](../AGENTS.md) — dùng lại 8 mascot `blob_<color>.png` hiện có, vẽ thêm sprite khối quặng, vết nứt và icon cuốc bằng Python/Pillow + `NEAREST`, `default_texture_filter=0`.

---

## 2. Luồng trải nghiệm tổng thể (Core User Flow)

```mermaid
flowchart LR
    A["Lobby.tscn\n(Tên, màu mascot, Solo/Room)"] --> B["Chọn chế độ:\nDon't Look Down / Dig It Up\n(+ thời lượng nếu là Dig It Up)"]
    B --> C{"Solo hay Multiplayer?"}
    C -- "Solo" --> D{"Chuyển scene theo mode"}
    C -- "Multiplayer (2-4 người)" --> E["Phòng chờ trong Lobby\n(relay/server.mjs đồng bộ mode & seed)"]
    E -->|"Host bấm Start"| D
    D -- "dont_look_down" --> F["res://scenes/GameWorld.tscn\n(Giữ nguyên code hiện tại)"]
    D -- "dig_it_up" --> G["res://scenes/DigWorld.tscn\n(Hầm mỏ 2D 40x80)"]
    G -->|"Giữ H đủ 3s"| H["Home Hub\nBán khối / Đổi cuốc / Nâng cấp"]
    H -->|"Cửa hầm / Nút Quay lại"| G
    G -->|"Hết giờ"| I["Bảng xếp hạng Cash\n& Màn hình Chiến thắng"]
    H -->|"Hết giờ"| I
```

---

## 3. Phạm vi MVP vs Post-MVP

### Trong phạm vi MVP (bắt buộc làm trước)
- [ ] **Lobby chọn chế độ:** Chọn giữa `dont_look_down` và `dig_it_up` cho cả Solo và Tạo phòng (`create_room` / `set_mode` trên `relay/server.mjs`). Host có thể chọn thời lượng (`5 / 10 / 15 phút`) cho `dig_it_up`.
- [ ] **Hệ thống 8 bậc cuốc** (Gỗ → Đá → Than → Sắt → Bạc → Vàng → Kim cương → Netherite), `DMG = 5^tier`.
- [ ] **Hệ thống 8 bậc khối** (Đất → Đá → Than → Sắt → Bạc → Vàng → Kim cương → Netherite), `HP = 4 × 5^tier`, `Giá = 5^tier`.
- [ ] **Đổi cuốc mới** bằng **10 khối cùng bậc** (ví dụ: 10 khối Đá → Cuốc Đá).
- [ ] **Giữ phím `H` liên tục 3,000ms** để dịch chuyển về Home (nhả sớm hoặc mất focus cửa sổ sẽ hủy và reset).
- [ ] **Home Hub (`DigHomeShop.tscn` / overlay):** Bán khối (có nút **bán phần dư giữ lại 10 khối**), Đổi cuốc, Mua **5 nâng cấp Cash** với giá tăng dần theo cấp.
- [ ] **Timer & Leaderboard Cash** thời gian thực; kết thúc ván xếp hạng theo Cash cao nhất (+ tie-breaker).
- [ ] **Đồng bộ Multiplayer tối đa 4 người** trên `relay/server.mjs` (Ghost mode — đi xuyên qua nhau; phá khối đồng bộ qua Host/Relay tránh nhân đôi phần thưởng).
- [ ] **Bộ test TDD** cho GDScript logic (`godot_project/tests/run_dig_tests.gd`) và WebSocket relay (`relay/dig_room_test.mjs`).

### Ngoài phạm vi MVP (để sau khi ván chơi cốt lõi ổn định)
- [ ] Vật phẩm tiêu hao (bom phá diện rộng, đèn soi, thang, máy khoan).
- [ ] Sự kiện ngẫu nhiên trong ván (giờ vàng x2 giá bán, xuất hiện rương kho báu).
- [ ] Âm thanh đào/vỡ quặng nâng cao, hiệu ứng hạt, skin cuốc riêng.
- [ ] Lưu thành tích dài hạn giữa các phiên.

---

## 4. Lộ trình triển khai theo giai đoạn (Phases)

| Giai đoạn | Mục tiêu | File chính sẽ thêm/sửa | Đầu ra kiểm chứng được |
|---|---|---|---|
| **Phase 1 — Room & Mode Selection** | Thêm `mode` & `duration_sec` vào `GameState`, `NetworkManager`, `Lobby`, `relay/server.mjs` | `GameState.gd`, `NetworkManager.gd`, `Lobby.gd`, `Lobby.tscn`, `relay/server.mjs` | Tạo phòng/Solo chọn đúng `dont_look_down` hoặc `dig_it_up`, relay chặn mode sai & đổi mode khi đang chơi |
| **Phase 2 — Core Engine (TDD)** | Viết test trước rồi cài đặt module GDScript thuần (`RefCounted`, không phụ thuộc scene) | `godot_project/scripts/dig/DigConfig.gd`, `DigEngine.gd`, `DigMapGenerator.gd`, `godot_project/tests/run_dig_tests.gd` | 100% test headless pass cho Cuốc, Khối, Đào, Hold `H` 3s, Bán, Đổi cuốc, Nâng cấp tăng giá, Xếp hạng |
| **Phase 3 — Pixel Assets & Mine Scene** | Tạo sprite pixel art khối/vết nứt/cuốc; dựng `DigWorld.tscn` + di chuyển + đào khối + rơi vào túi | `godot_project/assets/sprites/dig_*.png`, `DigWorld.gd`, `DigWorld.tscn`, `project.godot` (input actions) | Đào được từ Đất xuống Netherite, vết nứt/HP hiển thị rõ, dùng lại mascot `blob_<color>.png` |
| **Phase 4 — Home Hub & HUD** | Khu vực Home, UI Bán/Đổi cuốc/Nâng cấp, thanh tiến trình giữ `H`, HUD Cash/Timer/Rank, Results | `DigHUD.gd`, `DigHUD.tscn`, `DigHomeShop.gd` | Hoàn chỉnh vòng lặp `Đào → Giữ H 3s → Bán / Đổi cuốc / Nâng cấp → Quay lại đào → Hết giờ xếp hạng` |
| **Phase 5 — Multiplayer Sync & Polish** | Đồng bộ phá khối, vị trí & Cash/pickaxe giữa 2–4 người qua `relay/server.mjs` | `relay/server.mjs`, `relay/dig_room_test.mjs`, `NetworkManager.gd`, `DigWorld.gd` | 2+ người chơi cùng phòng không bị lệch map/nhân đôi phần thưởng, export HTML5 vẫn giữ `gl_compatibility` single-thread |

---

## 5. Rủi ro chính & phương án giảm thiểu

| Rủi ro | Hậu quả | Cách xử lý |
|---|---|---|
| **Làm hỏng `Don't Look Down` hiện có** | Regression ở `GameWorld.tscn` / `CourseGenerator.gd` | Không sửa logic nội bộ của `GameWorld.gd` hay `CourseGenerator.gd`; toàn bộ code mới đặt trong `scripts/dig/` và scene `DigWorld.tscn` |
| **Tranh chấp khi 2 người cùng đập 1 khối** | Nhân đôi phần thưởng hoặc lệch HP | Relay giữ trạng thái `brokenBlocks` (hoặc `blockHp` map) theo phòng và kiểm tra trước khi phát `dig_block_broken` chỉ **1 lần** cho người kết liễu |
| **Lỡ tay bán mất 10 khối đang gom đổi cuốc** | Người chơi chậm tiến độ, khó chịu | Thêm nút **"Bán phần dư (giữ 10)"** ngay cạnh nút Bán tất cả |
| **Lệch chuẩn HTML5 Web Export** | Không chạy được trên itch.io | Giữ `renderer/rendering_method="gl_compatibility"`, `variant/thread_support=false`, `default_texture_filter=0`, không dùng `Thread` hay API chỉ có trên desktop |
| **Mất cân bằng giá nâng cấp** | Quá rẻ hoặc quá đắt | Tập trung toàn bộ hằng số & bảng giá vào duy nhất `DigConfig.gd` để chỉnh nhanh sau playtest |
| **Cảnh báo GDScript thành lỗi headless** | Fail khi chạy `--headless --quit` | Luôn ghi rõ kiểu biến (`: int`, `: float`, `: Dictionary`, `: Array`) khi suy luận từ `Variant` hoặc `Node` |
