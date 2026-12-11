#!/usr/bin/env python3
"""Magenta chroma-key + trim + resize for the 3D-render tile item icons.
usage: make_tile_items.py [--special] seed.png sprout.png leaf.png flower.png fruit.png   (--special: bomb rainbow jump well rake [color_change])   (in colour_id order 0..4)
Sources are copied to art/source/items/; output godot/assets/art/tile_item_{0..4}.png (RGBA, 192 px)."""
import sys, shutil, pathlib
import numpy as np
from PIL import Image
ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "godot/assets/art"
SRC = ROOT / "art/source/items"
SIZE = 192
special = "--special" in sys.argv
args = [a for a in sys.argv[1:] if a != "--special"]
names = ["bomb", "rainbow", "jump", "well", "rake", "color_change"] if special else ["seed", "sprout", "leaf", "flower", "fruit"]
prefix = "tile_special_" if special else "tile_item_"
SRC.mkdir(parents=True, exist_ok=True)
for i, p in enumerate(args[:len(names)]):
    shutil.copy(p, SRC / (("special_" if special else "") + f"{names[i]}.png"))
    a = np.asarray(Image.open(p).convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # magenta-ness: both R and B high, G low
    m = np.minimum(r, b) - g
    alpha = np.clip(1.0 - (m - 60.0) / 100.0, 0.0, 1.0)   # <=60 opaque, >=160 transparent
    # de-spill: pull magenta tint out of edge pixels
    spill = np.clip(np.minimum(r, b) - g, 0, None) * (alpha < 1.0) * 0.9
    r2, b2 = r - spill * (r >= b), b - spill * (b > r)
    r2 = np.where(alpha < 1.0, np.minimum(r, g + (r - g) * 0.4 + 10), r)
    b2 = np.where(alpha < 1.0, np.minimum(b, g + (b - g) * 0.4 + 10), b)
    rgba = np.dstack([r2, g, b2, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(rgba, "RGBA")
    box = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    im = im.crop(box)
    w, h = im.size
    side = max(w, h)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.paste(im, ((side - w) // 2, (side - h) // 2))
    sq = sq.resize((SIZE, SIZE), Image.LANCZOS)
    sq.save(OUT / (prefix + (names[i] if special else str(i)) + ".png"), optimize=True)
    print(names[i], box, "->", prefix)
