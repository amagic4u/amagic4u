#!/usr/bin/env python3
"""Full-body gardener poses: art/source/gardener_v2/<pose>.png (magenta #FF00FF background)
-> godot/assets/art/gardener_<pose>.png (transparent, same scale, feet on the bottom edge, body axis at the horizontal centre).
All poses share ONE scale (idle's height becomes 520 px) and one canvas width, so switching poses never changes her size or position.
Usage: python3 tools/make_gardener_poses.py"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source" / "gardener_v2"
OUT = ROOT / "godot" / "assets" / "art"
POSES = ["idle", "happy", "cheer", "oops", "worried", "sad", "wave", "water"]
OPTIONAL = ["walk_a", "walk_b", "turn_34", "side_idle", "side_walk_a", "side_walk_b"]   # walking frames: used when both exist (art/source/gardener_v2/walk_a.png, walk_b.png)
IDLE_H = 520
# Sheets from a tool that stamps its logo in the bottom-right corner of the background: the logo is not part of the
# character, so that corner is left out of the cut-out (the artwork itself is not touched).
CORNER_STAMPED = {"side_idle"}   # turn_34 is now a ChatGPT image (no logo); side_walk_a/b too
EXTRA_SCALE = {"turn_34": 0.8}   # the new turn picture has a bigger head than idle: drawn smaller so the head size matches
NORMALISED = {"turn_34", "side_idle", "side_walk_a", "side_walk_b"}


def key(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    d = np.sqrt((255 - r) ** 2 + g ** 2 + (255 - b) ** 2)
    alpha = np.clip((d - 70.0) / 70.0, 0.0, 1.0)
    spill = np.clip(np.minimum(r, b) - g, 0, None) * (1.0 - alpha) * 0.9
    r2 = np.where(alpha < 1.0, r - spill, r)
    b2 = np.where(alpha < 1.0, b - spill, b)
    out = np.dstack([r2, g, b2, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(out, "RGBA")
    im.putalpha(im.getchannel("A").filter(ImageFilter.MinFilter(3)))
    return im


def feet_axis(im: Image.Image) -> float:
    """Horizontal centre of the boots (bottom 8 percent of the figure)."""
    al = np.asarray(im.getchannel("A")) > 40
    h = al.shape[0]
    xs = np.nonzero(al[int(h * 0.92):, :])[1]
    return float(xs.mean()) if xs.size else im.width / 2.0


def main() -> None:
    cut = {}
    for p in POSES + [q for q in OPTIONAL if (SRC / f"{q}.png").exists()]:
        raw = Image.open(SRC / f"{p}.png").convert("RGB")
        if p in CORNER_STAMPED:
            w0, h0 = raw.size
            raw.paste((255, 0, 255), (int(w0 * 0.74), int(h0 * 0.925), w0, h0))
        im = key(raw)
        im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox())
        cut[p] = im
    s = IDLE_H / cut["idle"].height
    # sheets made on another canvas are normalised to idle's height one by one; the first batch shares idle's scale
    scaled = {}
    for p, im in cut.items():
        k = ((IDLE_H / im.height) if p in NORMALISED else s) * EXTRA_SCALE.get(p, 1.0)
        scaled[p] = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    axis = {p: feet_axis(im) for p, im in scaled.items()}
    half = max(max(axis[p], im.width - axis[p]) for p, im in scaled.items())
    w = int(round(half * 2.0))
    hh = max(im.height for im in scaled.values())   # one shared canvas height; shorter poses get headroom, soles stay on the bottom edge
    for p, im in scaled.items():
        canvas = Image.new("RGBA", (w, hh), (0, 0, 0, 0))
        canvas.alpha_composite(im, (int(round(w / 2.0 - axis[p])), hh - im.height))
        dst = OUT / f"gardener_{p}.png"
        canvas.save(dst, optimize=True)
        px = np.asarray(canvas)
        mg = ((px[..., 0] > 200) & (px[..., 2] > 200) & (px[..., 1] < 110) & (px[..., 3] > 40)).sum()
        print(dst.name, canvas.size, "magenta-ish:", int(mg))


if __name__ == "__main__":
    main()
