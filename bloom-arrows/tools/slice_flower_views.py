#!/usr/bin/env python3
"""Cuts a turntable sheet of one flower level into the five painted views the yard uses.

Usage: python3 tools/slice_flower_views.py <sheet.png> <level 1-10>
The sheet shows the SAME flower five times in one row, left to right turned 0, 45, 90, 135 and 180 degrees, on a flat
magenta (#FF00FF) background. Output: godot/assets/art/yflower_<level>_<0-4>.png, 256 x 320, stem base at the bottom
centre, all five views scaled by one common factor so the flower does not change size while it turns.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

W, H, PAD = 256, 320, 6
OUT = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"


def key_out(img):
    """Background = magenta connected to the sheet border (flood fill), so pink or purple petals are never punched out."""
    from PIL import ImageDraw
    rgb = img.convert("RGB")
    marked = rgb.copy()
    sentinel = (1, 2, 3)
    w, h = rgb.size
    for seed in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)] + [(x, 0) for x in range(0, w, 60)] + [(x, h - 1) for x in range(0, w, 60)]:
        if marked.getpixel(seed) != sentinel and sum(abs(c - m) for c, m in zip(marked.getpixel(seed), (250, 10, 250))) < 90:
            ImageDraw.floodfill(marked, seed, sentinel, thresh=70)
    a = np.asarray(rgb).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = np.all(np.asarray(marked) == np.array(sentinel), axis=-1)
    # fringe: pixels within 2 px of the background that still lean magenta get half alpha and lose the pink cast
    ring = bg.copy()
    for _ in range(2):
        grown = ring.copy()
        grown[1:] |= ring[:-1]
        grown[:-1] |= ring[1:]
        grown[:, 1:] |= ring[:, :-1]
        grown[:, :-1] |= ring[:, 1:]
        ring = grown
    near = (r - g > 60) & (b - g > 60) & (np.abs(r - b) < 90) & (r > 170) & (b > 170)
    alpha = np.where(bg, 0, 255).astype(np.uint8)
    alpha = np.where(near & ring & ~bg, 140, alpha).astype(np.uint8)
    rgba = np.dstack([a.astype(np.uint8), alpha])
    fr = (rgba[..., 3] < 255) & ~bg
    rgba[..., 0][fr] = np.minimum(rgba[..., 0][fr], rgba[..., 1][fr] + 30)
    rgba[..., 2][fr] = np.minimum(rgba[..., 2][fr], rgba[..., 1][fr] + 30)
    return Image.fromarray(rgba, "RGBA")


def main():
    sheet, level = Path(sys.argv[1]), int(sys.argv[2])
    img = key_out(Image.open(sheet))
    alpha = np.asarray(img)[..., 3] > 0
    # drop specks: a column counts only if at least 3 pixels are opaque
    alpha &= (alpha.sum(axis=0) >= 3)[None, :]
    cols = np.where(alpha.any(axis=0))[0]
    # five blobs: split the occupied columns at the four widest empty gaps
    gaps = np.where(np.diff(cols) > 1)[0]
    widths = np.diff(cols)[gaps]
    cut = sorted(gaps[np.argsort(widths)[-4:]])
    if len(cut) != 4:
        sys.exit("could not find five separate flowers on the sheet")
    edges = [cols[0]] + [x for c in cut for x in (cols[c], cols[c + 1])] + [cols[-1]]
    boxes = []
    for i in range(5):
        x0, x1 = edges[2 * i], edges[2 * i + 1] + 1
        sub = alpha[:, x0:x1]
        ys = np.where(sub.any(axis=1))[0]
        boxes.append((x0, ys[0], x1, ys[-1] + 1))
    scale = min((W - 2 * PAD) / max(b[2] - b[0] for b in boxes), (H - 2 * PAD) / max(b[3] - b[1] for b in boxes))
    OUT.mkdir(parents=True, exist_ok=True)
    for i, (x0, y0, x1, y1) in enumerate(boxes):
        crop = img.crop((x0, y0, x1, y1))
        crop = crop.resize((max(1, round(crop.width * scale)), max(1, round(crop.height * scale))), Image.LANCZOS)
        # stem base = lowest opaque pixels' centre; put it on the bottom centre
        a = np.asarray(crop)[..., 3] > 40
        low = np.where(a[-max(3, crop.height // 40):].any(axis=0))[0]
        bx = int(low.mean()) if len(low) else crop.width // 2
        canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        canvas.alpha_composite(crop, (W // 2 - bx, H - PAD - crop.height))
        canvas.save(OUT / f"yflower_{level}_{i}.png")
    print(f"level {level}: 5 views, scale {scale:.2f}")


main()
