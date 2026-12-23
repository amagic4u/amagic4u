#!/usr/bin/env python3
"""Cuts the 16 painted walking sheets (art/source/gardener_v2/fixed/v4_<view>_*.png, 4 frames in a row, or 8 frames in 2 rows of 4; real alpha) into godot/assets/art/gw_<view>_<n>.png
and gs_<view>.png (views 1-15; view 0 only gets its walking frames, gs_0 stays the reference). Run from anywhere:  python3 tools/import_v4_sheets.py [view ...]
Per sheet: the see-through fringe (low alpha, yellow/red colour bleed) is removed, stray specks are dropped, edge colours are taken from the solid
pixels next to them, every frame is cut by its equal cell, ONE scale per view brings the mean figure height to gs_0's figure height, the torso sits on the
canvas middle line and the lowest sole on the bottom edge. Canvas height = gs_0 height. Afterwards run match_colours.py, align_heads.py, equalise_height.py, fill_holes.py, steady_heads.py."""
import sys
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "godot" / "assets" / "art"
SRC = ROOT / "art" / "source" / "gardener_v2" / "fixed"
PAD = 8
# Sheets whose cells are not in walking order: which drawn cell goes to each walking frame (a cell may be used twice).
# front 62675: right forward, left passing, left reaching, left forward, left forward, right reaching (only one drawn), same, right forward
# back 62824: the fourth and the eighth cell are swapped (the boot that reaches ahead is the other one)
CELL_ORDER = {"v4_00_front_62675.png": [4, 1, 6, 0, 7, 2, 2, 3], "v4_08_back_62824.png": [0, 1, 2, 7, 4, 5, 6, 3]}


def keep_mask(alpha: np.ndarray) -> np.ndarray:
    """Pixels of the big connected pieces only (4x4 blocks), grown by a few pixels so soft edges stay."""
    h, w = alpha.shape
    bh, bw = h // 4, w // 4
    blocks = (alpha[:bh * 4, :bw * 4] > 60).reshape(bh, 4, bw, 4).any(axis=(1, 3))
    seen = np.zeros_like(blocks)
    keep = np.zeros_like(blocks)
    for y in range(bh):
        for x in range(bw):
            if blocks[y, x] and not seen[y, x]:
                comp, dq = [], deque([(y, x)])
                seen[y, x] = True
                while dq:
                    cy, cx = dq.popleft()
                    comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < bh and 0 <= nx < bw and blocks[ny, nx] and not seen[ny, nx]:
                                seen[ny, nx] = True
                                dq.append((ny, nx))
                if len(comp) >= 60:
                    for cy, cx in comp:
                        keep[cy, cx] = True
    big = np.zeros((h, w), bool)
    big[:bh * 4, :bw * 4] = np.repeat(np.repeat(keep, 4, axis=0), 4, axis=1)
    for _ in range(2):
        g = big.copy()
        g[1:] |= big[:-1]; g[:-1] |= big[1:]; g[:, 1:] |= big[:, :-1]; g[:, :-1] |= big[:, 1:]
        big = g
    return big


def clean(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGBA")).astype(np.uint8).copy()
    al = a[..., 3].astype(int)
    hazy = float(((al > 0) & (al < 128)).mean()) > 0.2   # a translucent backdrop was left behind: cut harder
    al[al < (170 if hazy else 40)] = 0
    if hazy:   # and shave the one-pixel light rim the backdrop leaves on the outline
        al = np.minimum(al, np.asarray(Image.fromarray(al.astype(np.uint8)).filter(ImageFilter.MinFilter(3))).astype(int))
    al[~keep_mask(al.astype(np.uint8))] = 0
    solid = al >= 200
    rgb = a[..., :3].copy()
    known = solid.copy()
    for _ in range(4):   # colours of the soft edge come from the solid pixels beside it
        nxt = known.copy()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh_k = np.roll(known, (dy, dx), (0, 1))
            sh_c = np.roll(rgb, (dy, dx), (0, 1))
            take = sh_k & ~nxt
            rgb[take] = sh_c[take]
            nxt |= take
        known = nxt
    soft = (al > 0) & ~solid
    a[..., :3] = np.where(soft[..., None], rgb, a[..., :3])
    a[..., 3] = np.where(al >= 200, 255, np.where(al > 0, (al - 40) * 255 // 160, 0)).clip(0, 255).astype(np.uint8)
    return Image.fromarray(a, "RGBA")


def torso_centre(alpha: np.ndarray) -> float:
    ys = np.nonzero((alpha > 24).any(axis=1))[0]
    top, bot = int(ys.min()), int(ys.max())
    band = alpha[top: top + int((bot - top) * 0.40)] > 24
    xs = np.nonzero(band.any(axis=0))[0]
    return (xs.min() + xs.max()) / 2.0


def main() -> int:
    ref = Image.open(ART / "gs_0.png").convert("RGBA")
    ra = np.asarray(ref.getchannel("A")) > 24
    ry = np.nonzero(ra.any(axis=1))[0]
    target = float(ry.max() - ry.min() + 1)
    views = [int(a) for a in sys.argv[1:]] or list(range(16))
    for v in views:
        path = sorted(SRC.glob("v4_%02d_*.png" % v))[0]
        sheet = clean(Image.open(path))
        rows = 2 if sheet.width < 2 * sheet.height else 1   # 2 x 4 cells for an 8-frame walk
        w, h = sheet.width // 4, sheet.height // rows
        crops = []
        for i in range(4 * rows):
            piece = sheet.crop((i % 4 * w, i // 4 * h, (i % 4 + 1) * w, (i // 4 + 1) * h))
            bb = piece.getchannel("A").point(lambda x: 255 if x > 24 else 0).getbbox()
            crops.append(piece.crop(bb))
        k = target / float(np.mean([c.height for c in crops]))
        scaled = []
        for c in crops:
            cx = torso_centre(np.asarray(c.getchannel("A")))
            scaled.append((c.resize((max(1, round(c.width * k)), max(1, round(c.height * k))), Image.LANCZOS), cx * k))
        half = max(max(cx, im.width - cx) for im, cx in scaled)
        width = max(ref.width, int(2 * half) + 2 * PAD)
        width += width % 2
        for old in ART.glob("gw_%d_*.png" % v):
            old.unlink()
        scaled = [scaled[c] for c in CELL_ORDER.get(path.name, range(len(scaled)))]
        frames = []
        for i, (im, cx) in enumerate(scaled):
            full = Image.new("RGBA", (width, ref.height), (0, 0, 0, 0))
            full.paste(im, (round(width / 2 - cx), ref.height - im.height), im)
            full.save(ART / ("gw_%d_%d.png" % (v, i)), optimize=True)
            frames.append(full)
        if v != 0:
            frames[2 if rows == 1 else 0].save(ART / ("gs_%d.png" % v), optimize=True)   # standing = a contact frame
        print("view %2d %s: scale %.3f canvas %dx%d" % (v, path.name, k, width, ref.height))
    return 0


if __name__ == "__main__":
    sys.exit(main())
