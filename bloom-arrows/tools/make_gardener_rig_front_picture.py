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


# the other directions: the whole upper body (chest, straps, sleeves AND both arms) is one painted piece, the arms do not swing
# (the full-body pictures show them overlapping the body in every direction; a rigid arm cannot slide over the straps)
OTHER_VIEWS = {   # view: (picture, drawn facing left -> mirror, yaw)
    "y22": ("turntable_front_hires.png:0.93", False, 22.5), "y45": ("turntable_45_hires.png", False, 45.0), "y67": ("turntable_67_hires.png", False, 67.5),
    "y90": ("turntable_90_hires.png", False, 90.0), "y112": ("turntable_112_hires.png", False, 112.5),
    "y135": ("turntable_135_hires_left.png", True, 135.0), "y157": ("turntable_157_hires_left.png", True, 157.5), "back": ("turntable_180_hires.png", False, 180.0),
}
TOP_FR, BOTTOM_FR, FADE_FR = 0.284, 0.66, 0.02
WAIST_FR = 0.55   # a little below the hip joint (0.49): the tops of the swinging thighs stay covered; below it only arms and hands are kept   # chest top, lower edge (below the hands) and the melt-out, as fractions of the figure's height


def rigid_view(data: dict, view: str, name: str, flip: bool, yaw: float) -> None:
    parts = data["views"][view]["parts"]
    scale_x = 1.0
    if ":" in name:
        name, sx = name.split(":")
        scale_x = float(sx)
    img = Image.open(SRC.parent / name).convert("RGBA")
    if scale_x != 1.0:
        img = img.resize((round(img.width * scale_x), img.height), Image.LANCZOS)
    if flip:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    pic = cut_background(img)
    alpha = np.asarray(pic.getchannel("A")) > 40
    ys, xs = np.nonzero(alpha)
    ref_top, ref_h = int(ys.min()), int(ys.max() + 1 - ys.min())
    top = parts["head"]["box"][1] + parts["head"]["offset"][1]
    bottom = max(parts[n]["box"][3] + parts[n]["offset"][1] for n in ("boot_near", "boot_far"))
    k = (bottom - top) / ref_h
    tb = parts["torso"]["box"]
    tcx = (tb[0] + tb[2]) / 2 + parts["torso"]["offset"][0]
    # the picture's middle line: the middle of the trousers at hip height
    row = alpha[int(ref_top + ref_h * 0.60)]
    cx = float(np.nonzero(row)[0].mean())
    y0, y1 = int(ref_top + ref_h * TOP_FR), int(ref_top + ref_h * BOTTOM_FR)
    arr = np.asarray(pic).copy()
    yy = np.mgrid[0:arr.shape[0], 0:arr.shape[1]][0]
    # hair that hangs over the shoulders belongs to the head pieces. Hair lying on the blouse or skin stays (cutting it would leave
    # holes); hair farther than a few pixels from any body pixel (floating curls above the shoulder) is dropped
    hm = np.asarray(Image.fromarray((hair_mask(arr[..., :3]) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 127
    body = alpha & ~hm
    near_body = np.asarray(Image.fromarray((body * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 127
    alpha = alpha & ~(hm & ~near_body & (np.mgrid[0:alpha.shape[0], 0:alpha.shape[1]][0] < y0 + int(ref_h * 0.17)))
    a = np.where(alpha, 255, 0).astype(float)
    a[:y0] = 0
    a[y1:] = 0
    a *= np.clip((y1 - yy) / (ref_h * FADE_FR), 0.0, 1.0)
    # below the waist only the arms and hands stay in this piece: the trousers are the swinging leg pieces
    skin0 = skin_mask(arr[..., :3]) & alpha
    grown = np.asarray(Image.fromarray((skin0 * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 127
    notgreen = ~((arr[..., 1].astype(int) > arr[..., 0].astype(int) + 4) & (arr[..., 0] < 215))
    arm_px = (skin0 | (grown & alpha & notgreen))
    waist = ref_top + ref_h * WAIST_FR
    below = yy > waist
    cutfade = np.clip((waist + ref_h * 0.04 - yy) / (ref_h * 0.04), 0.0, 1.0)
    a = np.where(below & ~arm_px, a * cutfade, a)
    arr[..., 3] = a.astype(np.uint8)
    timg = Image.fromarray(arr)
    bb = timg.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    crop = timg.crop(bb)
    small = crop.resize((max(1, round(crop.width * k * STORE)), max(1, round(crop.height * k * STORE))), Image.LANCZOS)
    small.save(OUT / f"rig_{view}_torso.png", optimize=True)
    fx, fy = tcx + (bb[0] - cx) * k, top + (bb[1] - ref_top) * k
    old_pivot = parts["torso"]["pivot"]
    parts["torso"] = {"box": [round(fx, 1), round(fy, 1), round(fx + crop.width * k, 1), round(fy + crop.height * k, 1)], "offset": [0, 0], "pivot": old_pivot}
    # where the near hand is: the lowest skin of the near side in the lower part of the piece
    near_left = yaw > 95.0
    rgb = arr[..., :3]
    skin = skin_mask(rgb) & alpha
    skin[:int(ref_top + ref_h * 0.50)] = False
    skin[int(ref_top + ref_h * 0.625):] = False   # below this the skin is the cuff and the shins, not the hands
    skin[:, :] &= True
    sys_, sxs = np.nonzero(skin)
    if len(sxs) < 20:
        raise SystemExit("no hands found in %s" % view)
    mid = cx
    side_pick = sxs < mid if near_left else sxs >= mid
    if side_pick.sum() < 20:
        side_pick = np.ones_like(sxs, bool)
    hx_, hy_ = sxs[side_pick], sys_[side_pick]
    low = hy_ >= hy_.max() - 30
    hand_px = (float(hx_[low].mean()), float(hy_.max()) - 22.0)
    hand = [tcx + (hand_px[0] - cx) * k, top + (hand_px[1] - ref_top) * k]
    stub = Image.new("RGBA", (2, 2), (0, 0, 0, 0))
    for n in ("arm_near_up", "arm_near_fore", "arm_far_up", "arm_far_fore"):
        stub.save(OUT / f"rig_{view}_{n}.png")
        parts[n] = {"box": [round(hand[0] - 2, 1), round(hand[1] - 2, 1), round(hand[0] + 3, 1), round(hand[1] + 3, 1)], "offset": [0, 0], "pivot": [round(hand[0], 1), round(hand[1], 1)]}
    can = parts["can"]
    cw = can["box"][2] - can["box"][0]
    ch = can["box"][3] - can["box"][1]
    hx = (can["pivot"][0] - (can["box"][0] + can["offset"][0])) / cw
    hy = (can["pivot"][1] - (can["box"][1] + can["offset"][1])) / ch
    can["pivot"] = [round(hand[0], 1), round(hand[1], 1)]
    can["offset"] = [round(hand[0] - hx * cw - can["box"][0], 1), round(hand[1] - hy * ch - can["box"][1], 1)]
    data["views"][view]["rigid"] = True


def hair_mask(rgb: np.ndarray) -> np.ndarray:
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    return (r > 170) & (g > 60) & (g < 165) & (b < 120) & (r - g > 55)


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
    for view, (name, flip, yaw) in OTHER_VIEWS.items():
        rigid_view(data, view, name, flip, yaw)
    DATA.write_text(json.dumps(data, indent=1))
    print("front set rebuilt from the picture, k=%.3f; rigid upper bodies:" % k, list(OTHER_VIEWS))


if __name__ == "__main__":
    main()
