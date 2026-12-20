#!/usr/bin/env python3
"""Last step of the gardener rig pipeline: makes every direction as wide as the front picture says she is.
Heights were matched to the front set already; here the WIDTHS are matched to the full-body pictures
(art/source/gardener_v2/turntable_*_hires.png): hat and hair, shoulders and sleeves, trousers. Each group of parts is
stretched sideways (and spread apart or together about the body's middle line) until the assembled standing silhouette is
as wide as the reference at the same heights; the watering can is left out. The in-between 22.5 degrees has no full-body
picture, it takes the mean of the front and the 45 degree factors.
Run after make_gardener_rig_v4.py, make_gardener_rig_views.py and make_gardener_rig_oblique.py (it edits their output in
place; they rewrite it from scratch, so running the whole chain again never stacks the factors).
Usage: python3 tools/make_gardener_rig_widths.py"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source" / "gardener_v2"
OUT = ROOT / "godot" / "assets" / "art"
DATA = ROOT / "godot" / "data" / "rig.json"
BODY_H = 232.0
H = 464   # silhouette height in pixels (2 px per unit)

REFS = {"front": ("turntable_front_hires.png", False), "y45": ("turntable_45_hires.png", False), "y67": ("turntable_67_hires.png", False),
        "y90": ("turntable_90_hires.png", False), "y112": ("turntable_112_hires.png", False), "y135": ("turntable_135_hires_left.png", True),
        "y157": ("turntable_157_hires_left.png", True), "back": ("turntable_180_hires.png", False)}
GROUPS = {
    "head": ("head", "head_blink", "head_smile", "hair_back"),
    "upper": ("torso",),
    "arms": ("arm_near_up", "arm_far_up"),   # the sleeves keep their size (they are the puffed part); only the shoulders move apart
    "lower": ("thigh_near", "thigh_far", "shin_near", "shin_far"),
}
FOLLOW = {"arms": ("arm_near_fore", "arm_far_fore", "can"), "lower": ("boot_near", "boot_far")}   # moved with the group, not stretched
ROWS = {"head": (0.08, 0.12), "arms": (0.24, 0.26), "lower": (0.78, 0.82)}
FIXED = {"upper": 1.12}   # the belly is not fitted (the arms hang in the same rows)
LIMITS = {"head": (1.0, 1.3), "arms": (1.0, 1.9), "lower": (1.0, 1.3)}   # only ever wider: the parts are cut a little thin; the in-between pictures differ a lot in noise


def ref_mask(view: str) -> np.ndarray:
    name, flip = REFS[view]
    a = np.asarray(Image.open(SRC / name).convert("RGB")).astype(int)
    m = a.sum(axis=2) < 735
    ys, xs = np.nonzero(m)
    m = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    img = Image.fromarray((m * 255).astype(np.uint8)).resize((round(m.shape[1] * H / m.shape[0]), H), Image.BILINEAR)
    if flip:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    return np.asarray(img) > 127


def geometry(parts: dict):
    ns = ("head", "boot_near", "boot_far")
    top = min(parts[n]["box"][1] + parts[n]["offset"][1] for n in ns)
    bottom = max(parts[n]["box"][3] + parts[n]["offset"][1] for n in ns)
    return BODY_H / (bottom - top), top


def rig_mask(parts: dict, imgs: dict) -> np.ndarray:
    u, top = geometry(parts)
    s = H / BODY_H
    width = 1400
    canvas = np.zeros((H + 40, width), bool)
    tb = parts["torso"]["box"]
    tcx = (tb[0] + tb[2]) / 2
    for n, p in parts.items():
        if n in ("can", "head_blink", "head_smile"):
            continue
        a = np.asarray(imgs[n].getchannel("A")) > 40
        bx, (ox, oy) = p["box"], p["offset"]
        w = (bx[2] - bx[0]) * u * s
        h = (bx[3] - bx[1]) * u * s
        m = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((max(1, round(w)), max(1, round(h))), Image.BILINEAR)) > 127
        x = int(width / 2 + (bx[0] + ox - tcx) * u * s)
        y = int((bx[1] + oy - top) * u * s)
        ys = slice(max(y, 0), min(y + m.shape[0], canvas.shape[0]))
        xs = slice(max(x, 0), min(x + m.shape[1], width))
        canvas[ys, xs] |= m[ys.start - y:ys.stop - y, xs.start - x:xs.stop - x]
    return canvas[:H]


def row_width(mask: np.ndarray, fr: float) -> float:
    v = []
    for y in range(int(H * fr) - 3, int(H * fr) + 4):
        x = np.nonzero(mask[y])[0]
        if len(x):
            v.append(x.max() - x.min() + 1)
    return float(np.mean(v)) / H * BODY_H if v else 0.0


def stretched(parts: dict, imgs: dict, factors: dict):
    """New parts/images with each group stretched by factors[group] about its own centre and spread about the torso's middle line."""
    np_ = json.loads(json.dumps(parts))
    ni = dict(imgs)
    tb = parts["torso"]["box"]
    tcx = (tb[0] + tb[2]) / 2 + parts["torso"]["offset"][0]
    for g, names in GROUPS.items():
        r = factors[g] if g != "arms" else 1.0   # arms: spread only
        rs = factors[g]
        for n in names:
            if n not in np_:
                continue
            p = np_[n]
            bx, ox = p["box"], p["offset"][0]
            cxa = (bx[0] + bx[2]) / 2 + ox
            im = imgs[n]
            w = max(1, round(im.width * r))
            ni[n] = im.resize((w, im.height), Image.LANCZOS)
            nw = ni[n].width * (bx[2] - bx[0]) / im.width
            shift = (rs - 1.0) * (cxa - tcx) if g != "head" else 0.0
            p["box"] = [cxa - nw / 2 - ox, bx[1], cxa - nw / 2 - ox + nw, bx[3]]
            p["offset"][0] = ox + shift
            if "pivot" in p:
                p["pivot"][0] = cxa + (p["pivot"][0] - cxa) * r + shift
    for g, names in FOLLOW.items():
        r = factors[g]
        for n in names:
            if n not in np_:
                continue
            p = np_[n]
            cxa = (p["box"][0] + p["box"][2]) / 2 + p["offset"][0]
            shift = (r - 1.0) * (cxa - tcx)
            p["offset"][0] += shift
            if "pivot" in p:
                p["pivot"][0] += shift
    return np_, ni


def fit(view: str, parts: dict, imgs: dict) -> dict:
    ref = ref_mask(view)
    factors = {g: FIXED.get(g, 1.0) for g in GROUPS}
    for _ in range(6):
        cur_p, cur_i = stretched(parts, imgs, factors)
        rig = rig_mask(cur_p, cur_i)
        for g, rows in ROWS.items():
            a = np.mean([row_width(ref, f) for f in rows])
            b = np.mean([row_width(rig, f) for f in rows])
            if b > 1.0:
                factors[g] = float(np.clip(factors[g] * (a / b) ** 0.8, *LIMITS[g]))
    return factors


def main() -> None:
    data = json.loads(DATA.read_text())
    store = data["store"]
    all_f = {}
    views = data["views"]
    for v in views:
        if v in REFS:
            parts = views[v]["parts"]
            imgs = {n: Image.open(OUT / f"rig_{v}_{n}.png").convert("RGBA") for n in parts if (OUT / f"rig_{v}_{n}.png").exists()}
            all_f[v] = fit(v, parts, imgs)
            print(v, {g: round(f, 2) for g, f in all_f[v].items()})
    mean = {g: float(np.mean([f[g] for f in all_f.values()])) for g in GROUPS}
    for v in all_f:   # the picture of one direction is noisy: pull each fit halfway to the mean of all directions
        all_f[v] = {g: (FIXED[g] if g in FIXED else 0.5 * all_f[v][g] + 0.5 * mean[g]) for g in GROUPS}
    all_f["y22"] = {g: (all_f["front"][g] + all_f["y45"][g]) / 2 for g in GROUPS}
    import math
    yaws = {k: v["yaw"] for k, v in views.items() if "yaw" in v}
    for v, yw in yaws.items():   # the shoulders' spread follows the turn smoothly: full at the front/back, none at the side
        base = all_f["front"]["arms"] if yw <= 90 else all_f["back"]["arms"]
        all_f[v]["arms"] = 1.0 + (base - 1.0) * abs(math.cos(math.radians(yw)))
    print("y22", {g: round(f, 2) for g, f in all_f["y22"].items()})
    for v, f in all_f.items():
        factors = dict(f)
        if v == "front" or views[v].get("rigid"):   # chest, sleeves and arms come straight from the picture (make_gardener_rig_front_picture.py)
            factors["upper"] = 1.0
            factors["arms"] = 1.0
        parts = views[v]["parts"]
        imgs = {n: Image.open(OUT / f"rig_{v}_{n}.png").convert("RGBA") for n in parts if (OUT / f"rig_{v}_{n}.png").exists()}
        new_p, new_i = stretched(parts, imgs, factors)
        for n, im in new_i.items():
            if im is not imgs[n]:
                im.save(OUT / f"rig_{v}_{n}.png", optimize=True)
        for n, p in new_p.items():
            p["box"] = [round(x, 1) for x in p["box"]]
            p["offset"] = [round(x, 1) for x in p["offset"]]
            if "pivot" in p:
                p["pivot"] = [round(x, 1) for x in p["pivot"]]
        views[v]["parts"] = new_p
    DATA.write_text(json.dumps(data, indent=1))
    print("wrote", DATA)


if __name__ == "__main__":
    main()
