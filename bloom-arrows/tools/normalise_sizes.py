#!/usr/bin/env python3
"""Gives the gardener the same apparent size in every direction. The pictures come from separate AI sheets: all are as tall as the standing
canvas, but the hat (and so the head) is 20 percent smaller in the back views than in the front ones, and one view's walking frames shrank 5 percent
inside the cycle. Run LAST, after make_walk_frames.py, stabilise_can.py and the colour match:  python3 tools/normalise_sizes.py

Each picture of views 2-14 (gs_<v>, gw_<v>_<n>) is scaled about its soles so that height x hat width equals the front walking frames' (idempotent). The figure's height is kept within [LOW, HIGH] of its cut size (RAW_H). The canvas grows or shrinks with the picture; the game draws every picture at ONE
scale (the front standing canvas), see Turntable.draw. Views 0 and 1 and the mood and pouring pictures are the reference and stay as they are."""
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"
LOW, HIGH = 0.94, 1.08
# figure height (hat top to soles) of each view's cut sheet BEFORE any scaling: the limit is taken from these, so running the tool again never compounds
RAW_H = {2: 632, 3: 632, 4: 628, 5: 617, 6: 619, 7: 612, 8: 619, 9: 642, 10: 629, 11: 631, 12: 618, 13: 620, 14: 610}


def measure(img: Image.Image):
    a = np.asarray(img.convert("RGBA"))[..., 3] > 200
    ys = np.nonzero(a.any(axis=1))[0]
    top, bot = int(ys.min()), int(ys.max())
    h = bot - top + 1
    band = a[top: top + int(0.22 * h)]
    xs = np.nonzero(band.any(axis=0))[0]
    return h, int(xs.max() - xs.min() + 1)


def main() -> None:
    ref = [measure(Image.open(ART / ("gw_0_%d.png" % i))) for i in range(4)]
    target = float(np.mean([h * d for h, d in ref]))
    for v in range(2, 15):
        names = ["gs_%d" % v] + ["gw_%d_%d" % (v, i) for i in range(4)]
        if not (ART / (names[0] + ".png")).exists():
            continue
        out = []
        for n in names:
            img = Image.open(ART / (n + ".png")).convert("RGBA")
            h, d = measure(img)
            raw = RAW_H.get(v, h)
            h_new = max(raw * LOW, min(raw * HIGH, h * (target / (h * d)) ** 0.5))
            s = h_new / h
            if abs(s - 1.0) < 0.004:
                out.append((n, None, s))
                continue
            w2 = max(2, round(img.width * s))
            w2 += w2 % 2
            out.append((n, img.resize((w2, round(img.height * s)), Image.LANCZOS), s))
        for n, im, s in out:
            if im is not None:
                im.save(ART / (n + ".png"), optimize=True)
        print("view %2d: scale %s" % (v, " ".join("%.3f" % s for _, _, s in out)))


if __name__ == "__main__":
    main()
