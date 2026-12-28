# 03 — Phased Implementation Plan (Knockback & Farmchain Co-op)

Lộ trình triển khai từng phase rõ ràng, mỗi phase đều có **đầu ra cụ thể**, **tiêu chí hoàn thành (Acceptance Criteria)** và **lệnh kiểm chứng**.

> **Thứ tự khuyến nghị:** Build trọn vẹn **Knockback** (MVP → Multiplayer → Test) trước vì tận dụng ngay nền platformer 2D sẵn có, sau đó build **Farmchain Co-op**.

---

## Phase 0 — Nền tảng chung (Mode Routing & Relay Skeleton)
**Mục tiêu:** Cả 4 mode đều xuất hiện trong `Lobby`, chọn được preset (`Lives` cho Knockback, `Duration` cho Farmchain), không phá vỡ 2 mode cũ.

### Checklist
- [ ] Cập nhật `godot_project/scripts/GameState.gd`: thêm `MODE_KNOCKBACK`, `MODE_FARMCHAIN`, `KB_LIVES_PRESETS`, `FARM_DURATION_PRESETS`, `match_lives`.
- [ ] Cập nhật `godot_project/scenes/Lobby.tscn` & `godot_project/scripts/Lobby.gd`: thêm 2 nút mode mới và cụm chọn `Lives` (3 / 5 / 7).
- [ ] Cập nhật `godot_project/scripts/NetworkManager.gd`: khai báo trước signal & hàm gửi cho `knockback` và `farmchain`.
- [ ] Cập nhật `relay/server.mjs`: thêm `"knockback"` và `"farmchain"` vào `VALID_MODES` (tạm giữ stub an toàn).
- [ ] Tạo 2 scene khung rỗng tối thiểu `KnockbackWorld.tscn` và `FarmWorld.tscn` để Lobby chuyển scene không lỗi.

### Kiểm chứng
```bash
/home/dantey/.local/bin/godot --headless --path godot_project --import --quit
/home/dantey/.local/bin/godot --headless --path godot_project --quit
cd relay && npm test
```
**Done khi:** Chuyển qua lại 4 mode trong Lobby không báo warning/error; 2 mode cũ (`dont_look_down`, `dig_it_up`) vẫn pass test 100%.

---

## Phase 1 — Pixel Art Assets (`tools/generate_kb_farm_sprites.py`)
**Mục tiêu:** Có đầy đủ bộ sprite pixel art thống nhất theo quy chuẩn [AGENTS.md](../AGENTS.md) cho cả 2 mode.

### Checklist
- [ ] Viết `tools/generate_kb_farm_sprites.py` dùng Pillow + `Image.Resampling.NEAREST`.
- [ ] Sinh sprite **Knockback**: `kb_platform_main`, `kb_platform_mid`, `kb_platform_small`, `kb_pixelator`, `kb_bullet_pixel`, `kb_heart_full`, `kb_heart_empty`.
- [ ] Sinh sprite **Farmchain**: `farm_soil_dry`, `farm_soil_wet`, `farm_well`, `farm_stall_sell`, `farm_terminal_research`, `farm_bench_upgrade`, và **27 sprite cây trồng** (`9 loại × 3 giai đoạn`).
- [ ] Import toàn bộ asset vào Godot và kiểm tra filter `Nearest`.

### Kiểm chứng
```bash
python3 tools/generate_kb_farm_sprites.py
/home/dantey/.local/bin/godot --headless --path godot_project --import --quit
```
**Done khi:** Tất cả `.png` nằm đúng trong `godot_project/assets/sprites/`, có `.import`, nền trong suốt, sắc nét khi zoom.

---

## Phase 2 — Knockback MVP (Solo vs Bot AI)
**Mục tiêu:** Chơi được ngay 1 mình đấu với 1–3 Bot trên arena floating platforms, cảm giác bắn & hất văng sướng tay.

### Checklist
- [ ] Tạo `godot_project/scripts/knockback/KnockbackConfig.gd` (arena layout, vật lý, công thức fragility, bảng upgrade).
- [ ] Tạo `KnockbackPlayer.tscn` + `KnockbackPlayer.gd` (move, jump, double jump, coyote time, jump buffer, drop-through platform, aim theo chuột, shoot/reload, `apply_knockback`, respawn invuln).
- [ ] Tạo `KnockbackProjectile.tscn` + `KnockbackProjectile.gd`.
- [ ] Tạo `KnockbackBot.gd` (tránh rơi rìa, nhảy đôi hồi phục, ngắm bắn có sai số tự nhiên, tự nâng cấp).
- [ ] Tạo `KnockbackHUD.tscn` + `KnockbackHUD.gd` (Fragility % đổi màu, tim mạng sống, ammo/reload, panel upgrade `1–4`, màn hình thắng/thua).
- [ ] Hoàn thiện `KnockbackWorld.tscn` + `KnockbackWorld.gd` (KillZone, camera zoom mượt, hit-stop/screen-shake, restart / back to lobby).
- [ ] Thêm SFX vào `AudioManager.gd`.

### Kiểm chứng
```bash
/home/dantey/.local/bin/godot --headless --path godot_project res://scenes/KnockbackWorld.tscn --quit
```
**Done khi:** Vào chơi Solo đánh rơi Bot được, % fragility tăng rõ, KO giảm 50% fragility người bắn, mua upgrade `1–4` hoạt động thật, hết mạng hiện bảng kết thúc.

---

## Phase 3 — Knockback Multiplayer (`relay/server.mjs`)
**Mục tiêu:** Phòng 2–4 học sinh bắn nhau mượt qua room code 5 ký tự.

### Checklist
- [ ] Hoàn thiện `initKnockbackState(room)`, `endKnockbackRoom(room)` và handler `kb_shot`, `kb_hit`, `kb_ko`, `kb_upgrade` trong `relay/server.mjs`.
- [ ] Gắn sync remote player & authoritative `fragility`/`lives`/`coins`/`upgrades` trong `KnockbackWorld.gd`.
- [ ] Xử lý spectator khi 1 người hết mạng (chờ người còn lại đấu xong) và xử lý rời phòng giữa trận.
- [ ] Viết `relay/knockback_room_test.mjs` và thêm script `"test:kb"` vào `relay/package.json`.

### Kiểm chứng
```bash
cd relay && npm run test:kb
```
**Done khi:** Smoke test 3 client xác thực bắn trúng tăng fragility, KO trừ mạng & giảm 50% fragility attacker, còn ≤ 1 người sống thì broadcast `game_ended`.

---

## Phase 4 — Farmchain Co-op MVP (Solo / Local Simulation)
**Mục tiêu:** Chơi được trọn vòng lặp nông trại không Energy (`Lấy nước → Trồng → Chờ lớn → Thu hoạch → Bán → Research mở khóa → Nâng cấp`) với đủ 9 bậc cây.

### Checklist
- [ ] Tạo `godot_project/scripts/farm/FarmData.gd` (9 bậc cây + 3 nhánh nâng cấp + hằng số lưới `8×5`).
- [ ] Tạo `FarmPlot.tscn` + `FarmPlot.gd` (dry/wet soil, 3 stage cây, thanh tiến độ, highlight).
- [ ] Tạo `FarmPlayer.tscn` + `FarmPlayer.gd` (top-down 8 hướng, animation bob/walk, tương tác `E`/click).
- [ ] Tạo `FarmHUD.tscn` + `FarmHUD.gd` (thanh `Money / Water / Research / Timer`, hotbar chọn hạt giống `1–9`, modal `Research Tree`, modal `Upgrades`, toast thông báo, End Summary).
- [ ] Hoàn thiện `FarmWorld.tscn` + `FarmWorld.gd` (lưới 40 ô + 4 trạm: Well, Sell, Research, Upgrade; không cho soft-lock khi hết tiền).
- [ ] Thêm SFX farming vào `AudioManager.gd`.

### Kiểm chứng
```bash
/home/dantey/.local/bin/godot --headless --path godot_project res://scenes/FarmWorld.tscn --quit
```
**Done khi:** Trồng/tưới/thu hoạch/bán/research/upgrade mượt, mở được từ `Corn` tới `Gimberry`, hết timer hiện tổng kết.

---

## Phase 5 — Farmchain Co-op Multiplayer (`relay/server.mjs`)
**Mục tiêu:** 2–4 học sinh cùng chạy trên **1 nông trại chung**, đồng bộ tức thì mọi ô đất, tiền, nước, research và nâng cấp.

### Checklist
- [ ] Hoàn thiện `initFarmState(room)`, `endFarmRoom(room)` và handler `farm_water_refill`, `farm_plot_plant`, `farm_plot_harvest`, `farm_sell_all`, `farm_research_unlock`, `farm_upgrade_buy` trong `relay/server.mjs`.
- [ ] Bổ sung `farm_state_sync` khi bắt đầu trận để tất cả client nhận chung snapshot 40 ô đất.
- [ ] Gắn gọi relay & cập nhật state từ server trong `FarmWorld.gd` (đảm bảo idempotent khi 2 người bấm `E` cùng 1 ô).
- [ ] Viết `relay/farm_room_test.mjs` và thêm script `"test:farm"` vào `relay/package.json`.

### Kiểm chứng
```bash
cd relay && npm run test:farm
```
**Done khi:** Smoke test 2–3 client xác thực không thể trồng đè ô đã có cây, thu hoạch không bị đúp, tiền/research/nâng cấp đồng bộ chính xác cho cả phòng, hết giờ trả tổng kết Co-op + đóng góp từng người.

---

## Phase 6 — Automated Tests, Polish & Web Export
**Mục tiêu:** Đảm bảo chất lượng tổng thể, xuất được HTML5 single-threaded cho itch.io và không hồi quy.

### Checklist
- [ ] Viết `godot_project/tests/test_kb_farm_logic.gd` test thuần công thức knockback, giá 9 cây, unlock research, upgrade cap.
- [ ] Kiểm tra UX: phím tắt rõ ràng (`WASD`, `Space`, `Click`, `1–4` cho Knockback; `WASD`, `E`, `1–9`, `Esc` cho Farmchain), responsive cho màn hình `1280×720`.
- [ ] Chạy toàn bộ bộ kiểm thử (relay + Godot headless + export HTML5).

### Kiểm chứng cuối
```bash
# 1. Toàn bộ relay tests (DLD, Dig, Knockback, Farmchain)
cd relay && npm test

# 2. Godot import + scene validation
/home/dantey/.local/bin/godot --headless --path godot_project --import --quit
/home/dantey/.local/bin/godot --headless --path godot_project --quit
/home/dantey/.local/bin/godot --headless --path godot_project res://scenes/KnockbackWorld.tscn --quit
/home/dantey/.local/bin/godot --headless --path godot_project res://scenes/FarmWorld.tscn --quit

# 3. Export Web HTML5 (giữ gl_compatibility & single-threaded)
/home/dantey/.local/bin/godot --headless --path godot_project --export-release "Web" build/web/index.html
```
**Done khi:** Tất cả lệnh trên thoát mã `0`, không còn script error/warning, bản Web chạy tốt trong trình duyệt.
