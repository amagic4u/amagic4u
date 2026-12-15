#!/usr/bin/env python3
"""HUD portrait expressions: art/source/portrait_<mood>.png (magenta #FF00FF background) -> godot/assets/art/hud_portrait_<mood>.png (256 px, transparent).
Usage: python3 tools/make_portraits.py worried cheer"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = 256


def key(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # distance to pure magenta, scaled so near-magenta fringes become partly transparent
    d = np.sqrt((255 - r) ** 2 + g ** 2 + (255 - b) ** 2)
    alpha = np.clip((d - 70.0) / 70.0, 0.0, 1.0)
    # despill: pull the magenta cast out of the semi-transparent fringe
    spill = np.clip(np.minimum(r, b) - g, 0, None) * (1.0 - alpha) * 0.9
    r2 = np.where(alpha < 1.0, r - spill, r)
    b2 = np.where(alpha < 1.0, b - spill, b)
    out = np.dstack([r2, g, b2, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(out, "RGBA")
    al = im.getchannel("A").filter(ImageFilter.MinFilter(3))   # eat the last magenta-ish edge pixel
    im.putalpha(al)
    return im


def main() -> None:
    for mood in sys.argv[1:]:
        im = key(Image.open(ROOT / "art" / "source" / f"portrait_{mood}.png"))
        box = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        im = im.crop(box)
        side = max(im.size)
        sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        sq.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
        sq = sq.resize((OUT, OUT), Image.LANCZOS)
        dst = ROOT / "godot" / "assets" / "art" / f"hud_portrait_{mood}.png"
        sq.save(dst, optimize=True)
        px = np.asarray(sq)
        mg = ((px[..., 0] > 200) & (px[..., 2] > 200) & (px[..., 1] < 110) & (px[..., 3] > 40)).sum()
        print(dst.name, sq.size, "magenta-ish opaque pixels:", int(mg))


if __name__ == "__main__":
    main()
