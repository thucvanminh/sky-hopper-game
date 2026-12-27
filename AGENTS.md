# AGENTS.md — Don't Look Down (Sky Hopper)

## Project Overview
Cozy 2D vertical climbing game inspired by Gimkit's *Don't Look Down* (`0m → 2000m` across 4 altitude biomes: **Meadow**, **Sunset / Autumn**, **Alpine Snow**, **Cosmic Space**), built in **Godot 4.3** (`gl_compatibility`, single-threaded HTML5 export for **itch.io**) with **2–4 student room-code multiplayer** (`Ghost Mode` — players pass through each other) and offline **Solo Practice**.

## Directory Structure
- `godot_project/` — Active Godot 4.3 game client (`project.godot`, `export_presets.cfg`, `scenes/`, `scripts/`, `assets/sprites/`).
- `relay/` — Lightweight Node.js WebSocket relay server (`server.mjs`, `smoke_test.mjs`) for 5-char room codes, up to 4 players per room, profile/color sync, shared deterministic course seed, player state/animation relay, stars, and victory broadcast.
- `index.html`, `game.html`, `assets/` — Earlier standalone web prototype & preview renders (kept as reference; do not mix with `godot_project/`).

## Art Direction & Graphics Rules (IMPORTANT)
**Unified Style: Cozy Pixel Art (*Celeste / Stardew Valley* inspired).**
**Do NOT mix 2.5D Sculta-rendered sprites or flat vector/SVG-looking rounded shapes back into `godot_project/`.** All active Godot sprites must follow this exact visual language:

1. **Pixel Grid & Filtering:**
   - Generate assets via Python/Pillow on a crisp low-resolution pixel grid (e.g., `24×24` mascot frames, `32×18` to `56×34` platforms), then upscale cleanly using `Image.Resampling.NEAREST` (never `LANCZOS` blur!).
   - Keep `textures/canvas_textures/default_texture_filter=0` (`Nearest`) in `project.godot` so pixels stay razor-sharp at 150% camera zoom.
   - Use **warm/tinted dark colored outlines** (never harsh pure black `#000000`), **top rim highlights**, **overhanging grass/snow/moss fringes**, and **subtle pixel dithering/texture** on dirt, stone, wood, ice, and cosmic rock.
   - Save as transparent RGBA `.png` directly into `godot_project/assets/sprites/`.

2. **Character (`blob_<color>.png`):**
   - Simple, chunky rounded-square critter mascot (4 stubby legs underneath, small side arms, dark rounded eyes with white glint, soft rosy cheeks).
   - 6-frame horizontal sprite sheet (`768×128`, each frame `128×128`, `hframes = 6`):
     - `0`: `idle_0`, `1`: `idle_1` (breathing)
     - `2`: `walk_0`, `3`: `walk_1` (alternating legs)
     - `4`: `jump` (tucked upward, sparkling eyes)
     - `5`: `fall` (spread legs)
   - 8 student colors matching `GameState.PALETTE`: `coral`, `teal`, `gold`, `berry`, `sky`, `mint`, `violet`, `sunset`.

3. **Terrain & Biome Variety (`terr_*.png` — 16 silhouettes per biome, 64 total):**
   - Every biome has **16 distinct jumpable silhouettes** and evolves smoothly as altitude rises (blend in next biome's terrain in the last ~110m before a zone boundary; shrink stepping stones slightly and increase moving platforms higher up).
   - **Meadow (0–500m):** `terr_meadow_island`, `terr_meadow_log`, `terr_meadow_stone`, `terr_meadow_crate`, `terr_meadow_moss_arch`, `terr_meadow_barrel`, `terr_meadow_fence_deck`, `terr_meadow_flowerbed`, `terr_meadow_lilypad` *(bouncy)*, `terr_meadow_wagon`, `terr_meadow_haybale`, `terr_meadow_stump`, `terr_meadow_brick_step`, `terr_meadow_sign_ledge`, `terr_meadow_plank_short`, `terr_meadow_bush_puff` *(bouncy)*
   - **Sunset / Autumn (500–1000m):** `terr_autumn_island`, `terr_autumn_bridge`, `terr_autumn_mushroom` *(bouncy)*, `terr_autumn_crate`, `terr_autumn_pumpkin` *(bouncy)*, `terr_autumn_wagon_roof`, `terr_autumn_maple_stump`, `terr_autumn_lantern_beam`, `terr_autumn_acorn`, `terr_autumn_apple_box`, `terr_autumn_cinnamon_log`, `terr_autumn_stone_arch`, `terr_autumn_hay_loft`, `terr_autumn_shingle_roof`, `terr_autumn_drum`, `terr_autumn_leaf_pile` *(bouncy)*
   - **Alpine Snow (1000–1500m):** `terr_snow_island`, `terr_snow_ledge` *(can move)*, `terr_snow_rock`, `terr_snow_beam`, `terr_snow_igloo_top`, `terr_snow_sled`, `terr_snow_frost_arch`, `terr_snow_candy_beam`, `terr_snow_cabin_roof`, `terr_snow_ice_cube` *(can move)*, `terr_snow_snowball_pile` *(bouncy)*, `terr_snow_glacier_step`, `terr_snow_lantern_post`, `terr_snow_pine_log`, `terr_snow_crystal_shelf` *(can move)*, `terr_snow_boulder_twin`
   - **Cosmic Space (1500–2000m):** `terr_cosmic_island`, `terr_cosmic_hover` *(can move)*, `terr_cosmic_asteroid` *(can move)*, `terr_cosmic_crystal`, `terr_cosmic_planet` *(bouncy)*, `terr_cosmic_satellite` *(can move)*, `terr_cosmic_moon_crescent`, `terr_cosmic_ufo_disc` *(can move)*, `terr_cosmic_star_block`, `terr_cosmic_nebula_cloud` *(bouncy)*, `terr_cosmic_meteor_shard` *(can move)*, `terr_cosmic_prism`, `terr_cosmic_portal_pad`, `terr_cosmic_comet_ice`, `terr_cosmic_energy_bridge`, `terr_cosmic_orb_dock`
   - **Shared Props:** `terr_cloud` *(bouncy, can move)*, `prop_flag_2d`, `prop_spring_2d`, `prop_star_2d`.
   - When adding a new terrain sprite, always register its walkable top-surface ratio in `CourseGenerator.SPRITE_TOP_OFFSET`.

4. **Multi-Biome Sky Palette:**
   - Meadow `#3898f6` → Sunset `#f4725e` → Alpine `#5856a8` → Space `#181644`.

## Architecture & Coding Rules
- **Godot Version:** `4.3.stable` (`/home/dantey/.local/bin/godot`). Keep `default_texture_filter=0` (`Nearest`) for crisp pixel art. Always use explicit type annotations when inferring from `Variant` or generic `Node` references (warnings are treated as errors on headless check).
- **Web Export:** Keep `renderer/rendering_method="gl_compatibility"` and `variant/thread_support=false` (single-threaded HTML5 for itch.io with no `COOP/COEP` requirement).
- **Deterministic Multiplayer:** Rooms share a single integer `seed`; `CourseGenerator.generate(seed)` must stay 100% deterministic.
- **Ghost Mode:** `Player` uses `collision_layer = 0`, `collision_mask = 1` so students pass cleanly through each other.

## Verification Commands
```bash
# 1. Relay server smoke test
cd relay && npm test

# 2. Godot 4.3 headless asset import + scene/script checks
/home/dantey/.local/bin/godot --headless --path godot_project --import --quit
/home/dantey/.local/bin/godot --headless --path godot_project --quit
/home/dantey/.local/bin/godot --headless --path godot_project res://scenes/GameWorld.tscn --quit

# 3. Run locally
cd relay && npm start                                # Terminal 1 (ws://0.0.0.0:8080)
cd godot_project && /home/dantey/.local/bin/godot    # Terminal 2
```
