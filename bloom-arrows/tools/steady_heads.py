#!/usr/bin/env python3
"""Stops the head jumping while she walks: every walking and standing picture is moved up/down so the hat starts at the same row as on gs_0
(plus a small designed bob for 8-frame walks: the passing frames ride 2 px higher). The pictures get EXTRA see-through rows at the bottom, so a boot
that steps toward the viewer is not cut; the game hangs those rows below the ground line (turntable.gd). Run last, after equalise_height.py. Idempotent.
  python3 tools/steady_heads.py"""
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "godot" / "assets" / "art"
EXTRA = 24
BOB8 = [1, 0, -2, 0, 1, 0, -2, 0]


def top_row(img: Image.Image) -> int:
    return int(np.nonzero((np.asarray(img.getchannel("A")) > 128).any(axis=1))[0].min())


def place(path: Path, want: int, height: int) -> int:
    img = Image.open(path).convert("RGBA")
    dy = want - top_row(img)
    out = Image.new("RGBA", (img.width, height), (0, 0, 0, 0))
    out.paste(img, (0, dy))
    lost = int((np.asarray(img.getchannel("A")) > 128).sum()) - int((np.asarray(out.getchannel("A")) > 128).sum())
    if lost:
        raise SystemExit("%s: moving it %d px would cut %d pixels" % (path.name, dy, lost))
    out.save(path, optimize=True)
    return dy


def main() -> None:
    ref = Image.open(ART / "gs_0.png").convert("RGBA")
    want, height = top_row(ref), ref.height + EXTRA
    for v in range(16):
        n = sum(1 for _ in ART.glob("gw_%d_*.png" % v))
        moves = [place(ART / ("gw_%d_%d.png" % (v, i)), want + (BOB8[i] if n == 8 else 0), height) for i in range(n)]
        if v != 0:
            place(ART / ("gs_%d.png" % v), want + (BOB8[0] if n == 8 else 0), height)
        print("view %2d: moved %s" % (v, moves))


if __name__ == "__main__":
    main()
