class_name EndlessLevels
extends RefCounted
## Stages after the hand-tuned set: a seeded, deterministic remix of a tuned stage. The template's tile mix and
## move count are kept (so difficulty stays inside the already bot-checked range) while the layout is reshuffled.
## Challenge stages (every 5th) and normal stages draw from their own template pools. Difficulty creeps up slowly.

const LAST_FIXED := 100
const FIRST_TEMPLATE := 41           # templates: fixed stages 41-99 (no intro cards)
const LAST_TEMPLATE := 99
const MAX_BONUS := 0.25              # legacy cap, still used by the daily board / weekly challenge (stage >= PROGRESS_LIMIT)
const BONUS_PER_STAGE := 0.0025
const SHUFFLE_TRIES := 60
const PROGRESS_LIMIT := 5000         # below: the endless progression; above: daily / weekly boards keep the gentle legacy curve
const CYCLE := 10                    # a chapter = 10 stages: 8 climbing stages, then 2 easier ones [추정]
const REST := 2
const PROG_MAX_BONUS := 0.5          # objective target grows at most +50% in progression [추정]
const PROG_BONUS_PER_STAGE := 0.003
const MIN_MOVES := 8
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


static func _dict(stage: int, src: LevelDef, tiles: Array, rng: RandomNumberGenerator) -> Dictionary:
	var grow := growth(stage)
	var count := int(round(float(src.objective.target_count) * grow))
	var d := {"stage_id": stage, "width": src.width, "height": src.height, "moves": moves_for(stage, src.moves), "colors": src.colors, "star_moves": src.star_moves,
		"intro": "", "tiles": tiles,
		"spawn": {"bomb": src.spawn.bomb_permille, "rainbow": src.spawn.rainbow_permille, "jump": src.spawn.jump_permille,
			"rotate": src.spawn.rotate_permille, "color_change": src.spawn.color_change_permille},
		"objective": {"type": "collect_color" if src.objective.type == PuzzleSession.ObjectiveType.COLLECT_COLOR else "score",
			"color": rng.randi_range(0, src.colors - 1), "count": count},
		"mission": {"shape": ["line", "l", "square"][stage % 3], "count": 2},
		"meta": {"endless": true, "template": src.stage_id}}
	var secs := TimeLimit.seconds_for(stage, moves_for(stage, src.moves))
	if secs > 0:
		d["time_limit"] = secs
	return d
