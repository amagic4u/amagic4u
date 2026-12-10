class_name EndlessLevels
extends RefCounted
## Stages after the hand-tuned set: a seeded, deterministic remix of a tuned stage. The template's tile mix and
## move count are kept (so difficulty stays inside the already bot-checked range) while the layout is reshuffled.
## Challenge stages (every 5th) and normal stages draw from their own template pools. Difficulty creeps up slowly.

const LAST_FIXED := 100
const FIRST_TEMPLATE := 41           # templates: fixed stages 41-99 (no intro cards)
const LAST_TEMPLATE := 99
const MAX_BONUS := 0.25              # objective target grows at most +25% [추정]
const BONUS_PER_STAGE := 0.0025      # reaches the cap after 100 extra stages [추정]
const SHUFFLE_TRIES := 60


static func is_endless(stage: int) -> bool:
	return stage > LAST_FIXED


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
	for t in src.tiles:
		tiles.append(t.duplicate())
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
	var grow := 1.0 + minf(MAX_BONUS, float(stage - LAST_FIXED) * BONUS_PER_STAGE)
	var count := int(round(float(src.objective.target_count) * grow))
	var d := {"stage_id": stage, "width": src.width, "height": src.height, "moves": src.moves, "colors": src.colors,
		"intro": "", "tiles": tiles,
		"spawn": {"bomb": src.spawn.bomb_permille, "rainbow": src.spawn.rainbow_permille, "color_change": src.spawn.color_change_permille},
		"objective": {"type": "collect_color" if src.objective.type == PuzzleSession.ObjectiveType.COLLECT_COLOR else "score",
			"color": rng.randi_range(0, src.colors - 1), "count": count},
		"mission": {"shape": ["line", "l", "square"][stage % 3], "count": 2},
		"meta": {"endless": true, "template": src.stage_id}}
	var secs := TimeLimit.seconds_for(stage, src.moves)
	if secs > 0:
		d["time_limit"] = secs
	return d
