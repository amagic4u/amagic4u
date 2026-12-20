#!/usr/bin/env python3
"""Front set: chest, straps, bib, sleeves and arms are cut straight out of the full-body front picture
(art/source/gardener_v2/turntable_front_hires.png), so the front view shows exactly the painted outfit.
  torso     = neck to just below the belt WITH the puffed sleeves (one piece: sleeves and straps never slide over each other)
  arm_*_up  = the bare upper arm below the sleeve cuff (drawn BEHIND the torso, its top hidden under the sleeve)
  arm_*_fore= elbow to fingertips
The head, hair, legs, boots and the can stay as they are. Run after make_gardener_rig_views.py (and the oblique tool), before
make_gardener_rig_widths.py. Usage: python3 tools/make_gardener_rig_front_picture.py"""
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_turntable import cut_background   # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source" / "gardener_v2" / "turntable_front_hires.png"
OUT = ROOT / "godot" / "assets" / "art"
DATA = ROOT / "godot" / "data" / "rig.json"
STORE = 0.4
CX = 510.0   # the picture's middle line

# picture pixels (1024 x 1536)
TORSO_Y = (440, 905)        # collar/shoulder top down over the top of the trousers (the legs pieces overlap it)
ARM_UP_Y = (590, 812)       # top is filled with skin colour, hidden under the sleeve
ARM_FORE_Y = (800, 975)
SLEEVE_CUFF_Y = 658          # below this the skin at the sides belongs to the arms, not the torso
LEFT_X = (240, 430)          # the viewer's left arm window (far arm)
RIGHT_X = (590, 785)         # the viewer's right arm window (near arm: carries the can)


def skin_mask(rgb: np.ndarray) -> np.ndarray:
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    return (r > 200) & (g > 130) & (g < 242) & (b > 85) & (b < 215) & (r - b > 28) & (r >= g) & (g - b > 10)


def main() -> None:
    data = json.loads(DATA.read_text())
    front = data["views"]["front"]["parts"]
    top = front["head"]["box"][1] + front["head"]["offset"][1]
    bottom = max(front[n]["box"][3] + front[n]["offset"][1] for n in ("boot_near", "boot_far"))
    tb = front["torso"]["box"]
    tcx = (tb[0] + tb[2]) / 2 + front["torso"]["offset"][0]
    pic = cut_background(Image.open(SRC).convert("RGBA"))
    alpha = np.asarray(pic.getchannel("A")) > 40
    ys, _ = np.nonzero(alpha)
    ref_top, ref_h = int(ys.min()), int(ys.max() + 1 - ys.min())
    k = (bottom - top) / ref_h   # picture px -> rig frame px
    arr = np.asarray(pic).copy()
    rgb = arr[..., :3]
    skin = skin_mask(rgb) & alpha
    # the arm's painted outline is darker than its skin: grow the mask a few pixels over everything that is not trouser/boot green
    grown = np.asarray(Image.fromarray((skin * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 127
    notgreen = ~((rgb[..., 1].astype(int) > rgb[..., 0].astype(int) + 4) & (rgb[..., 0] < 215))
    skin_arm = (skin | (grown & alpha & notgreen))

    def to_frame(x, y):
        return [tcx + (x - CX) * k, top + (y - ref_top) * k]

    def put(name, img: Image.Image, x0, y0, piv):
        small = img.resize((max(1, round(img.width * k * STORE)), max(1, round(img.height * k * STORE))), Image.LANCZOS)
        small.save(OUT / f"rig_front_{name}.png", optimize=True)
        tl = to_frame(x0, y0)
        front[name] = {"box": [round(tl[0], 1), round(tl[1], 1), round(tl[0] + img.width * k, 1), round(tl[1] + img.height * k, 1)],
                       "offset": [0, 0], "pivot": [round(v, 1) for v in to_frame(*piv)]}

    # torso with sleeves: the side skin below the cuffs belongs to the arms
    t = arr.copy()
    t[..., 3] = np.where(alpha, 255, 0)
    yy, xx = np.mgrid[0:t.shape[0], 0:t.shape[1]]
    side_skin = skin_arm & (yy > SLEEVE_CUFF_Y) & ((xx < 360) | (xx > 665))
    t[..., 3] = np.where(side_skin, 0, t[..., 3])
    t[:TORSO_Y[0]] = 0
    t[TORSO_Y[1]:] = 0
    fade = np.clip((TORSO_Y[1] - yy) / 60.0, 0.0, 1.0)   # the lower edge melts into the trouser pieces under it
    t[..., 3] = (t[..., 3] * fade).astype(np.uint8)
    timg = Image.fromarray(t)
    bb = timg.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    old_pivot = front["torso"]["pivot"]
    put("torso", timg.crop(bb), bb[0], bb[1], (CX, 600))
    front["torso"]["pivot"] = old_pivot   # the body's turning point stays where the legs and head expect it

    ends = {}
    for side, (x0, x1) in (("far", LEFT_X), ("near", RIGHT_X)):
        # upper arm: skin below the cuff, topped up above it with skin colour (it is hidden under the sleeve)
        a = np.zeros_like(arr)
        win = np.zeros(alpha.shape, bool)
        win[ARM_UP_Y[0]:ARM_UP_Y[1], x0:x1] = True
        m = skin_arm & win
        m[:SLEEVE_CUFF_Y - 4] = False
        ysu, xsu = np.nonzero(m)
        if len(ysu) == 0:
            raise SystemExit("no skin found for the %s upper arm" % side)
        col = np.median(rgb[m], axis=0).astype(np.uint8)
        a[m] = np.concatenate([rgb[m], np.full((m.sum(), 1), 255, np.uint8)], axis=1)
        y_first = ysu.min()
        xs_first = xsu[ysu <= y_first + 3]
        for y in range(ARM_UP_Y[0], y_first):   # fill upward with the width of the first skin row
            a[y, xs_first.min():xs_first.max() + 1] = [*col, 255]
        up = Image.fromarray(a)
        bb = up.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        sh_x = (xs_first.min() + xs_first.max()) / 2
        put(f"arm_{side}_up", up.crop(bb), bb[0], bb[1], (sh_x, 600))
        # forearm and hand
        f = np.zeros_like(arr)
        win = np.zeros(alpha.shape, bool)
        win[ARM_FORE_Y[0]:ARM_FORE_Y[1], x0 - 10:x1 + 10] = True
        m = skin_arm & win
        yf, xf = np.nonzero(m)
        f[m] = np.concatenate([rgb[m], np.full((m.sum(), 1), 255, np.uint8)], axis=1)
        fi = Image.fromarray(f)
        bb = fi.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        el_x = float(xf[yf <= yf.min() + 6].mean())
        put(f"arm_{side}_fore", fi.crop(bb), bb[0], bb[1], (el_x, float(yf.min()) + 4))
        # the elbow joint sits at the forearm's top; the upper arm's pivot is the shoulder, so tie them: the upper arm piece
        # ends where the forearm starts (they overlap by a few rows)
        ends[side] = (el_x, float(yf.min()), float(yf.max()), float(xf[yf >= yf.max() - 25].mean()))

    # the can hangs from the near hand: same hold point in the can picture, new hand position
    can = front["can"]
    cw = can["box"][2] - can["box"][0]
    ch = can["box"][3] - can["box"][1]
    hx = (can["pivot"][0] - (can["box"][0] + can["offset"][0])) / cw
    hy = (can["pivot"][1] - (can["box"][1] + can["offset"][1])) / ch
    hand = to_frame(ends["near"][3], ends["near"][2] - 18)
    can["pivot"] = [round(hand[0], 1), round(hand[1], 1)]
    can["offset"] = [round(hand[0] - hx * cw - can["box"][0], 1), round(hand[1] - hy * ch - can["box"][1], 1)]
    DATA.write_text(json.dumps(data, indent=1))
    print("front set rebuilt from the picture, k=%.3f" % k)


if __name__ == "__main__":
    main()
