#!/usr/bin/env python3
"""Gives every walking/standing picture the colours of the FRONT standing picture gs_0 (the reference), so she does not change colour when she stops or turns.
Each view's pictures are quantile-matched per channel to gs_0, then the dungaree (olive) pixels get a gain so their mean equals gs_0's. Idempotent enough to re-run.
  python3 tools/match_colours.py [views...]     (default 0-15; view 0 and 1 only change the walking frames gw_<v>_<n> and gs_1)
Run from godot/ right after a new sheet is cut (make_walk_frames.py) and BEFORE normalise_sizes.py / equalise_height.py."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"


def load(n):
    return np.asarray(Image.open(ART / (n + ".png")).convert("RGBA")).astype(float)


def dung(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return (a[..., 3] > 200) & (r > 110) & (r < 235) & (g > r - 45) & (b < 90) & (g > b + 60)


def main() -> None:
    ref = load("gs_0")
    ro = ref[ref[..., 3] > 200][:, :3]
    qs = np.linspace(0, 1, 257)
    refq = [np.quantile(ro[:, c], qs) for c in range(3)]
    target = ref[dung(ref)][:, :3].mean(axis=0)
    views = [int(x) for x in sys.argv[1:]] or list(range(16))
    for v in views:
        names = ["gw_%d_%d" % (v, i) for i in range(sum(1 for _ in ART.glob("gw_%d_*.png" % v)))] + (["gs_%d" % v] if v != 0 else [])
        ims = [load(n) for n in names]
        pool = np.concatenate([i[i[..., 3] > 200][:, :3] for i in ims])
        srcq = [np.quantile(pool[:, c], qs) for c in range(3)]
        for n, a in zip(names, ims):
            b = a.copy()
            for c in range(3):
                b[..., c] = np.interp(a[..., c], srcq[c], refq[c])
            m = dung(b)
            if m.sum() > 300:
                gain = np.clip(target / np.maximum(b[m][:, :3].mean(axis=0), 1), 0.8, 1.25)
                for c in range(3):
                    b[..., c] = np.where(m, b[..., c] * gain[c], b[..., c])
            b[..., 3] = a[..., 3]
            Image.fromarray(np.clip(b, 0, 255).astype(np.uint8), "RGBA").save(ART / (n + ".png"), optimize=True)
        after = [load(n) for n in names[:2]]
        print("view %2d dungaree:" % v, [tuple(int(x) for x in i[dung(i)][:, :3].mean(axis=0)) for i in after])


if __name__ == "__main__":
    main()
