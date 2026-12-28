#!/usr/bin/env python3
"""
Generate crisp cozy pixel-art sprites for Knockback and Farmchain Co-op.
Follows AGENTS.md rules:
- Low-resolution pixel grid, upscaled cleanly with Image.Resampling.NEAREST
- Warm/tinted dark outlines (never harsh pure black #000000)
- Top rim highlights, subtle dithering/texture, transparent RGBA PNG
"""

from pathlib import Path
from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parent.parent / "godot_project" / "assets" / "sprites"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def save_nearest(img: Image.Image, name: str, scale: int) -> None:
    up = img.resize((img.width * scale, img.height * scale), Image.Resampling.NEAREST)
    path = OUT_DIR / f"{name}.png"
    up.save(path, "PNG")


def draw_kb_platform(w: int, h: int, name: str, scale: int = 4) -> None:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    outline = (46, 35, 58, 255)
    grass_top = (128, 214, 98, 255)
    grass_mid = (84, 174, 78, 255)
    grass_dark = (52, 128, 62, 255)
    stone_hi = (164, 152, 172, 255)
    stone_mid = (126, 114, 138, 255)
    stone_dark = (88, 76, 102, 255)

    # Rounded floating stone underside
    d.rounded_rectangle([1, 2, w - 2, h - 2], radius=3, fill=stone_mid, outline=outline)
    for y in range(6, h - 2):
        for x in range(2, w - 2):
            if (x + y) % 5 == 0 and y > h // 2:
                img.putpixel((x, y), stone_dark)
            elif (x * 3 + y) % 7 == 0 and y < h - 4:
                img.putpixel((x, y), stone_hi)
    # Bevel bottom shadow
    d.line([3, h - 3, w - 4, h - 3], fill=stone_dark)
    # Grass top cap with overhang
    d.rounded_rectangle([0, 0, w - 1, 5], radius=2, fill=grass_mid, outline=outline)
    d.line([2, 1, w - 3, 1], fill=grass_top)
    d.line([2, 2, w - 3, 2], fill=grass_top)
    # Grass tuft fringe
    for x in range(3, w - 3, 4):
        drop = 1 if (x // 4) % 2 == 0 else 2
        for dy in range(drop):
            img.putpixel((x, 5 + dy), grass_dark)
            if x + 1 < w - 2:
                img.putpixel((x + 1, 5 + dy), grass_mid)
    save_nearest(img, name, scale)


def draw_kb_pixelator() -> None:
    # 16x8 -> 48x24 (scale 3)
    img = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol = (38, 30, 56, 255)
    body = (98, 128, 224, 255)
    hi = (164, 198, 255, 255)
    dark = (60, 82, 168, 255)
    core = (94, 244, 232, 255)
    grip = (118, 86, 74, 255)

    # Grip
    d.rectangle([2, 4, 5, 7], fill=grip, outline=ol)
    # Main barrel
    d.rectangle([1, 1, 13, 5], fill=body, outline=ol)
    d.line([2, 2, 12, 2], fill=hi)
    d.line([2, 4, 12, 4], fill=dark)
    # Glowing core & muzzle
    d.rectangle([7, 2, 10, 3], fill=core)
    d.rectangle([13, 1, 15, 5], fill=ol)
    d.rectangle([14, 2, 14, 4], fill=core)
    save_nearest(img, "kb_pixelator", 3)


def draw_kb_bullet() -> None:
    # 10x10 -> 20x20 (scale 2)
    img = Image.new("RGBA", (10, 10), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol = (42, 34, 88, 255)
    outer = (88, 232, 255, 255)
    inner = (248, 255, 255, 255)
    d.rounded_rectangle([1, 1, 8, 8], radius=3, fill=outer, outline=ol)
    d.rectangle([3, 3, 6, 6], fill=inner)
    save_nearest(img, "kb_bullet_pixel", 2)


def draw_heart(name: str, full: bool) -> None:
    # 12x12 -> 24x24 (scale 2)
    grid = [
        "..##..##..",
        ".#HH##HH#.",
        "#HFFHFFFF#",
        "#FFFFFFFF#",
        "#FFFFFFFD#",
        ".#FFFFFD#.",
        "..#FFFD#..",
        "...#FD#...",
        "....##....",
    ]
    img = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    ol = (64, 34, 48, 255)
    if full:
        col_f = (245, 92, 92, 255)
        col_h = (255, 168, 168, 255)
        col_d = (196, 52, 68, 255)
    else:
        col_f = (92, 82, 104, 255)
        col_h = (128, 118, 140, 255)
        col_d = (66, 58, 78, 255)
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            if ch == "#":
                img.putpixel((x + 1, y + 2), ol)
            elif ch == "F":
                img.putpixel((x + 1, y + 2), col_f)
            elif ch == "H":
                img.putpixel((x + 1, y + 2), col_h)
            elif ch == "D":
                img.putpixel((x + 1, y + 2), col_d)
    save_nearest(img, name, 2)


def draw_soil(name: str, wet: bool) -> None:
    # 16x16 -> 48x48 (scale 3)
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol = (68, 44, 32, 255)
    if wet:
        base = (108, 68, 46, 255)
        furrow = (80, 48, 32, 255)
        hi = (138, 92, 64, 255)
    else:
        base = (168, 116, 78, 255)
        furrow = (136, 88, 56, 255)
        hi = (198, 146, 102, 255)
    d.rounded_rectangle([0, 0, 15, 15], radius=2, fill=base, outline=ol)
    for y in (3, 7, 11):
        d.line([2, y, 13, y], fill=furrow)
        d.line([2, y - 1, 13, y - 1], fill=hi)
    if wet:
        for px, py in ((4, 5), (11, 5), (6, 9), (12, 13)):
            img.putpixel((px, py), (118, 198, 232, 255))
    save_nearest(img, name, 3)


def draw_well() -> None:
    # 24x24 -> 96x96 (scale 4)
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol = (48, 36, 46, 255)
    stone = (158, 154, 168, 255)
    stone_d = (114, 108, 126, 255)
    water = (68, 178, 244, 255)
    water_hi = (164, 230, 255, 255)
    wood = (146, 98, 64, 255)
    roof = (86, 158, 212, 255)
    roof_hi = (134, 198, 244, 255)

    # Posts
    d.rectangle([4, 6, 6, 15], fill=wood, outline=ol)
    d.rectangle([17, 6, 19, 15], fill=wood, outline=ol)
    # Stone well base
    d.rounded_rectangle([3, 12, 20, 22], radius=3, fill=stone, outline=ol)
    d.rectangle([5, 13, 18, 16], fill=water, outline=ol)
    d.line([6, 14, 12, 14], fill=water_hi)
    for y in (18, 20):
        d.line([4, y, 19, y], fill=stone_d)
    # Cozy pitched roof
    d.polygon([(2, 8), (11, 2), (12, 2), (21, 8)], fill=roof, outline=ol)
    d.line([4, 7, 11, 3], fill=roof_hi)
    d.line([12, 3, 19, 7], fill=roof_hi)
    save_nearest(img, "farm_well", 4)


def draw_sell_stall() -> None:
    # 28x22 -> 112x88 (scale 4)
    img = Image.new("RGBA", (28, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol = (60, 38, 36, 255)
    wood = (176, 118, 72, 255)
    wood_d = (134, 84, 48, 255)
    red = (232, 88, 76, 255)
    cream = (252, 242, 220, 255)
    gold = (255, 206, 72, 255)

    # Counter base
    d.rectangle([3, 12, 24, 20], fill=wood, outline=ol)
    d.line([4, 13, 23, 13], fill=(214, 158, 102, 255))
    d.line([4, 19, 23, 19], fill=wood_d)
    # Posts
    d.rectangle([4, 6, 5, 12], fill=wood_d, outline=ol)
    d.rectangle([22, 6, 23, 12], fill=wood_d, outline=ol)
    # Produce crates & gold coin sign
    d.rectangle([7, 9, 11, 12], fill=(242, 166, 56, 255), outline=ol)
    d.rectangle([16, 9, 20, 12], fill=(96, 202, 92, 255), outline=ol)
    d.rectangle([12, 15, 15, 18], fill=gold, outline=ol)
    # Striped awning
    for x in range(1, 27, 4):
        col = red if ((x // 4) % 2 == 0) else cream
        d.rectangle([x, 2, min(x + 3, 26), 7], fill=col, outline=ol)
    save_nearest(img, "farm_stall_sell", 4)


def draw_research_terminal() -> None:
    # 20x22 -> 80x88 (scale 4)
    img = Image.new("RGBA", (20, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol = (36, 46, 58, 255)
    casing = (92, 132, 164, 255)
    hi = (146, 192, 218, 255)
    screen = (56, 222, 202, 255)
    screen_d = (30, 148, 144, 255)
    desk = (138, 104, 80, 255)

    # Stand
    d.rectangle([3, 14, 16, 20], fill=desk, outline=ol)
    # Monitor body
    d.rounded_rectangle([2, 2, 17, 15], radius=2, fill=casing, outline=ol)
    d.line([4, 3, 15, 3], fill=hi)
    d.rectangle([4, 5, 15, 12], fill=screen_d, outline=ol)
    d.line([5, 6, 14, 6], fill=screen)
    d.line([5, 9, 10, 9], fill=screen)
    d.line([11, 8, 14, 8], fill=(255, 240, 120, 255))
    # Antenna
    d.line([10, 0, 10, 2], fill=ol)
    img.putpixel((10, 0), (255, 212, 82, 255))
    save_nearest(img, "farm_terminal_research", 4)


def draw_upgrade_bench() -> None:
    # 22x18 -> 88x72 (scale 4)
    img = Image.new("RGBA", (22, 18), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol = (54, 38, 32, 255)
    wood = (182, 128, 76, 255)
    wood_d = (128, 82, 46, 255)
    steel = (178, 192, 208, 255)
    gold = (255, 206, 76, 255)

    # Legs
    d.rectangle([3, 10, 5, 16], fill=wood_d, outline=ol)
    d.rectangle([16, 10, 18, 16], fill=wood_d, outline=ol)
    # Tabletop
    d.rounded_rectangle([1, 6, 20, 11], radius=1, fill=wood, outline=ol)
    d.line([2, 7, 19, 7], fill=(216, 168, 112, 255))
    # Wrench/hammer & gear badge
    d.rectangle([4, 3, 10, 6], fill=steel, outline=ol)
    d.rectangle([13, 3, 17, 6], fill=gold, outline=ol)
    save_nearest(img, "farm_bench_upgrade", 4)


CROP_PALETTES = {
    "corn": ((248, 212, 68, 255), (255, 240, 148, 255), (96, 184, 72, 255)),
    "wheat": ((236, 188, 78, 255), (255, 228, 142, 255), (154, 196, 76, 255)),
    "potato": ((204, 154, 96, 255), (232, 192, 134, 255), (86, 174, 78, 255)),
    "grapes": ((156, 86, 208, 255), (206, 144, 248, 255), (78, 162, 82, 255)),
    "raspberry": ((232, 64, 112, 255), (255, 138, 172, 255), (74, 168, 86, 255)),
    "watermelon": ((66, 174, 88, 255), (244, 92, 104, 255), (44, 128, 66, 255)),
    "coffee": ((124, 76, 52, 255), (176, 116, 80, 255), (68, 156, 76, 255)),
    "orange": ((248, 142, 46, 255), (255, 204, 104, 255), (76, 168, 78, 255)),
    "gimberry": ((86, 232, 255, 255), (255, 152, 236, 255), (96, 212, 164, 255)),
}


def draw_crop(crop_id: str, main: tuple, hi: tuple, leaf: tuple) -> None:
    ol = (48, 38, 44, 255)
    # Stage 0: Sprout
    img0 = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d0 = ImageDraw.Draw(img0)
    d0.rectangle([7, 10, 8, 13], fill=leaf, outline=ol)
    d0.rectangle([5, 8, 7, 10], fill=leaf, outline=ol)
    d0.rectangle([8, 8, 10, 10], fill=leaf, outline=ol)
    save_nearest(img0, f"farm_crop_{crop_id}_0", 3)

    # Stage 1: Growing leafy plant with bud
    img1 = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d1 = ImageDraw.Draw(img1)
    d1.rectangle([7, 8, 8, 14], fill=leaf, outline=ol)
    d1.ellipse([3, 6, 8, 11], fill=leaf, outline=ol)
    d1.ellipse([7, 6, 12, 11], fill=leaf, outline=ol)
    d1.ellipse([6, 4, 9, 7], fill=main, outline=ol)
    save_nearest(img1, f"farm_crop_{crop_id}_1", 3)

    # Stage 2: Mature ready-to-harvest crop with highlight
    img2 = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(img2)
    d2.ellipse([2, 8, 13, 14], fill=leaf, outline=ol)
    if crop_id in ("corn", "wheat"):
        d2.rounded_rectangle([5, 2, 10, 12], radius=2, fill=main, outline=ol)
        d2.line([6, 3, 6, 10], fill=hi)
        d2.line([9, 4, 9, 10], fill=hi)
    elif crop_id == "grapes":
        for gx, gy in ((6, 4), (9, 4), (5, 7), (8, 7), (10, 7), (7, 10)):
            d2.ellipse([gx - 2, gy - 2, gx + 1, gy + 1], fill=main, outline=ol)
        img2.putpixel((6, 3), hi)
        img2.putpixel((8, 6), hi)
    elif crop_id == "watermelon":
        d2.ellipse([2, 4, 13, 13], fill=main, outline=ol)
        d2.line([5, 5, 5, 12], fill=leaf)
        d2.line([10, 5, 10, 12], fill=leaf)
        d2.rectangle([6, 6, 9, 8], fill=hi)
    else:
        d2.ellipse([3, 3, 12, 12], fill=main, outline=ol)
        d2.ellipse([5, 4, 8, 7], fill=hi)
    # Sparkle dot showing it's ready!
    img2.putpixel((13, 2), (255, 250, 180, 255))
    img2.putpixel((12, 3), (255, 250, 180, 255))
    img2.putpixel((14, 3), (255, 250, 180, 255))
    img2.putpixel((13, 4), (255, 250, 180, 255))
    save_nearest(img2, f"farm_crop_{crop_id}_2", 3)


def main() -> None:
    # Knockback sprites
    draw_kb_platform(64, 16, "kb_platform_main", scale=4)   # 256x64
    draw_kb_platform(36, 10, "kb_platform_mid", scale=4)    # 144x40
    draw_kb_platform(24, 8, "kb_platform_small", scale=4)   # 96x32
    draw_kb_pixelator()                                     # 48x24
    draw_kb_bullet()                                        # 20x20
    draw_heart("kb_heart_full", full=True)                  # 24x24
    draw_heart("kb_heart_empty", full=False)                # 24x24

    # Farmchain sprites
    draw_soil("farm_soil_dry", wet=False)                   # 48x48
    draw_soil("farm_soil_wet", wet=True)                    # 48x48
    draw_well()                                             # 96x96
    draw_sell_stall()                                       # 112x88
    draw_research_terminal()                                # 80x88
    draw_upgrade_bench()                                    # 88x72
    for cid, pal in CROP_PALETTES.items():
        draw_crop(cid, *pal)

    print(f"Generated Knockback & Farmchain pixel-art sprites in {OUT_DIR}")


if __name__ == "__main__":
    main()
