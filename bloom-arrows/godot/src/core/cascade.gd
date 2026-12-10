class_name Cascade
extends RefCounted
## Timing for the one-after-another removal animation. Rules apply instantly; only the visuals are staggered.

const PER_TILE := 0.035   # seconds between tiles
const MAX_TOTAL := 0.4    # whole cascade never lasts longer than this


## Start delay (seconds) for each of `count` removed tiles, in removal order. All zero when effects are reduced.
static func delays(count: int, reduced: bool) -> Array[float]:
	var out: Array[float] = []
	if count <= 0:
		return out
	var per := 0.0 if reduced else minf(PER_TILE, MAX_TOTAL / float(count))
	for i in count:
		out.append(per * i)
	return out
