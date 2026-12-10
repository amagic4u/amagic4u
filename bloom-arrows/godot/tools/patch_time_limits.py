#!/usr/bin/env python3
"""Adds/refreshes the optional "time_limit" (seconds) of data/levels/level_NNN.json without touching tiles or moves.
Mirrors TimeLimit.seconds_for (src/core/time_limit.gd): every 5th stage from 15, clamp(moves * 5, 60, 150)."""
import json, pathlib, sys

FIRST, EVERY, MIN_S, MAX_S, PER_MOVE = 15, 5, 60, 150, 5
root = pathlib.Path(__file__).resolve().parent.parent / "data" / "levels"


def seconds_for(stage, moves):
    if stage < FIRST or stage % EVERY != 0:
        return 0
    return max(MIN_S, min(MAX_S, moves * PER_MOVE))


count = 0
for f in sorted(root.glob("level_*.json")):
    d = json.loads(f.read_text())
    secs = seconds_for(int(d["stage_id"]), int(d["moves"]))
    if secs > 0:
        d["time_limit"] = secs
        count += 1
    else:
        d.pop("time_limit", None)
    f.write_text(json.dumps(d, indent="\t") + "\n")
print("time limits set on", count, "levels", file=sys.stderr)
