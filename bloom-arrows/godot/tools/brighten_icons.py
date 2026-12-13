#!/usr/bin/env python3
"""Makes the tile icons (tile_item_0..4, tile_special_*) more vivid. Starts from art/source/icons_orig so re-runs never compound.
Dark outlines (low value) are kept; only mid/high value colours get more saturation and a lift.
Usage: python3 godot/tools/brighten_icons.py [sat=1.3] [val=1.08]
"""
import colorsys
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ORIG = ROOT / "art" / "source" / "icons_orig"
DST = ROOT / "godot" / "assets" / "art"


def main() -> None:
    sat = float(sys.argv[1]) if len(sys.argv) > 1 else 1.3
    val = float(sys.argv[2]) if len(sys.argv) > 2 else 1.08
    for src in sorted(ORIG.glob("*.png")):
        im = Image.open(src).convert("RGBA")
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                k = min(1.0, max(0.0, (v - 0.25) / 0.3))   # 0 on the dark outline, 1 on the fill colours
                s = min(1.0, s * (1 + (sat - 1) * k))
                v = min(1.0, v * (1 + (val - 1) * k))
                if src.stem == "tile_item_3" and 0.68 <= h <= 1.0 and s > 0.12 and v > 0.3:   # dull mauve petals -> bright rose pink
                    h, s, v = 0.96, min(1.0, s * 0.95), min(1.0, v * 1.45 + 0.08)
                if src.stem == "tile_item_1" and 0.2 <= h <= 0.45:   # sprout: lighter, fresher green
                    v = min(1.0, v * 1.12 + 0.04)
                r2, g2, b2 = colorsys.hsv_to_rgb(h, s, v)
                px[x, y] = (round(r2 * 255), round(g2 * 255), round(b2 * 255), a)
        im.save(DST / src.name)
        print("saved", src.name)


if __name__ == "__main__":
    main()
