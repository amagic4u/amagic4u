class_name ButterflyLevels
extends RefCounted
## Boards of the secret puzzle "나비 길": butterflies rest on some cells and every one must be passed by a path. Endless and
## deterministic: board n is the same on every device. Numbers are calibrated with GreedyBot (tools/calibrate_butterfly.gd), [추정].

const BASE := 30000          # stage ids 30001-39999 (weekly boards 10000+, daily boards 40000+)
const LAST := 9999
const WIDTH := 6
const HEIGHT := 7
const FIRST_MARKS := 5
const MAX_MARKS := 12
const TRIES := 80


static func stage_id(n: int) -> int:
	return BASE + clampi(n, 1, LAST)


static func is_stage(id: int) -> bool:
	return id > BASE and id <= BASE + LAST


static func number(id: int) -> int:
	return id - BASE


## One more butterfly every second board, up to MAX_MARKS.
static func marks_for(n: int) -> int:
	return mini(MAX_MARKS, FIRST_MARKS + n / 2)


static func colors_for(n: int) -> int:
	return 4 if n < 8 else 5


## The last butterfly costs about the same however many there are, so the base matters more than the count.
static func moves_for(n: int) -> int:
	return marks_for(n) + 12 + (3 if n == 1 else 0) + (2 if colors_for(n) == 5 else 0)


## Same shape as LevelLoader.load_*: {ok, level, warnings, error}.
static func make(n: int) -> Dictionary:
	n = clampi(n, 1, LAST)
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 15485863 + 11
	var out := {}
	for attempt in TRIES:
		out = LevelLoader.parse(_dict(n, rng))
		if out["ok"] and Availability.has_any_valid_path(out["level"].build_board()):
			return out
	return out


static func _dict(n: int, rng: RandomNumberGenerator) -> Dictionary:
	var colors := colors_for(n)
	var tiles: Array = []
	for y in HEIGHT:
		for x in WIDTH:
			tiles.append({"x": x, "y": y, "type": "arrow", "color": rng.randi_range(0, colors - 1)})
	return {"stage_id": stage_id(n), "width": WIDTH, "height": HEIGHT, "moves": moves_for(n), "star_moves": ceili(moves_for(n) * 0.4), "colors": colors, "tiles": tiles,
		"spawn": {"bomb": 20, "rainbow": 25}, "objective": {"type": "visit"}, "marks": _marks(marks_for(n), rng)}


## `count` cells, never two side by side, so each butterfly asks for its own bit of path.
static func _marks(count: int, rng: RandomNumberGenerator) -> Array:
	var best: Array = []
	for attempt in 40:
		var free: Array = []
		for y in HEIGHT:
			for x in WIDTH:
				if not (x in [0, WIDTH - 1] and y in [0, HEIGHT - 1]):   # a corner has only two ways in: too easy to get stuck on
					free.append(Vector2i(x, y))
		var got: Array = []
		while got.size() < count and not free.is_empty():
			var c: Vector2i = free[rng.randi_range(0, free.size() - 1)]
			got.append([c.x, c.y])
			free = free.filter(func(o: Vector2i) -> bool: return absi(o.x - c.x) + absi(o.y - c.y) >= 2)
		if got.size() > best.size():
			best = got
		if best.size() >= count:
			break
	return best
