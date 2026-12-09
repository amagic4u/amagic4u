#!/usr/bin/env python3
"""Cuts the ChatGPT sheets (tiles, special tiles, gardener poses, UI items) on #00FF00 into art/incoming/.
Re-uses the keying and cell-finding helpers of slice_garden.py. Run: python3 tools/slice_ui.py  (then tools/prep_art.py)"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import slice_garden as sg  # noqa: E402

SRC, OUT = sg.SRC, sg.OUT


def load(name: str):
    rgb = np.asarray(Image.open(SRC / name).convert("RGB"))
    return rgb, sg.key_mask(rgb) > 0.5


def pad(box, shape, p=6):
    x0, y0, x1, y1 = box
    return (max(x0 - p, 0), max(y0 - p, 0), min(x1 + p, shape[1]), min(y1 + p, shape[0]))


def row_of_cells(sheet: str, names: list, min_gap: int = 12) -> None:
    rgb, obj = load(sheet)
    cols = sg.runs(obj.any(axis=0), min_gap)
    assert len(cols) == len(names), f"{sheet}: expected {len(names)} cells, found {len(cols)}"
    for (x0, x1), name in zip(cols, names):
        if name is None:
            continue
        ys = np.where(obj[:, x0:x1].any(axis=1))[0]
        sg.cut(rgb, pad((x0, ys[0], x1, ys[-1] + 1), rgb.shape)).save(OUT / f"{name}.png")


def grid_of_cells(sheet: str, rows: int, cols: int, names: list, row_gap: int = 30, col_gap: int = 20) -> None:
    rgb, obj = load(sheet)
    rr = sg.runs(obj.any(axis=1), row_gap)
    assert len(rr) == rows, f"{sheet}: expected {rows} rows, found {len(rr)}"
    i = 0
    for (y0, y1) in rr:
        cc = sg.runs(obj[y0:y1].any(axis=0), col_gap)
        assert len(cc) == cols, f"{sheet}: expected {cols} cols in a row, found {len(cc)}"
        for (x0, x1) in cc:
            sg.cut(rgb, pad((x0, y0, x1, y1), rgb.shape)).save(OUT / f"{names[i]}.png")
            i += 1


PALETTE = {"tile_c0": "E69F00", "tile_c1": "56B4E9", "tile_c2": "009E73", "tile_c3": "CC79A7", "tile_c4": "D55E00"}


def recolour_face(name: str) -> None:
    """Pull the flat tile face onto the colour-blind-safe palette colour (texture is kept, wood frame untouched)."""
    path = OUT / f"{name}.png"
    im = Image.open(path).convert("RGBA")
    a = np.asarray(im).astype(np.float32)
    h, w = a.shape[:2]
    cy, cx = int(h * 0.42), w // 2
    mean = a[cy - 25:cy + 25, cx - 25:cx + 25, :3].reshape(-1, 3).mean(0)
    target = np.array([int(PALETTE[name][i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)
    dist = np.linalg.norm(a[..., :3] - mean, axis=-1)
    m = np.clip(1.0 - (dist - 40.0) / 30.0, 0.0, 1.0)[..., None]       # 1 on the face, 0 on wood / outline
    gain = np.clip(target / np.maximum(mean, 1.0), 0.5, 2.0)
    out = a.copy()
    out[..., :3] = a[..., :3] * (1.0 - m) + np.clip(a[..., :3] * gain, 0, 255) * m
    Image.fromarray(out.astype(np.uint8), "RGBA").save(path)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    row_of_cells("sheet_tiles5_chatgpt.png", ["tile_c0", "tile_c1", "tile_c2", "tile_c3", "tile_c4"])
    for n in PALETTE:
        recolour_face(n)
    # ice and thorn from this sheet are full tiles, not overlays; the earlier overlay versions are kept
    row_of_cells("sheet_special_chatgpt.png", ["tile_bomb", "tile_rainbow", "tile_portal", None, None])
    grid_of_cells("sheet_gardener_chatgpt.png", 2, 3, ["gardener_idle", "gardener_happy", "gardener_cheer", "gardener_oops", "gardener_worried", "gardener_sad"])
    grid_of_cells("sheet_ui_chatgpt.png", 2, 4, ["button_green", "button_cream", "star_full", "star_empty", "coin", "seed", "btn_round", "btn_settings"])
    print("ok")


if __name__ == "__main__":
    main()
