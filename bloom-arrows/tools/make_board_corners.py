#!/usr/bin/env python3
"""Cut the vine/flower corner decorations out of the popup panel (godot/assets/art/panel_popup.png) for the board frame.
The cream parchment is flood-filled away from the middle so only wood, vines and flowers stay.
Output: godot/assets/art/board_corner_{tl,tr,bl,br}.png (RGBA)."""
import pathlib
import numpy as np
from PIL import Image, ImageDraw
ART = pathlib.Path(__file__).resolve().parent.parent / "godot/assets/art"
im = Image.open(ART / "panel_popup.png").convert("RGBA")
W, H = im.size
rgb = im.convert("RGB")
marked = rgb.copy()
sent = (1, 2, 3)
# seed the parchment on a grid of interior points that are cream-coloured
for x in range(110, W - 110, 40):
    for y in range(110, H - 80, 40):
        px = marked.getpixel((x, y))
        if px != sent and px[0] > 225 and px[1] > 215 and px[2] > 180:
            ImageDraw.floodfill(marked, (x, y), sent, thresh=26)
paper = np.all(np.asarray(marked) == np.array(sent), axis=-1)
a = np.asarray(im).copy()
alpha = a[..., 3].astype(int)
alpha[paper] = 0
# soften the edge of the cut
edge = paper.copy()
g = edge.copy(); g[1:] |= edge[:-1]; g[:-1] |= edge[1:]; g[:, 1:] |= edge[:, :-1]; g[:, :-1] |= edge[:, 1:]
alpha[g & ~paper] = (alpha[g & ~paper] * 0.6).astype(int)
# stray cream speckles left by the cut (not the daisies)
r, g_, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
cream = (r > 205) & (g_ > 195) & (b > 150) & (r - b < 70)
yy, xx = np.mgrid[0:H, 0:W]
for cx, cy in [(583, 66), (587, 375), (150, 385), (625, 305), (160, 27)]:
    cream &= ((xx - cx) ** 2 + (yy - cy) ** 2) > 34 ** 2
alpha[cream & (alpha > 0)] = 0
a[..., 3] = alpha.clip(0, 255)
clean = Image.fromarray(a.astype(np.uint8), "RGBA")
clean.save(ART.parent.parent.parent / "art/source/board_frame_clean.png")
CW, CH = 122, 118   # compact corner clusters: flower/leaves/brackets only, no long tendrils
crops = {"tl": (0, 0), "tr": (W - CW, 0), "bl": (0, H - CH), "br": (W - CW, H - CH)}
for k, (x, y) in crops.items():
    c = np.asarray(clean.crop((x, y, x + CW, y + CH))).astype(float).copy()
    # feather the sides that face the board, so a cut vine fades out instead of ending in a hard edge
    fx = np.ones(CW); fy = np.ones(CH)
    ramp = 26
    for i in range(ramp):
        v = (i + 1) / ramp
        if k.endswith("l"): fx[CW - 1 - i] = min(fx[CW - 1 - i], v)
        else: fx[i] = min(fx[i], v)
        if k.startswith("t"): fy[CH - 1 - i] = min(fy[CH - 1 - i], v)
        else: fy[i] = min(fy[i], v)
    c[..., 3] *= np.outer(fy, fx)
    Image.fromarray(c.clip(0, 255).astype(np.uint8), "RGBA").save(ART / f"board_corner_{k}.png", optimize=True)
    print(k)
