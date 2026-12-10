#!/usr/bin/env python3
"""Brightens the five colour tiles (tile_c0..4.png): more saturation + value, alpha untouched.

Always starts from the untouched originals kept in art/source/tiles_orig/, so re-running never compounds.
Usage: python3 godot/tools/brighten_tiles.py [sat_gain=1.12] [val_gain=1.14]
"""
import colorsys
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "godot" / "assets" / "art"
ORIG = ROOT / "art" / "source" / "tiles_orig"


def boost(im: Image.Image, sat: float, val: float) -> Image.Image:
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            s = min(1.0, s * sat)
            v = min(1.0, v ** 0.9 * val)   # gamma lifts the dark wood/shadow areas more than the highlights
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (round(r2 * 255), round(g2 * 255), round(b2 * 255), a)
    return im


def main() -> None:
    sat = float(sys.argv[1]) if len(sys.argv) > 1 else 1.12
    val = float(sys.argv[2]) if len(sys.argv) > 2 else 1.14
    ORIG.mkdir(parents=True, exist_ok=True)
    for i in range(5):
        name = f"tile_c{i}.png"
        src = ORIG / name
        if not src.exists():
            shutil.copy2(ART / name, src)
        out = boost(Image.open(src).convert("RGBA"), sat, val)
        out.save(ART / name, optimize=True)
        print("brightened", name)


if __name__ == "__main__":
    main()
