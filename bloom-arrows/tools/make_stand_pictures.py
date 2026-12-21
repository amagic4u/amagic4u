#!/usr/bin/env python3
"""Cuts a standing-pose sheet (several views of the gardener side by side on plain white) into godot/assets/art/gs_<view>.png,
on the same canvas height and scale as turn_<view>.png and the walking frames gw_<view>_<n>.png (make_walk_frames.py).
The game draws gs_<view> for standing when it exists, turn_<view> otherwise.

  python3 tools/make_stand_pictures.py <sheet.png> <views, comma separated, left to right> [--mirror]
  e.g.  python3 tools/make_stand_pictures.py art/source/gardener_v2/stand_sheet_A.png 0,2,3

views: 0 front, 2 = 45, 3 = 67.5, 4 = 90 (faces the viewer's right), 5 = 112.5, 6 = 135, 7 = 157.5, 8 = back.
View 0 also writes view 1 (22.5 degrees): the front picture, 7 percent narrower, like turn_1 and gw_1_*.
Each picture is as tall as turn_<view>'s figure, centred on its hat and head (arms and the can do not shift it), soles on the bottom edge.
Needs `python3 tools/make_turntable.py` first."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_turntable import cut_background, clean_feet   # noqa: E402
from make_walk_frames import segments, torso_centre, PAD   # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "godot" / "assets" / "art"


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    mirror = "--mirror" in sys.argv
    if len(args) < 2:
        print(__doc__)
        return 1
    views = [int(v) for v in args[1].split(",")]
    sheet = Image.open(args[0]).convert("RGBA")   # keep a real alpha channel if the sheet has one
    if mirror:
        sheet = sheet.transpose(Image.FLIP_LEFT_RIGHT)
    rgba = clean_feet(cut_background(sheet.convert("RGBA")))
    alpha = np.asarray(rgba.getchannel("A"))
    segs = segments(alpha, len(views))
    if mirror:
        segs = list(reversed(segs))
    for view, (x0, x1) in zip(views, segs):
        piece = rgba.crop((x0, 0, x1, rgba.height))
        bb = piece.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        img = piece.crop(bb)
        ref = Image.open(ART / ("turn_%d.png" % view)).convert("RGBA")
        ry = np.nonzero((np.asarray(ref.getchannel("A")) > 24).any(axis=1))[0]
        k = float(ry.max() - ry.min() + 1) / img.height
        cx = torso_centre(np.asarray(img.getchannel("A"))) * k
        im2 = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
        width = max(ref.width, int(2 * max(cx, im2.width - cx)) + 2 * PAD)
        width += width % 2
        full = Image.new("RGBA", (width, ref.height), (0, 0, 0, 0))
        full.paste(im2, (round(width / 2 - cx), ref.height - im2.height), im2)
        full.save(ART / ("gs_%d.png" % view), optimize=True)
        print("view %d: scale %.3f, canvas %dx%d" % (view, k, width, ref.height))
        if view == 0:
            narrow = full.resize((round(full.width * 0.93), full.height), Image.LANCZOS)
            one = Image.new("RGBA", full.size, (0, 0, 0, 0))
            one.alpha_composite(narrow, ((full.width - narrow.width) // 2, 0))
            one.save(ART / "gs_1.png", optimize=True)
            print("view 1 (22.5 degrees): the front picture, narrower")
    return 0


if __name__ == "__main__":
    sys.exit(main())
