#!/usr/bin/env python3
"""Cuts art/source/gardener_v2/turntable_sheet.png (3x3 grid, 9 views of the gardener turning in 22.5 degree steps
toward the viewer's right: 0, 22.5, 45, 67.5, 90, 112.5, 135, 157.5, 180) into godot/assets/art/turn_0..8.png.
All pictures share one scale and one canvas: soles on the bottom edge, the body's centre on the middle column.
The other seven of the 16 directions are mirrors (see src/ui/turntable.gd). Writes godot/data/turntable.json."""
import json
import os
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art", "source", "gardener_v2", "turntable_sheet.png")
OUT = os.path.join(ROOT, "godot", "assets", "art")
CANVAS_H = 640     # body height (hat top to soles) of the tallest view, in pixels
PAD = 8


def cut_background(im: Image.Image) -> Image.Image:
    """White background connected to the borders becomes transparent (the cream blouse is not white, so it stays).
    A picture that already has a real transparent background keeps its own alpha (faint halo alpha under 24 is cleared)."""
    if im.mode == "RGBA":
        al = np.asarray(im.getchannel("A"))
        if (al < 10).mean() > 0.3 and al[0, 0] < 10 and al[-1, -1] < 10:
            arr = np.array(im)
            arr[..., 3] = np.where(arr[..., 3] < 24, 0, arr[..., 3])
            arr[arr[..., 3] == 0, :3] = 255
            return Image.fromarray(arr, "RGBA")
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


def clean_feet(im: Image.Image) -> Image.Image:
    """White background trapped between the legs and boots (not connected to the border) becomes transparent too:
    in the lowest fifth of the figure, near-white pixels are never part of the girl (boots are orange, cuffs cream)."""
    import numpy as np
    arr = np.asarray(im).copy()
    a = arr[..., 3] > 24
    ys = np.nonzero(a.any(axis=1))[0]
    top, bot = int(ys.min()), int(ys.max())
    y0 = bot - int((bot - top) * 0.20)
    low = arr[y0:bot + 1]
    white = low[..., :3].min(axis=2) >= 232
    low[..., 3][white] = 0
    arr[y0:bot + 1] = low
    return Image.fromarray(arr, "RGBA")


# index -> (file in art/source/gardener_v2, mirror?, cell of the 3x3 sheet when the file is the sheet)
SOURCES = [
    ("turntable_front_hires.png", False, None),    # 0
    ("turntable_front_hires.png", False, "squeeze"),  # 1  22.5: no full-body picture exists; the front one, 7 percent narrower (the sheet picture is another tone)
    ("turntable_45_hires.png", False, None),       # 2
    ("turntable_67_hires.png", False, None),       # 3
    ("turntable_90_hires.png", False, None),       # 4
    ("turntable_112_hires.png", False, None),      # 5
    ("turntable_135_hires_left.png", True, None),  # 6  drawn facing left: mirrored so every view faces the viewer's right
    ("turntable_157_hires_left.png", True, None),  # 7
    ("turntable_180_hires.png", False, None),      # 8
]


def load_view(i: int) -> Image.Image:
    name, mirror, cell = SOURCES[i]
    im = Image.open(os.path.join(os.path.dirname(SRC), name))
    if cell == "squeeze":
        im = im.resize((round(im.width * 0.93), im.height), Image.LANCZOS)
        cell = None
    if cell is not None:
        w, h = im.size
        cw, ch = w / 3.0, h / 3.0
        col, row = cell % 3, cell // 3
        im = im.crop((round(col * cw), round(row * ch), round((col + 1) * cw), round((row + 1) * ch)))
    if mirror:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return clean_feet(cut_background(im))


def main() -> int:
    views = []
    for i in range(9):
        rgba = load_view(i)
        bb = rgba.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        if bb is None:
            print("empty view", i)
            return 1
        views.append([rgba, bb, 1.0])
    hh = lambda v: v[1][3] - v[1][1]
    tallest = max(hh(v) * v[2] for v in views)
    k0 = CANVAS_H / tallest
    canvas_w = 0
    cut = []
    for rgba, bb, extra in views:
        k = k0 * extra
        foot_top = bb[3] - int((bb[3] - bb[1]) * 0.12)
        fb = rgba.getchannel("A").crop((0, foot_top, rgba.width, bb[3])).point(lambda v: 255 if v > 24 else 0).getbbox()
        cx = (fb[0] + fb[2]) / 2.0 + 0.0
        cx = (fb[0] + fb[2]) / 2.0
        cut.append((rgba, bb, cx, k))
        canvas_w = max(canvas_w, int(2 * max(cx - bb[0], bb[2] - cx) * k) + 2 * PAD)
    canvas_w += canvas_w % 2
    os.makedirs(OUT, exist_ok=True)
    for i, (rgba, bb, cx, k) in enumerate(cut):
        crop = rgba.crop((bb[0], bb[1], bb[2], bb[3]))
        crop = crop.resize((max(1, round(crop.width * k)), max(1, round(crop.height * k))), Image.LANCZOS)
        full = Image.new("RGBA", (canvas_w, CANVAS_H + PAD), (0, 0, 0, 0))
        x = round(canvas_w / 2 - (cx - bb[0]) * k)
        full.alpha_composite(crop, (x, CANVAS_H + PAD - crop.height))   # soles on the bottom edge
        full.save(os.path.join(OUT, "turn_%d.png" % i), optimize=True)
    with open(os.path.join(ROOT, "godot", "data", "turntable.json"), "w") as f:
        json.dump({"views": 9, "w": canvas_w, "h": CANVAS_H + PAD, "body_h": CANVAS_H, "pad_top": PAD}, f)
    print("turntable: 9 views, canvas", canvas_w, "x", CANVAS_H + PAD)
    return 0


if __name__ == "__main__":
    sys.exit(main())
