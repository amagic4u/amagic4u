#!/usr/bin/env python3
"""Cuts the garden sheets (flowers 3 colours x 5 stages, 3 plots) on a #00FF00 background into art/incoming/.

  art/source/sheet_flowers_chatgpt.png -> flower_{pink,yellow,purple}_{seed,sprout,bud,half,full}.png
  art/source/sheet_plots_chatgpt.png   -> plot_empty.png, plot_grow.png, plot_ready.png
Cells are found with row/column projections (no scipy). The key is removed with a soft alpha and the green spill on
antialiased edges is undone, so no green halo is left on the leaves. Run: python3 tools/slice_garden.py
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source"
OUT = ROOT / "art" / "incoming"
KEY = np.array([0.0, 255.0, 0.0])
COLORS = ["pink", "yellow", "purple"]
STAGES = ["seed", "sprout", "bud", "half", "full"]


def key_mask(rgb: np.ndarray) -> np.ndarray:
    """1.0 = object. Leaves have g - max(r,b) of about 60 or less; the key is about 235."""
    a = rgb.astype(np.float32)
    d = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    return np.clip(1.0 - (d - 70.0) / 120.0, 0.0, 1.0)


def cut(rgb: np.ndarray, box) -> Image.Image:
    x0, y0, x1, y1 = box
    c = rgb[y0:y1, x0:x1].astype(np.float32)
    alpha = key_mask(c)
    a3 = np.maximum(alpha, 1e-3)[..., None]
    col = np.clip((c - (1.0 - a3) * KEY) / a3, 0, 255)       # remove the key colour mixed into edge pixels
    col[alpha > 0.98] = c[alpha > 0.98]
    out = np.dstack([col, alpha * 255.0]).astype(np.uint8)
    im = Image.fromarray(out, "RGBA")
    bb = im.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    return im.crop(bb)


def tone_frame(im: Image.Image, band: float = 0.2) -> Image.Image:
    """The generated wood is bright orange; darken/desaturate only the outer frame band to match the brown signs."""
    import colorsys
    a = np.asarray(im).astype(np.float32) / 255.0
    h, w = a.shape[:2]
    out = a.copy()
    by, bx = int(h * band), int(w * band)
    ys, xs = np.mgrid[0:h, 0:w]
    ring = (ys < by) | (ys >= h - by) | (xs < bx) | (xs >= w - bx)
    idx = np.argwhere(ring & (a[..., 3] > 0.05))
    for y, x in idx:
        r, g, b = a[y, x, :3]
        hh, ss, vv = colorsys.rgb_to_hsv(r, g, b)
        if vv < 0.72:   # soil and outlines stay as they are
            continue
        r2, g2, b2 = colorsys.hsv_to_rgb(hh, min(ss * 1.25, 1.0), vv * 0.72)
        out[y, x, :3] = (r2, g2, b2)
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


def runs(profile: np.ndarray, min_gap: int) -> list:
    on = np.where(profile)[0]
    if len(on) == 0:
        return []
    res, start, prev = [], on[0], on[0]
    for i in on[1:]:
        if i - prev > min_gap:
            res.append((start, prev + 1))
            start = i
        prev = i
    res.append((start, prev + 1))
    return res


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    rgb = np.asarray(Image.open(SRC / "sheet_flowers_chatgpt.png").convert("RGB"))
    obj = key_mask(rgb) > 0.5
    rows = runs(obj.any(axis=1), 30)
    assert len(rows) == 3, f"expected 3 flower rows, found {len(rows)}"
    for ri, (y0, y1) in enumerate(rows):
        cols = runs(obj[y0:y1].any(axis=0), 40)
        assert len(cols) == 5, f"row {ri}: expected 5 stages, found {len(cols)}"
        for ci, (x0, x1) in enumerate(cols):
            cut(rgb, (max(x0 - 6, 0), max(y0 - 6, 0), min(x1 + 6, rgb.shape[1]), min(y1 + 6, rgb.shape[0]))).save(OUT / f"flower_{COLORS[ri]}_{STAGES[ci]}.png")
    rgb = np.asarray(Image.open(SRC / "sheet_plots_chatgpt.png").convert("RGB"))
    obj = key_mask(rgb) > 0.5
    cols = runs(obj.any(axis=0), 60)
    assert len(cols) == 3, f"expected 3 plots, found {len(cols)}"
    for (x0, x1), name in zip(cols, ["plot_empty", "plot_grow", "plot_ready"]):
        ys = np.where(obj[:, x0:x1].any(axis=1))[0]
        tone_frame(cut(rgb, (max(x0 - 6, 0), max(ys[0] - 6, 0), min(x1 + 6, rgb.shape[1]), min(ys[-1] + 7, rgb.shape[0])))).save(OUT / f"{name}.png")
    print("ok")


if __name__ == "__main__":
    main()
