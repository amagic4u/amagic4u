#!/usr/bin/env python3
"""Closes the see-through holes the background cut left inside the trouser cuffs (the garden showed through the turn-ups):  python3 tools/fill_holes.py
A hole = transparent area completely enclosed by the figure, in the lower 45 percent, under 3000 px, whose rim is cream or dungaree coloured (the can handle's
hole has a silver rim and stays open). Filled with the rim colour spread inward. Idempotent."""
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"


def holes(solid: np.ndarray):
    h, w = solid.shape
    seen = np.zeros_like(solid, dtype=bool)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if not solid[y, x] and not seen[y, x]:
                seen[y, x] = True; dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if not solid[y, x] and not seen[y, x]:
                seen[y, x] = True; dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not solid[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True; dq.append((ny, nx))
    inner = ~solid & ~seen
    out, lab = [], np.zeros(solid.shape, dtype=int)
    n = 0
    for y0, x0 in zip(*np.nonzero(inner)):
        if lab[y0, x0]:
            continue
        n += 1; comp = [(y0, x0)]; lab[y0, x0] = n; dq.append((y0, x0))
        while dq:
            y, x = dq.popleft()
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = y + dy, x + dx
                if 0 <= ny < h and 0 <= nx < w and inner[ny, nx] and not lab[ny, nx]:
                    lab[ny, nx] = n; comp.append((ny, nx)); dq.append((ny, nx))
        out.append(comp)
    return out


def main() -> None:
    fixed = 0
    for p in sorted(ART.glob("g[swm]_*.png")) + sorted(ART.glob("gp_*.png")):
        im = np.asarray(Image.open(p).convert("RGBA")).copy()
        solid = im[..., 3] > 128
        h = im.shape[0]
        changed = False
        for comp in holes(solid):
            ys = np.array([c[0] for c in comp]); xs = np.array([c[1] for c in comp])
            if len(comp) > 3000 or ys.mean() < h * 0.55:
                continue
            m = np.zeros(solid.shape, bool); m[ys, xs] = True
            rim = np.zeros_like(m)
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                rim |= np.roll(m, (dy, dx), axis=(0, 1))
            rim &= solid & ~m
            rgb = im[rim][:, :3].astype(int)
            if len(rgb) == 0:
                continue
            mean = rgb.mean(axis=0)
            cream = mean[0] > 215 and mean[1] > 190 and mean[2] > 130
            green = mean[1] > mean[2] + 70 and mean[0] > 100 and mean[1] > 120
            if not (cream or green):
                continue
            # fill from the rim inward, one ring at a time
            todo = m.copy()
            while todo.any():
                ring = np.zeros_like(todo)
                for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    ring |= np.roll(solid_nb := (im[..., 3] > 128), (dy, dx), axis=(0, 1)) & todo
                if not ring.any():
                    break
                for y, x in zip(*np.nonzero(ring)):
                    cols = [im[y + dy, x + dx, :3] for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= y + dy < h and 0 <= x + dx < im.shape[1] and im[y + dy, x + dx, 3] > 128]
                    if cols:
                        im[y, x, :3] = np.mean(cols, axis=0).astype(np.uint8); im[y, x, 3] = 255
                todo &= ~ring
            changed = True
        if changed:
            Image.fromarray(im, "RGBA").save(p, optimize=True); fixed += 1
    print("pictures with holes closed:", fixed)


if __name__ == "__main__":
    main()
