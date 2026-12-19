#!/usr/bin/env python3
"""Cut-out rig parts for the gardener from ONE sheet (art/source/gardener_v2/rig_sheet_v4.png, 1536 x 1024, magenta
background, profile facing right): every part comes from the same drawing, so the scales match.
Writes godot/assets/art/rig_<part>.png + godot/data/rig.json (same format as make_gardener_rig.py).
Blink: the eye of the head is painted over (skin + a lash line); head_smile is the plain head (no separate picture).
Usage: python3 tools/make_gardener_rig_v4.py"""
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_gardener_rig import key, components   # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SHEET = ROOT / "art" / "source" / "gardener_v2" / "rig_sheet_v4.png"
OUT = ROOT / "godot" / "assets" / "art"
DATA = ROOT / "godot" / "data" / "rig.json"
STORE = 0.4
FORE_TURN = 55.0   # the forearm is drawn pointing forward-down; it is turned clockwise so that it hangs
EYE = (366, 233)   # eye centre on the sheet (blink paint-over) [measured by eye]
SKIN_AT = (395, 250)
LEG_STRETCH = 1.3   # thigh and shin pictures drawn longer (lengthwise only)
OLD = ["rig_arm_near", "rig_arm_far"]

# (x range, y range) of the blob's centre -> part
RULES = {
    "head": ((0, 470), (0, 440)), "hair_back": ((470, 900), (0, 440)), "hat_ribbon": ((900, 1200), (0, 440)), "torso": ((1200, 1536), (0, 470)),
    "sleeve_near": ((0, 400), (430, 680)), "fore_near": ((200, 560), (480, 680)), "sleeve_far": ((560, 780), (430, 680)), "fore_far": ((770, 1100), (480, 680)),
    "can": ((1100, 1536), (480, 760)),
    "thigh_near": ((0, 220), (680, 1024)), "shin_near": ((220, 400), (700, 1024)), "boot_near": ((400, 620), (780, 1024)),
    "thigh_far": ((620, 780), (680, 1024)), "shin_far": ((780, 950), (700, 1024)), "boot_far": ((950, 1200), (780, 1024)),
}


def blink(sheet: Image.Image) -> Image.Image:
    """The head's eye painted shut: skin over the eye, a curved dark lash line."""
    im = sheet.copy()
    skin = im.getpixel(SKIN_AT)
    ov = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    ex, ey = EYE
    d.ellipse((ex - 27, ey - 31, ex + 27, ey + 31), fill=skin + (255,))
    ov = ov.filter(ImageFilter.GaussianBlur(2.5))
    im.paste(ov, (0, 0), ov)
    d = ImageDraw.Draw(im)
    d.arc((ex - 26, ey - 22, ex + 26, ey + 14), 20, 160, fill=(96, 52, 28), width=4)
    return im


def crop_part(keyed: Image.Image, b: tuple, rot: float = 0.0):
    crop = keyed.crop(b)
    if rot:
        crop = crop.rotate(-rot, Image.BICUBIC, expand=True)
    bb = crop.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    return crop.crop(bb)


def save(name: str, img: Image.Image) -> None:
    small = img.resize((max(1, round(img.width * STORE)), max(1, round(img.height * STORE))), Image.LANCZOS)
    small.save(OUT / f"rig_{name}.png", optimize=True)


def main() -> None:
    sheet = Image.open(SHEET).convert("RGB")
    keyed = key(sheet)
    boxes = components(np.asarray(keyed.getchannel("A")) > 40)
    found = {}
    for b in boxes:
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        for name, (xr, yr) in RULES.items():
            if xr[0] <= cx < xr[1] and yr[0] <= cy < yr[1] and name not in found:
                found[name] = b
                break
    missing = [n for n in RULES if n not in found]
    if missing:
        raise SystemExit(f"parts not found: {missing}; blobs {boxes}")
    parts = {}   # name -> {"box": [x0,y0,x1,y1] in sheet px (assembled later), "img": PIL}
    for name, b in found.items():
        rot = FORE_TURN if name.startswith("fore") else 0.0
        img = crop_part(keyed, b, rot)
        out_name = {"sleeve_near": "arm_near_up", "sleeve_far": "arm_far_up", "fore_near": "arm_near_fore", "fore_far": "arm_far_fore"}.get(name, name)
        if out_name.startswith(("thigh", "shin")):
            img = img.resize((img.width, round(img.height * LEG_STRETCH)), Image.LANCZOS)
        parts[out_name] = {"img": img, "src": b}
    # blinking head: same box, other picture
    blinked = crop_part(key(blink(sheet)), found["head"])
    parts["head_blink"] = {"img": blinked, "src": found["head"]}
    parts["head_smile"] = {"img": parts["head"]["img"], "src": found["head"]}
    # boxes: parts keep their size; position is given by assembly (offset), the box top-left is the sheet position of the trimmed picture
    for n, p in parts.items():
        b = p["src"]
        bb = (b[0] + (0 if n.startswith("arm_") and n.endswith("fore") else 0), b[1])
        w, h = p["img"].size
        if n.endswith("fore"):   # rotated pictures have no sheet position: they get a fresh box at the source centre
            cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
            p["box"] = [round(cx - w / 2), round(cy - h / 2), round(cx + w / 2), round(cy + h / 2)]
        else:
            tight = keyed.crop(b).getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
            p["box"] = [b[0] + tight[0], b[1] + tight[1], b[0] + tight[0] + w, b[1] + tight[1] + h]
    for n, p in parts.items():
        save(n, p["img"])
        print(n, p["box"], p["img"].size)
    for old in OLD:
        (OUT / f"{old}.png").unlink(missing_ok=True)

    def box(n):
        return parts[n]["box"]

    def fx(n, fr):   # point inside a part's box
        b = box(n)
        return [b[0] + (b[2] - b[0]) * fr[0], b[1] + (b[3] - b[1]) * fr[1]]

    def centroid(n, y0, y1):   # centre of the picture's opaque pixels between two row fractions
        a = np.asarray(parts[n]["img"].getchannel("A")) > 40
        h = a.shape[0]
        ys, xs = np.nonzero(a[int(h * y0):int(h * y1)])
        b = box(n)
        return [b[0] + xs.mean(), b[1] + int(h * y0) + ys.mean()]

    asm = {}
    tb = box("torso")
    asm["torso"] = {"offset": [0, 0], "pivot": [round(fx("torso", (0.5, 0.6))[0]), round(fx("torso", (0.5, 0.6))[1])]}
    neck_torso = fx("torso", (0.30, 0.07))
    neck_head = [box("head")[0] + (box("head")[2] - box("head")[0]) * 0.58, box("head")[3] - 12]
    hoff = [round(neck_torso[0] - neck_head[0]), round(neck_torso[1] - neck_head[1])]
    for n in ("head", "head_blink", "head_smile"):
        asm[n] = {"offset": hoff, "pivot": [round(neck_torso[0]), round(neck_torso[1])]}
    hb = box("head")
    hw, hh = hb[2] - hb[0], hb[3] - hb[1]
    for n, anchor, own in (("hair_back", [hb[0] + hw * 0.30, hb[1] + hh * 0.52], fx("hair_back", (0.5, 0.22))),
                           ("hat_ribbon", [hb[0] + hw * 0.30, hb[1] + hh * 0.40], fx("hat_ribbon", (0.85, 0.28)))):
        want = [anchor[0] + hoff[0], anchor[1] + hoff[1]]
        asm[n] = {"offset": [round(want[0] - own[0]), round(want[1] - own[1])], "pivot": [round(want[0]), round(want[1])]}
    shoulder = fx("torso", (0.20, 0.50))
    for side, dy in (("near", 0), ("far", 10)):
        up, fo = f"arm_{side}_up", f"arm_{side}_fore"
        sleeve = fx(up, (0.5, 0.35))
        u_off = [round(shoulder[0] - sleeve[0]), round(shoulder[1] - sleeve[1]) + dy]
        ub = box(up)
        elbow = [(ub[0] + ub[2]) / 2 + u_off[0], ub[3] - 14 + u_off[1]]
        el_own = centroid(fo, 0.0, 0.12)
        f_off = [round(elbow[0] - el_own[0]), round(elbow[1] - el_own[1])]
        asm[up] = {"offset": u_off, "pivot": [round(shoulder[0]), round(shoulder[1]) + dy]}
        asm[fo] = {"offset": f_off, "pivot": [round(elbow[0]), round(elbow[1])]}
    hip = fx("torso", (0.53, 0.88))
    for side, dx in (("near", 0.0), ("far", 14.0)):
        t, sh, bo = box("thigh_" + side), box("shin_" + side), box("boot_" + side)
        tcx = (t[0] + t[2]) / 2
        g_off = [round(hip[0] + dx - tcx), round(hip[1] - (t[1] + 14))]
        asm["thigh_" + side] = {"offset": g_off, "pivot": [round(hip[0] + dx), round(hip[1])]}
        knee = [tcx + g_off[0], t[3] + g_off[1] - 70]
        scx = (sh[0] + sh[2]) / 2
        s_off = [round(knee[0] - scx), round(knee[1] - (sh[1] + 26))]
        asm["shin_" + side] = {"offset": s_off, "pivot": [round(knee[0]), round(knee[1])]}
        ankle_own = centroid("shin_" + side, 0.88, 1.0)
        ankle = [ankle_own[0] + s_off[0], sh[3] + s_off[1] - 10]
        boot_own = centroid("boot_" + side, 0.0, 0.14)
        b_off = [round(ankle[0] - boot_own[0]), round(ankle[1] - (bo[1] + 8))]
        asm["boot_" + side] = {"offset": b_off, "pivot": [round(ankle[0]), round(ankle[1])]}
    hand = centroid("arm_near_fore", 0.80, 1.0)
    f_off = asm["arm_near_fore"]["offset"]
    hand_asm = [hand[0] + f_off[0], hand[1] + f_off[1] - 6]
    handle_top = fx("can", (0.38, 0.06))
    asm["can"] = {"offset": [round(hand_asm[0] - handle_top[0]), round(hand_asm[1] - handle_top[1])], "pivot": [round(hand_asm[0]), round(hand_asm[1])]}
    out = {}
    for n, p in parts.items():
        out[n] = {"box": p["box"], **asm[n]}
    DATA.parent.mkdir(exist_ok=True)
    DATA.write_text(json.dumps({"store": STORE, "parts": out}, indent=1))
    print("wrote", DATA)


if __name__ == "__main__":
    main()
