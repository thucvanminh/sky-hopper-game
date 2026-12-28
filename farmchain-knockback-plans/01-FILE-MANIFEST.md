# 01 — File Manifest (Knockback & Farmchain Co-op)

Tài liệu mô tả chi tiết **từng file sẽ tạo mới** và **từng file hiện có cần chỉnh sửa** khi tích hợp hai chế độ chơi mới vào `godot_project/` (Godot 4.3, `gl_compatibility`, pixel art `Nearest`) và `relay/` (Node.js WebSocket).

> **Quyết định phạm vi đã chốt:**
> - **Không dùng Energy / Quiz Overlay** ở giai đoạn này (Arcade thuần).
> - **Farmchain là Co-op chung 1 nông trại** (tối đa 4 người dùng chung lưới ô đất, tiền, nước, research, nâng cấp).
> - **Ưu tiên triển khai:** `Knockback` trước → `Farmchain Co-op` sau.

---

## A. Các file hiện có cần chỉnh sửa

| File | Trách nhiệm thay đổi |
|---|---|
| `godot_project/scripts/GameState.gd` | Thêm hằng số `MODE_KNOCKBACK = "knockback"`, `MODE_FARMCHAIN = "farmchain"`, thêm vào `VALID_MODES`; cập nhật `get_mode_display_name()`, `get_game_scene_path()`; thêm cấu hình `KB_LIVES_PRESETS = [3, 5, 7]`, `FARM_DURATION_PRESETS = [300, 600, 900]` và biến `match_lives: int = 5`. |
| `godot_project/scripts/Lobby.gd` | Hỗ trợ chọn 4 mode trên UI; hiện preset `Lives` khi chọn `Knockback` và `Duration` khi chọn `Farmchain`; đồng bộ metadata phòng qua `NetworkManager.set_room_mode()` và chuyển scene đúng mode khi bấm Start. |
| `godot_project/scenes/Lobby.tscn` | Thêm 2 nút mode (`Knockback`, `Farmchain`) và nhóm nút chọn `Lives` (3 / 5 / 7) giữ nguyên phong cách pixel art cozy hiện có. |
| `godot_project/scripts/NetworkManager.gd` | Thêm signal & hàm gửi cho **Knockback** (`kb_shot`, `kb_hit`, `kb_ko`, `kb_upgrade`, `kb_respawn`, `kb_stats_updated`) và **Farmchain Co-op** (`farm_state_sync`, `farm_plot_action`, `farm_plot_updated`, `farm_sell`, `farm_research_unlock`, `farm_upgrade_buy`, `farm_water_refill`, `farm_hud_updated`). |
| `godot_project/scripts/AudioManager.gd` | Thêm SFX synthesized/nhẹ cho Knockback (`sfx_shoot`, `sfx_hit_light`, `sfx_hit_heavy`, `sfx_ko`, `sfx_respawn`, `sfx_double_jump`) và Farmchain (`sfx_plant`, `sfx_water`, `sfx_harvest`, `sfx_sell`, `sfx_research`, `sfx_upgrade`). |
| `relay/server.mjs` | Mở rộng `VALID_MODES` thêm `"knockback"` và `"farmchain"`. Thêm `initKnockbackState(room)`, `endKnockbackRoom(room)`, `initFarmState(room)`, `endFarmRoom(room)` cùng bộ handler tin nhắn WebSocket riêng cho từng mode (chịu trách nhiệm xác thực & broadcast). |
| `relay/package.json` | Thêm script test `"test:kb"`, `"test:farm"` và gộp vào `"test"` chạy cả smoke test hiện có lẫn test 2 mode mới. |

---

## B. Công cụ tạo Pixel Art (chạy một lần / tái tạo khi chỉnh sprite)

| File | Mô tả |
|---|---|
| `tools/generate_kb_farm_sprites.py` | Script Python/Pillow sinh toàn bộ sprite pixel art độ phân giải thấp, upscale `Image.Resampling.NEAREST` theo đúng quy chuẩn `AGENTS.md` (viền tối ấm, highlight đỉnh, dither nhẹ, RGBA trong suốt). Xuất thẳng vào `godot_project/assets/sprites/`. |

---

## C. Chế độ **Knockback** (Platform Fighter PvP)

### C.1 Scenes
| File | Mô tả |
|---|---|
| `godot_project/scenes/KnockbackWorld.tscn` | Scene chính của arena đấu trường: nền trời/mây pixel, nhóm `Platforms`, container `Players`, container `Projectiles`, `KillZone` (Area2D biên ngoài), `Camera2D` động, `KnockbackHUD` (CanvasLayer). |
| `godot_project/scenes/KnockbackPlayer.tscn` | Nhân vật đấu trường (dùng `blob_<color>.png` `768×128`), `Sprite2D` súng Pixelator xoay theo chuột, `Label` tên + `Fragility %` dưới chân, `CollisionShape2D`, `AudioStreamPlayer`. |
| `godot_project/scenes/KnockbackProjectile.tscn` | Đạn pixel (`Area2D` + `Sprite2D` + `CollisionShape2D` + `Timer` tự hủy) bay theo hướng ngắm, mang thông tin `owner_id`, `damage_fragility`, `knockback_power`. |
| `godot_project/scenes/KnockbackHUD.tscn` | HUD gọn nhẹ: thẻ trạng thái từng người chơi (tên, số mạng ♥, `Fragility %`, kills), thanh đạn/reload góc dưới, nút/phím tắt `1–4` mở nâng cấp nhanh bằng Coins/Kills, đồng hồ trận đấu và overlay **End Match Leaderboard**. |

### C.2 Scripts (`godot_project/scripts/knockback/`)
| File | Mô tả |
|---|---|
| `KnockbackConfig.gd` | Hằng số gameplay & công thức cân bằng: danh sách bục đấu trường (deterministic theo seed/map preset), thông số vật lý (`MOVE_SPEED`, `JUMP_VEL`, `DOUBLE_JUMP_VEL`, `COYOTE_TIME`), công thức knockback theo `fragility`, bảng giá nâng cấp 4 nhánh (`Force`, `Fire Rate`, `Mag Size`, `Reload`), và thông số Bot AI. |
| `KnockbackWorld.gd` | Điều phối vòng đời trận đấu: sinh bục bay từ `KnockbackConfig`, spawn player local + remote ghost/puppet (hoặc 1–3 Bot AI khi solo), đồng bộ `kb_shot`/`kb_hit`/`kb_ko`/`kb_upgrade`, quản lý `KillZone`, camera zoom mượt theo bounding box các player còn sống, hit-stop & screen shake, hiển thị bảng xếp hạng cuối trận. |
| `KnockbackPlayer.gd` | Controller nhân vật PvP (`CharacterBody2D`): di chuyển trái/phải, jump + double jump + coyote time + jump buffer, rơi xuyên bục mỏng (`S`/`Down`), ngắm súng theo chuột, bắn/nạp đạn, nhận impulse knockback (`apply_knockback`), trạng thái bất tử ngắn sau respawn (`invuln_timer`), gửi trạng thái qua `NetworkManager`. |
| `KnockbackBot.gd` | AI đơn giản kế thừa/gắn vào `KnockbackPlayer` cho chế độ Solo hoặc bù slot: tìm đối thủ gần nhất, quay về bục gần nhất nếu rơi ra ngoài rìa, nhảy đôi để hồi phục, ngắm bắn có sai số tự nhiên theo độ khó. |
| `KnockbackProjectile.gd` | Logic bay thẳng của đạn pixel, kiểm tra va chạm player (bỏ qua chủ sở hữu và người đang bất tử), gửi event hit, tạo hạt nổ pixel nhỏ và tự giải phóng. |
| `KnockbackHUD.gd` | Render & cập nhật UI: đổi màu `Fragility %` theo ngưỡng (0% trắng → 50% vàng → 120% cam → 250%+ đỏ đậm), cập nhật icon mạng, progress bar reload, panel upgrade (`1–4`), và màn hình tổng kết `Play Again / Back to Lobby`. |

### C.3 Sprites (`godot_project/assets/sprites/`)
| File | Kích thước xuất | Mô tả |
|---|---|---|
| `kb_platform_main.png` | `256×64` | Đảo trung tâm đấu trường rộng, chắc chắn. |
| `kb_platform_mid.png` | `144×40` | Bục lơ lửng tầm trung (bục mỏng có thể nhảy xuyên từ dưới). |
| `kb_platform_small.png` | `96×32` | Bục nhỏ ở rìa/trên cao. |
| `kb_pixelator.png` | `48×24` | Súng Pixelator cầm tay (có viền tối ấm & nòng phát sáng). |
| `kb_bullet_pixel.png` | `20×20` | Đạn pixel năng lượng vuông tròn có viền sáng. |
| `kb_heart_full.png` / `kb_heart_empty.png` | `24×24` | Icon mạng sống trên HUD. |

---

## D. Chế độ **Farmchain Co-op** (2D Top-Down Farming Tycoon)

### D.1 Scenes
| File | Mô tả |
|---|---|
| `godot_project/scenes/FarmWorld.tscn` | Scene nông trại chung: nền cỏ/đường đất/hàng rào, container `Plots` (lưới `8×5` = 40 ô đất), `WellStation` (giếng lấy nước), `SellStation` (sạp bán nông sản), `ResearchStation` (máy nghiên cứu), `UpgradeStation` (bàn nâng cấp), `Players`, `FarmHUD`. |
| `godot_project/scenes/FarmPlayer.tscn` | Nhân vật top-down (tái sử dụng `blob_<color>.png`), vùng tương tác `InteractArea` (`Area2D`), nhãn tên, bóng đổ tròn pixel dưới chân, indicator vật phẩm đang cầm/nước. |
| `godot_project/scenes/FarmPlot.tscn` | 1 ô đất tương tác: nền đất (khô / đã tưới / chưa mở), sprite cây theo `stage` (`0=mầm`, `1=lớn`, `2=chín`), thanh tiến độ nhỏ khi đang lớn, viền highlight khi player đứng gần. |
| `godot_project/scenes/FarmHUD.tscn` | HUD trên cùng: `Money`, `Water / Max`, `Research`, `Timer`, danh sách đồng đội nhỏ. Modal gọn (đóng mở nhanh bằng `E`/`Esc` hoặc click): **Seed Picker**, **Research Tree**, **Upgrades**, **End Match Summary**. |

### D.2 Scripts (`godot_project/scripts/farm/`)
| File | Mô tả |
|---|---|
| `FarmData.gd` | Nguồn dữ liệu duy nhất (không có Energy): bảng **9 bậc cây trồng** (`Corn → Gimberry`) gồm `id`, `name`, `seed_cost`, `sell_price`, `research_cost`, `grow_sec`, `water_cost`; bảng nâng cấp **3 nhánh** (`Water Tank`, `Growth Speed`, `Sell Multiplier`); hằng số kích thước lưới (`8×5`), `WATER_REFILL_AMOUNT`, `MAX_LEVEL`. |
| `FarmWorld.gd` | Điều phối nông trại Co-op: khởi tạo lưới 40 ô đất & các trạm tương tác, giữ bản sao trạng thái chung (`money`, `water`, `water_max`, `research`, `unlocked_crops`, `upgrades`, `plots`, `inventory`), xử lý tick cây lớn theo `delta` (và đồng bộ từ server khi multiplayer), phát hiện player gần ô/trạm để hiện prompt phím `E`, mở modal đúng trạm. |
| `FarmPlayer.gd` | Controller top-down 8 hướng (`WASD`/Arrow), animation walk/idle từ `blob_<color>.png`, tương tác phím `E`/click chuột trái, gửi vị trí `player_state` lên relay và nội suy mượt các đồng đội. |
| `FarmPlot.gd` | Quản lý hiển thị 1 ô đất: `empty`, `growing`, `ready`; cập nhật texture đất khô/ướt và sprite cây `farm_crop_<id>_<stage>.png`; hiệu ứng nảy nhẹ khi gieo/tưới/thu hoạch. |
| `FarmHUD.gd` | Cập nhật thanh tài nguyên chung, bộ chọn hạt giống đang dùng (phím `1–9` hoặc click), bảng Research Tree (mở khóa cây mới), bảng Upgrades (tăng bình nước / tốc độ lớn / hệ số bán), thông báo toast nhỏ (`+25$`, `Unlocked Wheat!`), và bảng tổng kết Co-op cuối giờ (tổng tiền, tổng cây thu hoạch, đóng góp từng người). |

### D.3 Sprites (`godot_project/assets/sprites/`)
| File | Kích thước xuất | Mô tả |
|---|---|---|
| `farm_soil_dry.png` / `farm_soil_wet.png` | `48×48` | Ô đất cày khô và đất ẩm đã tưới. |
| `farm_well.png` | `96×96` | Giếng đá lấy nước có mái gỗ cozy. |
| `farm_stall_sell.png` | `112×88` | Sạp bán nông sản mái sọc đỏ-trắng. |
| `farm_terminal_research.png` | `80×88` | Bàn/máy nghiên cứu xanh teal có đèn sáng. |
| `farm_bench_upgrade.png` | `88×72` | Bàn nâng cấp công cụ gỗ & búa. |
| `farm_crop_<crop>_<0..2>.png` | `48×48` | 9 loại cây (`corn`, `wheat`, `potato`, `grapes`, `raspberry`, `watermelon`, `coffee`, `orange`, `gimberry`) × 3 giai đoạn lớn = **27 sprite**. |

---

## E. Test & Kiểm thử

| File | Mô tả |
|---|---|
| `relay/knockback_room_test.mjs` | Smoke test Node.js giả lập 2–3 client vào phòng `knockback`: bắn đạn, tăng fragility, KO giảm 50% fragility người bắn, trừ mạng, hết mạng kết thúc trận. |
| `relay/farm_room_test.mjs` | Smoke test Node.js giả lập 2–3 client Co-op vào phòng `farmchain`: lấy nước, trồng cùng lưới ô đất, chặn trồng đè ô đã có cây, thu hoạch, bán cộng tiền chung, mở khóa Research, nâng cấp, hết giờ trả tổng kết. |
| `godot_project/tests/test_kb_farm_logic.gd` | Script headless kiểm tra thuần logic: công thức knockback theo fragility, bảng giá 9 cây trồng trong `FarmData.gd`, điều kiện unlock Research, giới hạn `Water` và `Money`. |
