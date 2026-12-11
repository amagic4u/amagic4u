class_name BookRewards
extends RefCounted
## Flower-book completion milestones. Collected = reached flower levels + variants found (max 10 + 9 = 19).
## Each milestone pays once. All values [추정], tune with playtests.

const MILESTONES := [   # [collected, coins, seeds, hints]
	[5, 100, 1, 0],
	[10, 200, 2, 1],
	[15, 400, 3, 1],
	[19, 800, 5, 2],
]


static func total() -> int:
	return GardenState.MAX_LEVEL + (GardenState.MAX_LEVEL - 1)


static func collected(g: GardenState) -> int:
	return clampi(g.best_level, 0, GardenState.MAX_LEVEL) + g.variants_seen.size()


## Index into MILESTONES of the first reached and unclaimed milestone, or -1.
static func claimable(g: GardenState, claimed: Array) -> int:
	var n := collected(g)
	for i in MILESTONES.size():
		if n >= int(MILESTONES[i][0]) and not claimed.has(int(MILESTONES[i][0])):
			return i
	return -1


## Index of the next milestone not yet reached, or -1 when all are reached.
static func next_index(g: GardenState) -> int:
	var n := collected(g)
	for i in MILESTONES.size():
		if n < int(MILESTONES[i][0]):
			return i
	return -1


static func sanitize(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for v in raw:
		for m in MILESTONES:
			if int(v) == int(m[0]) and not out.has(int(m[0])):
				out.append(int(m[0]))
	return out
