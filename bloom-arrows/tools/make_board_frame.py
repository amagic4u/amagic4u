#!/usr/bin/env python3
"""Cut the board frame out of the popup card (godot/assets/art/panel_popup.png) so the game board wears the same
wooden frame, copper corner caps, flowers and vines as the popup cards.
The cream parchment is flood-filled away, then the frame is split into 4 corner pieces (vegetation overhangs the bars)
and 4 plain bar strips that the game stretches. Every piece is stored at 2x with a light unsharp mask, so a phone that
shows it at about 1.2x has more pixels than it needs (crisp) instead of fewer (soft).
Output: godot/assets/art/board_f_{tl,tr,bl,br,top,bottom,left,right}.png. Geometry constants live in BoardView."""
import pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent
ART = ROOT / "godot/assets/art"
im = Image.open(ART / "panel_popup.png").convert("RGBA")
W, H = im.size
rgb = im.convert("RGB")
marked = rgb.copy()
sent = (1, 2, 3)
for x in range(110, W - 110, 40):   # seed the parchment on a grid of cream interior points
    for y in range(110, H - 80, 40):
        px = marked.getpixel((x, y))
        if px != sent and px[0] > 225 and px[1] > 215 and px[2] > 180:
            ImageDraw.floodfill(marked, (x, y), sent, thresh=26)
paper = np.all(np.asarray(marked) == np.array(sent), axis=-1)
a = np.asarray(im).copy()
alpha = a[..., 3].astype(int)
alpha[paper] = 0
g = paper.copy(); g[1:] |= paper[:-1]; g[:-1] |= paper[1:]; g[:, 1:] |= paper[:, :-1]; g[:, :-1] |= paper[:, 1:]
alpha[g & ~paper] = (alpha[g & ~paper] * 0.6).astype(int)   # soften the cut
r, gg, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
cream = (r > 205) & (gg > 195) & (b > 150) & (r - b < 70)
yy, xx = np.mgrid[0:H, 0:W]
keep = np.zeros((H, W), bool)   # the daisies and the small white flower must survive the speckle clean-up
for cx, cy in [(583, 66), (587, 375), (150, 385), (625, 305), (160, 27)]:
    keep |= ((xx - cx) ** 2 + (yy - cy) ** 2) <= 36 ** 2
edge_band = ((xx >= 55) & (xx <= 66)) | ((xx >= 604) & (xx <= 617)) | ((yy >= 62) & (yy <= 76) & ((xx < 195) | (xx > 475))) | ((yy >= 378) & (yy <= 388))
alpha[cream & (alpha > 0) & ~keep & edge_band] = 0   # leftover parchment right beside the bars
alpha[cream & (alpha > 0) & ~keep & (alpha < 200)] = 0
a[..., 3] = alpha.clip(0, 255)
clean = Image.fromarray(a.astype(np.uint8), "RGBA")
clean.save(ROOT / "art/source/board_frame_clean.png")

# (name, source box)  box = left, top, right, bottom in the 655x420 picture
PIECES = {
    "tl": (0, 0, 152, 126), "tr": (503, 0, 655, 126), "bl": (0, 294, 186, 420), "br": (500, 294, 655, 420),
    "top": (152, 36, 198, 64), "bottom": (200, 386, 500, 414), "left": (28, 135, 57, 290), "right": (615, 140, 644, 300),
}
for name, box in PIECES.items():
    c = clean.crop(box)
    c = c.resize((c.width * 2, c.height * 2), Image.LANCZOS)
    r_, g_, b_, al = c.split()
    sharp = Image.merge("RGB", (r_, g_, b_)).filter(ImageFilter.UnsharpMask(radius=1.2, percent=70, threshold=2))
    out = sharp.convert("RGBA")
    out.putalpha(al)
    out.save(ART / f"board_f_{name}.png", optimize=True)
    print(name, out.size)
