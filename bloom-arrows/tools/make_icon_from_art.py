#!/usr/bin/env python3
"""Builds all launcher icons from the supplied gardener-girl illustration.
Usage: tools/make_icon_from_art.py <source.png> [scale]
Outputs into godot/assets/icon/: icon_1024, main_192, play_store_512, adaptive_bg_432, adaptive_fg_432, monochrome_432.
Adaptive icons are masked by the launcher (safe zone = centre 66 %), so the art is shrunk inside the foreground and
blended into a blurred, enlarged copy of itself used as the background."""
import sys, os
from PIL import Image, ImageFilter, ImageDraw, ImageChops

OUT = os.path.join(os.path.dirname(__file__), "..", "godot", "assets", "icon")


def feather_mask(size, margin):
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).rectangle([margin, margin, size - margin, size - margin], fill=255)
    return m.filter(ImageFilter.GaussianBlur(margin * 0.5))


def main(src, scale=0.76):
    art = Image.open(src).convert("RGB")
    save = lambda im, n: im.save(os.path.join(OUT, n))
    save(art.resize((1024, 1024), Image.LANCZOS), "icon_1024.png")
    save(art.resize((512, 512), Image.LANCZOS), "play_store_512.png")
    main192 = art.resize((192, 192), Image.LANCZOS).convert("RGBA")
    save(main192, "main_192.png")
    # background: enlarged, blurred copy of the art
    bg = art.resize((432, 432), Image.LANCZOS)
    bgf = bg.filter(ImageFilter.GaussianBlur(36))   # soft colour wash that matches the art's own edges
    save(bgf, "adaptive_bg_432.png")
    # foreground: art at `scale`, edges feathered into transparency
    s = int(432 * scale)
    fg = art.resize((s, s), Image.LANCZOS).convert("RGBA")
    fg.putalpha(feather_mask(s, int(s * 0.07)))
    layer = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    layer.paste(fg, ((432 - s) // 2, (432 - s) // 2), fg)
    save(layer, "adaptive_fg_432.png")
    # themed (monochrome) icon: a five-petal flower, centred in the safe zone
    mono = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    d = ImageDraw.Draw(mono)
    import math
    cx = cy = 216
    for k in range(5):
        a = math.radians(-90 + 72 * k)
        px, py = cx + 62 * math.cos(a), cy + 62 * math.sin(a)
        d.ellipse([px - 46, py - 46, px + 46, py + 46], fill=(255, 255, 255, 255))
    d.ellipse([cx - 34, cy - 34, cx + 34, cy + 34], fill=(0, 0, 0, 0))
    d.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], fill=(255, 255, 255, 255))
    save(mono, "monochrome_432.png")
    # preview of the circular launcher crop
    prev = Image.alpha_composite(bgf.convert("RGBA"), layer)
    m = Image.new("L", (432, 432), 0)
    ImageDraw.Draw(m).ellipse([432 * 0.085, 432 * 0.085, 432 * 0.915, 432 * 0.915], fill=255)
    prev.putalpha(m)
    prev.save(os.path.join(os.path.dirname(src), "..", "..", "art", "icon_preview_circle.png") if False else "/tmp/icon_preview_circle.png")


if __name__ == "__main__":
    main(sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 0.76)
