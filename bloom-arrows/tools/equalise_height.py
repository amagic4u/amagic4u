#!/usr/bin/env python3
"""Every direction gets the SAME figure height (hat top to soles) as the front walking frames. The sheets come from separate AI runs, so the cut figures were
618-672 px tall against 639 in front (up to 5 percent): she looked bigger from one side than from another. One factor per view (mean of its four walking frames),
applied to the standing picture and the walking frames alike, so the walk cycle keeps its own natural bounce. Idempotent. Run AFTER normalise_sizes.py and
align_heads.py:  python3 tools/equalise_height.py   (then normalise_build.py and fill_holes.py are still valid: the area/height^2 measure does not change)."""
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"


def height(img: Image.Image) -> int:
    a = np.asarray(img.convert("RGBA"))[..., 3] > 200
    ys = np.nonzero(a.any(axis=1))[0]
    return int(ys.max() - ys.min() + 1)


def main() -> None:
    ref = float(np.mean([height(Image.open(ART / ("gw_0_%d.png" % i))) for i in range(4)]))
    for v in range(1, 16):
        walk = [ART / ("gw_%d_%d.png" % (v, i)) for i in range(sum(1 for _ in ART.glob("gw_%d_*.png" % v)))]
        if not all(p.exists() for p in walk):
            continue
        f = ref / float(np.mean([height(Image.open(p)) for p in walk]))
        if abs(f - 1.0) < 0.006:
            print("view %2d: height ok" % v)
            continue
        for p in walk + [ART / ("gs_%d.png" % v)]:
            im = Image.open(p).convert("RGBA")
            w = max(2, round(im.width * f))
            w += w % 2
            im.resize((w, round(im.height * f)), Image.LANCZOS).save(p, optimize=True)
        print("view %2d: scaled x%.3f to the front height %.0f" % (v, f, ref))


if __name__ == "__main__":
    main()
