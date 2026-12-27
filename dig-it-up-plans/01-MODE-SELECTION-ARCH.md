# 01 — Kiến trúc Tạo phòng & Chọn chế độ chơi (`Don't Look Down` vs `Dig It Up`)

> **Mục tiêu:** Mở rộng trực tiếp **`Lobby.tscn` / `GameState.gd` / `NetworkManager.gd` / `relay/server.mjs`** hiện tại để người chơi và Host luôn chọn rõ giữa **`dont_look_down`** và **`dig_it_up`**, dùng chung hạ tầng phòng 5 ký tự (tối đa 4 người), nhưng tách biệt hoàn toàn scene & logic gameplay.

---

## 1. Hằng số & Trạng thái Chế độ (`GameState.gd`)

Mở rộng `godot_project/scripts/GameState.gd`:

```gdscript
const MODE_DONT_LOOK_DOWN: String = "dont_look_down"
const MODE_DIG_IT_UP: String = "dig_it_up"
const VALID_MODES: Array[String] = [MODE_DONT_LOOK_DOWN, MODE_DIG_IT_UP]
const DIG_DURATION_PRESETS: Array[int] = [300, 600, 900] # 5, 10, 15 phút

var game_mode: String = MODE_DONT_LOOK_DOWN
var match_duration_sec: int = 300
```

Thêm hàm helper:
```gdscript
func get_game_scene_path(mode: String = game_mode) -> String:
	if mode == MODE_DIG_IT_UP:
		return "res://scenes/DigWorld.tscn"
	return "res://scenes/GameWorld.tscn"

func is_valid_mode(mode: String) -> bool:
	return VALID_MODES.has(mode)
```

### Quy tắc bắt buộc
1. **Không có giá trị mặc định âm thầm ở Relay khi nhận `create_room`:** Client UI có thể chọn sẵn một thẻ để tiện thao tác, nhưng `relay/server.mjs` **phải kiểm tra** `VALID_MODES.has(msg.mode)` — nếu thiếu hoặc sai thì trả về `{ type: "error", code: "INVALID_MODE", message: "Invalid game mode." }`.
2. **Không cho đổi `mode` hoặc `duration_sec` khi ván đã bắt đầu (`room.started === true` hoặc `room.ended === true`).** Chỉ Host mới được gọi `set_mode` khi đang ở phòng chờ (`lobby`).
3. **Tương thích ngược cho smoke test cũ nếu cần:** Không thay đổi luồng `create_room → join_room → start_game → player_state → summit_reached` của `dont_look_down` (ngoài việc truyền thêm `mode: "dont_look_down"` trong payload `create_room` và cập nhật `relay/smoke_test.mjs`).

---

## 2. Cấu trúc thư mục tích hợp trong repo hiện tại

```text
godot_project/
├── scenes/
│   ├── Lobby.tscn             # [SỬA] Thêm 2 thẻ chọn mode + chọn thời lượng (khi Dig It Up)
│   ├── GameWorld.tscn         # [GIỮ NGUYÊN] Don't Look Down
│   ├── HUD.tscn               # [GIỮ NGUYÊN] HUD của Don't Look Down
│   ├── Player.tscn            # [GIỮ NGUYÊN] Có thể dùng lại mascot blob_<color>.png
│   ├── DigWorld.tscn          # [MỚI] Scene chính của Dig It Up (Hầm + Home)
│   └── DigHUD.tscn            # [MỚI] Cash, Timer, Rank, thanh giữ H, Shop/Đổi cuốc
├── scripts/
│   ├── GameState.gd           # [SỬA] Thêm game_mode, match_duration_sec, scene helper
│   ├── NetworkManager.gd      # [SỬA] Thêm mode, duration_sec và signal cho Dig It Up
│   ├── Lobby.gd               # [SỬA] UI chọn mode, hiển thị mode cho người join
│   ├── CourseGenerator.gd     # [GIỮ NGUYÊN]
│   ├── GameWorld.gd           # [GIỮ NGUYÊN]
│   ├── Player.gd              # [GIỮ NGUYÊN]
│   └── dig/                   # [MỚI] Toàn bộ code của Dig It Up tách riêng hoàn toàn
│       ├── DigConfig.gd       # Hằng số 8 bậc cuốc, 8 bậc khối, bảng giá nâng cấp
│       ├── DigEngine.gd       # Logic thuần (RefCounted) cho TDD: mining, return H, economy, rank
│       ├── DigMapGenerator.gd # Sinh bản đồ 2D 40x80 tất định theo course_seed
│       ├── DigWorld.gd        # Kết nối input, Tile/Sprite render, camera, NetworkManager
│       ├── DigHUD.gd          # Thanh giữ H 3s, Timer, Cash, Mini leaderboard
│       └── DigHomeShop.gd     # Popup Bán (có giữ 10), Đổi cuốc, Mua nâng cấp
├── assets/sprites/
│   ├── blob_<color>.png       # [DÙNG LẠI] 8 mascot 6-frame hiện có
│   └── dig_*.png              # [MỚI] Block tiles 8 bậc, vết nứt 3 mức, icon cuốc, cửa hầm
└── tests/
    └── run_dig_tests.gd       # [MỚI] Script chạy unit test GDScript bằng Godot --headless

relay/
├── server.mjs                 # [SỬA] Thêm mode, duration_sec, ended, dig_* events & trọng tài phá khối
├── smoke_test.mjs             # [SỬA] Truyền mode: "dont_look_down" để test hồi quy mode cũ
└── dig_room_test.mjs          # [MỚI] Test tạo phòng dig_it_up, validate mode, đồng bộ phá khối & xếp hạng
```

---

## 3. Giao thức WebSocket (`relay/server.mjs` ↔ `NetworkManager.gd`)

### A. Cấu trúc phòng trên Relay
Mở rộng object `room` trong `relay/server.mjs`:
```js
const room = {
  code,
  hostId: id,
  mode: msg.mode,                 // "dont_look_down" | "dig_it_up" (bắt buộc hợp lệ)
  durationSec: cleanDuration(msg.duration_sec), // mặc định 300 với dig_it_up
  phase: "lobby",                 // "lobby" | "playing" | "ended"
  started: false,
  startedAt: null,
  endsAt: null,
  seed: Math.floor(Math.random() * 9000000) + 100000,
  players: new Map(),
  dig: null, // Khởi tạo khi mode === "dig_it_up": { blockHp: Map, brokenBlocks: Set, stats: Map }
};
```

### B. Message bổ sung (giữ nguyên toàn bộ message cũ của `dont_look_down`)

| Hướng | `type` | Payload chính | Ghi chú |
|---|---|---|---|
| Client → Relay | `create_room` | `name, color_index, mode, duration_sec?` | Từ chối `INVALID_MODE` nếu `mode` sai |
| Client → Relay | `set_mode` | `mode, duration_sec?` | Chỉ Host, chỉ khi `phase === "lobby"`, nếu đã chơi trả `ROOM_ALREADY_STARTED` |
| Relay → Client | `room_created` / `room_joined` / `room_state` | Bổ sung `mode, duration_sec, phase, ends_at` | Mọi người trong phòng thấy ngay mode Host đã chọn |
| Relay → Client | `game_started` | `seed, mode, duration_sec, ends_at` | Client chuyển đúng scene (`GameWorld.tscn` hoặc `DigWorld.tscn`) |
| Client → Relay | `dig_block_hit` | `gx, gy, damage` | Relay kiểm tra `block` chưa vỡ, trừ HP; nếu `hp <= 0` thì đánh dấu vỡ & broadcast `dig_block_broken` duy nhất **1 lần** |
| Relay → Client | `dig_block_update` | `gx, gy, hp, max_hp` | Đồng bộ vết nứt giữa các người chơi |
| Relay → Client | `dig_block_broken` | `gx, gy, tier, breaker_id` | Chỉ `breaker_id` nhận khối (tính thêm Fortune ở client hoặc relay) |
| Client → Relay | `dig_player_stats` | `cash, pickaxe_tier, total_blocks_mined, location` | Cập nhật bảng xếp hạng Cash thời gian thực |
| Relay → Client | `dig_leaderboard` | `entries: [...]` | Sắp xếp theo `cash` → `pickaxe_tier` → `total_blocks_mined` |
| Relay → Client | `game_ended` | `mode, leaderboard: [...]` | Gửi khi hết `duration_sec` trên server (single source of truth) |

### C. Signals bổ sung trong `NetworkManager.gd`
- `room_meta_updated(mode: String, duration_sec: int, phase: String)`
- `dig_block_updated(gx: int, gy: int, hp: int, max_hp: int)`
- `dig_block_broken(gx: int, gy: int, tier: int, breaker_id: String)`
- `dig_leaderboard_updated(entries: Array)`
- `game_ended(mode: String, leaderboard: Array)`

---

## 4. Thiết kế chọn chế độ trong `Lobby.tscn` / `Lobby.gd`

Trong card của `Lobby.tscn`, ngay phía trên khu vực `SoloBtn` / `RoomRow`:
- Thêm **`ModeRow`** gồm 2 nút dạng thẻ (toggle button group):
  | Nút / Thẻ | Giá trị `mode` | Mô tả ngắn |
  |---|---|---|
  | **Don't Look Down** | `dont_look_down` | Leo lên đỉnh `2000m`, tránh rơi xuống dưới. |
  | **Dig It Up** | `dig_it_up` | Đào quặng, giữ `H` 3s về Home. Nhiều **Cash** nhất thắng! |
- Khi chọn **`Dig It Up`**, hiện thêm **`DurationRow`** (`5 phút` / `10 phút` / `15 phút`).
- Khi ở trong `RoomPanel` (phòng chờ):
  - Hiển thị nhãn **`MODE: Don't Look Down`** hoặc **`MODE: Dig It Up (5:00)`** cho mọi người chơi.
  - Host có thể đổi mode/thời lượng ngay trong phòng chờ trước khi bấm **Start**.
  - Người chơi thường (không phải Host) chỉ xem mode, không bấm đổi được.
