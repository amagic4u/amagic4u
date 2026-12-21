#!/usr/bin/env python3
"""Keeps the painted watering can from jumping about. The can sits in a different place in every painted frame
(it swings with the arm, and the standing pictures were drawn by another run). Run LAST, ONCE per regenerated view, after make_walk_frames.py / import_sprite_set.py:  python3 tools/stabilise_can.py [view ...]

For every view:
  1. the can (grey, unsaturated pixels) is located in each walking frame; each frame is moved sideways by -WEIGHT times how far
     its can is from the cycle's mean, so the can's swing is split between the can and the body (the body sways a little instead).
     Feet stay on the ground line: frames only move horizontally.
  2. the standing picture: if its can is on the other side than in the walking frames (the hand differs), the passing frame
     (feet together) becomes the standing picture; otherwise it is moved the same way towards the walking mean.
Running it again only corrects what is left (it converges). The canvas is widened so nothing is cut off."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "godot" / "assets" / "art"
WEIGHT = 0.5        # share of the can's offset that moves the body instead
SWAP_AT = 30        # standing can farther than this (px) from the walking mean sideways: use the passing frame
MARGIN = 40         # extra canvas on each side
MAX_SHIFT = 25      # a frame never moves more than this (px): the head and hat flower must not jump either


def can_x(img: Image.Image):
    a = np.asarray(img.convert("RGBA")).astype(int)
    rgb, al = a[..., :3], a[..., 3] > 40
    mx, mn = rgb.max(axis=2), rgb.min(axis=2)
    low = np.zeros_like(al)
    low[int(img.height * 0.38):] = True   # below the head: the hat's white daisy is not the can
    m = al & low & ((mx - mn) < 40) & (mx > 120)   # silver, incl. its bright highlights
    ys, xs = np.nonzero(m)
    if len(xs) < 200:
        return None
    return float(xs.mean()) - img.width / 2.0


def shifted(img: Image.Image, dx: int, width: int) -> Image.Image:
    out = Image.new("RGBA", (width, img.height), (0, 0, 0, 0))
    out.paste(img, ((width - img.width) // 2 + dx, 0))   # no mask: RGBA copied as it is (a mask would darken the soft edges)
    return out


def main() -> int:
    only = [int(a) for a in sys.argv[1:]]   # optional: only these views (after regenerating just one view)
    for v in (only or range(10)):
        paths = [ART / ("gw_%d_%d.png" % (v, i)) for i in range(8) if (ART / ("gw_%d_%d.png" % (v, i))).exists()]
        if len(paths) < 2:
            continue
        frames = [Image.open(p).convert("RGBA") for p in paths]
        xs = [can_x(f) for f in frames]
        if any(x is None for x in xs):
            print("view %d: can not found in every frame, skipped" % v)
            continue
        mean = sum(xs) / len(xs)
        width = max(f.width for f in frames) + 2 * MARGIN
        width += width % 2
        new = []
        for f, x in zip(frames, xs):
            dx = max(-MAX_SHIFT, min(MAX_SHIFT, round(-WEIGHT * (x - mean))))
            new.append(shifted(f, dx, width))
        spread_before = max(xs) - min(xs)
        after = [can_x(n) for n in new]
        spread_after = max(after) - min(after)
        for p, n in zip(paths, new):
            n.save(p, optimize=True)
        # standing = the passing frame of the same cycle (feet together): same hat flower and same hand and can as the walk, no switch when she starts to move
        new[1].save(ART / ("gs_%d.png" % v), optimize=True)
        note = ", standing = passing frame"
        if v == 0:   # 22.5 degrees: the front picture, 7 percent narrower
            front = new[1]
            narrow = front.resize((round(front.width * 0.93), front.height), Image.LANCZOS)
            one = Image.new("RGBA", front.size, (0, 0, 0, 0))
            one.alpha_composite(narrow, ((front.width - narrow.width) // 2, 0))
            one.save(ART / "gs_1.png", optimize=True)
        print("view %d: can swing %d -> %d px%s" % (v, spread_before, spread_after, note))
    return 0


if __name__ == "__main__":
    sys.exit(main())
