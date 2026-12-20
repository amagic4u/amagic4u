#!/usr/bin/env python3
"""Cuts art/source/gardener_v2/turntable_sheet.png (3x3 grid, 9 views of the gardener turning in 22.5 degree steps
toward the viewer's right: 0, 22.5, 45, 67.5, 90, 112.5, 135, 157.5, 180) into godot/assets/art/turn_0..8.png.
All pictures share one scale and one canvas: soles on the bottom edge, the body's centre on the middle column.
The other seven of the 16 directions are mirrors (see src/ui/turntable.gd). Writes godot/data/turntable.json."""
import json
import os
import sys
from collections import deque

from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art", "source", "gardener_v2", "turntable_sheet.png")
OUT = os.path.join(ROOT, "godot", "assets", "art")
CANVAS_H = 640     # body height (hat top to soles) of the tallest view, in pixels
PAD = 8


def cut_background(im: Image.Image) -> Image.Image:
    """White background connected to the borders becomes transparent (the cream blouse is not white, so it stays)."""
    rgb = im.convert("RGB")
    w, h = rgb.size
    px = rgb.load()
    bg = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        q.append((x, 0)); q.append((x, h - 1))
    for y in range(h):
        q.append((0, y)); q.append((w - 1, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or bg[y][x]:
            continue
        r, g, b = px[x, y]
        if min(r, g, b) < 238:
            continue
        bg[y][x] = True
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    alpha = Image.new("L", (w, h), 255)
    ap = alpha.load()
    for y in range(h):
        for x in range(w):
            if bg[y][x]:
                ap[x, y] = 0
    alpha = alpha.filter(ImageFilter.GaussianBlur(0.7))
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out


def main() -> int:
    sheet = Image.open(SRC)
    w, h = sheet.size
    cw, ch = w / 3.0, h / 3.0
    views = []
    for i in range(9):
        col, row = i % 3, i // 3
        cell = sheet.crop((round(col * cw), round(row * ch), round((col + 1) * cw), round((row + 1) * ch)))
        rgba = cut_background(cell)
        bb = rgba.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        if bb is None:
            print("empty cell", i)
            return 1
        views.append((rgba, bb))
    tallest = max(bb[3] - bb[1] for _, bb in views)
    k = CANVAS_H / tallest
    # the body's centre: the middle of the boots (bottom 12% of each picture), the same for mirrors
    canvas_w = 0
    cut = []
    for rgba, bb in views:
        foot_top = bb[3] - int((bb[3] - bb[1]) * 0.12)
        fb = rgba.getchannel("A").crop((0, foot_top, rgba.width, bb[3])).point(lambda v: 255 if v > 24 else 0).getbbox()
        cx = (fb[0] + fb[2]) / 2.0
        cut.append((rgba, bb, cx))
        canvas_w = max(canvas_w, int(2 * max(cx - bb[0], bb[2] - cx) * k) + 2 * PAD)
    canvas_w += canvas_w % 2
    os.makedirs(OUT, exist_ok=True)
    for i, (rgba, bb, cx) in enumerate(cut):
        crop = rgba.crop((bb[0], bb[1], bb[2], bb[3]))
        crop = crop.resize((max(1, round(crop.width * k)), max(1, round(crop.height * k))), Image.LANCZOS)
        canvas = Image.new("RGBA", (canvas_w, CANVAS_H + PAD), (0, 0, 0, 0))
        x = round(canvas_w / 2 - (cx - bb[0]) * k)
        canvas.alpha_composite(crop, (x, PAD))
        # trim nothing: every picture has the same canvas, soles on the bottom edge
        canvas = canvas.crop((0, 0, canvas_w, PAD + crop.height))
        full = Image.new("RGBA", (canvas_w, CANVAS_H + PAD), (0, 0, 0, 0))
        full.alpha_composite(canvas, (0, CANVAS_H + PAD - canvas.height))
        full.save(os.path.join(OUT, "turn_%d.png" % i), optimize=True)
    with open(os.path.join(ROOT, "godot", "data", "turntable.json"), "w") as f:
        json.dump({"views": 9, "w": canvas_w, "h": CANVAS_H + PAD, "body_h": CANVAS_H, "pad_top": PAD}, f)
    print("turntable: 9 views, canvas", canvas_w, "x", CANVAS_H + PAD)
    return 0


if __name__ == "__main__":
    sys.exit(main())
