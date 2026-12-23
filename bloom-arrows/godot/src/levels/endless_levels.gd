class_name EndlessLevels
extends RefCounted
## Stages after the hand-tuned set: a seeded, deterministic remix of a tuned stage. The template's tile mix and
## move count are kept (so difficulty stays inside the already bot-checked range) while the layout is reshuffled.
## Challenge stages (every 5th) and normal stages draw from their own template pools. Difficulty creeps up slowly.

const LAST_FIXED := 100
const FIRST_TEMPLATE := 41           # templates: fixed stages 41-99 (no intro cards)
const LAST_TEMPLATE := 99
const MAX_BONUS := 0.12              # target raise of the daily board / weekly challenge (stage >= PROGRESS_LIMIT)
const BONUS_PER_STAGE := 0.0025
const SHUFFLE_TRIES := 60
const PROGRESS_LIMIT := 5000         # below: the endless progression; above: daily / weekly boards keep the gentle legacy curve
const CYCLE := 10                    # a chapter = 10 stages: 8 climbing stages, then 2 easier ones [추정]
const REST := 2
const PROG_MAX_BONUS := 0.15         # objective target grows at most +15% in progression: at +50% the bot won only 0.24 - 0.39 of the stages after 180 [추정]
const PROG_BONUS_PER_STAGE := 0.0015
const MIN_MOVES := 8
## Stages whose shuffled board was far harder or easier for the bot than its neighbours: [moves, target, third star]
## (tools/trace_balance.gd + tools/tune_balance.py --table, 36 - 40 games per stage) [추정]. Remake it when a template or the growth changes.
const TUNED := {
	105: [30, 1930, 7], 107: [26, 16, 13], 108: [27, 23, 11], 113: [25, 1599, 10], 115: [24, 1650, 5], 119: [28, 20, 8],
	122: [30, 1585, 12], 125: [29, 2139, 7], 127: [29, 21, 12], 128: [30, 1590, 12], 131: [24, 24, 9], 133: [36, 1486, 14],
	134: [20, 15, 9], 135: [27, 1562, 9], 137: [30, 1790, 9], 144: [24, 19, 11], 151: [34, 23, 10], 152: [30, 1515, 12],
	153: [24, 1472, 4], 154: [32, 1915, 7], 156: [26, 21, 10], 157: [22, 1180, 9], 159: [34, 1870, 10], 162: [30, 1545, 10],
	165: [29, 1865, 9], 167: [26, 24, 11], 175: [31, 22, 9], 179: [30, 24, 11], 180: [29, 20, 8], 184: [24, 22, 8],
	186: [29, 20, 11], 190: [30, 1910, 8], 191: [26, 18, 10], 194: [25, 1598, 9], 195: [25, 18, 9], 196: [27, 20, 6],
	197: [27, 18, 11], 199: [22, 25, 11], 206: [29, 1740, 9], 208: [27, 16, 9], 215: [34, 2012, 8], 216: [29, 22, 8],
	217: [31, 21, 10], 219: [30, 24, 9], 220: [26, 21, 8], 221: [21, 1395, 6], 222: [30, 22, 10], 223: [33, 1782, 13],
	226: [29, 23, 10], 227: [28, 1780, 8], 228: [24, 1524, 4], 230: [26, 25, 12], 231: [28, 19, 6], 232: [26, 20, 10],
	235: [29, 1860, 8], 236: [25, 17, 9], 237: [30, 1880, 7], 239: [26, 1650, 7], 243: [25, 1390, 11], 245: [30, 2152, 5],
	246: [30, 1782, 9], 247: [28, 20, 7], 248: [23, 16, 6], 249: [21, 17, 9], 252: [28, 18, 9], 253: [29, 24, 7],
	254: [23, 23, 11], 255: [33, 1720, 12], 256: [24, 1105, 11], 257: [29, 23, 9], 258: [25, 1696, 7], 259: [30, 2040, 6],
	260: [30, 1735, 13], 261: [23, 22, 6], 262: [32, 1576, 12], 263: [21, 1595, 5], 267: [28, 1730, 6], 268: [22, 21, 8],
	270: [29, 19, 7], 272: [24, 20, 8], 273: [27, 1670, 7], 274: [20, 20, 8], 283: [25, 21, 8], 285: [29, 1900, 4],
	286: [21, 25, 9], 287: [28, 1937, 7], 290: [30, 2145, 8], 292: [30, 1665, 7], 295: [29, 1915, 7], 296: [29, 25, 10],
	297: [20, 21, 7], 298: [28, 18, 10], 299: [24, 23, 12], 300: [32, 2135, 9]
}
const TIER_EVERY := 60               # every 60 stages the hardest stages of a chapter lose one more move (max 2)


static func is_endless(stage: int) -> bool:
	return stage > LAST_FIXED


## Chapters: every CYCLE stages after the fixed set. Position 0 starts a chapter.
static func cycle_pos(stage: int) -> int:
	return posmod(stage - LAST_FIXED - 1, CYCLE)


static func chapter(stage: int) -> int:
	return (stage - LAST_FIXED - 1) / CYCLE + 1


static func is_chapter_start(stage: int) -> bool:
	return is_endless(stage) and stage < PROGRESS_LIMIT and cycle_pos(stage) == 0


## Every 25th endless stage pays a milestone bonus (see StageRewards).
static func is_milestone(stage: int) -> bool:
	return is_endless(stage) and stage < PROGRESS_LIMIT and stage % 25 == 0


## 0..1: how hard this stage is inside its chapter (the last REST stages of a chapter are 0 = a breather).
static func pressure(stage: int) -> float:
	var p := cycle_pos(stage)
	if p >= CYCLE - REST:
		return 0.0
	return float(p) / float(CYCLE - REST - 1)


## Objective growth factor and move count for a progression stage; daily / weekly boards use the legacy gentle curve.
static func growth(stage: int) -> float:
	if stage >= PROGRESS_LIMIT:
		return 1.0 + minf(MAX_BONUS, float(stage - LAST_FIXED) * BONUS_PER_STAGE)
	var base := minf(PROG_MAX_BONUS, float(stage - LAST_FIXED) * PROG_BONUS_PER_STAGE)
	return 1.0 + base * (0.5 + 0.5 * pressure(stage))


static func moves_for(stage: int, base_moves: int) -> int:
	if stage >= PROGRESS_LIMIT:
		return base_moves
	var tier := mini(2, (stage - LAST_FIXED) / TIER_EVERY)
	var cut := int(round(float(tier) * pressure(stage)))
	return maxi(MIN_MOVES, base_moves - cut) if base_moves > MIN_MOVES else base_moves


## Template stage for `stage`: same "every 5th" class, picked by a stage seed.
static func template_for(stage: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = stage * 104729 + 7
	var pool: Array[int] = []
	for s in range(FIRST_TEMPLATE, LAST_TEMPLATE + 1):
		if (s % 5 == 0) == (stage % 5 == 0):
			pool.append(s)
	return pool[rng.randi_range(0, pool.size() - 1)]


## Same result for the same stage on every device. Returns the LevelLoader.load_* dictionary.
static func make(stage: int) -> Dictionary:
	var base := LevelLoader.load_stage(template_for(stage))
	if not base["ok"]:
		return base
	var src: LevelDef = base["level"]
	var rng := RandomNumberGenerator.new()
	rng.seed = stage * 7919 + 31
	var tiles: Array = []
	for t in src.tiles:   # a loaded tile holds enum numbers, the loader reads names
		var d: Dictionary = t.duplicate()
		d["type"] = LevelLoader.TYPE_NAMES.find_key(t["type"])
		d["dir"] = LevelLoader.DIR_NAMES.find_key(t["dir"])
		d["obstacle"] = LevelLoader.OBSTACLE_NAMES.find_key(t["obstacle"])
		tiles.append(d)
	var out: Dictionary = {}
	for attempt in SHUFFLE_TRIES:
		for i in range(tiles.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = tiles[i]
			tiles[i] = tiles[j]
			tiles[j] = tmp
		var placed: Array = []
		for i in tiles.size():
			var d: Dictionary = tiles[i].duplicate()
			d["x"] = i % src.width
			d["y"] = i / src.width
			placed.append(d)
		out = _dict(stage, src, placed, rng)
		var parsed := LevelLoader.parse(out)
		if parsed["ok"] and Availability.has_any_valid_path(parsed["level"].build_board()):
			return parsed
	return LevelLoader.parse(out)


## [moves, target, moves left for the third star] of a stage: from its template and chapter, or measured where the remix came out too hard or too easy.
static func demands(stage: int, src: LevelDef) -> Array:
	if TUNED.has(stage):
		return TUNED[stage]
	return [moves_for(stage, src.moves), int(round(float(src.objective.target_count) * growth(stage))), src.star_moves]


static func _dict(stage: int, src: LevelDef, tiles: Array, rng: RandomNumberGenerator) -> Dictionary:
	var ask := demands(stage, src)
	var moves: int = ask[0]
	var count: int = ask[1]
	var d := {"stage_id": stage, "width": src.width, "height": src.height, "moves": moves, "colors": src.colors, "star_moves": ask[2],
		"intro": "", "tiles": tiles,
		"spawn": {"bomb": src.spawn.bomb_permille, "rainbow": src.spawn.rainbow_permille, "jump": src.spawn.jump_permille,
			"rotate": src.spawn.rotate_permille, "color_change": src.spawn.color_change_permille},
		"objective": {"type": "collect_color" if src.objective.type == PuzzleSession.ObjectiveType.COLLECT_COLOR else "score",
			"color": rng.randi_range(0, src.colors - 1), "count": count},
		"mission": {"shape": ["line", "l", "square"][stage % 3], "count": 2},
		"meta": {"endless": true, "template": src.stage_id}}
	var secs := TimeLimit.seconds_for(stage, moves)
	if secs > 0:
		d["time_limit"] = secs
	return d
