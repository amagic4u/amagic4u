#!/usr/bin/env python3
"""Rebuilds the tile body tile_blank.png from art/source/tile_blank_orig.png:
 - rounder corners (R px radius) with a clean dark outline,
 - smooth honey frame band (no painted wood grain, no carved-in groove),
 - clean warm-white cream face.
Always starts from the original so re-running never compounds.  Usage: python3 godot/tools/brighten_tile.py [radius_px=46]
"""
import colorsys
import math
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "source" / "tile_blank_orig.png"
DST = ROOT / "godot" / "assets" / "art" / "tile_blank.png"
CREAM = (255, 251, 238)
OUTLINE = (105, 36, 4)
BAND = 24.0       # frame band width in px (outline included)
OUT_W = 3.0       # outline width in px
BEVEL = 7.0       # raised bevel width in px along the outer edge


def sd_round(px: float, py: float, cx: float, cy: float, hx: float, hy: float, r: float) -> float:
    qx = abs(px - cx) - (hx - r)
    qy = abs(py - cy) - (hy - r)
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


def honey(x: int, y: int, w: int, h: int) -> tuple:
    k = y / (h - 1)
    col = [round(a + (b - a) * k) for a, b in zip((250, 176, 78), (234, 146, 52))]
    if x + y < (w + h) / 2:   # lit upper-left half
        col = [min(255, c + 10) for c in col]
    return tuple(col)


def main() -> None:
    radius = float(sys.argv[1]) if len(sys.argv) > 1 else 46.0
    im = Image.open(SRC).convert("RGBA")
    w, h = im.size
    px = im.load()
    cx, cy = w / 2, h / 2
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            fx, fy = x + 0.5, y + 0.5
            sdo = sd_round(fx, fy, cx, cy, w / 2, h / 2, radius)
            cover = min(1.0, max(0.0, 0.5 - sdo))
            if cover <= 0.0:
                px[x, y] = (0, 0, 0, 0)
                continue
            sdi = sd_round(fx, fy, cx, cy, w / 2 - BAND, h / 2 - BAND, max(4.0, radius - BAND))
            if sdo > -OUT_W:
                col = OUTLINE
            else:
                # outward normal of the outer rounded rect, for the raised bevel (light from the upper left)
                e = 0.75
                nx = sd_round(fx + e, fy, cx, cy, w / 2, h / 2, radius) - sd_round(fx - e, fy, cx, cy, w / 2, h / 2, radius)
                ny = sd_round(fx, fy + e, cx, cy, w / 2, h / 2, radius) - sd_round(fx, fy - e, cx, cy, w / 2, h / 2, radius)
                nl = math.hypot(nx, ny) or 1.0
                facing = (nx / nl) * -0.5 + (ny / nl) * -0.86      # +1 faces the light, -1 faces away
                bw = max(0.0, 1.0 - (-sdo - OUT_W) / BEVEL)        # bevel only along the outer edge
                hh, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                face = (s < 0.30 and v > 0.78) or sdi < -1.5
                f = honey(x, y, w, h)
                if sdi > 0.5:
                    amt = 46 * facing * bw
                    col = tuple(min(255, max(0, round(c + amt))) for c in f)
                else:
                    kk = y / (h - 1)   # gentle top-to-bottom face shading
                    face_c = tuple(round(a0 + (a1 - a0) * kk) for a0, a1 in zip((255, 253, 246), (249, 240, 218)))
                    cr = face_c
                    t = min(1.0, max(0.0, sdi + 0.5))   # soft edge between cream and honey
                    col = tuple(round(cr[i] * (1 - t) + f[i] * t) for i in range(3))
            px[x, y] = (col[0], col[1], col[2], round(255 * cover))
    im.save(DST)
    print("saved", DST, im.size, "radius", radius)


if __name__ == "__main__":
    main()
