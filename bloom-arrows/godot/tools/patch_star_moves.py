#!/usr/bin/env python3
"""Writes "star_moves" (moves left needed for the third star) into data/levels/level_NNN.json from the JSON that
tools/calibrate_stars.gd prints. Usage: patch_star_moves.py thresholds.json. Tiles, moves and the rest stay untouched."""
import json, pathlib, sys

root = pathlib.Path(__file__).resolve().parent.parent / "data" / "levels"
table = json.loads(pathlib.Path(sys.argv[1]).read_text())
for f in sorted(root.glob("level_*.json")):
    d = json.loads(f.read_text())
    d["star_moves"] = int(table[str(int(d["stage_id"]))])
    f.write_text(json.dumps(d, indent="\t") + "\n")
print("star_moves set on", len(table), "levels", file=sys.stderr)
