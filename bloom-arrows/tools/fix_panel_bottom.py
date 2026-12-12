"""Paint out the leftover leaf tips and flat patch in the bottom paper band of panel_popup.png
(a decoration was removed from the source sheet). Run after slice_sheets.py; safe to run twice."""
from pathlib import Path
import numpy as np
from PIL import Image

P = Path(__file__).resolve().parent.parent / "godot/assets/art/panel_popup.png"
a = np.asarray(Image.open(P).convert("RGBA")).astype(np.float32)
x0, x1, y0, y1 = 218, 452, 304, 380
rng = np.random.default_rng(7)
for y in range(y0, y1):
    left, right = a[y, 196:212].mean(0), a[y, 458:474].mean(0)
    for x in range(x0, x1):
        t = (x - x0) / (x1 - x0)
        a[y, x] = left * (1 - t) + right * t
        a[y, x, :3] += rng.normal(0, 1.6)
Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(P)
