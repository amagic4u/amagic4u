class_name SeedLevels
extends RefCounted
## Boards of the secret puzzle "씨앗 지키기": seeds lie on some tiles, to be watered from the side and never stepped on.
## Endless and deterministic like ButterflyLevels. Numbers are calibrated with GreedyBot (tools/calibrate_secret.gd), [추정].

const BASE := 60000          # stage ids 60001-69999 (weekly boards use 10000 + week, daily boards 20000 + day number: about 41000 in 2027)
const LAST := 9999
const WIDTH := 6
const HEIGHT := 7
const MAX_SEEDS := 7
const TRIES := 80


static func stage_id(n: int) -> int:
	return BASE + clampi(n, 1, LAST)


static func is_stage(id: int) -> bool:
	return id > BASE and id <= BASE + LAST


static func number(id: int) -> int:
	return id - BASE


## Three seeds at first, one more every third board.
static func seeds_for(n: int) -> int:
	return mini(MAX_SEEDS, 3 + n / 3)


static func colors_for(n: int) -> int:
	return 4 if n < 8 else 5


static func moves_for(n: int) -> int:
	return 5 + seeds_for(n) * 2 + (7 if n == 1 else 0) + (3 if seeds_for(n) >= 6 else 0)


## Same shape as LevelLoader.load_*: {ok, level, warnings, error}.
static func make(n: int) -> Dictionary:
	n = clampi(n, 1, LAST)
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 49979687 + 11
	var out := {}
	for attempt in TRIES:
		out = LevelLoader.parse(_dict(n, rng))
		if out["ok"] and out["level"].marks.size() == seeds_for(n) and Availability.has_any_valid_path(out["level"].build_board()):
			return out
	return out


static func _dict(n: int, rng: RandomNumberGenerator) -> Dictionary:
	var colors := colors_for(n)
	var tiles: Array = []
	for y in HEIGHT:
		for x in WIDTH:
			tiles.append({"x": x, "y": y, "type": "arrow", "color": rng.randi_range(0, colors - 1)})
	return {"stage_id": stage_id(n), "width": WIDTH, "height": HEIGHT, "moves": moves_for(n), "star_moves": ceili(moves_for(n) * 0.4), "colors": colors, "tiles": tiles,
		"spawn": {"bomb": 20, "rainbow": 25}, "objective": {"type": "grow"}, "marks": _seeds(seeds_for(n), rng)}


## Never in a corner (only two cells touch it there), never side by side.
static func _seeds(count: int, rng: RandomNumberGenerator) -> Array:
	var free: Array = []
	for y in HEIGHT:
		for x in WIDTH:
			if not (x in [0, WIDTH - 1] and y in [0, HEIGHT - 1]):
				free.append(Vector2i(x, y))
	var got: Array = []
	while got.size() < count and not free.is_empty():
		var c: Vector2i = free[rng.randi_range(0, free.size() - 1)]
		got.append([c.x, c.y])
		free = free.filter(func(o: Vector2i) -> bool: return absi(o.x - c.x) + absi(o.y - c.y) >= 2)
	return got
