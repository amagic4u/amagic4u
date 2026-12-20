#!/usr/bin/env python3
"""Parts of the gardener seen from the seven in-between directions (22.5, 45, 67.5, 90, 112.5, 135, 157.5 degrees, turned
toward the viewer's right), one white-background sheet each: art/source/gardener_v2/rig_sheet_y<N>.png (1536 x 1024, the
same layout: row 1 head, back hair, torso; row 2 two sleeves, two forearms, two thighs; row 3 two boots, two shins).
Writes godot/assets/art/rig_y<N>_<part>.png and the "views" entries of godot/data/rig.json. Run make_gardener_rig_v4.py and
make_gardener_rig_views.py first (they write the side view, front/back and the json), then this. The watering can is the
side view's, resized and put into the near hand. Usage: python3 tools/make_gardener_rig_oblique.py"""
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_gardener_rig import components   # noqa: E402
from make_turntable import cut_background   # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source" / "gardener_v2"
OUT = ROOT / "godot" / "assets" / "art"
DATA = ROOT / "godot" / "data" / "rig.json"
STORE = 0.4
BODY_H = 232.0
YAWS = {"y22": 22.5, "y45": 45.0, "y67": 67.5, "y90": 90.0, "y112": 112.5, "y135": 135.0, "y157": 157.5}


def geometry_scale(parts: dict) -> float:
    top = min(parts[n]["box"][1] + parts[n]["offset"][1] for n in ("head", "boot_near", "boot_far"))
    bottom = max(parts[n]["box"][3] + parts[n]["offset"][1] for n in ("head", "boot_near", "boot_far"))
    return BODY_H / (bottom - top)


def classify(boxes, near_left: bool):
    top = sorted([b for b in boxes if (b[1] + b[3]) / 2 < 380], key=lambda b: b[0])
    mid = sorted([b for b in boxes if 380 <= (b[1] + b[3]) / 2 < 700], key=lambda b: (b[0] + b[2]) / 2)
    low = sorted([b for b in boxes if (b[1] + b[3]) / 2 >= 700], key=lambda b: (b[0] + b[2]) / 2)
    if len(top) != 3 or len(mid) != 6 or len(low) != 4:
        raise SystemExit("unexpected pieces: top %d mid %d low %d" % (len(top), len(mid), len(low)))
    found = {"head": top[0], "hair_back": top[1], "torso": top[2]}
    pairs = (("arm_%s_up", mid[0], mid[1]), ("arm_%s_fore", mid[2], mid[3]), ("thigh_%s", mid[4], mid[5]),
             ("boot_%s", low[0], low[1]), ("shin_%s", low[2], low[3]))
    for n, l, r in pairs:
        near, far = (l, r) if near_left else (r, l)
        found[n % "near"] = near
        found[n % "far"] = far
    return found


def process(view: str, yaw: float, side_parts: dict, factors: dict) -> dict:
    # the "near" arm is the one that carries the can, her left arm: the viewer's right while she faces us (like the front set),
    # the viewer's left once she faces away (like the back set), so the can does not hop across her body as she turns
    near_left = yaw > 95.0
    sheet = Image.open(SRC / f"rig_sheet_{view}.png")
    keyed = cut_background(sheet)
    alpha = np.asarray(keyed.getchannel("A")) > 40
    boxes = []
    for b in components(alpha):
        if b[3] - b[1] > 420 and b[0] > 900:   # a thigh and the shin under it that touch: cut at the emptiest row between them
            rows = alpha[b[1]:b[3], b[0]:b[2]].sum(axis=1)
            lo, hi = 200, (b[3] - b[1]) - 150
            cut = b[1] + lo + int(np.argmin(rows[lo:hi]))
            boxes += [(b[0], b[1], b[2], cut), (b[0], cut, b[2], b[3])]
        else:
            boxes.append(b)
    found = classify(boxes, near_left)
    parts, imgs = {}, {}
    for name, b in found.items():
        crop = keyed.crop(b)
        bb = crop.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        crop = crop.crop(bb)
        f = factors.get(name, 1.0)
        if abs(f - 1.0) > 0.002:   # scaled so this part is as big as the same part in the front set
            crop = crop.resize((max(1, round(crop.width * f)), max(1, round(crop.height * f))), Image.LANCZOS)
        box = [b[0] + bb[0], b[1] + bb[1], b[0] + bb[0] + crop.width, b[1] + bb[1] + crop.height]
        small = crop.resize((max(1, round(crop.width * STORE)), max(1, round(crop.height * STORE))), Image.LANCZOS)
        small.save(OUT / f"rig_{view}_{name}.png", optimize=True)
        parts[name] = {"box": box}
        imgs[name] = crop
    # blinking and smiling are not drawn in these views: the plain head stands in for both
    for extra in ("head_blink", "head_smile"):
        parts[extra] = {"box": list(parts["head"]["box"])}
        imgs[extra] = imgs["head"]
        imgs["head"].resize((max(1, round(imgs["head"].width * STORE)), max(1, round(imgs["head"].height * STORE))), Image.LANCZOS).save(OUT / f"rig_{view}_{extra}.png", optimize=True)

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

    spread = max(abs(float(np.cos(np.radians(yaw)))), 0.12)   # how far the two shoulders / hips sit apart across the picture
    asm = {}
    tb = box("torso")
    asm["torso"] = {"offset": [0, 0], "pivot": [round(fx("torso", (0.5, 0.6))[0]), round(fx("torso", (0.5, 0.6))[1])]}
    neck_torso = fx("torso", (0.5, 0.05))
    hb = box("head")
    neck_own = centroid("head", 0.93, 1.0)
    hoff = [round(neck_torso[0] - neck_own[0]), round(neck_torso[1] - (hb[3] - 12))]
    for n in ("head", "head_blink", "head_smile"):
        asm[n] = {"offset": hoff, "pivot": [round(neck_torso[0]), round(neck_torso[1])]}
    hair_anchor = [(hb[0] + hb[2]) / 2 + hoff[0], hb[1] + (hb[3] - hb[1]) * 0.45 + hoff[1]]
    hair_own = fx("hair_back", (0.5, 0.30))
    asm["hair_back"] = {"offset": [round(hair_anchor[0] - hair_own[0]), round(hair_anchor[1] - hair_own[1])], "pivot": [round(hair_anchor[0]), round(hair_anchor[1])]}
    for side in ("near", "far"):
        on_left = (side == "near") == near_left
        reach_x = 0.37 * spread * (1.0 if side == "near" else 0.7)   # the far shoulder is mostly hidden behind the body
        shoulder = fx("torso", (0.5 + (-1 if on_left else 1) * reach_x, 0.30))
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
        on_left = (side == "near") == near_left
        hip = [hip_cx + (-1 if on_left else 1) * tw * 0.20 * spread, hip_y]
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
    # the side view's watering can, resized to this sheet's scale and put into the near hand
    out = {}
    for n, p in parts.items():
        out[n] = {"box": p["box"], **asm[n]}
    u_view = geometry_scale(out)
    u_side = geometry_scale(side_parts)
    can_side = Image.open(OUT / "rig_can.png")
    ratio = u_side / u_view
    can = can_side.resize((max(1, round(can_side.width * ratio)), max(1, round(can_side.height * ratio))), Image.LANCZOS)
    can.save(OUT / f"rig_{view}_can.png", optimize=True)
    sc = side_parts["can"]
    sbx = sc["box"]
    hx = (sc["pivot"][0] - (sbx[0] + sc["offset"][0])) / (sbx[2] - sbx[0])
    hy = (sc["pivot"][1] - (sbx[1] + sc["offset"][1])) / (sbx[3] - sbx[1])
    cw, ch = can.width / STORE, can.height / STORE
    hand = centroid("arm_near_fore", 0.80, 1.0)
    f_off = asm["arm_near_fore"]["offset"]
    pivot = [hand[0] + f_off[0], hand[1] + f_off[1] - 6]
    out["can"] = {"box": [0, 0, round(cw), round(ch)], "offset": [round(pivot[0] - hx * cw), round(pivot[1] - hy * ch)], "pivot": [round(pivot[0]), round(pivot[1])]}
    return out


TRACKED = ["head", "hair_back", "torso", "arm_near_up", "arm_far_up", "arm_near_fore", "arm_far_fore", "thigh_near", "thigh_far", "shin_near", "shin_far", "boot_near", "boot_far"]


def heights(parts: dict) -> dict:
    u = geometry_scale(parts)
    return {n: (parts[n]["box"][3] - parts[n]["box"][1]) * u for n in TRACKED}


def main() -> None:
    data = json.loads(DATA.read_text())
    views = data.setdefault("views", {})
    ref = heights(views["front"]["parts"])   # the front set is the standard: every part is scaled to its height in units
    for v, yaw in YAWS.items():
        factors: dict = {}
        for it in range(5):
            out = process(v, yaw, data["parts"], factors)
            h = heights(out)
            for n in TRACKED:
                factors[n] = factors.get(n, 1.0) * ref[n] / h[n]
        out = process(v, yaw, data["parts"], factors)
        views[v] = {"parts": out, "yaw": yaw}
        print(v, "ok", {n: round(factors[n], 2) for n in ("head", "torso", "thigh_near", "boot_near")})
    DATA.write_text(json.dumps(data, indent=1))
    print("wrote", DATA)


if __name__ == "__main__":
    main()
