#!/usr/bin/env python3
"""Clay tile sheets (magenta background) -> godot/assets/art/tile_clay_{0..4}.png (RGBA, 256 px, tile trimmed square).
usage: make_clay_tiles.py            (reads art/source/items/clay_{0..4}.png and clay_special_{bomb,rainbow,jump,well,rake,color_change}.png)
The background is the magenta connected to the image border (flood fill), so pink tiles are never punched out."""
import pathlib
import numpy as np
from PIL import Image, ImageDraw
ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "art/source/items"
OUT = ROOT / "godot/assets/art"
SIZE = 256


def key_out(img):
    rgb = img.convert("RGB")
    marked = rgb.copy()
    sentinel = (1, 2, 3)
    w, h = rgb.size
    seeds = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)] + [(x, 0) for x in range(0, w, 50)] + [(x, h - 1) for x in range(0, w, 50)] + [(0, y) for y in range(0, h, 50)] + [(w - 1, y) for y in range(0, h, 50)]
    for s in seeds:
        px = marked.getpixel(s)
        if px != sentinel and sum(abs(c - m) for c, m in zip(px, (255, 0, 255))) < 120:
            ImageDraw.floodfill(marked, s, sentinel, thresh=70)
    a = np.asarray(rgb).astype(int)
    bg = np.all(np.asarray(marked) == np.array(sentinel), axis=-1)
    # soften + despill the 2 px fringe next to the background
    ring = bg.copy()
    for _ in range(2):
        g2 = ring.copy()
        g2[1:] |= ring[:-1]; g2[:-1] |= ring[1:]; g2[:, 1:] |= ring[:, :-1]; g2[:, :-1] |= ring[:, 1:]
        ring = g2
    edge = ring & ~bg
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    lean = edge & (r - g > 90) & (b - g > 90) & (np.abs(r - b) < 70)
    alpha = np.where(bg, 0, 255)
    alpha = np.where(lean, 120, alpha)
    out = a.copy()
    out[lean, 2] = np.minimum(out[lean, 2], out[lean, 1] + 60)   # pull the blue/magenta cast out
    return Image.fromarray(np.dstack([out, alpha]).clip(0, 255).astype(np.uint8), "RGBA")


JOBS = [(f"clay_{i}.png", f"tile_clay_{i}.png") for i in range(5)] + [
    (f"clay_special_{n}.png", f"tile_clay_{n}.png") for n in ("bomb", "rainbow", "jump", "well", "rake", "color_change")]
for src, dst in JOBS:
    if not (SRC / src).exists():
        continue
    i = src
    im = key_out(Image.open(SRC / src))
    box = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    im = im.crop(box)
    w, h = im.size
    side = max(w, h)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.paste(im, ((side - w) // 2, (side - h) // 2))
    sq.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / dst, optimize=True)
    print(i, box)
