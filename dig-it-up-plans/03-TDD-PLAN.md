# 03 — Kế hoạch TDD (Test-Driven Development) cho Dig It Up

> **Nguyên tắc thực hiện:** Áp dụng vòng lặp **Red → Green → Refactor** cho toàn bộ logic lõi trên cả **Godot 4.3 (GDScript headless)** lẫn **WebSocket Relay (Node.js)** trước khi nối UI `DigWorld.tscn` / `DigHUD.tscn`.

---

## 1. Cấu trúc file test phù hợp repo hiện tại

```text
godot_project/
└── tests/
    └── run_dig_tests.gd        # SceneTree script chạy bằng Godot --headless (không cần cài plugin ngoài)

relay/
├── smoke_test.mjs              # [CẬP NHẬT] Kiểm tra hồi quy Don't Look Down (kèm mode: "dont_look_down")
└── dig_room_test.mjs           # [MỚI] Kiểm tra room mode validation, Dig It Up sync & end-game leaderboard
```

### Lệnh chạy test chuẩn
```bash
# 1. Test logic GDScript (constants, mining, returnHome, economy, ranking)
/home/dantey/.local/bin/godot --headless --path godot_project --script res://tests/run_dig_tests.gd

# 2. Test Relay server (cả Don't Look Down lẫn Dig It Up)
cd relay && npm test
```
*(Cập nhật `relay/package.json` script `"test": "node smoke_test.mjs && node dig_room_test.mjs"`.)*

---

## 2. Danh sách Test Case (Viết TRƯỚC khi code)

### A. Room & Chọn chế độ (`relay/dig_room_test.mjs` + `smoke_test.mjs`)
| ID | Mô tả test | Kỳ vọng |
|---|---|---|
| RM-01 | Tạo phòng với `mode: "dont_look_down"` | Thành công, `room_created.mode === "dont_look_down"`, `phase === "lobby"` |
| RM-02 | Tạo phòng với `mode: "dig_it_up", duration_sec: 300` | Thành công, `mode === "dig_it_up"`, `duration_sec === 300`, khởi tạo state đào |
| RM-03 | Tạo phòng thiếu `mode` hoặc `mode: "unknown"` | Trả lỗi `{ type: "error", code: "INVALID_MODE" }`, không tạo phòng |
| RM-04 | Host gửi `set_mode` khi `phase === "playing"` | Bị từ chối (`ROOM_ALREADY_STARTED`) |
| RM-05 | Host gửi `start_game` | `phase === "playing"`, broadcast `game_started` có `mode`, `seed`, `ends_at === started_at + duration_sec * 1000` |
| RM-06 | Người không phải Host gửi `set_mode` | Bị bỏ qua hoặc trả lỗi `NOT_HOST` |
| RM-07 | 2 người chơi gửi nhát kết liễu `dig_block_hit` vào cùng 1 khối `(gx, gy)` | Relay chỉ broadcast `dig_block_broken` **1 lần** cho người được xử lý trước |

### B. Công thức Cuốc, Khối & Bảng giá nâng cấp (`run_dig_tests.gd`)
| ID | Mô tả test | Kỳ vọng |
|---|---|---|
| CT-01 | HP của 8 bậc khối (`tier 0..7`) | `[4, 20, 100, 500, 2500, 12500, 62500, 312500]` |
| CT-02 | Giá bán gốc của 8 bậc khối | `[1, 5, 25, 125, 625, 3125, 15625, 78125]` |
| CT-03 | DMG gốc của 8 bậc cuốc | `[1, 5, 25, 125, 625, 3125, 15625, 78125]` |
| CT-04 | Tỷ lệ `HP(tier) / DMG(tier)` | Luôn bằng `4` cho mọi `tier` từ `0` đến `7` |
| CT-05 | Độ dài mảng giá `costs` của 5 nâng cấp | Bằng đúng `max_level` của từng nâng cấp |
| CT-06 | Tính đơn điệu tăng của giá nâng cấp | Với mọi nâng cấp và `i >= 1`: `costs[i] > costs[i - 1]` |

### C. Đào khối & Sát thương (`run_dig_tests.gd`)
| ID | Mô tả test | Kỳ vọng |
|---|---|---|
| MN-01 | Cuốc Gỗ đập khối Đất (HP 4) | 3 nhát đầu HP còn `3, 2, 1`; nhát thứ 4 vỡ & cộng `+1` Đất |
| MN-02 | Cuốc Đá (DMG 5) đập khối Đá (HP 20) | Vỡ sau đúng 4 nhát |
| MN-03 | Cuốc Gỗ đập khối Đá (HP 20) | Vỡ sau đúng 20 nhát |
| MN-04 | Đập khi đang trong `swing_cooldown` | Bị bỏ qua (`COOLDOWN_ACTIVE`), không trừ HP |
| MN-05 | `swing_speed` Lv 2 (`+30%` tốc độ) | Cooldown giảm đúng theo `450.0 / 1.3` |
| MN-06 | `damage_boost` Lv 5 (`+100%` DMG) | Cuốc Gỗ gây `2` DMG, đập Đất vỡ sau `2` nhát |
| MN-07 | Fortune kích hoạt (inject `rng_value = 0.05` khi `fortune` Lv 1 = `12%`) | Rơi **2 khối** thay vì 1 |
| MN-08 | Fortune không kích hoạt (inject `rng_value = 0.50` khi `fortune` Lv 1 = `12%`) | Rơi **1 khối** |
| MN-09 | Đập vào ô đã trống (`hp <= 0`) | Trả lỗi `BLOCK_ALREADY_EMPTY`, không cộng thưởng |

### D. Giữ phím `H` 3s quay về Home (`run_dig_tests.gd`)
| ID | Mô tả test | Kỳ vọng |
|---|---|---|
| RH-01 | Bắt đầu giữ `H` khi đang ở `"mine"` (`now_ms = 1000`) | `return_hold_started_at = 1000`, `location` vẫn `"mine"` |
| RH-02 | Tick ở `now_ms = 3999` (2,999ms) | Chưa dịch chuyển, `progress ≈ 0.9997` |
| RH-03 | Tick ở `now_ms = 4000` (đủ 3,000ms) | Dịch chuyển `location = "home"`, reset `return_hold_started_at = -1`, giữ nguyên `inventory` & `cash` |
| RH-04 | Nhả phím `H` ở `now_ms = 3500` (chưa đủ 3s) | Hủy giữ, reset `-1`, vẫn ở `"mine"` |
| RH-05 | Mất focus cửa sổ (`NOTIFICATION_APPLICATION_FOCUS_OUT`) | Hủy giữ, reset tiến trình về `0.0` |
| RH-06 | Giữ `H` khi đang ở `"home"` | Trả `ALREADY_AT_HOME`, không làm gì |

### E. Bán khối, Đổi cuốc & Nâng cấp tăng giá (`run_dig_tests.gd`)
| ID | Mô tả test | Kỳ vọng |
|---|---|---|
| EC-01 | Bán 5 khối Đất, `haggle` Lv 0 | `+5` Cash, trừ 5 Đất |
| EC-02 | Bán 10 khối Đá (`$5`/khối), `haggle` Lv 2 (`+20%`) | `+60` Cash, trừ 10 Đá |
| EC-03 | Bán nhiều hơn số khối đang có | Trả lỗi `INSUFFICIENT_BLOCKS`, không đổi state |
| EC-04 | Bán phần dư giữ 10 (đang có 14 khối Đá) | Bán đúng `4` khối, giữ lại `10` khối |
| EC-05 | Đổi cuốc Đá khi có 9 khối Đá | Trả lỗi `INSUFFICIENT_BLOCKS`, vẫn là cuốc Gỗ |
| EC-06 | Đổi cuốc Đá khi có 10 khối Đá | Thành công, `pickaxe_tier = 1`, `inventory[1] = 0` |
| EC-07 | Đổi lại cuốc đã có hoặc hạ bậc | Trả lỗi `INVALID_PICKAXE_UPGRADE` |
| EC-08 | Mua `swing_speed` Lv 1 với `cash = 10` | Thành công, `cash = 0`, `upgrades["swing_speed"] = 1` |
| EC-09 | Mua `swing_speed` Lv 2 với `cash = 24` (cần `$25`) | Trả lỗi `INSUFFICIENT_CASH`, giữ nguyên `cash = 24`, Lv 1 |
| EC-10 | Mua `swing_speed` Lv 2 với `cash = 25` | Thành công, `cash = 0`, `upgrades["swing_speed"] = 2` |
| EC-11 | Mua nâng cấp khi đã đạt `max_level` | Trả lỗi `MAX_LEVEL_REACHED`, không trừ tiền |

### F. Điều kiện chiến thắng (`run_dig_tests.gd`)
| ID | Mô tả test | Kỳ vọng |
|---|---|---|
| RK-01 | 3 người chơi có Cash `100`, `500`, `250` | Xếp hạng: `500 → 250 → 100` |
| RK-02 | 2 người bằng Cash (`500`), khác bậc cuốc (`tier 3` vs `tier 2`) | Người có `tier 3` xếp trên |
| RK-03 | 2 người bằng Cash & bậc cuốc, khác `total_blocks_mined` | Người đào nhiều khối hơn xếp trên |
| RK-04 | Gọi đào/bán/mua/đổi cuốc khi `phase == "ended"` | Từ chối (`GAME_ENDED`) |

---

## 3. Thứ tự thực hiện TDD gợi ý

1. `run_dig_tests.gd` (nhóm `CT-*`) → tạo `godot_project/scripts/dig/DigConfig.gd`
2. `relay/dig_room_test.mjs` + cập nhật `smoke_test.mjs` (nhóm `RM-*`) → sửa `relay/server.mjs`
3. `run_dig_tests.gd` (nhóm `EC-*`) → tạo `DigEngine.gd` (bán, giữ 10, đổi cuốc, nâng cấp)
4. `run_dig_tests.gd` (nhóm `MN-*`) → thêm `hit_block` vào `DigEngine.gd` (inject `now_ms: int` & `rng_value: float`)
5. `run_dig_tests.gd` (nhóm `RH-*`) → thêm `start_return_hold`, `cancel_return_hold`, `tick_return_hold`
6. `run_dig_tests.gd` (nhóm `RK-*`) → thêm `rank_players` & end-game guards
7. Chạy lại toàn bộ kiểm chứng `AGENTS.md` (Godot `--import --quit`, scene check, `relay npm test`) trước khi nối UI `Lobby.tscn`, `DigWorld.tscn`, `DigHUD.tscn`.
