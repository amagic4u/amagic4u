#!/usr/bin/env python3
"""Imports the two pouring pictures painted facing the viewer's LEFT (transparent PNGs, one figure each):
  python3 tools/import_pour_left.py <prepare.png> <water.png>
Writes godot/assets/art/gp_prepare_l.png and gp_water_l.png on the scale of the right-facing gp_prepare / gp_water (same figure height, feet on the picture's
centre line, bottom on the edge) and prints the spout-tip fractions to put in Turntable.SPOUT_PREPARE_L / SPOUT_WATER_L."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"
PAD = 8


def bbox(img):
    return img.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    for src, ref_name, dst in [(sys.argv[1], "gp_prepare", "gp_prepare_l"), (sys.argv[2], "gp_water", "gp_water_l")]:
        ref = Image.open(ART / (ref_name + ".png")).convert("RGBA")
        ref_h = bbox(ref)[3] - bbox(ref)[1]
        im = Image.open(src).convert("RGBA")
        bb = bbox(im)
        crop = im.crop(bb)
        k = ref_h / float(crop.height)
        crop = crop.resize((max(1, round(crop.width * k)), max(1, round(crop.height * k))), Image.LANCZOS)
        a = np.asarray(crop.getchannel("A")) > 24
        feet = a[int(crop.height * 0.93):]
        xs = np.nonzero(feet.any(axis=0))[0]
        piv = int((xs.min() + xs.max()) / 2)
        half = max(piv, crop.width - piv, Image.open(ART / "gs_0.png").width // 2) + PAD
        W = 2 * half
        canvas = Image.new("RGBA", (W, crop.height), (0, 0, 0, 0))
        canvas.alpha_composite(crop, (W // 2 - piv, 0))
        canvas.save(ART / (dst + ".png"), optimize=True)
        c = np.asarray(canvas).astype(int)
        silver = (c[..., 3] > 40) & ((c[..., :3].max(2) - c[..., :3].min(2)) < 40) & (c[..., :3].max(2) > 120)
        silver[: int(canvas.height * 0.38)] = False
        ys, xs2 = np.nonzero(silver)
        tip = xs2.argmin()
        print(dst, canvas.size, "spout tip fractions (%.3f, %.3f)" % (xs2[tip] / canvas.width, ys[tip] / canvas.height))
    return 0


if __name__ == "__main__":
    sys.exit(main())
