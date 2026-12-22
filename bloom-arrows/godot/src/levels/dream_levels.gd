class_name DreamLevels
extends RefCounted
## Boards of the secret puzzle "꿈의 정원": the three secret rules together. Four rows have light, with butterflies and seeds;
## three rows are dark, with moonflowers. Endless and deterministic like ButterflyLevels. Numbers are calibrated with
## GreedyBot (tools/calibrate_secret.gd), [추정].

const BASE := 70000          # stage ids 70001-79999
const LAST := 9999
const WIDTH := 6
const HEIGHT := 7
const LIT_ROWS := 4
const TRIES := 80


static func stage_id(n: int) -> int:
	return BASE + clampi(n, 1, LAST)


static func is_stage(id: int) -> bool:
	return id > BASE and id <= BASE + LAST


static func number(id: int) -> int:
	return id - BASE


## How many butterflies, seeds and moonflowers there are, of each kind.
static func each_for(n: int) -> int:
	return 2 if n < 6 else 3


static func colors_for(n: int) -> int:
	return 4 if n < 10 else 5


static func moves_for(n: int) -> int:
	return 6 + each_for(n) * 5 + (2 if colors_for(n) > 4 else 0)


## Same shape as LevelLoader.load_*: {ok, level, warnings, error}.
static func make(n: int) -> Dictionary:
	n = clampi(n, 1, LAST)
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 67867967 + 13
	var out := {}
	for attempt in TRIES:
		out = LevelLoader.parse(_dict(n, rng))
		if out["ok"] and out["level"].objective.target_count == each_for(n) * 3 and Availability.has_any_valid_path(out["level"].build_board()):
			return out
	return out


static func _dict(n: int, rng: RandomNumberGenerator) -> Dictionary:
	var colors := colors_for(n)
	var each := each_for(n)
	var from_top := rng.randf() < 0.5   # which side has the light
	var tiles: Array = []
	var lit: Array = []
	var bright: Array = []
	var deep: Array = []   # dark cells that the first move cannot light
	for y in HEIGHT:
		var row := y if from_top else HEIGHT - 1 - y   # 0 = the outer lit row
		for x in WIDTH:
			tiles.append({"x": x, "y": y, "type": "arrow", "color": rng.randi_range(0, colors - 1)})
			if row < LIT_ROWS:
				lit.append([x, y])
				bright.append(Vector2i(x, y))
			elif row > LIT_ROWS:
				deep.append(Vector2i(x, y))
	var seeds := _pick(bright.filter(func(c: Vector2i) -> bool: return not (c.x in [0, WIDTH - 1] and c.y in [0, HEIGHT - 1])), each, 2, rng)
	var flies := _pick(bright.filter(func(c: Vector2i) -> bool: return not seeds.has(c)), each, 2, rng)
	var buds := _pick(deep, each, 2, rng)
	var as_pair := func(c: Vector2i) -> Array: return [c.x, c.y]
	return {"stage_id": stage_id(n), "width": WIDTH, "height": HEIGHT, "moves": moves_for(n), "star_moves": ceili(moves_for(n) * 0.4), "colors": colors, "tiles": tiles,
		"spawn": {"bomb": 20, "rainbow": 25}, "objective": {"type": "mix"}, "lit": lit, "marks": (flies + buds).map(as_pair), "seeds": seeds.map(as_pair)}


## `count` cells at least `gap` steps from each other.
static func _pick(from: Array, count: int, gap: int, rng: RandomNumberGenerator) -> Array:
	var free := from.duplicate()
	var got: Array = []
	while got.size() < count and not free.is_empty():
		var c: Vector2i = free[rng.randi_range(0, free.size() - 1)]
		got.append(c)
		free = free.filter(func(o: Vector2i) -> bool: return absi(o.x - c.x) + absi(o.y - c.y) >= gap)
	return got
