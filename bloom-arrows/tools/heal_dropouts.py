#!/usr/bin/env python3
"""Fills short dropouts (sudden near-silence inside a dense passage) of a 16-bit WAV.
Usage: heal_dropouts.py <wav> <beat_seconds> <start_s:end_s> [<start_s:end_s> ...]
Inside each region the audio one beat earlier is mixed in (beat-aligned, so the groove is kept) with
12 ms raised-cosine ramps at both edges; outside the region the file is untouched."""
import sys, wave
import numpy as np


def main(path: str, beat: float, regions: list) -> None:
    w = wave.open(path)
    ch, sr, n = w.getnchannels(), w.getframerate(), w.getnframes()
    x = np.frombuffer(w.readframes(n), dtype=np.int16).reshape(-1, ch).astype(np.float64)
    w.close()
    shift = int(round(beat * sr))
    ramp = int(sr * 0.012)
    out = x.copy()
    for r in regions:
        a, b = (int(float(v) * sr) for v in r.split(":"))
        g = np.zeros(n)
        g[a:b] = 1.0
        up = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, ramp))
        g[a:a + ramp] = up
        g[b - ramp:b] = up[::-1]
        src = np.roll(x, shift, axis=0)
        out = out * (1 - g[:, None]) + src * g[:, None]
    pcm = np.clip(np.round(out), -32768, 32767).astype(np.int16)
    o = wave.open(path, "wb")
    o.setnchannels(ch)
    o.setsampwidth(2)
    o.setframerate(sr)
    o.writeframes(pcm.tobytes())
    o.close()


if __name__ == "__main__":
    main(sys.argv[1], float(sys.argv[2]), sys.argv[3:])
