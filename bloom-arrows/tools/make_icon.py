#!/usr/bin/env python3
"""Builds the app icon set from the existing art (no new AI image needed).
Out: godot/assets/icon/{icon_1024,play_store_512,main_192,adaptive_fg_432,adaptive_bg_432,monochrome_432}.png
Concept: garden backdrop, a cream arrow path that ends in a blooming pink flower (the game's core loop).
Adaptive icons keep all content inside the central 66% safe zone."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "godot" / "assets" / "art"
OUT = ROOT / "godot" / "assets" / "icon"
OUT.mkdir(parents=True, exist_ok=True)
N = 1024


def backdrop() -> Image.Image:
    bg = Image.open(ART / "bg_full.png").convert("RGB")
    w, h = bg.size
    s = min(w, h)
    bg = bg.crop(((w - s) // 2, int(h * 0.25), (w - s) // 2 + s, int(h * 0.25) + s)).resize((N, N), Image.LANCZOS)
    bg = bg.filter(ImageFilter.GaussianBlur(18))
    bg = ImageEnhance.Contrast(ImageEnhance.Color(bg).enhance(1.2)).enhance(1.1)
    veil = Image.new("RGB", (N, N), (30, 92, 56))
    out = Image.blend(bg, veil, 0.70)
    glow = Image.new("L", (N, N), 0)
    ImageDraw.Draw(glow).ellipse((150, 100, 874, 824), fill=110)
    glow = glow.filter(ImageFilter.GaussianBlur(120))
    return Image.composite(Image.new("RGB", (N, N), (255, 244, 205)), out, glow)


def foreground(scale: float = 1.0, mono: bool = False) -> Image.Image:
    """Transparent layer; `scale` shrinks the whole motif toward the centre (safe zone)."""
    fg = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(fg)
    cream = (255, 248, 230, 255)
    pts = [(290, 890), (290, 800), (512, 800), (512, 730)]
    d.line(pts, fill=(0, 0, 0, 90), width=70, joint="curve")
    d.line(pts, fill=cream, width=62, joint="curve")
    for p in (pts[0], pts[-1]):
        d.ellipse((p[0] - 31, p[1] - 31, p[0] + 31, p[1] + 31), fill=cream)
    d.polygon([(436, 734), (588, 734), (512, 650)], fill=cream)       # arrow head pointing up into the flower
    fl = Image.open(ART / "flower_pink_full.png").convert("RGBA")
    fh = 580
    fl = fl.resize((int(fl.width * fh / fl.height), fh), Image.LANCZOS)
    fg.alpha_composite(fl, (512 - fl.width // 2, 50))
    if mono:
        a = fg.getchannel("A")
        fg = Image.new("RGBA", (N, N), (255, 255, 255, 0))
        fg.putalpha(a)
    if scale != 1.0:
        sz = int(N * scale)
        small = fg.resize((sz, sz), Image.LANCZOS)
        fg = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        fg.alpha_composite(small, ((N - sz) // 2, (N - sz) // 2))
    return fg


def rounded(img: Image.Image, r: int) -> Image.Image:
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, img.width - 1, img.height - 1), r, fill=255)
    out = img.convert("RGBA")
    out.putalpha(m)
    return out


bg = backdrop()
master = bg.convert("RGBA")
master.alpha_composite(foreground(0.9))
master.convert("RGB").save(OUT / "icon_1024.png")                       # full-bleed square (Play asks for no rounding)
master.convert("RGB").resize((512, 512), Image.LANCZOS).save(OUT / "play_store_512.png")
rounded(master, 190).resize((192, 192), Image.LANCZOS).save(OUT / "main_192.png")
bg.resize((432, 432), Image.LANCZOS).save(OUT / "adaptive_bg_432.png")
# 432 px canvas, content scaled so the motif sits inside the 288 px safe circle area
foreground(0.62).resize((432, 432), Image.LANCZOS).save(OUT / "adaptive_fg_432.png")
foreground(0.62, mono=True).resize((432, 432), Image.LANCZOS).save(OUT / "monochrome_432.png")
for p in sorted(OUT.glob("*.png")):
    print(p.name, Image.open(p).size, p.stat().st_size // 1024, "KB")
