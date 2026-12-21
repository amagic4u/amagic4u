#!/usr/bin/env python3
"""Keeps her build (chubby or slim) the same from every side. The sheets come from separate AI runs: seen from the same angle one run drew her 15 percent
wider than another, so she looked chubby in one direction and slim in the next. Run LAST (after normalise_sizes.py, align_heads.py):  python3 tools/normalise_build.py

Measure = silhouette area / height squared of the walking cycle (can and arms included, they are alike in every view). Each view's pictures are stretched sideways
only (height stays) until that measure equals TARGET[view], a smooth curve from the front (0.33) to the side (0.285) and the back (0.30), the same for left and right.
Views 0 and 1: the standing picture and the mood pictures are widened/narrowed to the front walking frames' value. Idempotent; a stretch is limited to [0.85, 1.15]."""
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"
TARGET = {2: 0.300, 3: 0.285, 4: 0.285, 5: 0.275, 6: 0.288, 7: 0.289, 8: 0.302, 9: 0.285, 10: 0.300, 11: 0.285, 12: 0.275, 13: 0.288, 14: 0.289}
LOW, HIGH = 0.85, 1.15


def area(img: Image.Image) -> float:
    a = np.asarray(img.convert("RGBA"))[..., 3] > 200
    ys = np.nonzero(a.any(axis=1))[0]
    h = ys.max() - ys.min() + 1
    return float(a[ys.min(): ys.max() + 1].sum()) / float(h * h)


def stretch(path: Path, sx: float) -> None:
    im = Image.open(path).convert("RGBA")
    w = max(2, round(im.width * sx))
    w += w % 2
    im.resize((w, im.height), Image.LANCZOS).save(path, optimize=True)


def main() -> None:
    for v, tgt in TARGET.items():
        walk = [ART / ("gw_%d_%d.png" % (v, i)) for i in range(4)]
        if not all(p.exists() for p in walk):
            continue
        mean = float(np.mean([area(Image.open(p)) for p in walk]))
        sx = max(LOW, min(HIGH, tgt / mean))
        if abs(sx - 1.0) < 0.012:
            print("view %2d: build ok (%.3f)" % (v, mean))
            continue
        for p in walk + [ART / ("gs_%d.png" % v)]:
            stretch(p, sx)
        print("view %2d: area %.3f -> %.3f, stretched sideways x%.3f" % (v, mean, tgt, sx))
    walk0 = float(np.mean([area(Image.open(ART / ("gw_0_%d.png" % i))) for i in range(4)]))
    stand0 = area(Image.open(ART / "gs_0.png"))
    sx = max(LOW, min(HIGH, walk0 / stand0))
    if abs(sx - 1.0) >= 0.012:
        for p in [ART / "gs_0.png", ART / "gs_1.png"] + sorted(ART.glob("gm_*.png")):
            stretch(p, sx)
        print("front standing and mood pictures: stretched sideways x%.3f to match the front walk" % sx)
    else:
        print("front standing picture ok")


if __name__ == "__main__":
    main()
