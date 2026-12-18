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
SHEET = ROOT / "art" / "source" / "gardener_v2" / "rig_sheet.png"
OUT = ROOT / "godot" / "assets" / "art"
DATA = ROOT / "godot" / "data" / "rig.json"
STORE = 0.4   # stored picture size relative to the sheet
CORNER = (1.0, 1.0)   # no tool logo on the ChatGPT sheet (a corner of the sheet would be masked out here)

# which component is which part: (x range, y range) of its box centre, in sheet pixels (1536 x 1024 ChatGPT sheet)
PART_RULES = {
    "head": ((0, 450), (0, 460)),
    "torso": ((600, 760), (0, 500)),
    "arm_far": ((800, 930), (0, 500)),
    "arm_near": ((950, 1200), (0, 500)),
    "leg_far": ((0, 300), (460, 1024)),
    "leg_near": ((300, 640), (460, 1024)),
    "can": ((500, 900), (520, 760)),
}
# assembled body (sheet coordinates): torso stays put; the others move so the joints meet.
ASSEMBLY = {
    "torso": {"offset": [0, 0], "pivot": [652, 280]},
    "head": {"offset": [290, -247], "pivot": [642, 105]},        # neck bottom meets the torso's neck stub
    "arm_near": {"offset": [-435, 25], "pivot": [610, 200]},     # shoulder = centre of the puff sleeve on the torso
    "arm_far": {"offset": [-222, 10], "pivot": [640, 190]},
    "leg_near": {"offset": [180, -44], "pivot": [645, 410]},     # hip, inside the torso's lower half
    "leg_far": {"offset": [470, -44], "pivot": [645, 410]},
    "can": {"offset": [0, 0], "pivot": [0, 0]},                  # filled in below: hangs from the near hand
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
    # the can hangs from the near hand: its handle top sits on the palm at the end of the near arm
    ab = parts["arm_near"]["box"]
    cb = parts["can"]["box"]
    hand = [ab[2] - 45, ab[3] - 60]   # palm, assembled below with the arm's offset
    a_off = ASSEMBLY["arm_near"]["offset"]
    hand_asm = [hand[0] + a_off[0], hand[1] + a_off[1]]
    handle_top = [(cb[0] + cb[2]) / 2 - 60, cb[1] + 6]
    ASSEMBLY["can"]["offset"] = [round(hand_asm[0] - handle_top[0]), round(hand_asm[1] - handle_top[1])]
    ASSEMBLY["can"]["pivot"] = [ASSEMBLY["arm_near"]["pivot"][0], ASSEMBLY["arm_near"]["pivot"][1]]
    for name in parts:
        parts[name].update(ASSEMBLY[name])
    DATA.parent.mkdir(exist_ok=True)
    DATA.write_text(json.dumps({"store": STORE, "parts": parts}, indent=1))
    print("wrote", DATA)


if __name__ == "__main__":
    main()
