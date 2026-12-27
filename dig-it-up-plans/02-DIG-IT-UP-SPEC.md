# 02 — Đặc tả chi tiết Gameplay: Dig It Up (Godot 4.3)

> **Phiên bản:** v2.0 (tích hợp trong `godot_project/` + `relay/server.mjs`)  
> **Quy ước cốt lõi:** Không có trắc nghiệm lấy năng lượng; luôn giữ `H` 3s để về Home; giá nâng cấp tăng dần theo từng cấp độ; đồ họa **Cozy Pixel Art** đồng bộ với dự án.

---

## 1. Hệ thống Khối (Blocks) & Cuốc (Pickaxes)

### Công thức tổng quát (bậc `tier` từ `0` đến `7`)
- **Máu khối (HP):** `HP(tier) = 3 × 5^tier`
- **Giá bán cơ bản (`$`/khối):** `Value(tier) = 5^tier`
- **Sát thương cơ bản của cuốc (DMG):** `DMG(tier) = 5^tier`
- **Cuốc khởi đầu:** Người chơi bắt đầu từ **Cuốc Đá (`tier = 1`, DMG `5`)** — bỏ qua Cuốc Gỗ.
- **Điều kiện đổi cuốc bậc `tier` (`tier >= 2`):** Tiêu hao **10 khối bậc trước (`tier - 1`)** (ví dụ: 10 Đá → Cuốc Than, 10 Than → Cuốc Sắt...).

### Bảng số liệu chuẩn (8 bậc khối, bắt đầu từ Cuốc Đá)

| Tier | Tên Khối | HP Khối | Giá bán gốc | Tên Cuốc | DMG gốc | Yêu cầu đổi cuốc | Số nhát cùng bậc | Số nhát cao hơn 1 bậc |
|---:|---|---:|---:|---|---:|---|---:|---:|
| 0 | Đất (Dirt) | 3 | $1 | *(bỏ qua Cuốc Gỗ)* | — | — | 1 nhát (bằng Cuốc Đá) | — |
| 1 | Đá (Stone) | 15 | $5 | Cuốc Đá (Stone) | 5 | **Mặc định** | 3 nhát | 15 nhát |
| 2 | Than (Coal) | 75 | $25 | Cuốc Than (Coal) | 25 | 10 khối Đá | 3 nhát | 15 nhát |
| 3 | Sắt (Iron) | 375 | $125 | Cuốc Sắt (Iron) | 125 | 10 khối Than | 3 nhát | 15 nhát |
| 4 | Bạc (Silver) | 1,875 | $625 | Cuốc Bạc (Silver) | 625 | 10 khối Sắt | 3 nhát | 15 nhát |
| 5 | Vàng (Gold) | 9,375 | $3,125 | Cuốc Vàng (Gold) | 3,125 | 10 khối Bạc | 3 nhát | 15 nhát |
| 6 | Kim cương (Diamond) | 46,875 | $15,625 | Cuốc Kim cương | 15,625 | 10 khối Vàng | 3 nhát | 15 nhát |
| 7 | Netherite | 234,375 | $78,125 | Cuốc Netherite | 78,125 | 10 khối Kim cương | 3 nhát | — |

> **Ghi chú cân bằng:** Cả HP lẫn DMG đều nhân 5 mỗi bậc nên cảm giác đào luôn nhất quán (4 nhát/khối cùng bậc). Để lên đời cuốc kế tiếp cần gom 10 khối bậc trên (~200 nhát cơ bản) — nâng cấp **Damage Boost** và **Swing Speed** giúp tăng tốc rõ rệt.

---

## 2. Cơ chế Đào & Điều khiển trong Godot 4.3

### Input actions bổ sung trong `project.godot`
Giữ nguyên `move_left` (`A`/←), `move_right` (`D`/→), `jump` (`Space`/`W`/↑) và thêm:
- **`return_home`**: phím `H` (`KEY_H`) — giữ liên tục 3 giây để về Home.
- **`dig_action`**: chuột trái (`MOUSE_BUTTON_LEFT`) hoặc phím `J` (`KEY_J`) — đập khối đang nhắm trong tầm với (`range = 1..2` ô quanh nhân vật).

### Công thức sát thương & tốc độ vung
```gdscript
# DigConfig.gd
const BASE_SWING_COOLDOWN_MS: int = 450

static func calc_damage(pickaxe_tier: int, damage_boost_level: int) -> int:
	return int(round(base_pickaxe_dmg(pickaxe_tier) * (1.0 + 0.20 * damage_boost_level)))

static func calc_swing_cooldown_ms(swing_speed_level: int) -> float:
	return float(BASE_SWING_COOLDOWN_MS) / (1.0 + 0.15 * swing_speed_level)
```

### Thu hoạch khi phá khối (`hp <= 0`)
- Mặc định rơi **1 khối** vào túi đồ (`inventory[tier] += 1`).
- **Fortune:** xác suất `0.12 * upgrades["fortune"]` rơi **2 khối** thay vì 1.
- Tăng `total_blocks_mined += 1`.
- Ô vừa phá chuyển thành ô trống (`tier = -1`) để nhân vật đi qua hoặc rơi xuống.
- **Hiển thị vết nứt:** Khi `0 < hp < max_hp`, vẽ overlay 3 mức vết nứt (`< 75%`, `< 50%`, `< 25%`) và thanh HP mini phía trên khối đang đập.

---

## 3. Phân tầng bản đồ 2D (`DigMapGenerator.gd`)

Sinh tất định từ `GameState.course_seed` bằng `RandomNumberGenerator` để cả phòng 2–4 người có **cùng một hầm mỏ giống hệt nhau**.  
Kích thước MVP: **Rộng `40` cột × Sâu `80` hàng** (mỗi ô `32×32` px thế giới, hoặc `16×16` pixel grid upscale `2×` bằng `NEAREST`).

| Độ sâu (hàng `gy`) | Loại khối chính (75%) | Quặng xen kẽ (25%) |
|---|---|---|
| `0` | **Bề mặt / Cửa hầm** (khu vực an toàn, không khối chắn) | — |
| `1 – 10` | Đất (Tier 0) | Đá (Tier 1) |
| `11 – 20` | Đá (Tier 1) | Than (Tier 2) |
| `21 – 30` | Than (Tier 2) | Sắt (Tier 3) |
| `31 – 40` | Sắt (Tier 3) | Bạc (Tier 4) |
| `41 – 50` | Bạc (Tier 4) | Vàng (Tier 5) |
| `51 – 60` | Vàng (Tier 5) | Kim cương (Tier 6) |
| `61 – 70` | Kim cương (Tier 6) | Netherite (Tier 7) |
| `71 – 80` | Netherite (Tier 7) | Netherite (Tier 7) |

---

## 4. Cơ chế quay về Home (Giữ phím `H` trong 3,000ms)

- Khi nhân vật đang ở `"mine"`:
  - Nhấn `return_home` (bỏ qua `echo`): ghi `return_hold_started_at = now_ms`.
  - Hiển thị thanh/vòng tiến trình `0% → 100%` trong **3,000ms** trên `DigHUD.tscn`.
  - Nhả phím `H` trước khi đủ `3,000ms` **hoặc** nhận `NOTIFICATION_APPLICATION_FOCUS_OUT` (mất focus tab trình duyệt/cửa sổ): hủy ngay và reset về `0%`.
  - Khi giữ đủ `>= 3,000ms`: dịch chuyển `location = "home"`, giữ nguyên `inventory` và `cash`.
- Khi đang ở `"home"`: nhấn giữ `H` không làm gì (`ALREADY_AT_HOME`).
- **Quay lại hầm:** Bấm nút **"Quay lại đào"** hoặc đi vào cổng hầm tại Home (xuất hiện ở bề mặt hầm `gy = 0`).

---

## 5. Home Hub: Bán khối, Đổi cuốc & Nâng cấp

### 5.1. Bán khối lấy Cash
```gdscript
static func calc_sell_payout(tier: int, quantity: int, haggle_level: int) -> int:
	var unit_price: float = float(base_block_value(tier)) * (1.0 + 0.10 * haggle_level)
	return int(round(unit_price * quantity))
```
Cung cấp 3 nút tiện lợi trong `DigHomeShop`:
1. **Bán theo số lượng / bán 1 loại.**
2. **Bán tất cả.**
3. **Bán phần dư (giữ lại tối đa 10 khối)** cho từng bậc để tránh lỡ tay bán mất nguyên liệu đổi cuốc.

### 5.2. Đổi cuốc
- Chỉ cho đổi **lên bậc tiếp theo** (`pickaxe_tier + 1`) khi `inventory[target_tier] >= 10`.
- Không cho hạ bậc hoặc đổi lại cuốc đã sở hữu (`INVALID_PICKAXE_UPGRADE`).
- Khi đổi thành công: `inventory[target_tier] -= 10`, `pickaxe_tier = target_tier`.

### 5.3. Bảng 5 nâng cấp Cash (giá tăng dần theo cấp)

Tất cả giá dưới đây tính bằng `$` (Cash) để mua **lên cấp tương ứng**:

| Nâng cấp (`id`) | Tác dụng mỗi cấp | Max | Lv 1 | Lv 2 | Lv 3 | Lv 4 | Lv 5 | Lv 6 | Lv 7 | Lv 8 |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **`swing_speed`** *(Tốc độ đào)* | `+15%` tốc độ vung cuốc | 8 | $10 | $25 | $65 | $160 | $400 | $1,000 | $2,500 | $6,250 |
| **`agility`** *(Tốc độ chạy & nhảy)* | `+10%` tốc độ chạy, `+5%` lực nhảy | 5 | $15 | $40 | $100 | $250 | $625 | — | — | — |
| **`damage_boost`** *(Sức mạnh tay)* | `+20%` DMG cho mọi cuốc | 8 | $25 | $70 | $200 | $550 | $1,500 | $4,200 | $12,000 | $33,000 |
| **`fortune`** *(Nhân đôi thu hoạch)* | `+12%` cơ hội rơi 2 khối | 6 | $50 | $150 | $450 | $1,350 | $4,050 | $12,150 | — | — |
| **`haggle`** *(Tăng giá bán)* | `+10%` giá bán mọi khối | 6 | $40 | $120 | $360 | $1,080 | $3,240 | $9,720 | — | — |

Quy tắc mua: trả `costs[current_level]` khi `current_level < max_level` và `cash >= costs[current_level]`.

---

## 6. Điều kiện chiến thắng & Tie-breaker

Khi đồng hồ về `0` (trên Relay đối với multiplayer, hoặc local timer đối với Solo):
1. Đóng băng mọi thao tác đào, bán, đổi cuốc, mua nâng cấp và giữ `H` (`GAME_ENDED`).
2. **Xếp hạng theo thứ tự ưu tiên:**
   1. **`cash` cao hơn** (mặc định không tự động bán khối chưa bán trong túi).
   2. Nếu bằng `cash` → **`pickaxe_tier` cao hơn**.
   3. Nếu vẫn bằng → **`total_blocks_mined` cao hơn**.
   4. Nếu vẫn bằng → đồng hạng.

---

## 7. Quy chuẩn Pixel Art cho asset mới (theo `AGENTS.md`)

- **Nhân vật:** Dùng lại nguyên bộ 8 màu `blob_<color>.png` (`768×128`, `hframes = 6`) ở Ghost Mode (`collision_layer = 0`, `collision_mask = 1`).
- **Khối quặng (`dig_block_<tier>.png`):** Vẽ bằng Python/Pillow trên lưới `16×16` hoặc `24×24`, viền màu tối ấm (không dùng `#000000`), có highlight mép trên & chấm khoáng sản dither, upscale bằng `Image.Resampling.NEAREST`.
- **Vết nứt (`dig_crack_1..3.png`):** Overlay trong suốt 3 cấp độ.
- **Icon cuốc (`dig_pickaxe_<tier>.png`):** 8 bậc màu tương ứng Đất/Gỗ → Netherite.
- Lưu toàn bộ vào `godot_project/assets/sprites/` và giữ `default_texture_filter=0` (`Nearest`).
