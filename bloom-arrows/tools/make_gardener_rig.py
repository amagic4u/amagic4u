#!/usr/bin/env python3
"""Cut-out rig parts for the gardener: art/source/gardener_v2/rig_sheet.png (body parts laid out apart on a magenta
background, profile facing right) -> godot/assets/art/rig_<part>.png + godot/data/rig.json.
rig.json holds, in the sheet's own pixel coordinates: each part's trimmed box (`box`), where it sits when the body is
put together (`offset` added to the box position) and the joint it turns about (`pivot`, in assembled coordinates).
To use another sheet (e.g. a new generation) change SHEET, the PART_RULES below if the layout differs, and ASSEMBLY.
Usage: python3 tools/make_gardener_rig.py"""
import json
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SHEET = ROOT / "art" / "source" / "gardener_v2" / "rig_sheet_v3.png"
OUT = ROOT / "godot" / "assets" / "art"
DATA = ROOT / "godot" / "data" / "rig.json"
SHEET_B = ROOT / "art" / "source" / "gardener_v2" / "sheet_b_arms.png"   # two-piece arms (upper with sleeve, forearm with hand) and the can
SHEET_FACES = ROOT / "art" / "source" / "gardener_v2" / "sheet_faces.png"   # the head three times: open smile, blink, closed smile
SHEET_TORSO = ROOT / "art" / "source" / "gardener_v2" / "sheet_torso_profile.png"   # torso in true side profile
TORSO_STRETCH = 1.3   # the profile torso came out slim: a little wider so it carries the big chibi head
LEG_STRETCH = 1.3   # thigh and shin are drawn longer so the legs match the long trousers of the standing picture
HAIR_SCALE = 0.85   # back hair and ribbon follow the smaller head
FACE_SCALE = 0.85   # faces sheet to main sheet scale [estimate, tuned by eye]
SHEET_C = ROOT / "art" / "source" / "gardener_v2" / "sheet_c_head.png"   # head with short front hair, back hair, hat ribbon (+ a torso for scale)
STORE = 0.4   # stored picture size relative to the sheet
CORNER = (1.0, 1.0)   # no tool logo on the ChatGPT sheet (a corner of the sheet would be masked out here)
SHIN_BOOT_Y = 847   # sheet row where the shin's bare ankle ends and the boot starts (one blob on the sheet)

# which component is which part: (x range, y range) of its box centre, in sheet pixels (1536 x 1024 ChatGPT sheet)
PART_RULES = {
    "head": ((0, 620), (0, 500)),
    "torso": ((620, 980), (0, 500)),
    "arm_near": ((1000, 1230), (0, 500)),
    "arm_far": ((1230, 1536), (0, 500)),
    "thigh_near": ((300, 620), (460, 640)),
    "thigh_far": ((620, 900), (460, 640)),
    "low_near": ((300, 620), (640, 1024)),   # shin and boot together, split at SHIN_BOOT_Y
    "low_far": ((620, 900), (640, 1024)),
    "can": ((900, 1400), (560, 900)),
}
def key(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    d = np.sqrt((255 - r) ** 2 + g ** 2 + (255 - b) ** 2)
    alpha = np.clip((d - 70.0) / 70.0, 0.0, 1.0)
    spill = np.clip(np.minimum(r, b) - g, 0, None) * (1.0 - alpha) * 0.9
    r2 = np.where(alpha < 1.0, r - spill, r)
    b2 = np.where(alpha < 1.0, b - spill, b)
    out = np.dstack([r2, g, b2, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(out, "RGBA")
    im.putalpha(im.getchannel("A").filter(ImageFilter.MinFilter(3)))
    return im


def components(mask: np.ndarray, step: int = 4):
    """Connected blobs of a boolean mask, found on a coarse grid (parts of one piece touch within a few pixels)."""
    small = mask[::step, ::step]
    h, w = small.shape
    grown = small.copy()
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            grown |= np.roll(np.roll(small, dy, 0), dx, 1)
    seen = np.zeros_like(grown, bool)
    out = []
    for y in range(h):
        for x in range(w):
            if grown[y, x] and not seen[y, x]:
                q = deque([(y, x)])
                seen[y, x] = True
                ys, xs = [], []
                while q:
                    cy, cx = q.popleft()
                    ys.append(cy)
                    xs.append(cx)
                    for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                        if 0 <= ny < h and 0 <= nx < w and grown[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            q.append((ny, nx))
                if len(ys) > 60:
                    out.append((min(xs) * step, min(ys) * step, (max(xs) + 1) * step, (max(ys) + 1) * step))
    return out


def cut_sheet_c(parts: dict, tb_ref: list) -> dict:
    """Head (short front hair), back hair and hat ribbon from sheet C, scaled so its torso matches the main sheet's torso.
    Replaces parts["head"]; adds parts["hair_back"], parts["hat_ribbon"]. Returns the attachment points (assembled sheet px)."""
    keyed = key(Image.open(SHEET_C).convert("RGB"))
    boxes = components(np.asarray(keyed.getchannel("A")) > 40)
    rules = {"head": ((0, 900), (0, 540)), "torso": ((0, 900), (540, 1100)), "hair_back": ((800, 1536), (0, 660)), "hat_ribbon": ((800, 1536), (660, 1024))}
    found = {}
    for b in boxes:
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        for name, (xr, yr) in rules.items():
            if xr[0] <= cx < xr[1] and yr[0] <= cy < yr[1] and name not in found:
                found[name] = b
                break
    if len(found) != 4:
        raise SystemExit(f"sheet C parts not found: {found}")
    f = (tb_ref[3] - tb_ref[1]) / (found["torso"][3] - found["torso"][1])
    for name in ("head", "hair_back", "hat_ribbon"):
        b = found[name]
        crop = keyed.crop(b)
        bb = crop.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        crop = crop.crop(bb)
        k = f * HAIR_SCALE
        box = [(b[0] + bb[0]) * f, (b[1] + bb[1]) * f, (b[0] + bb[0]) * f + crop.width * k, (b[1] + bb[1]) * f + crop.height * k]
        small = crop.resize((max(1, round(crop.width * k * STORE)), max(1, round(crop.height * k * STORE))), Image.LANCZOS)
        small.save(OUT / f"rig_{name}.png", optimize=True)
        parts[name] = {"box": [round(v) for v in box]}
        print(name, parts[name]["box"], small.size)
    return head_anchors(parts)


def head_anchors(parts: dict) -> dict:
    hb = parts["head"]["box"]
    hw, hh = hb[2] - hb[0], hb[3] - hb[1]
    rb = parts["hair_back"]["box"]
    tb = parts["hat_ribbon"]["box"]
    return {
        "hair_anchor": [hb[0] + hw * 0.30, hb[1] + hh * 0.52], "hair_own": [(rb[0] + rb[2]) / 2 + 20, rb[1] + (rb[3] - rb[1]) * 0.22],
        "ribbon_anchor": [hb[0] + hw * 0.30, hb[1] + hh * 0.40], "ribbon_own": [tb[0] + (tb[2] - tb[0]) * 0.12, tb[1] + (tb[3] - tb[1]) * 0.30],
    }


def cut_faces(parts: dict) -> None:
    """The head from sheet_faces.png in three faces cut with one common box (so they swap without a jump):
    head = open smile, head_blink, head_smile. Replaces the head of sheet C."""
    keyed = key(Image.open(SHEET_FACES).convert("RGB"))
    bands = [(0, 518), (518, 1020), (1020, 1536)]
    first = keyed.crop((bands[0][0], 0, bands[0][1], keyed.height))
    bb = first.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    for (x0, x1), name in zip(bands, ("head", "head_blink", "head_smile")):
        crop = keyed.crop((x0, 0, x1, keyed.height)).crop(bb)
        small = crop.resize((max(1, round(crop.width * FACE_SCALE * STORE)), max(1, round(crop.height * FACE_SCALE * STORE))), Image.LANCZOS)
        small.save(OUT / f"rig_{name}.png", optimize=True)
        parts[name] = {"box": [round(v * FACE_SCALE) for v in (x0 + bb[0], bb[1], x0 + bb[2], bb[3])]}
        print(name, parts[name]["box"], small.size)
    # all three faces share the first one's box position, the others only differ in the picture
    for n in ("head_blink", "head_smile"):
        parts[n]["box"] = list(parts["head"]["box"])


def cut_torso(parts: dict) -> None:
    """The side-profile torso, scaled to the height of the torso it replaces and set on the same spot."""
    old = parts["torso"]["box"]
    keyed = key(Image.open(SHEET_TORSO).convert("RGB"))
    bb = keyed.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    crop = keyed.crop(bb)
    k = (old[3] - old[1]) / crop.height
    small = crop.resize((max(1, round(crop.width * k * STORE * TORSO_STRETCH)), max(1, round(crop.height * k * STORE))), Image.LANCZOS)
    small.save(OUT / "rig_torso.png", optimize=True)
    cx = (old[0] + old[2]) / 2
    w = crop.width * k * TORSO_STRETCH
    parts["torso"]["box"] = [round(cx - w / 2), old[1], round(cx + w / 2), old[3]]
    print("torso", parts["torso"]["box"], small.size)


def cut_sheet_b(parts: dict, tb_ref: list) -> None:
    """Arms in two pieces and the can from sheet B, scaled so its torso matches the main sheet's torso.
    Removes the one-piece arms; adds arm_<side>_up, arm_<side>_fore, and replaces can."""
    keyed = key(Image.open(SHEET_B).convert("RGB"))
    boxes = components(np.asarray(keyed.getchannel("A")) > 40)
    rules = {"torso": ((0, 500), (0, 1100)), "arm_near_up": ((500, 740), (100, 520)), "arm_far_up": ((740, 1000), (100, 520)),
             "arm_near_fore": ((500, 740), (520, 900)), "arm_far_fore": ((740, 1000), (520, 900)), "can": ((1000, 1536), (250, 700))}
    found = {}
    for b in boxes:
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        for name, (xr, yr) in rules.items():
            if xr[0] <= cx < xr[1] and yr[0] <= cy < yr[1] and name not in found:
                found[name] = b
                break
    if len(found) != len(rules):
        raise SystemExit(f"sheet B parts not found: {found}")
    f = (tb_ref[3] - tb_ref[1]) / (found["torso"][3] - found["torso"][1])
    parts.pop("arm_near", None)
    parts.pop("arm_far", None)
    for name in rules:
        if name == "torso":
            continue
        b = found[name]
        crop = keyed.crop(b)
        bb = crop.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        crop = crop.crop(bb)
        k = f * (0.82 if name == "can" else 1.0)   # the can was drawn large: it should look like a small one
        box = [(b[0] + bb[0]) * f, (b[1] + bb[1]) * f, (b[0] + bb[0]) * f + crop.width * k, (b[1] + bb[1]) * f + crop.height * k]
        small = crop.resize((max(1, round(crop.width * k * STORE)), max(1, round(crop.height * k * STORE))), Image.LANCZOS)
        small.save(OUT / f"rig_{name}.png", optimize=True)
        parts[name] = {"box": [round(v) for v in box]}
        print(name, parts[name]["box"], small.size)


def stretch_legs(parts: dict) -> dict:
    """Thigh and shin pictures are stretched lengthwise by LEG_STRETCH (rewrites the stored pictures and boxes).
    Returns how much lower the boots must sit per side."""
    extra = {}
    for side in ("near", "far"):
        for part in ("thigh", "shin"):
            n = f"{part}_{side}"
            path = OUT / f"rig_{n}.png"
            im = Image.open(path)
            h = max(1, round(im.height * LEG_STRETCH))
            im.resize((im.width, h), Image.LANCZOS).save(path, optimize=True)
            b = parts[n]["box"]
            new_h = (b[3] - b[1]) * LEG_STRETCH
            if part == "shin":
                extra[side] = round(new_h - (b[3] - b[1]))
            parts[n]["box"] = [b[0], b[1], b[2], round(b[1] + new_h)]
    return extra


def main() -> None:
    sheet = Image.open(SHEET).convert("RGB")
    w0, h0 = sheet.size
    sheet.paste((255, 0, 255), (int(w0 * CORNER[0]), int(h0 * CORNER[1]), w0, h0))
    keyed = key(sheet)
    alpha = np.asarray(keyed.getchannel("A")) > 40
    boxes = components(alpha)
    found = {}
    for b in boxes:
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        for name, (xr, yr) in PART_RULES.items():
            if xr[0] <= cx < xr[1] and yr[0] <= cy < yr[1] and name not in found:
                found[name] = b
                break
    missing = [n for n in PART_RULES if n not in found]
    if missing:
        raise SystemExit(f"parts not found on the sheet: {missing}; blobs: {boxes}")
    for side in ("near", "far"):   # shin and boot are one blob: cut it at the ankle
        b = found.pop("low_" + side)
        found["shin_" + side] = [b[0], b[1], b[2], SHIN_BOOT_Y]
        found["boot_" + side] = [b[0], SHIN_BOOT_Y, b[2], b[3]]
    parts = {}
    for name, b in found.items():
        crop = keyed.crop(b)
        bb = crop.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        crop = crop.crop(bb)
        box = [b[0] + bb[0], b[1] + bb[1], b[0] + bb[2], b[1] + bb[3]]
        small = crop.resize((max(1, round(crop.width * STORE)), max(1, round(crop.height * STORE))), Image.LANCZOS)
        small.save(OUT / f"rig_{name}.png", optimize=True)
        parts[name] = {"box": box}
        print(name, box, small.size)
    cut_sheet_b(parts, tb_ref=parts["torso"]["box"])
    head_extra = cut_sheet_c(parts, tb_ref=parts["torso"]["box"])
    cut_faces(parts)
    head_extra = head_anchors(parts)
    cut_torso(parts)
    leg_extra = stretch_legs(parts)
    tb = parts["torso"]["box"]
    hb = parts["head"]["box"]
    asm = {"torso": {"offset": [0, 0], "pivot": [round((tb[0] + tb[2]) / 2), round(tb[1] + (tb[3] - tb[1]) * 0.6)]}}
    # head: its neck stub meets the torso's neck opening
    neck_head = [hb[0] + (hb[2] - hb[0]) * 0.52, hb[3] - 14]   # bottom of the neck stub
    neck_torso = [tb[0] + (tb[2] - tb[0]) * 0.51, tb[1] + (tb[3] - tb[1]) * 0.05]
    asm["head"] = {"offset": [round(neck_torso[0] - neck_head[0]), round(neck_torso[1] - neck_head[1])], "pivot": [round(neck_torso[0]), round(neck_torso[1])]}
    asm["head_blink"] = dict(asm["head"])   # same spot: the faces only swap pictures
    asm["head_smile"] = dict(asm["head"])
    # back hair hangs from the back of the skull, the ribbon tail from the hat band's knot (both ride on the head)
    for n, anchor_part, anchor_own in (("hair_back", head_extra["hair_anchor"], head_extra["hair_own"]), ("hat_ribbon", head_extra["ribbon_anchor"], head_extra["ribbon_own"])):
        hoff = asm["head"]["offset"]
        want = [anchor_part[0] + hoff[0], anchor_part[1] + hoff[1]]
        asm[n] = {"offset": [round(want[0] - anchor_own[0]), round(want[1] - anchor_own[1])], "pivot": [round(want[0]), round(want[1])]}
    # arms: the puff sleeve centre sits on the torso's sleeve stub
    sleeve_torso = [tb[0] + (tb[2] - tb[0]) * 0.39, tb[1] + (tb[3] - tb[1]) * 0.23]
    for side, dy in (("near", 0), ("far", 10)):
        ub, fb = parts[f"arm_{side}_up"]["box"], parts[f"arm_{side}_fore"]["box"]
        sleeve = [ub[0] + (ub[2] - ub[0]) * 0.5, ub[1] + (ub[3] - ub[1]) * 0.30]
        u_off = [round(sleeve_torso[0] - sleeve[0]), round(sleeve_torso[1] - sleeve[1]) + dy]
        elbow = [(ub[0] + ub[2]) / 2 + u_off[0], ub[3] - 12 + u_off[1]]   # where the bare upper arm ends, assembled
        f_off = [round(elbow[0] - (fb[0] + fb[2]) / 2), round(elbow[1] - (fb[1] + 12))]
        asm[f"arm_{side}_up"] = {"offset": u_off, "pivot": [round(sleeve_torso[0]), round(sleeve_torso[1]) + dy]}
        asm[f"arm_{side}_fore"] = {"offset": f_off, "pivot": [round(elbow[0]), round(elbow[1])]}
    # legs: thigh top at the hips, knee at the thigh's lower end, ankle at the shin's lower end
    hip = [tb[0] + (tb[2] - tb[0]) * 0.50, tb[3] - (tb[3] - tb[1]) * 0.07]
    for side, dx in (("near", 0.0), ("far", 14.0)):
        t, sh, bo = parts["thigh_" + side]["box"], parts["shin_" + side]["box"], parts["boot_" + side]["box"]
        tcx = (t[0] + t[2]) / 2
        g_off = [round(hip[0] + dx - tcx), round(hip[1] - (t[1] + 14))]
        asm["thigh_" + side] = {"offset": g_off, "pivot": [round(hip[0] + dx), round(hip[1])]}
        # the shin hangs from the thigh's lower end, boot continues the shin (they were one picture)
        shin_off = [g_off[0], g_off[1] + 14]
        asm["shin_" + side] = {"offset": shin_off, "pivot": [round((t[0] + t[2]) / 2 + g_off[0]), round(t[3] + g_off[1] - 16)]}
        asm["boot_" + side] = {"offset": [shin_off[0], shin_off[1] + leg_extra[side]], "pivot": [round((sh[0] + sh[2]) / 2 + shin_off[0]), round(sh[3] + shin_off[1] - 14)]}
    # the can hangs from the near hand: its carrying handle sits in the fist at the end of the near forearm
    fb = parts["arm_near_fore"]["box"]
    cb = parts["can"]["box"]
    f_off = asm["arm_near_fore"]["offset"]
    hand_asm = [fb[0] + (fb[2] - fb[0]) * 0.45 + f_off[0], fb[3] - (fb[3] - fb[1]) * 0.12 + f_off[1]]
    handle_top = [cb[0] + (cb[2] - cb[0]) * 0.38, cb[1] + (cb[3] - cb[1]) * 0.05]
    asm["can"] = {"offset": [round(hand_asm[0] - handle_top[0]), round(hand_asm[1] - handle_top[1])], "pivot": [round(hand_asm[0]), round(hand_asm[1])]}
    for name in parts:
        parts[name].update(asm[name])
    DATA.parent.mkdir(exist_ok=True)
    DATA.write_text(json.dumps({"store": STORE, "parts": parts}, indent=1))
    print("wrote", DATA)


if __name__ == "__main__":
    main()
