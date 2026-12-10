#!/usr/bin/env python3
"""Adds/refreshes the optional "mission" field of data/levels/level_NNN.json without touching tiles or moves.
Mirrors GenLevels.mission_for (tools/gen_levels.gd): shape cycles line, l, square from stage 7; two completions from stage 30."""
import json, pathlib, sys

FIRST = 7
root = pathlib.Path(__file__).resolve().parent.parent / "data" / "levels"


def mission_for(stage):
    if stage < FIRST:
        return None
    return {"shape": ["line", "l", "square"][(stage - FIRST) % 3], "count": 1 if stage < 30 else 2}


for f in sorted(root.glob("level_*.json")):
    d = json.loads(f.read_text())
    m = mission_for(int(d["stage_id"]))
    if m is None:
        d.pop("mission", None)
    else:
        d["mission"] = m
    f.write_text(json.dumps(d, indent="\t") + "\n")
print("patched", len(list(root.glob("level_*.json"))), "files", file=sys.stderr)
