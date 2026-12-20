#!/usr/bin/env python3
"""Front and back view parts of the gardener from two one-piece sheets (art/source/gardener_v2/rig_sheet_front.png and
rig_sheet_back.png, 1536 x 1024, magenta background): godot/assets/art/rig_<view>_<part>.png and the "views" entry of
godot/data/rig.json (same part format as the side view). Run make_gardener_rig_v4.py first (it writes the side view and
the json), then this.
"near" = the hand that carries the can: the viewer's right in the front view, the viewer's left in the back view.
Usage: python3 tools/make_gardener_rig_views.py"""
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_gardener_rig import key, components   # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source" / "gardener_v2"
OUT = ROOT / "godot" / "assets" / "art"
DATA = ROOT / "godot" / "data" / "rig.json"
STORE = 0.4
LEG_SQUASH = 0.9   # thigh and shin a little shorter: these sheets drew longer legs than the in-between sheets, and the legs must not change length when she turns
FRONT_HEADS_SPLIT = 432   # the two front heads touch on the sheet: cut between them here
HANDLE_X = {"front": 0.37, "back": 0.58}   # where the can's carrying handle sits across the picture
VIEWS = {"front": "near_right", "back": "near_left"}


def blobs(path: Path, view: str):
    keyed = key(Image.open(path).convert("RGB"))
    alpha = np.asarray(keyed.getchannel("A")) > 40
    out = components(alpha)
    if view == "front":   # split the merged pair of heads
        merged = [b for b in out if b[0] < 100 and b[2] > 700 and b[1] < 100]
        if merged:
            b = merged[0]
            out.remove(b)
            out += [(b[0], b[1], FRONT_HEADS_SPLIT, b[3]), (FRONT_HEADS_SPLIT, b[1], b[2], b[3])]
    return keyed, out


def classify(view: str, boxes):
    """part name -> blob box, by where the blob sits on the (shared) sheet layout"""
    near_right = VIEWS[view] == "near_right"
    top = sorted([b for b in boxes if (b[1] + b[3]) / 2 < 380], key=lambda b: b[0])
    found = {"head": top[0]}
    if view == "front":
        found["head_blink"] = top[1]
        found["hair_back"] = top[2]
    else:
        found["hair_back"] = top[1]
    row = lambda lo, hi: sorted([b for b in boxes if lo <= (b[1] + b[3]) / 2 < hi], key=lambda b: (b[0] + b[2]) / 2)   # noqa: E731
    mid = row(380, 700)   # torso, 2 sleeves, 2 forearms, 2 thighs
    found["torso"] = mid[0]
    sl, sr = mid[1], mid[2]
    fl, fr = mid[3], mid[4]
    tl, tr = mid[5], mid[6]
    for n, l, r in (("arm_%s_up", sl, sr), ("arm_%s_fore", fl, fr), ("thigh_%s", tl, tr)):
        near, far = (r, l) if near_right else (l, r)
        found[n % "near"] = near
        found[n % "far"] = far
    low = row(700, 1024)   # 2 shins, 2 boots, can
    for n, l, r in (("shin_%s", low[0], low[1]), ("boot_%s", low[2], low[3])):
        near, far = (r, l) if near_right else (l, r)
        found[n % "near"] = near
        found[n % "far"] = far
    found["can"] = low[4]
    return found


def process(view: str) -> dict:
    keyed, boxes = blobs(SRC / f"rig_sheet_{view}.png", view)
    found = classify(view, boxes)
    parts = {}
    imgs = {}
    for name, b in found.items():
        crop = keyed.crop(b)
        bb = crop.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        crop = crop.crop(bb)
        if name.startswith(("thigh_", "shin_")):
            crop = crop.resize((crop.width, round(crop.height * LEG_SQUASH)), Image.LANCZOS)
        box = [b[0] + bb[0], b[1] + bb[1], b[0] + bb[0] + crop.width, b[1] + bb[1] + crop.height]
        small = crop.resize((max(1, round(crop.width * STORE)), max(1, round(crop.height * STORE))), Image.LANCZOS)
        small.save(OUT / f"rig_{view}_{name}.png", optimize=True)
        parts[name] = {"box": box}
        imgs[name] = crop
    if view == "back":   # the back view has no second head: a blink is not visible from behind
        parts["head_blink"] = {"box": list(parts["head"]["box"])}
        imgs["head_blink"] = imgs["head"]
        imgs["head"].resize((max(1, round(imgs["head"].width * STORE)), max(1, round(imgs["head"].height * STORE))), Image.LANCZOS).save(OUT / "rig_back_head_blink.png", optimize=True)

    def box(n):
        return parts[n]["box"]

    def fx(n, fr):
        b = box(n)
        return [b[0] + (b[2] - b[0]) * fr[0], b[1] + (b[3] - b[1]) * fr[1]]

    def centroid(n, y0, y1):
        a = np.asarray(imgs[n].getchannel("A")) > 40
        h = a.shape[0]
        ys, xs = np.nonzero(a[int(h * y0):int(h * y1)])
        b = box(n)
        return [b[0] + xs.mean(), b[1] + int(h * y0) + ys.mean()]

    asm = {}
    tb = box("torso")
    asm["torso"] = {"offset": [0, 0], "pivot": [round(fx("torso", (0.5, 0.6))[0]), round(fx("torso", (0.5, 0.6))[1])]}
    neck_torso = fx("torso", (0.5, 0.05))
    hb = box("head")
    neck_own = centroid("head", 0.93, 1.0)
    hoff = [round(neck_torso[0] - neck_own[0]), round(neck_torso[1] - (hb[3] - 12))]
    for n in ("head", "head_blink"):
        asm[n] = {"offset": hoff, "pivot": [round(neck_torso[0]), round(neck_torso[1])]}
    hair_anchor = [(hb[0] + hb[2]) / 2 + hoff[0], hb[1] + (hb[3] - hb[1]) * 0.45 + hoff[1]]
    hair_own = fx("hair_back", (0.5, 0.30))
    asm["hair_back"] = {"offset": [round(hair_anchor[0] - hair_own[0]), round(hair_anchor[1] - hair_own[1])], "pivot": [round(hair_anchor[0]), round(hair_anchor[1])]}
    left_is_far = VIEWS[view] == "near_right"
    for side in ("near", "far"):
        on_left = (side == "far") == left_is_far   # far = the left one in the front view
        shoulder = fx("torso", (0.19 if on_left else 0.81, 0.30))   # in from the very edge: the arms hang from the shoulders, not from the coat hanger
        up, fo = f"arm_{side}_up", f"arm_{side}_fore"
        sleeve = fx(up, (0.5, 0.35))
        u_off = [round(shoulder[0] - sleeve[0]), round(shoulder[1] - sleeve[1])]
        ub = box(up)
        elbow = [(ub[0] + ub[2]) / 2 + u_off[0], ub[3] - 14 + u_off[1]]
        el_own = centroid(fo, 0.0, 0.12)
        f_off = [round(elbow[0] - el_own[0]), round(elbow[1] - el_own[1])]
        asm[up] = {"offset": u_off, "pivot": [round(shoulder[0]), round(shoulder[1])]}
        asm[fo] = {"offset": f_off, "pivot": [round(elbow[0]), round(elbow[1])]}
    hip_y = tb[3] - (tb[3] - tb[1]) * 0.12
    hip_cx = (tb[0] + tb[2]) / 2
    tw = tb[2] - tb[0]
    for side in ("near", "far"):
        on_left = (side == "far") == left_is_far
        hip = [hip_cx + (-1 if on_left else 1) * tw * 0.20, hip_y]
        t, sh, bo = box("thigh_" + side), box("shin_" + side), box("boot_" + side)
        tcx = (t[0] + t[2]) / 2
        g_off = [round(hip[0] - tcx), round(hip[1] - (t[1] + 14))]
        asm["thigh_" + side] = {"offset": g_off, "pivot": [round(hip[0]), round(hip[1])]}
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
    handle_top = fx("can", (HANDLE_X[view], 0.06))
    asm["can"] = {"offset": [round(hand_asm[0] - handle_top[0]), round(hand_asm[1] - handle_top[1])], "pivot": [round(hand_asm[0]), round(hand_asm[1])]}
    out = {}
    for n, p in parts.items():
        out[n] = {"box": p["box"], **asm[n]}
        print(view, n, p["box"])
    return out


def main() -> None:
    data = json.loads(DATA.read_text())
    data["views"] = {v: {"parts": process(v)} for v in VIEWS}
    DATA.write_text(json.dumps(data, indent=1))
    print("wrote", DATA)


if __name__ == "__main__":
    main()
