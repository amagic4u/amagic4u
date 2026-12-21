#!/usr/bin/env python3
"""Stopgap for a walking sheet whose painted can jumps from one side of the body to the other between frames (view 3, 67.5 degrees right:
frames 0 and 2 have the can behind the leg with the spout left, frames 1 and 3 in front with the spout right). The game then showed the can
flipping 100 px every quarter cycle. This keeps only the frames on the majority side and holds each for half a cycle: [a, a, b, b].
  python3 tools/hold_steady_can_frames.py <view> <frame a> <frame b>      e.g.  3 1 3
Replace it with a new sheet that keeps the can on one side (tools/make_walk_frames.py + stabilise_can.py + normalise_sizes.py + align_heads.py)."""
import sys
from pathlib import Path
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"
v, a, b = (int(x) for x in sys.argv[1:4])
fa, fb = (Image.open(ART / ("gw_%d_%d.png" % (v, i))).convert("RGBA") for i in (a, b))
w = max(fa.width, fb.width)
def widen(im):
    out = Image.new("RGBA", (w, im.height), (0, 0, 0, 0)); out.paste(im, ((w - im.width) // 2, 0)); return out
fa, fb = widen(fa), widen(fb)
for i, im in enumerate((fa, fa, fb, fb)):
    im.save(ART / ("gw_%d_%d.png" % (v, i)), optimize=True)
fa.save(ART / ("gs_%d.png" % v), optimize=True)
print("view %d: cycle is now frames %d, %d, %d, %d of the sheet" % (v, a, a, b, b))
