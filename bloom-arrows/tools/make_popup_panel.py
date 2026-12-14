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

    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(OUT, optimize=True)
    print("wrote", OUT, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
