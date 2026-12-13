#!/usr/bin/env python3
"""Brightens the cream body of tile_blank.png (frame saturation up, cream pushed toward a clean warm white).

Always starts from art/source/tile_blank_orig.png so re-running never compounds. Alpha untouched.
Usage: python3 godot/tools/brighten_tile.py
"""
import colorsys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "source" / "tile_blank_orig.png"
DST = ROOT / "godot" / "assets" / "art" / "tile_blank.png"
CREAM = (255, 251, 238)


def main() -> None:
    im = Image.open(SRC).convert("RGBA")
    w, h = im.size
    px = im.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            d = min(x, w - 1 - x, y, h - 1 - y)
            if 4 <= d <= 22:   # wooden frame band: smooth honey gradient instead of the painted wood grain (grain looked dull)
                k = y / (h - 1)
                col = [round(t0 + (t1 - t0) * k) for t0, t1 in zip((250, 176, 78), (234, 146, 52))]
                if min(x, y) < min(w - 1 - x, h - 1 - y):   # lit upper-left half
                    col = [min(255, c + 10) for c in col]
                px[x, y] = (col[0], col[1], col[2], a)
                continue
            hh, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if s < 0.30 and v > 0.78:   # cream face
                # flatten the top-to-bottom darkening and pull toward the clean cream
                t = 0.95
                r, g, b = (round(c * (1 - t) + k * t) for c, k in zip((r, g, b), CREAM))
                px[x, y] = (min(255, r), min(255, g), min(255, b), a)
            elif v < 0.62 and 9 <= min(x, w - 1 - x, y, h - 1 - y) <= 27:   # dark inner groove of the painted frame: it read as carved in
                k = 0.7
                px[x, y] = (round(r * (1 - k) + 206 * k), round(g * (1 - k) + 122 * k), round(b * (1 - k) + 44 * k), a)
            else:                         # wooden frame: a bit more saturated and lighter
                s = min(1.0, s * 1.10)
                v = min(1.0, v * 1.06)
                r2, g2, b2 = colorsys.hsv_to_rgb(hh, s, v)
                px[x, y] = (round(r2 * 255), round(g2 * 255), round(b2 * 255), a)
    im.save(DST)
    print("saved", DST, im.size)


if __name__ == "__main__":
    main()
