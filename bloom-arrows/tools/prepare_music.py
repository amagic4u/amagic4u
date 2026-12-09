#!/usr/bin/env python3
"""Turns the user-supplied music file into a seamless, loudness-normalised OGG loop for the game.
Usage: tools/prepare_music.py <input.mp3> <output.ogg>
Needs: ffmpeg (libvorbis), numpy. Prints LOOP_OFFSET to put into src/audio/music.gd.
Loop points were chosen by beat-grid + chroma similarity analysis (95 BPM, D major)."""
import subprocess, sys, tempfile, os, re
import numpy as np

SR = 44100
BPM = 95.0
PHASE = 0.28            # first beat (s), found by onset comb analysis
INTRO_BARS = 4          # intro plays once, loop starts after 4 bars
LOOP_BARS = 6
XFADE = 0.35            # equal-power crossfade at the seam (s)
TARGET_LUFS = -18.0     # file level; per-track in-game gain is applied in code
CEILING = 0.8           # -1.9 dBFS sample peak limit after gain

def run(cmd):
    return subprocess.run(cmd, check=True, capture_output=True)

def main(src, dst):
    raw = run(["ffmpeg", "-v", "error", "-i", src, "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"]).stdout
    x = np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()
    bar = 60.0 / BPM * 4.0
    ls = PHASE + INTRO_BARS * bar
    le = ls + LOOP_BARS * bar
    li, ei, xf = int(ls * SR), int(le * SR), int(XFADE * SR)
    assert ei + xf <= len(x) and li - xf > 0, "source too short for chosen loop"
    out = x[:ei].copy()
    t = np.linspace(0, np.pi / 2, xf, dtype=np.float32)[:, None]
    # tail fades out while the material that precedes the loop start fades in -> wrap is seamless
    out[ei - xf:ei] = x[ei - xf:ei] * np.cos(t) + x[li - xf:li] * np.sin(t)
    # light high-cut (source has noise above 16 kHz) is done by ffmpeg below
    with tempfile.TemporaryDirectory() as d:
        rawp = os.path.join(d, "o.raw"); out.astype(np.float32).tofile(rawp)
        base = ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", rawp]
        meas = ["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", rawp]
        m = subprocess.run(meas + ["-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
        lufs = float(re.findall(r"I:\s+(-?\d+\.\d+) LUFS", m)[-1])
        gain = TARGET_LUFS - lufs
        af = f"lowpass=f=16000,volume={gain:.2f}dB,alimiter=limit={CEILING}:level=disabled"
        run(base + ["-af", af, "-c:a", "libvorbis", "-q:a", "4", dst])
    print(f"source loudness {lufs:.1f} LUFS -> gain {gain:+.2f} dB, target {TARGET_LUFS} LUFS")
    print(f"LOOP_OFFSET={ls:.3f}  (loop length {LOOP_BARS * bar:.3f} s, file length {le:.3f} s)")

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
