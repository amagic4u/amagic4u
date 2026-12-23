#!/usr/bin/env python3
"""Where are her two boots and her hips in every walking picture?  Writes data/mascot/walk_keys.json (read by src/ui/walk_mesh.gd).

Run from godot/:  python3 tools/measure_walk.py [overlay.png]
Needs numpy, Pillow, scipy. Run it again after any gw_* picture changes.

Per view: a = the boot that lands on frame 0 and carries her through the first half of the cycle, b = the other one (lands half way).
hat = [left, right, top] of the hat per picture (pictures that follow each other are fitted to the same hat, so it never pops); can = the watering can as a line.
A point is the middle of the boot, at its lowest row. Boots are found by colour; where one hides the other the point is read off the picture (MANUAL).
"""
import glob, json, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

ART = "assets/art/"
OUT = "data/mascot/walk_keys.json"
YAW = {0: 0, 1: 22.5, 2: 45, 3: 67.5, 4: 90, 5: 112.5, 6: 135, 7: 157.5, 8: 180, 14: 202.5, 13: 225, 12: 247.5, 9: 270, 11: 292.5, 10: 315, 15: 337.5}
MANUAL = {  # "view_frame": (a, b)
    "0_0": ((280, 644), (313, 584)), "0_1": ((255, 640), (313, 551)), "0_2": ((256, 643), (307, 557)), "0_3": ((245, 600), (301, 646)),
    "0_4": ((245, 584), (280, 657)), "0_5": ((250, 560), (301, 638)), "0_6": ((252, 558), (300, 636)), "0_7": ((260, 644), (315, 592)),
    "6_6": ((265, 579), (248, 641)),
    "8_0": ((292, 579), (223, 656)), "8_1": ((277, 643), (216, 574)), "8_2": ((277, 641), (216, 564)), "8_3": ((274, 640), (222, 549)),
    "8_4": ((278, 650), (216, 598)), "8_5": ((291, 573), (227, 643)), "8_6": ((295, 559), (233, 640)), "8_7": ((286, 534), (231, 638)),
    "14_0": ((203, 612), (302, 648)), "14_1": ((227, 640), (258, 597)), "14_2": ((285, 648), (198, 603)), "14_3": ((262, 590), (216, 642)),
    "15_0": ((247, 644), (198, 594)), "15_1": ((250, 644), (178, 543)), "15_2": ((270, 596), (217, 644)), "15_3": ((160, 537), (252, 645)),
}
# the watering can (body to spout) per view: this part of the picture must not follow the legs
CAN = {0: ((380, 500), (450, 470)), 1: ((385, 470), (415, 450)), 2: ((130, 440), (200, 480)), 3: ((400, 450), (430, 440)), 4: ((135, 455), (205, 485)), 5: ((95, 470), (175, 500)),
       6: ((110, 470), (185, 500)), 7: ((95, 470), (170, 500)), 8: ((95, 455), (155, 490)), 9: ((155, 460), (250, 500)), 10: ((265, 460), (350, 485)), 11: ((250, 470), (330, 480)),
       12: ((90, 470), (175, 495)), 13: ((90, 465), (170, 490)), 14: ((75, 470), (165, 500)), 15: ((365, 495), (450, 460))}
STILL = ["gs_0", "gm_blink", "gm_wave", "gm_cheer", "gm_oops", "gm_worried", "gm_sad", "gp_prepare", "gp_water", "gp_prepare_l", "gp_water_l"]


def hat(px):
    head = px[:200, :, 3] > 128
    xs = np.nonzero(head.any(0))[0]
    return [int(xs.min()), int(xs.max()), int(np.nonzero(head.any(1))[0].min())]


def boots(px):
    r, g, b, al = [px[..., i] for i in range(4)]
    mx = px[..., :3].max(-1)
    mn = px[..., :3].min(-1)
    hue = 60 * (g - b) / np.maximum(mx - mn, 1)
    m = (al > 128) & (r == mx) & (b == mn) & (hue > 5) & (hue < 36) & ((mx - mn) / np.maximum(mx, 1) > 0.45)
    m[:450] = False
    lab, n = nd.label(nd.binary_opening(m, iterations=2))
    found = []
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        if len(ys) >= 1200:
            found.append((len(ys), ((int(xs.min()) + int(xs.max())) // 2, int(ys.max()))))
    return [p for _, p in sorted(found, reverse=True)[:2]]


def main():
    out = {}
    marks = []
    for v, yaw in sorted(YAW.items()):
        files = sorted(glob.glob(f"{ART}gw_{v}_?.png"))
        n = len(files)
        fwd = np.array([np.sin(np.radians(yaw)), np.cos(np.radians(yaw))])
        a, b, hips, hats = [], [], [], []
        for i, f in enumerate(files):
            px = np.array(Image.open(f).convert("RGBA")).astype(int)
            key = f"{v}_{i}"
            if key in MANUAL:
                pa, pb = MANUAL[key]
            else:
                two = boots(px)
                assert len(two) == 2, (key, two)
                low, high = sorted(two, key=lambda p: -p[1])
                front, rear = sorted(two, key=lambda p: -float(np.dot(p, fwd)))
                if i == 0:
                    pa, pb = front, rear
                elif i == n // 2 or i == n // 2 - 1 > 1:   # b lands, or is about to
                    pa, pb = rear, front
                elif i == n - 1 > 3:   # a is about to land
                    pa, pb = front, rear
                elif i < n // 2:
                    pa, pb = low, high   # a stands, b swings
                else:
                    pa, pb = high, low
            a.append(list(pa))
            b.append(list(pb))
            r, g, bl, al = [px[..., k] for k in range(4)]
            olive = (al > 200) & (g > 0.88 * r) & (bl < 0.6 * g) & (g > 70)
            hips += list(np.nonzero(olive[380:415])[1])
            hats.append(hat(px))
            marks.append((f, pa, pb))
        out[str(v)] = {"w": Image.open(files[0]).width, "hip": [int(np.median(hips)), 405], "can": CAN[v], "a": a, "b": b, "hat": hats}
    for name in STILL:
        im = Image.open(f"{ART}{name}.png").convert("RGBA")
        out[name] = {"w": im.width, "h": im.height, "hat": [hat(np.array(im).astype(int))]}
    with open(OUT, "w") as fh:
        fh.write("{\n" + ",\n".join(f'"{k}": {json.dumps(x)}' for k, x in out.items()) + "\n}\n")
    if len(sys.argv) > 1:
        cols = 16
        w, h = 130, 168
        sheet = Image.new("RGB", (cols * w, -(-len(marks) // cols) * h), (120, 150, 110))
        d = ImageDraw.Draw(sheet)
        for i, (f, pa, pb) in enumerate(marks):
            im = Image.open(f).convert("RGBA")
            v = f.split("_")[1]
            im = im.resize((im.width // 4, im.height // 4))
            x, y = (i % cols) * w, (i // cols) * h
            sheet.paste(im, (x, y), im)
            hx, hy = out[v]["hip"]
            for p, c in ((pa, "red"), (pb, "blue")):
                d.line((x + hx / 4, y + hy / 4, x + p[0] / 4, y + p[1] / 4), fill=c, width=2)
                d.ellipse((x + p[0] / 4 - 4, y + p[1] / 4 - 4, x + p[0] / 4 + 4, y + p[1] / 4 + 4), fill=c)
            d.text((x + 2, y + 2), f[-9:-4].strip("w_"), fill="white")
        sheet.save(sys.argv[1])


main()
