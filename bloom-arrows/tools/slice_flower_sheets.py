#!/usr/bin/env python3
"""Cuts the two AI flower sheets (green #00FF00 background) into single flowers in art/incoming/.

  sheet_flower_variants.png : 3x3 grid -> flower_v2 .. flower_v10  (variant flower of each merge level)
  sheet_flower_lv6_10.png   : 1x5 row  -> flower_l6 .. flower_l10  (painted flowers for levels 6-10)
Run:  python3 tools/slice_flower_sheets.py      (then python3 tools/prep_art.py)
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from prep_art import key_green   # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source"
OUT = ROOT / "art" / "incoming"


def cells(sheet: str, cols: int, rows: int):
    img = Image.open(SRC / f"{sheet}.png").convert("RGB")
    w, h = img.size
    for r in range(rows):
        for c in range(cols):
            yield img.crop((c * w // cols, r * h // rows, (c + 1) * w // cols, (r + 1) * h // rows))


def trim(img: Image.Image) -> Image.Image:
    a = np.asarray(img)[..., 3]
    ys, xs = np.where(a > 24)
    return img.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = [("sheet_flower_variants", 3, 3, [f"flower_v{lv}" for lv in range(2, 11)]),
            ("sheet_flower_lv6_10", 5, 1, [f"flower_l{lv}" for lv in range(6, 11)])]
    for sheet, cols, rows, names in jobs:
        for cell, name in zip(cells(sheet, cols, rows), names):
            out = trim(key_green(cell))
            out.save(OUT / f"{name}.png")
            print(f"{name}: {out.size}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
