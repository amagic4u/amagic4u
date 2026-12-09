#!/usr/bin/env python3
"""Cuts game assets out of the AI-generated sheets in art/source/ and writes them to art/incoming/.

Sheets (1024x1024, cream paper background) and the portrait background come from the user's Gemini generations.
What it does:
  * cut-outs: crops each item and removes the cream background (flood fill from the edges, feathered edge)
  * tiles:    removes the baked-in arrow from the clean blue tile and recolours it to the five colour-blind-safe
              palette colours (the game draws arrow + shape badge in code, so direction and colour-shape pairing stay exact)
  * panel:    removes the two empty circle slots from the parchment panel
Run:  python3 tools/slice_sheets.py      (then python3 tools/prep_art.py)
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source"
OUT = ROOT / "art" / "incoming"
PAPER = (247, 244, 235)

PALETTE = {"tile_c0": "E69F00", "tile_c1": "56B4E9", "tile_c2": "009E73", "tile_c3": "CC79A7", "tile_c4": "D55E00"}

# (sheet, output name, box) in sheet pixels. Boxes were read off the 1024x1024 sheets.
CUTOUTS = [
    ("sheet_tiles_clean_panel", "tile_bomb", (545, 60, 735, 255)),
    ("sheet_tiles_clean_panel", "tile_rainbow", (750, 70, 950, 262)),
    ("sheet_tiles_clean_panel", "tile_portal", (525, 295, 730, 498)),
    ("sheet_tiles_clean_panel", "tile_ice", (752, 295, 955, 498)),
    ("sheet_tiles_clean_panel", "tile_thorn", (66, 515, 275, 720)),
    ("sheet_tiles_clean_panel", "tile_thorn2", (66, 735, 275, 955)),
    ("sheet_hud", "hud_portrait", (55, 100, 470, 495)),
    ("sheet_hud", "hud_bar", (505, 215, 975, 405)),
    ("sheet_hud", "hud_sign", (110, 545, 920, 955)),
]
BLUE_TILE = ("sheet_tiles_clean_panel", (296, 68, 498, 270))
PANEL = ("sheet_tiles_clean_panel", "panel_popup", (305, 540, 960, 960))
PANEL_HOLES = [(560, 838, 636, 916), (645, 838, 722, 916)]   # sheet coords of the two empty circle slots


def load(name: str) -> Image.Image:
    return Image.open(SRC / f"{name}.png").convert("RGB")


def bg_alpha(arr: np.ndarray, tol: int = 0) -> np.ndarray:
    """255 inside the object, 0 for paper background connected to the image border."""
    h, w, _ = arr.shape
    f = arr.astype(np.float32)
    lum = 0.299 * f[..., 0] + 0.587 * f[..., 1] + 0.114 * f[..., 2]
    sat = (f.max(-1) - f.min(-1)) / (f.max(-1) + 1e-6)
    cand = (lum > 214) & (sat < 0.115) & (f[..., 2] > 195)   # cream paper incl. grain, not ink or leaves
    out = np.zeros((h, w), bool)
    stack = [(0, 0), (0, w - 1), (h - 1, 0), (h - 1, w - 1)]
    for x in range(0, w, 8):
        stack += [(0, x), (h - 1, x)]
    for y in range(0, h, 8):
        stack += [(y, 0), (y, w - 1)]
    while stack:
        y, x = stack.pop()
        if y < 0 or x < 0 or y >= h or x >= w or out[y, x] or not cand[y, x]:
            continue
        out[y, x] = True
        stack += [(y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)]
    al = np.where(out, 0, 255).astype(np.uint8)
    return np.asarray(Image.fromarray(al).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8)))


def cutout(sheet: str, box: tuple) -> Image.Image:
    arr = np.asarray(load(sheet).crop(box)).copy()
    img = Image.fromarray(arr).convert("RGBA")
    img.putalpha(Image.fromarray(bg_alpha(arr)))
    return img


def inpaint(f: np.ndarray, mask: np.ndarray, iters: int = 500) -> np.ndarray:
    for _ in range(iters):
        n = (np.roll(f, 1, 0) + np.roll(f, -1, 0) + np.roll(f, 1, 1) + np.roll(f, -1, 1)) / 4
        f[mask] = n[mask]
    return f


def make_tiles() -> dict:
    sheet, box = BLUE_TILE
    t = np.asarray(load(sheet).crop(box)).astype(np.float32)
    h, w, _ = t.shape
    r, g, b = t[..., 0], t[..., 1], t[..., 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = (t.max(-1) - t.min(-1)) / (t.max(-1) + 1e-6)
    wood = (r > b + 35) & (r > 110) & (lum < 175)

    def rect(m):
        z = np.zeros((h, w), bool)
        z[m:h - m, m:w - m] = True
        return z

    interior = rect(20) & (rect(36) | ~wood)
    core = rect(30)
    blueish = b > r + 20
    base = np.median(t[core & blueish & (lum < 185)], axis=0)
    bad = core & (((lum > 175) & (sat < 0.4)) | (lum < np.percentile(lum[core & blueish], 4)))
    bad = (np.asarray(Image.fromarray((bad * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(15))) > 0) & core
    f = t.copy()
    f[bad] = base
    f = inpaint(f, bad)
    rng = np.random.default_rng(3)
    ns = np.asarray(Image.fromarray(np.clip(rng.normal(128, 40, (h, w)), 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32) - 128
    f[bad] += ns[bad][..., None] * 0.18
    lum2 = 0.299 * f[..., 0] + 0.587 * f[..., 1] + 0.114 * f[..., 2]
    ml = lum2[interior & ~bad].mean()
    alpha = bg_alpha(t.astype(np.uint8))
    out = {}
    for name, hexcol in PALETTE.items():
        col = np.array([int(hexcol[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
        o = f.copy()
        o[interior] = np.clip(col * np.clip(lum2 / ml, 0.55, 1.35)[..., None][interior], 0, 255)
        img = Image.fromarray(o.astype(np.uint8)).convert("RGBA")
        img.putalpha(Image.fromarray(alpha))
        out[name] = img
    return out


def make_panel() -> Image.Image:
    sheet, name, box = PANEL
    im = load(sheet)
    arr = np.asarray(im).astype(np.float32).copy()
    ref = arr[700:760, 420:860].reshape(-1, 3)
    med = np.median(ref, axis=0)
    mask = np.zeros(arr.shape[:2], bool)
    for x0, y0, x1, y1 in PANEL_HOLES:
        mask[y0:y1, x0:x1] = True
    arr[mask] = med
    for _ in range(40):   # soften seams
        n = (np.roll(arr, 1, 0) + np.roll(arr, -1, 0) + np.roll(arr, 1, 1) + np.roll(arr, -1, 1)) / 4
        arr[mask] = (arr[mask] * 0.6 + n[mask] * 0.4)
    arr[mask] += np.random.default_rng(5).normal(0, 2.0, (int(mask.sum()), 3))
    crop = arr[box[1]:box[3], box[0]:box[2]].clip(0, 255).astype(np.uint8)
    img = Image.fromarray(crop).convert("RGBA")
    img.putalpha(Image.fromarray(bg_alpha(crop, 12)))
    return img


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for sheet, name, box in CUTOUTS:
        cutout(sheet, box).save(OUT / f"{name}.png")
    for name, img in make_tiles().items():
        img.save(OUT / f"{name}.png")
    make_panel().save(OUT / "panel_popup.png")
    bg = SRC / "bg_garden.png"
    if bg.exists():
        Image.open(bg).convert("RGB").save(OUT / "bg_full.png")
    print("wrote", len(list(OUT.glob("*.png"))), "files to", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
