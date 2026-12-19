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
        box = [(b[0] + bb[0]) * f, (b[1] + bb[1]) * f, (b[0] + bb[2]) * f, (b[1] + bb[3]) * f]
        small = crop.resize((max(1, round(crop.width * f * STORE)), max(1, round(crop.height * f * STORE))), Image.LANCZOS)
        small.save(OUT / f"rig_{name}.png", optimize=True)
        parts[name] = {"box": [round(v) for v in box]}
        print(name, parts[name]["box"], small.size)
    hb = parts["head"]["box"]
    hw, hh = hb[2] - hb[0], hb[3] - hb[1]
    rb = parts["hair_back"]["box"]
    tb = parts["hat_ribbon"]["box"]
    return {
        "hair_anchor": [hb[0] + hw * 0.30, hb[1] + hh * 0.52], "hair_own": [(rb[0] + rb[2]) / 2 + 20, rb[1] + (rb[3] - rb[1]) * 0.22],
        "ribbon_anchor": [hb[0] + hw * 0.30, hb[1] + hh * 0.40], "ribbon_own": [tb[0] + (tb[2] - tb[0]) * 0.12, tb[1] + (tb[3] - tb[1]) * 0.30],
    }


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
    head_extra = cut_sheet_c(parts, tb_ref=parts["torso"]["box"])
    tb = parts["torso"]["box"]
    hb = parts["head"]["box"]
    asm = {"torso": {"offset": [0, 0], "pivot": [round((tb[0] + tb[2]) / 2), round(tb[1] + (tb[3] - tb[1]) * 0.6)]}}
    # head: its neck stub meets the torso's neck opening
    neck_head = [hb[0] + (hb[2] - hb[0]) * 0.52, hb[3] - 14]   # bottom of the neck stub
    neck_torso = [tb[0] + (tb[2] - tb[0]) * 0.55, tb[1] + 26]
    asm["head"] = {"offset": [round(neck_torso[0] - neck_head[0]), round(neck_torso[1] - neck_head[1])], "pivot": [round(neck_torso[0]), round(neck_torso[1])]}
    # back hair hangs from the back of the skull, the ribbon tail from the hat band's knot (both ride on the head)
    for n, anchor_part, anchor_own in (("hair_back", head_extra["hair_anchor"], head_extra["hair_own"]), ("hat_ribbon", head_extra["ribbon_anchor"], head_extra["ribbon_own"])):
        hoff = asm["head"]["offset"]
        want = [anchor_part[0] + hoff[0], anchor_part[1] + hoff[1]]
        asm[n] = {"offset": [round(want[0] - anchor_own[0]), round(want[1] - anchor_own[1])], "pivot": [round(want[0]), round(want[1])]}
    # arms: the puff sleeve centre sits on the torso's sleeve stub
    sleeve_torso = [tb[0] + (tb[2] - tb[0]) * 0.22, tb[1] + 110]
    for n in ("arm_near", "arm_far"):
        ab = parts[n]["box"]
        sleeve = [ab[0] + (ab[2] - ab[0]) * 0.40, ab[1] + 80]
        off = [round(sleeve_torso[0] - sleeve[0]), round(sleeve_torso[1] - sleeve[1]) + (0 if n == "arm_near" else 10)]
        asm[n] = {"offset": off, "pivot": [round(sleeve_torso[0]), round(sleeve_torso[1])]}
    # legs: thigh top at the hips, knee at the thigh's lower end, ankle at the shin's lower end
    hip = [tb[0] + (tb[2] - tb[0]) * 0.52, tb[3] - 28]
    for side, dx in (("near", 0.0), ("far", 14.0)):
        t, sh, bo = parts["thigh_" + side]["box"], parts["shin_" + side]["box"], parts["boot_" + side]["box"]
        tcx = (t[0] + t[2]) / 2
        g_off = [round(hip[0] + dx - tcx), round(hip[1] - (t[1] + 14))]
        asm["thigh_" + side] = {"offset": g_off, "pivot": [round(hip[0] + dx), round(hip[1])]}
        # the shin hangs from the thigh's lower end, boot continues the shin (they were one picture)
        shin_off = [g_off[0], g_off[1] + 14]
        asm["shin_" + side] = {"offset": shin_off, "pivot": [round((t[0] + t[2]) / 2 + g_off[0]), round(t[3] + g_off[1] - 16)]}
        asm["boot_" + side] = {"offset": shin_off, "pivot": [round((sh[0] + sh[2]) / 2 + shin_off[0]), round(sh[3] + shin_off[1] - 14)]}
    # the can hangs from the near hand: its handle top sits on the palm at the end of the near arm
    ab = parts["arm_near"]["box"]
    cb = parts["can"]["box"]
    hand = [ab[2] - 45, ab[3] - 60]
    a_off = asm["arm_near"]["offset"]
    hand_asm = [hand[0] + a_off[0], hand[1] + a_off[1]]
    handle_top = [(cb[0] + cb[2]) / 2 - 50, cb[1] + 6]
    asm["can"] = {"offset": [round(hand_asm[0] - handle_top[0]), round(hand_asm[1] - handle_top[1])], "pivot": list(asm["arm_near"]["pivot"])}
    for name in parts:
        parts[name].update(asm[name])
    DATA.parent.mkdir(exist_ok=True)
    DATA.write_text(json.dumps({"store": STORE, "parts": parts}, indent=1))
    print("wrote", DATA)


if __name__ == "__main__":
    main()
