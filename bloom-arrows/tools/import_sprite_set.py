#!/usr/bin/env python3
"""Imports the parts of the externally made Gardener_Sprite_Set_v1.0_AlphaClean (512x512 RGBA frames, art/source/gardener_v2/set_v1_alphaclean/frames)
that the game uses:
  * the true LEFT view (not a mirror): gw_9_0..3 (walk) and gs_9 (standing), used for 270 degrees by Turntable.pick
  * mood pictures gm_wave (expressions/cheer), gm_cheer (actions/celebrate), gm_oops (expressions/surprised), aligned on the hat rose like make_mood_pictures.py
All pictures: one common scale (figure as tall as gs_0), soles on the bottom edge, hat/head anchored so the body does not shift between frames.
A mild hue shift moves the dungarees' yellow towards the colour of the other pictures (DUNG_SHIFT degrees, only strongly saturated yellow-orange pixels).
  python3 tools/import_sprite_set.py"""
import sys, colorsys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_mood_pictures import rose_centre   # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "godot" / "assets" / "art"
SRC = ROOT / "art" / "source" / "gardener_v2" / "set_v1_alphaclean" / "frames"
PAD = 8
DUNG_SHIFT = 8.0   # degrees of hue, towards green


def bbox(img):
    return img.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()


def recolour(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGBA")).astype(np.float32) / 255.0
    rgb = a[..., :3]
    mx = rgb.max(2); mn = rgb.min(2); d = mx - mn + 1e-6
    s = d / (mx + 1e-6)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
    m = (hue > 38) & (hue < 62) & (s > 0.7) & (mx > 0.6) & (a[..., 3] > 0.05)
    if not m.any():
        return img
    idx = np.nonzero(m)
    for y, x in zip(*idx):
        h, sv, v = colorsys.rgb_to_hsv(*[float(c) for c in rgb[y, x]])
        h = (h * 360.0 + DUNG_SHIFT) / 360.0
        rgb[y, x] = colorsys.hsv_to_rgb(h, sv, v)
    out = np.concatenate([rgb, a[..., 3:]], axis=2)
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def head_anchor(img: Image.Image) -> float:
    """x of the hat and head (top 35 percent of the figure), so arms, can and legs do not move the picture."""
    al = np.asarray(img.getchannel("A")) > 24
    ys = np.nonzero(al.any(axis=1))[0]
    top, h = ys.min(), ys.max() - ys.min() + 1
    band = al[top:top + int(0.35 * h)]
    xs = np.nonzero(band)[1]
    return float(xs.mean())


def main() -> int:
    gs0 = Image.open(ART / "gs_0.png").convert("RGBA")
    g = np.asarray(gs0)
    gys = np.nonzero((g[..., 3] > 24).any(axis=1))[0]
    fig_h = float(gys.max() - gys.min() + 1)
    canvas_h = gs0.height
    # one scale for the whole set: from the standing front picture
    idle_front = Image.open(SRC / "idle" / "front.png").convert("RGBA")
    k = fig_h / float(bbox(idle_front)[3] - bbox(idle_front)[1])
    print("scale %.3f (figure %d px)" % (k, fig_h))

    # --- left view
    names = [("walk/left/01", "gw_9_0"), ("walk/left/02", "gw_9_1"), ("walk/left/03", "gw_9_2"), ("walk/left/04", "gw_9_3"), ("idle/left", "gs_9")]
    pics = []
    for src, dst in names:
        im = recolour(Image.open(SRC / (src + ".png")).convert("RGBA"))
        bb = bbox(im)
        crop = im.crop(bb)
        crop = crop.resize((max(1, round(crop.width * k)), max(1, round(crop.height * k))), Image.LANCZOS)
        pics.append((dst, crop, head_anchor(crop)))
    left = max(a for _, _, a in pics)
    right = max(c.width - a for _, c, a in pics)
    W = 2 * (int(max(left, right)) + PAD)
    for dst, crop, a in pics:
        canvas = Image.new("RGBA", (W, canvas_h), (0, 0, 0, 0))
        canvas.alpha_composite(crop, (round(W / 2.0 - a), canvas_h - crop.height))
        canvas.save(ART / (dst + ".png"), optimize=True)
        print(dst, crop.size, "canvas", canvas.size)

    # --- moods, aligned on the rose of gs_0 like make_mood_pictures.py
    grx, _ = rose_centre(g)
    dx = grx - gs0.width / 2.0
    for src, dst in [("expressions/cheer", "gm_wave"), ("actions/celebrate", "gm_cheer"), ("expressions/surprised", "gm_oops")]:
        im = recolour(Image.open(SRC / (src + ".png")).convert("RGBA"))
        crop = im.crop(bbox(im))
        crop = crop.resize((max(1, round(crop.width * k)), max(1, round(crop.height * k))), Image.LANCZOS)
        rc = rose_centre(np.asarray(crop))
        if rc is None:
            print("no rose in", src)
            return 2
        half = int(max(rc[0] - dx, crop.width - rc[0] + dx, gs0.width / 2.0)) + PAD
        Wm = 2 * half
        canvas = Image.new("RGBA", (Wm, crop.height), (0, 0, 0, 0))
        canvas.alpha_composite(crop, (round(Wm / 2.0 + dx - rc[0]), 0))
        canvas.save(ART / (dst + ".png"), optimize=True)
        print(dst, crop.size, "canvas", canvas.size, "rose", tuple(round(v) for v in rc))

    # --- pouring pictures (facing the viewer's right; the game mirrors them for the left): feet on the set's pivot, bottom on the edge
    for src, dst in [("actions/prepare_water", "gp_prepare"), ("actions/water", "gp_water")]:
        im = recolour(Image.open(SRC / (src + ".png")).convert("RGBA"))
        bb = bbox(im)
        crop = im.crop(bb)
        crop = crop.resize((max(1, round(crop.width * k)), max(1, round(crop.height * k))), Image.LANCZOS)
        piv = round((256 - bb[0]) * k)    # the set's foot pivot x (256) inside the crop
        half = max(piv, crop.width - piv, gs0.width // 2) + PAD
        Wp = 2 * half
        canvas = Image.new("RGBA", (Wp, crop.height), (0, 0, 0, 0))
        canvas.alpha_composite(crop, (Wp // 2 - piv, 0))
        canvas.save(ART / (dst + ".png"), optimize=True)
        a = np.asarray(canvas).astype(int)
        silver = (a[..., 3] > 40) & ((a[..., :3].max(2) - a[..., :3].min(2)) < 40) & (a[..., :3].max(2) > 120)
        silver[: int(canvas.height * 0.38)] = False
        ys, xs = np.nonzero(silver)
        tip = xs.argmax()
        print(dst, canvas.size, "spout tip at x=%d y=%d (fractions %.3f %.3f of the picture)" % (xs[tip], ys[tip], (xs[tip]) / canvas.width, ys[tip] / canvas.height))
    return 0


if __name__ == "__main__":
    sys.exit(main())
