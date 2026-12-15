#!/usr/bin/env python3
"""art/incoming/*.png -> godot/assets/art/*.png : optional chroma-key, trim, downscale to the size budget, report.

Usage: python3 tools/prep_art.py [--key]   (--key removes a #00FF00 background from files that have no alpha)
Only downsizes (never upsamples) and never touches files outside the SPEC table.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
IN = ROOT / "art" / "incoming"
OUT = ROOT / "godot" / "assets" / "art"
BUDGET_BYTES = 20 * 1024 * 1024   # was 8, then 12: six 720x1280 meadow backdrops (flower showcase + garden/yard styles)

# name -> max (width, height). Anything not listed is skipped with a warning.
SPEC = {
    "tile_c0": (256, 256), "tile_c1": (256, 256), "tile_c2": (256, 256), "tile_c3": (256, 256), "tile_c4": (256, 256),
    "tile_bomb": (256, 256), "tile_rainbow": (256, 256), "tile_portal": (256, 256), "tile_ice": (256, 256),
    "tile_thorn": (256, 256), "tile_thorn2": (256, 256),
    "hud_portrait": (256, 256), "hud_bar": (640, 260), "hud_sign": (720, 400), "panel_popup": (720, 480),
    "bg_full": (1080, 2400), "showcase_bg_day": (720, 1280), "showcase_bg_gold": (720, 1280),
    "showcase_bg_spring": (720, 1280), "showcase_bg_autumn": (720, 1280), "showcase_bg_winter": (720, 1280), "showcase_bg_night": (720, 1280),
    "gardener_idle": (360, 520), "gardener_happy": (360, 520), "gardener_cheer": (360, 520),
    "gardener_oops": (360, 520), "gardener_worried": (360, 520), "gardener_sad": (360, 520), "gardener_wave": (360, 520),
    "btn_round": (160, 160), "btn_settings": (160, 160),
    "panel_sign": (256, 256), "ribbon": (768, 160), "frame_bed": (256, 256),
    "button_green": (176, 119), "button_cream": (176, 119),
    "star_full": (160, 160), "star_empty": (160, 160), "coin": (128, 128), "seed": (128, 128),
    "plot_empty": (320, 320), "plot_grow": (320, 320), "plot_ready": (320, 320),
    **{f"flower_{c}_{s}": (256, 256) for c in ("pink", "yellow", "purple") for s in ("seed", "sprout", "bud", "half", "full")},
    **{f"flower_v{lv}": (256, 256) for lv in range(2, 11)}, **{f"flower_l{lv}": (256, 256) for lv in range(6, 11)},
    "app_icon": (1024, 1024), "feature_graphic": (1024, 500),
}
PALETTE = {"tile_c0": "E69F00", "tile_c1": "56B4E9", "tile_c2": "009E73", "tile_c3": "CC79A7", "tile_c4": "D55E00"}


def key_green(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGBA")).astype(np.int16)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    dist = np.maximum(np.abs(r - 0), np.maximum(np.abs(g - 255), np.abs(b - 0)))
    alpha = np.clip((dist - 40) * 4, 0, 255)
    spill = (g > r + 30) & (g > b + 30) & (alpha > 0)
    a[..., 1] = np.where(spill, np.minimum(g, np.maximum(r, b) + 10), g)
    a[..., 3] = np.minimum(a[..., 3], alpha)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def lab(rgb):
    c = np.array(rgb, float) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    x = (0.4124 * c[0] + 0.3576 * c[1] + 0.1805 * c[2]) / 0.95047
    y = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    z = (0.0193 * c[0] + 0.1192 * c[1] + 0.9505 * c[2]) / 1.08883
    f = lambda t: t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    fx, fy, fz = f(x), f(y), f(z)
    return np.array([116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)])


def delta_e(a, b) -> float:
    return float(np.linalg.norm(lab(a) - lab(b)))


def main() -> int:
    key = "--key" in sys.argv
    OUT.mkdir(parents=True, exist_ok=True)
    total = 0
    warn = 0
    for f in sorted(IN.glob("*.png")):
        name = f.stem
        if name not in SPEC:
            print(f"skip   {f.name}: not in SPEC")
            continue
        img = Image.open(f)
        if key and img.mode != "RGBA":
            img = key_green(img)
        img = img.convert("RGBA") if not (name in ("bg_full", "app_icon", "feature_graphic") or name.startswith("showcase_bg")) else img.convert("RGB")
        mw, mh = SPEC[name]
        if img.width > mw or img.height > mh:
            img.thumbnail((mw, mh), Image.LANCZOS)
        dst = OUT / f"{name}.png"
        img.save(dst, optimize=True)
        size = dst.stat().st_size
        total += size
        note = ""
        if name in PALETTE:   # colour-blind safety: the tile body must stay close to the palette colour
            cx, cy = img.width // 2, img.height // 2
            patch = np.asarray(img.convert("RGB").crop((cx - 25, cy - 25, cx + 25, cy + 25))).reshape(-1, 3).mean(0)
            want = tuple(int(PALETTE[name][i:i + 2], 16) for i in (0, 2, 4))
            de = delta_e(patch, want)
            note = f"  dE={de:.1f}"
            if de > 12:
                note += "  WARNING: colour drifted from palette"
                warn += 1
        print(f"ok     {name:18s} {img.width}x{img.height}  {size / 1024:.0f} KB{note}")
    print(f"total {total / 1024 / 1024:.2f} MB (budget {BUDGET_BYTES / 1024 / 1024:.0f} MB)")
    if total > BUDGET_BYTES:
        print("WARNING: over budget")
        warn += 1
    return 1 if warn else 0


if __name__ == "__main__":
    sys.exit(main())
