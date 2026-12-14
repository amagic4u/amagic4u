#!/usr/bin/env python3
"""Calms the clay tile colours: the orange and the vermilion tile were both very saturated and only 15 degrees of hue
apart, and the green was at full saturation, which tires the eye. Only saturated pixels (the tile body) change; the
cream item on the tile is left alone. Originals live in art/source/items/clay_orig/, so this is safe to re-run.
(file, hue shift in degrees, saturation factor, brightness factor)"""
import pathlib
import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
ORIG = ROOT / "art/source/items/clay_orig"
OUT = ROOT / "godot/assets/art"
TUNES = {"tile_clay_0": (1, 0.86, 0.99), "tile_clay_2": (0, 0.86, 1.06), "tile_clay_4": (-14, 0.88, 1.0)}
BODY_SAT = 0.55


def tune(src: pathlib.Path, dh: float, ds: float, dv: float) -> Image.Image:
    im = Image.open(src).convert("RGBA")
    a = np.asarray(im).astype(float) / 255
    rgb = a[..., :3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    body = sat > BODY_SAT
    hsv = np.array(Image.fromarray((rgb * 255).astype(np.uint8)).convert("HSV")).astype(float)
    hsv[..., 0] = (hsv[..., 0] + dh / 360 * 255) % 255
    hsv[..., 1] = np.where(body, np.clip(hsv[..., 1] * ds, 0, 255), hsv[..., 1])
    hsv[..., 2] = np.where(body, np.clip(hsv[..., 2] * dv, 0, 255), hsv[..., 2])
    out = np.asarray(Image.fromarray(hsv.astype(np.uint8), "HSV").convert("RGB")).astype(float) / 255
    res = np.where(body[..., None], out, rgb)
    return Image.fromarray((np.dstack([res, a[..., 3]]) * 255).astype(np.uint8), "RGBA")


for name, (dh, ds, dv) in TUNES.items():
    tune(ORIG / f"{name}.png", dh, ds, dv).save(OUT / f"{name}.png", optimize=True)
    print(name, "tuned")
