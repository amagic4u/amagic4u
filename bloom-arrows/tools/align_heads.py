#!/usr/bin/env python3
"""Keeps her head still while she walks. In some painted cycles the head jumps sideways from frame to frame (view 3: +-28 px), because the
frames were centred on their bounding boxes (arms, ribbon and flowers move those). Run after normalise_sizes.py:  python3 tools/align_heads.py [view ...]

Every walking frame of a view is moved sideways so that the centre of the straw hat (colour mask, upper part of the picture) sits where it does on average
over the cycle; the standing picture follows the passing frame (frame 1). Idempotent. Frames only move horizontally, never vertically (feet stay on the ground)."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"
MAX_SHIFT = 40
MIN_SHIFT = 2   # smaller differences are painting noise


def hat_x(img: Image.Image) -> float:
    a = np.asarray(img.convert("RGBA"))
    r, g, b, al = [a[..., i].astype(int) for i in range(4)]
    m = (al > 200) & (r > 225) & (g > 190) & (b > 110) & (b < 205) & (r - b > 40) & (g > b + 25)
    m[int(a.shape[0] * 0.4):] = False
    xs = np.nonzero(m)[1]
    return float(xs.mean()) - a.shape[1] / 2.0


def shifted(img: Image.Image, dx: int, width: int) -> Image.Image:
    out = Image.new("RGBA", (width, img.height), (0, 0, 0, 0))
    out.paste(img, ((width - img.width) // 2 + dx, 0))
    return out


def main() -> None:
    views = [int(a) for a in sys.argv[1:]] or list(range(1, 16))
    for v in views:
        paths = [ART / ("gw_%d_%d.png" % (v, i)) for i in range(sum(1 for _ in ART.glob("gw_%d_*.png" % v)))]
        if not all(p.exists() for p in paths):
            continue
        frames = [Image.open(p).convert("RGBA") for p in paths]
        xs = [hat_x(f) for f in frames]
        mean = sum(xs) / len(xs)
        moves = [max(-MAX_SHIFT, min(MAX_SHIFT, round(mean - x))) for x in xs]
        moves = [m if abs(m) >= MIN_SHIFT else 0 for m in moves]
        if not any(moves):
            print("view %2d: head already steady" % v)
            continue
        width = max(f.width for f in frames) + 2 * max(abs(m) for m in moves)
        width += width % 2
        new = [shifted(f, m, width) for f, m in zip(frames, moves)]
        for p, n in zip(paths, new):
            n.save(p, optimize=True)
        if v != 0:   # gs_0 is the reference standing picture
            new[1].save(ART / ("gs_%d.png" % v), optimize=True)
        print("view %2d: head moved %s px (spread %d -> %d)" % (v, moves, max(xs) - min(xs), max(hat_x(n) for n in new) - min(hat_x(n) for n in new)))


if __name__ == "__main__":
    main()
