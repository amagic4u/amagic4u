#!/usr/bin/env python3
"""Cuts a walking-cycle sheet (N poses of the gardener side by side on a plain white background, one direction) into
godot/assets/art/gw_<view>_<n>.png, on the same canvas and scale as turn_<view>.png (see make_turntable.py).

  python3 tools/make_walk_frames.py <view 0-14> <sheet.png> [frames=4] [--mirror] [--ref=<turn_N>]

view: 0 front, 2 = 45, 3 = 67.5, 4 = 90 (faces the viewer's right), 5 = 112.5, 6 = 135, 7 = 157.5, 8 = back.
  (the other seven of 16 directions are mirrors at run time). Views 10-14 are the painted LEFT diagonals (10 = 45, 11 = 67.5, 12 = 112.5,
13 = 135, 14 = 157.5 degrees to the viewer's left): they have no turn_<view>, so give the matching right-hand picture with --ref=turn_2 / turn_3 / turn_5 / turn_6 / turn_7. --mirror: the sheet shows the girl facing LEFT.
  View 0 also writes view 1 (22.5 degrees): the front frames, 7 percent narrower, like turn_1.
The poses are found by the empty columns between them; if that does not give exactly `frames` pieces the sheet is cut in equal parts.
All frames share ONE scale (the standing picture's height is matched to the tallest frame), the torso stays on the
standing picture's middle line, and the lowest sole of the cycle sits on the bottom edge. Needs `python3 tools/make_turntable.py` first."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_turntable import cut_background, clean_feet   # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "godot" / "assets" / "art"
PAD = 8
MAX_FRAMES = 8


def segments(alpha: np.ndarray, n: int) -> list:
    cols = (alpha > 24).any(axis=0)
    segs, start = [], None
    for x, c in enumerate(cols):
        if c and start is None:
            start = x
        elif not c and start is not None:
            segs.append((start, x))
            start = None
    if start is not None:
        segs.append((start, len(cols)))
    segs = [s for s in segs if s[1] - s[0] > 12]
    if len(segs) == n:
        return segs
    w = alpha.shape[1]
    return [(round(w * i / n), round(w * (i + 1) / n)) for i in range(n)]


def torso_centre(alpha: np.ndarray) -> float:
    ys = np.nonzero((alpha > 24).any(axis=1))[0]
    top, bot = int(ys.min()), int(ys.max())
    band = alpha[top: top + int((bot - top) * 0.40)] > 24   # hat and head: they barely move, unlike arms and the can
    xs = np.nonzero(band.any(axis=0))[0]
    return (xs.min() + xs.max()) / 2.0


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    mirror = "--mirror" in sys.argv
    ref_name = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--ref=")), "turn_%s" % (args[0] if args else "0"))
    if len(args) < 2:
        print(__doc__)
        return 1
    view = int(args[0])
    n = int(args[2]) if len(args) > 2 else 4
    if not 2 <= n <= MAX_FRAMES:
        print("frames must be 2 ... %d" % MAX_FRAMES)
        return 1
    sheet = Image.open(args[1]).convert("RGBA")   # keep a real alpha channel if the sheet has one
    if mirror:
        sheet = sheet.transpose(Image.FLIP_LEFT_RIGHT)
    rgba = clean_feet(cut_background(sheet.convert("RGBA")))
    alpha = np.asarray(rgba.getchannel("A"))
    segs = segments(alpha, n)
    if mirror:
        segs = list(reversed(segs))   # the flipped sheet reads right to left: keep the cycle order as drawn
    ref = Image.open(ART / (ref_name + ".png")).convert("RGBA")
    ref_a = np.asarray(ref.getchannel("A"))
    ry = np.nonzero((ref_a > 24).any(axis=1))[0]
    ref_h = int(ry.max() - ry.min() + 1)
    ref_cx = torso_centre(ref_a)
    crops = []
    for (x0, x1) in segs:
        piece = rgba.crop((x0, 0, x1, rgba.height))
        bb = piece.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        crops.append(piece.crop(bb))
    # one scale for all: the tallest frame (lifted foot included) is as tall as the standing picture
    tall = max(c.height for c in crops)
    k = ref_h / float(tall)
    scaled = []
    for img in crops:
        cx = torso_centre(np.asarray(img.getchannel("A")))
        scaled.append((img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS), cx * k))
    # the canvas is as tall as turn_<view> (so the picture is drawn at the same scale) and wide enough for the widest stride
    half = max(max(cx, im.width - cx) for im, cx in scaled)
    width = max(ref.width, int(2 * half) + 2 * PAD)
    width += width % 2
    out_frames = []
    for im2, cx in scaled:
        full = Image.new("RGBA", (width, ref.height), (0, 0, 0, 0))
        x = round(width / 2 - cx)
        full.paste(im2, (x, ref.height - im2.height), im2)
        out_frames.append(full)
    for old in ART.glob("gw_%d_*.png" % view):
        old.unlink()
    for i, f in enumerate(out_frames):
        f.save(ART / ("gw_%d_%d.png" % (view, i)), optimize=True)
    if view == 0:
        for old in ART.glob("gw_1_*.png"):
            old.unlink()
        for i, f in enumerate(out_frames):
            narrow = f.resize((round(f.width * 0.93), f.height), Image.LANCZOS)
            full = Image.new("RGBA", f.size, (0, 0, 0, 0))
            full.alpha_composite(narrow, ((f.width - narrow.width) // 2, 0))
            full.save(ART / ("gw_1_%d.png" % i), optimize=True)
    print("view %d: %d frames, scale %.3f, canvas %dx%d" % (view, len(out_frames), k, out_frames[0].width, ref.height))
    return 0


if __name__ == "__main__":
    sys.exit(main())
