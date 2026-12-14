#!/usr/bin/env python3
"""Clean the popup card art (godot/assets/art/panel_popup.png) that every popup uses.

The AI sheet crop had (1) cut leaf tips and flat white blocks in the bottom paper band (a decoration was removed
from the source) and (2) thin white slivers peeking out above the top wood bar and beside the left bar.
Source of truth: art/source/panel_popup_raw.png (never overwritten). Safe to re-run.
Run after slice_sheets.py. Keeps size/alpha/decorations; only rebuilds the damaged paper and removes the slivers.
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "art/source/panel_popup_raw.png"
OUT = ROOT / "godot/assets/art/panel_popup.png"

# x0, y0, x1, y1 (native pixels of the 655x420 art)
DEFECT = (213, 298, 462, 388)                     # bottom paper band: leaf tips + flat blocks
SLIVERS = [(100, 28, 200, 41), (520, 26, 574, 41), (20, 120, 40, 175)]   # white bits outside the wood frame
SAMPLE_L = (196, 212)
SAMPLE_R = (463, 479)


def paperish(px: np.ndarray) -> np.ndarray:
    """cream paper: bright, low saturation, warm (not green/pink/brown)."""
    r, g, b = px[..., 0], px[..., 1], px[..., 2]
    return (r > 225) & (g > 215) & (b > 180) & (r >= g) & (g >= b) & ((r - b) < 60)


def _premult(a):
    out = a.copy()
    out[..., :3] *= (a[..., 3:4] / 255.0)
    return out


def _unpremult(a):
    out = a.copy()
    al = np.maximum(a[..., 3:4], 1e-3) / 255.0
    out[..., :3] = np.where(a[..., 3:4] > 0.5, a[..., :3] / al, 0.0)
    return out


def _mirror_tile(src: np.ndarray, n: int, axis: int) -> np.ndarray:
    """n entries along `axis` built by bouncing back and forth over `src` (grain stays natural, no hard seam)."""
    m = src.shape[axis]
    idx = [(i % (2 * m - 2)) if (i % (2 * m - 2)) < m else (2 * m - 2 - (i % (2 * m - 2))) for i in range(n)]
    return np.take(src, idx, axis=axis)


def _smooth(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def shorten_vines(a: np.ndarray) -> np.ndarray:
    """Make the long vines compact: each vine fades into clean wood/paper, only a short sprig stays at the corner.
    (y0, y1, x0, x1) region + the clean source strip it is rebuilt from; w = how much of the original stays (0..1)."""
    pm = _premult(a)
    out = pm.copy()
    # vertical bars (left / right): keep the corner sprigs, remove the long middle part
    for x0, x1, src_x in ((0, 80, (0, 80)), (570, 655, (570, 655))):
        y0, y1 = 100, 350
        src = pm[232:260, src_x[0]:src_x[1]]
        fill = _mirror_tile(src, y1 - y0, 0)
        for y in range(y0, y1):
            top = 1.0 - _smooth((y - TOP_KEEP) / TOP_FADE)         # stays 1 near the top corner, fades to 0
            bot = _smooth((y - BOT_START) / BOT_FADE)              # 0 until BOT_START, then rises to 1
            w = max(top, bot)
            out[y, x0:x1] = pm[y, x0:x1] * w + fill[y - y0] * (1 - w)
    # horizontal bars (top / bottom): shorten the runs that crawl toward the middle
    def run(y0, y1, x0, x1, src, keep_left, start, fade, adjacent=False):
        sx0, sx1 = src
        fill = _mirror_tile(pm[y0:y1, sx0:sx1], x1 - x0, 1)
        if adjacent:   # source strip touches the region: make the fill continue it without a seam
            fill = _mirror_tile(pm[y0:y1, sx0:sx1][:, ::-1], x1 - x0, 1) if not keep_left else _mirror_tile(pm[y0:y1, sx0:sx1], x1 - x0, 1)[:, ::-1]
        for x in range(x0, x1):
            t = _smooth((x - start) / fade)
            w = (1.0 - t) if keep_left else t
            out[y0:y1, x] = pm[y0:y1, x] * w + fill[:, x - x0] * (1 - w)
    run(10, 78, 116, 205, (472, 496), True, 128, 22)    # top-left vine: keep the part by the flower
    run(10, 78, 494, 560, (472, 496), False, 522, 20)   # top-right vine: keep the part by the daisy
    run(318, 420, 118, 232, (232, 286), True, 160, 20, True)    # bottom-left vine (keeps the little clover)
    run(318, 420, 470, 570, (416, 470), False, 530, 22, True)   # bottom-right vine
    return _unpremult(out)


TOP_KEEP, TOP_FADE = 100.0, 22.0
BOT_START, BOT_FADE = 312.0, 22.0


def main() -> None:
    a = np.asarray(Image.open(RAW).convert("RGBA")).astype(np.float32)
    rng = np.random.default_rng(7)

    # 1. slivers: near-white, unsaturated pixels outside the frame become transparent
    for x0, y0, x1, y1 in SLIVERS:
        box = a[y0:y1, x0:x1]
        mn = box[..., :3].min(axis=2)
        mx = box[..., :3].max(axis=2)
        white = (mn > 195) & ((mx - mn) < 36)
        dark = (mx < 95) & ((box[..., 1] - box[..., 0]) < 8)      # the sliver's grey/black outline (vine outlines are green)
        box[white | dark, 3] = 0.0

    # 2. bottom band: row-wise blend of the clean paper on both sides (keeps the soft shading toward the wood)
    x0, y0, x1, y1 = DEFECT
    prev_l = prev_r = None
    for y in range(y0, y1):
        row = a[y]
        l = row[SAMPLE_L[0]:SAMPLE_L[1]]
        r = row[SAMPLE_R[0]:SAMPLE_R[1]]
        lm, rm = paperish(l), paperish(r)
        left = np.median(l[lm], axis=0) if lm.sum() >= 4 else prev_l
        right = np.median(r[rm], axis=0) if rm.sum() >= 4 else prev_r
        if left is None or right is None:
            continue
        prev_l, prev_r = left, right
        w = min(1.0, (y - y0 + 1) / 10.0)          # soft top edge of the repaired band
        for x in range(x0, x1):
            t = (x - x0) / (x1 - x0 - 1)
            new = left * (1 - t) + right * t
            new[:3] += rng.normal(0, 1.2)
            new[3] = 255.0
            a[y, x] = a[y, x] * (1 - w) + new * w

    a = shorten_vines(a)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(OUT, optimize=True)
    print("wrote", OUT, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
