# 02 — Technical Blueprint (Knockback & Farmchain Co-op)

Bản thiết kế kiến trúc kỹ thuật cho hai chế độ chơi mới trong **Sky Hopper / Godot 4.3**, tái sử dụng tối đa hạ tầng `Lobby`, `GameState`, `NetworkManager`, `AudioManager`, 8 nhân vật `blob_<color>.png` và WebSocket relay `relay/server.mjs`.

> **Nguyên tắc thiết kế cốt lõi:**
> - **Không có Energy / Quiz** — mọi thao tác diễn ra liên tục kiểu Arcade để nhịp chơi nhanh, mượt trên lớp học và itch.io.
> - **Farmchain Co-op** — toàn bộ phòng (1–4 học sinh) **chia sẻ chung 1 nông trại**: cùng lưới ô đất, cùng quỹ tiền, nước, research và nâng cấp.
> - **Pixel Art thống nhất** — tuân thủ tuyệt đối [AGENTS.md](../AGENTS.md): `Nearest` filter, không dùng `#000000`, `gl_compatibility`, HTML5 single-threaded.

---

## 1. Kiến trúc tổng thể & Mode Routing

```mermaid
flowchart TD
    Lobby["Lobby.tscn (Mode Picker + Room 5 ký tự)"] --> GS["GameState.gd"]
    GS -->|"dont_look_down"| DLD["GameWorld.tscn"]
    GS -->|"dig_it_up"| DIG["DigWorld.tscn"]
    GS -->|"knockback"| KB["KnockbackWorld.tscn"]
    GS -->|"farmchain"| FARM["FarmWorld.tscn"]

    KB --> NET["NetworkManager.gd (WebSocketPeer)"]
    FARM --> NET
    DLD --> NET
    DIG --> NET

    NET <-->|"JSON over WSS"| RELAY["relay/server.mjs"]
    RELAY --> RS1["Room State: knockback"]
    RELAY --> RS2["Room State: farmchain (co-op shared)"]
```

### Quy ước `GameState.gd`
```gdscript
const MODE_DONT_LOOK_DOWN: String = "dont_look_down"
const MODE_DIG_IT_UP: String = "dig_it_up"
const MODE_KNOCKBACK: String = "knockback"
const MODE_FARMCHAIN: String = "farmchain"

const VALID_MODES: Array[String] = [
    MODE_DONT_LOOK_DOWN,
    MODE_DIG_IT_UP,
    MODE_KNOCKBACK,
    MODE_FARMCHAIN,
]

const KB_LIVES_PRESETS: Array[int] = [3, 5, 7]
const FARM_DURATION_PRESETS: Array[int] = [300, 600, 900]
var match_lives: int = 5
```

---

## 2. Blueprint: **Knockback** (Platform Fighter PvP)

### 2.1 Sơ đồ Arena (`1280×720` logic, camera động)
```text
+-------------------------------------------------------------------+
|                           KillZone (Top)                          |
|                                                                   |
|                      [  Small Top (96x32)  ]                      |
|                                                                   |
|       [ Mid Left (144x40) ]         [ Mid Right (144x40) ]        |
|                                                                   |
|                 [===== Main Island (256x64) =====]                |
|                                                                   |
|   [Small L]                                           [Small R]   |
|                                                                   |
|                        KillZone (Bottom)                          |
+-------------------------------------------------------------------+
```
- **Main Island**: Va chạm đặc (solid).
- **Mid / Small platforms**: Bục one-way (`one_way_collision = true`) để nhảy xuyên từ dưới lên, bấm `S`/`Down` để tụt xuống.
- **KillZone**: Hình chữ nhật lớn bao quanh arena (ví dụ `x < -420`, `x > 1700`, `y < -360`, `y > 1060`). Chạm vào là **Ring-Out**.

### 2.2 Vật lý & Công thức Knockback
| Tham số | Giá trị khởi điểm | Ghi chú |
|---|---:|---|
| `MOVE_SPEED` | `260.0 px/s` | Tăng nhẹ trên không để dễ cứu rìa |
| `GRAVITY` | `980.0 px/s²` | Cảm giác chắc, không quá lơ lửng |
| `JUMP_VEL` | `-440.0 px/s` | Nhảy lần 1 |
| `DOUBLE_JUMP_VEL` | `-400.0 px/s` | Nhảy lần 2 trên không (reset khi chạm đất) |
| `COYOTE_TIME` | `0.12 s` | Cho phép nhảy ngay sau khi rời mép bục |
| `JUMP_BUFFER` | `0.12 s` | Bấm nhảy sớm trước khi chạm đất vẫn ăn lệnh |
| `MAX_FRAGILITY` | `999%` | Giới hạn cứng giống Gimkit |
| `RESPAWN_INVULN` | `2.0 s` | Nhấp nháy mờ, đạn xuyên qua |

**Công thức đẩy lùi khi trúng đạn:**
```gdscript
# Khi đạn của attacker trúng victim:
victim.fragility = clampf(victim.fragility + shot_fragility, 0.0, 999.0)

# Hướng đẩy: theo vận tốc đạn, cộng thêm lực hất lên nhẹ để dễ bay khỏi bục
var push_dir := (shot_velocity.normalized() + Vector2(0.0, -0.35)).normalized()
var scale := 1.0 + (victim.fragility / 100.0) * 1.15
var impulse := push_dir * (base_knockback * scale)

# Cộng vào velocity kèm hit-stun rất ngắn để người chơi vẫn kịp phản xạ
victim.velocity = victim.velocity * 0.25 + impulse
victim.knockback_stun_timer = 0.14
```
- **Thưởng KO (hạ gục đối thủ):** Khi `victim` rơi khỏi `KillZone`, server/world xác định `last_attacker_id` (trong vòng `6.0 s` gần nhất):
  - `attacker.kills += 1`
  - `attacker.coins += 100` (dùng mua nâng cấp Pixelator, **không cần Energy**)
  - `attacker.fragility = maxf(0.0, attacker.fragility * 0.5)` (**giảm 50% Fragility**)
- **Khi respawn:** `victim.lives -= 1`. Nếu `lives > 0`, hồi sinh ở trên `Main Island` với `fragility = victim.fragility * 0.5` và `invuln_timer = 2.0`. Nếu `lives == 0`, chuyển sang chế độ **Spectator** tới khi trận kết thúc.

### 2.3 Súng Pixelator & 4 nhánh nâng cấp (mua bằng `Coins`)
Người chơi nhận **Coins** khi:
- Bắn trúng đối thủ: `+10 Coins / hit`
- Hạ gục (KO): `+100 Coins`
- Sống sót theo thời gian (tùy chọn): `+5 Coins / 5s`

| Nhánh (Phím tắt) | Cấp 1 (Gốc) | Mỗi cấp tăng | Max Level | Giá cấp 2 → 5 |
|---|---|---|---|---|
| `1` Force (Lực đẩy) | `base=190`, `+12% frag` | `+35 base`, `+3% frag` | 5 | `60 / 120 / 220 / 350` |
| `2` Fire Rate (Tốc độ bắn) | `0.38 s / viên` | `-0.05 s` | 5 | `60 / 120 / 220 / 350` |
| `3` Mag Size (Băng đạn) | `8 viên` | `+3 viên` | 5 | `50 / 100 / 180 / 300` |
| `4` Reload (Tốc độ nạp) | `1.35 s` | `-0.18 s` | 5 | `50 / 100 / 180 / 300` |

### 2.4 Bot AI (dùng cho Solo hoặc slot trống)
- **Mục tiêu 1 (An toàn):** Nếu cách mép bục ngoài hoặc thấp hơn `Main Island` → ưu tiên di chuyển về tâm arena + dùng jump/double jump.
- **Mục tiêu 2 (Giao tranh):** Ngắm đối thủ gần nhất với sai số `±6°` (tránh bắn chuẩn 100% gây khó chịu), bắn theo nhịp khi trong tầm nhìn.
- **Mục tiêu 3 (Tiến bộ):** Tự mua upgrade khi đủ Coins.

### 2.5 Giao thức WebSocket (`knockback`)
| Event Client → Server | Payload chính | Hành vi Server |
|---|---|---|
| `kb_shot` | `{ x, y, vx, vy, frag, power }` | Relay ngay sang các client khác để vẽ đạn mượt. |
| `kb_hit` | `{ victim_id, frag_delta, power, dir_x, dir_y }` | Server kiểm tra victim còn sống & không invuln, cập nhật `fragility` (cap `999`), cộng `+10 coins` cho attacker, broadcast `kb_hit_applied`. |
| `kb_ko` | `{ victim_id }` | Server trừ 1 `lives` của victim, kiểm tra `last_attacker_id` trong `6s` → cộng kill, `+100 coins`, giảm `50%` fragility attacker, broadcast `kb_ko_applied`. Nếu chỉ còn ≤ 1 người sống → gọi `endKnockbackRoom()`. |
| `kb_upgrade` | `{ branch }` | Server xác thực Coins đủ & level `< 5`, trừ Coins, tăng level, broadcast `kb_stats_updated`. |

> **Chống lệch mạng (Anti-desync):** `lives`, `fragility`, `kills`, `coins`, `upgrades` do **server giữ nguồn sự thật** (trong multiplayer). Khi solo, `KnockbackWorld` dùng logic cục bộ tương đương.

---

## 3. Blueprint: **Farmchain Co-op** (2D Top-Down Shared Farm)

### 3.1 Bố cục Nông trại chung (`1024×640` logic)
```text
+-------------------------------------------------------------------+
|     [Well Station]                           [Research Terminal]  |
|      (Lấy Water)                              (Mở khóa giống)     |
|                                                                   |
|         +---+---+---+---+---+---+---+---+                         |
|         |   |   |   |   |   |   |   |   |                         |
|         +---+---+---+---+---+---+---+---+   8 x 5 = 40 ô đất      |
|         |   |   |   |   |   |   |   |   |   (Dùng chung Co-op)    |
|         +---+---+---+---+---+---+---+---+                         |
|         |   |   |   |   |   |   |   |   |                         |
|         +---+---+---+---+---+---+---+---+                         |
|                                                                   |
|     [Upgrade Bench]                           [Sell Stall]        |
|     (Nâng cấp chung)                          (Bán nông sản)      |
+-------------------------------------------------------------------+
```
- Mỗi người chơi di chuyển tự do 8 hướng (`WASD`/Arrows).
- Đi gần ô đất/trạm nào → ô/trạm đó sáng viền + hiện nhãn `[E] ...`.
- Cả đội dùng chung **1 pool tài nguyên**: `money`, `water`, `water_max`, `research`, `unlocked_crops`, `upgrades`, `plots[40]`, `harvested_bag`.

### 3.2 Vòng lặp không Energy (nhanh, gọn, dễ hiểu)
1. **Lấy nước** tại `Well Station`: bấm `E` → hồi đầy `water` (hoặc `+10` mỗi lần bấm, tối đa `water_max`).
2. **Gieo hạt** lên ô `empty`: tốn `seed_cost` (Money) + `water_cost` (Water).
   - Nếu đang ở **Corn** (`seed_cost = 0`), người chơi luôn có thể gieo kể cả khi `money = 0` → không bao giờ bị kẹt mềm (soft-lock).
3. **Cây tự lớn** qua 3 giai đoạn (`0 → 1 → 2`), hiển thị thanh tiến độ nhỏ.
4. **Thu hoạch** ô `ready`: cây vào **kho chung** (`harvested_bag[crop_id] += 1`) **và cộng Research** (`+research_gain`) ngay khi thu hoạch.
5. **Bán nông sản** tại `Sell Stall`: bấm `E` để bán toàn bộ kho chung thành `Money` (nhân với `sell_multiplier` từ Upgrades).
6. **Nghiên cứu** tại `Research Terminal`: dùng điểm `Research` (tích từ thu hoạch) để mở khóa hạt giống bậc cao hơn.
7. **Nâng cấp** tại `Upgrade Bench`: dùng `Money` để nâng cấp 3 nhánh dùng chung cho cả phòng.

### 3.3 Bảng 9 bậc cây trồng (`FarmData.gd`)
| # | ID | Tên | Giá hạt (`$`) | Giá bán (`$`) | Research mở khóa | Research nhận khi thu | Thời gian lớn (`s`) | Nước (`Water`) |
|---:|---|---|---:|---:|---:|---:|---:|---:|
| 0 | `corn` | Corn | 0 | 5 | 0 | +5 | 4.0 | 1 |
| 1 | `wheat` | Wheat | 25 | 50 | 25 | +10 | 5.0 | 1 |
| 2 | `potato` | Potato | 150 | 300 | 75 | +18 | 6.0 | 2 |
| 3 | `grapes` | Grapes | 750 | 1,500 | 150 | +28 | 7.0 | 2 |
| 4 | `raspberry` | Raspberry | 4,000 | 8,000 | 260 | +42 | 8.0 | 3 |
| 5 | `watermelon` | Watermelon | 20,000 | 40,000 | 400 | +65 | 9.0 | 3 |
| 6 | `coffee` | Coffee Bean | 100,000 | 200,000 | 600 | +95 | 10.0 | 4 |
| 7 | `orange` | Orange | 500,000 | 1,000,000 | 850 | +140 | 11.5 | 4 |
| 8 | `gimberry` | **Gimberry** | 5,000,000 | 25,000,000 | 1,200 | +250 | 13.0 | 5 |

*(Ghi chú cân bằng: vì đã bỏ Energy, **Research** được nhận trực tiếp mỗi lần thu hoạch cây để giữ trọn vòng lặp tiến trình 9 bậc mà vẫn cuốn và không cần Quiz.)*

### 3.4 3 nhánh Nâng cấp chung (`Upgrade Bench`)
| Nhánh | Hiệu ứng mỗi cấp | Max | Giá cấp 2 → 5 (`$`) |
|---|---|---:|---|
| `water_tank` | `+15 water_max` (khởi đầu `20`) | 5 | `100 / 800 / 6,000 / 50,000` |
| `growth_speed` | `-12%` thời gian lớn cây | 5 | `150 / 1,200 / 9,000 / 75,000` |
| `sell_mult` | `+25%` giá bán nông sản | 5 | `200 / 1,500 / 12,000 / 100,000` |

### 3.5 Giao thức WebSocket (`farmchain` Co-op)
Server là **Single Source of Truth** cho toàn bộ nông trại để tránh 2 người cùng trồng đè hoặc thu hoạch đúp 1 ô đất:

| Event Client → Server | Payload | Hành vi Server |
|---|---|---|
| `farm_water_refill` | `{}` | Đặt `water = water_max`, broadcast `farm_hud_updated`. |
| `farm_plot_plant` | `{ plot_idx, crop_id }` | Kiểm tra ô `empty`, `crop_id` đã unlock, đủ `money` & `water` → trừ tài nguyên, đặt `state = "growing"`, lưu `ready_at_ms`, broadcast `farm_plot_updated` + `farm_hud_updated`. |
| `farm_plot_harvest` | `{ plot_idx }` | Kiểm tra ô `ready` (`Date.now() >= ready_at_ms`) → reset ô `empty`, cộng `harvested_bag[crop_id] += 1`, cộng `research`, cộng `player.harvests += 1`, broadcast `farm_plot_updated` + `farm_hud_updated`. |
| `farm_sell_all` | `{}` | Tính tổng tiền từ `harvested_bag * sell_price * sell_mult`, xóa bag, cộng `money`, cộng `player.sold_value`, broadcast `farm_hud_updated`. |
| `farm_research_unlock` | `{ crop_id }` | Kiểm tra chưa unlock, đúng thứ tự bậc, đủ `research` → trừ `research`, thêm `crop_id` vào `unlocked_crops`, broadcast `farm_hud_updated`. |
| `farm_upgrade_buy` | `{ branch }` | Kiểm tra level `< 5`, đủ `money` → trừ `money`, tăng level (nếu `water_tank` thì tăng `water_max`), broadcast `farm_hud_updated`. |

**Reconnect / Sync đầy đủ:** Khi client mới join hoặc vào game, server gửi `farm_state_sync` chứa snapshot toàn bộ `plots[40]` + tài nguyên chung.

---

## 4. Ràng buộc chất lượng & Anti-Desync
1. **Không soft-lock:** `Corn` luôn miễn phí (`seed_cost = 0`); nếu `water = 0`, luôn lấy được ở `Well Station`.
2. **Idempotent harvest/plant trên relay:** Khi 2 học sinh bấm `E` cùng lúc vào 1 ô đất, server chỉ chấp nhận request đầu tiên; request sau bị bỏ qua an toàn.
3. **Đồng bộ thời gian server:** `farm_plot` dùng `ready_at_ms` theo đồng hồ server (client chỉ render progress bar dựa trên thời gian còn lại), không phụ thuộc FPS máy học sinh.
4. **Ghost Mode:** Trong cả `Knockback` và `Farmchain`, va chạm thân giữa các người chơi được tắt (`collision_layer = 0` hoặc mask không đụng nhau) để không bị kẹt/đẩy lung tung ngoài ý muốn (Knockback chỉ đẩy nhau bằng đạn Pixelator).
5. **Single-threaded Web:** Không dùng `Thread`, không dùng `Mutex`, giữ `gl_compatibility` và `default_texture_filter = 0`.
