#!/usr/bin/env python3
"""Cuts a mood sheet (3 poses side by side on white) into godot/assets/art/gm_<name>.png.
All pictures share the draw scale of gs_0 (standing front) and are aligned on the hat's rose (x) and the ground line (y),
so switching between standing and a mood picture does not move the hat flower.

  python3 tools/make_mood_pictures.py <sheet.png> <names, comma separated> <index of the plain standing pose>
  e.g.  python3 tools/make_mood_pictures.py art/source/gardener_v2/mood_sheet_1.png wave,cheer,oops 0
        python3 tools/make_mood_pictures.py art/source/gardener_v2/mood_sheet_2.png worried,sad,blink 2
Each picture has the canvas of gs_0 (width widened if needed) plus extra height above the head, soles at the bottom edge."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_turntable import cut_background, clean_feet   # noqa: E402
from make_walk_frames import segments, PAD   # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "godot" / "assets" / "art"


def rose_centre(rgba: np.ndarray):
    """Centroid of the pink rose in the top 30 percent of the figure (x, y), or None."""
    a = rgba[..., 3] > 24
    ys = np.nonzero(a.any(axis=1))[0]
    top, h = ys.min(), ys.max() - ys.min() + 1
    r, g, b = [rgba[..., i].astype(int) for i in range(3)]
    m = a & (r > 200) & (g < 130) & (b > 70) & (b < 160) & (r - g > 90)
    m[int(top + 0.3 * h):] = False
    yy, xx = np.nonzero(m)
    if len(xx) < 30:
        return None
    return float(xx.mean()), float(yy.mean())


def main() -> int:
    if len(sys.argv) < 4:
        print(__doc__)
        return 1
    names = sys.argv[2].split(",")
    ref_idx = int(sys.argv[3])
    sheet = Image.open(sys.argv[1]).convert("RGBA")
    rgba = clean_feet(cut_background(sheet))
    segs = segments(np.asarray(rgba.getchannel("A")), len(names))
    pieces = []
    for x0, x1 in segs:
        p = rgba.crop((x0, 0, x1, rgba.height))
        bb = p.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        pieces.append(p.crop(bb))
    gs0 = Image.open(ART / "gs_0.png").convert("RGBA")
    g = np.asarray(gs0)
    gys = np.nonzero((g[..., 3] > 24).any(axis=1))[0]
    ref_h = float(gys.max() - gys.min() + 1)
    grx, gry = rose_centre(g)
    refp = pieces[ref_idx]
    k = ref_h / refp.height
    # ground line: bottom of the reference pose; rose of the reference pose pairs with gs_0's rose
    scaled = []
    for p in pieces:
        scaled.append(p.resize((max(1, round(p.width * k)), max(1, round(p.height * k))), Image.LANCZOS))
    rr = rose_centre(np.asarray(scaled[ref_idx]))
    for name, p in zip(names, scaled):
        rc = rose_centre(np.asarray(p))
        if rc is None:
            print("no rose in", name)
            return 2
        # canvas centre = gs_0's canvas centre; the rose sits where gs_0's rose sits relative to it
        dx = grx - gs0.width / 2.0
        left = rc[0] - dx          # picture pixels left of the canvas centre
        right = p.width - rc[0] + dx
        half = int(max(left, right, gs0.width / 2.0)) + PAD
        W = 2 * half
        canvas = Image.new("RGBA", (W, p.height), (0, 0, 0, 0))
        canvas.alpha_composite(p, (round(W / 2.0 + dx - rc[0]), 0))   # soles / lowest mark on the bottom edge
        canvas.save(ART / ("gm_%s.png" % name), optimize=True)
        print("%s: scale %.3f picture %dx%d canvas %dx%d rose %s" % (name, k, p.width, p.height, canvas.width, canvas.height, tuple(round(v) for v in rc)))
    print("gs_0 rose", (round(grx), round(gry)), "ref pose rose", tuple(round(v) for v in rr))
    return 0


if __name__ == "__main__":
    sys.exit(main())
