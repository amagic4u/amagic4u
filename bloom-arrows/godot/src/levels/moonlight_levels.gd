class_name MoonlightLevels
extends RefCounted
## Boards of the secret puzzle "달빛 정원": a small lit patch, the rest dark, moonflowers asleep in the dark. Endless and
## deterministic like ButterflyLevels. Numbers are calibrated with GreedyBot (tools/calibrate_secret.gd), [추정].

const BASE := 20000          # stage ids 20001-29999 (daily boards use 20000 + day number, above 40000 since October 2024)
const LAST := 9999
const WIDTH := 6
const HEIGHT := 7
const MAX_BUDS := 7
const TRIES := 80


static func stage_id(n: int) -> int:
	return BASE + clampi(n, 1, LAST)


static func is_stage(id: int) -> bool:
	return id > BASE and id <= BASE + LAST


static func number(id: int) -> int:
	return id - BASE


## Three flowers at first, one more every third board.
static func buds_for(n: int) -> int:
	return mini(MAX_BUDS, 3 + n / 3)


static func colors_for(n: int) -> int:
	return 4 if n < 8 else 5


static func moves_for(n: int) -> int:
	return ceili(8.0 + buds_for(n) * 1.5) + (3 if n == 1 else 0) + (3 if colors_for(n) == 5 else 0)


## Same shape as LevelLoader.load_*: {ok, level, warnings, error}.
static func make(n: int) -> Dictionary:
	n = clampi(n, 1, LAST)
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 32452843 + 7
	var out := {}
	for attempt in TRIES:
		out = LevelLoader.parse(_dict(n, rng))
		if out["ok"] and out["level"].marks.size() == buds_for(n) and Availability.has_any_valid_path(out["level"].build_board()):
			return out
	return out


static func _dict(n: int, rng: RandomNumberGenerator) -> Dictionary:
	var colors := colors_for(n)
	var tiles: Array = []
	for y in HEIGHT:
		for x in WIDTH:
			tiles.append({"x": x, "y": y, "type": "arrow", "color": rng.randi_range(0, colors - 1)})
	var corner := Vector2i(rng.randi_range(0, WIDTH - 3), rng.randi_range(0, HEIGHT - 3))   # the lit patch: 3 x 3
	var lit: Array = []
	for y in 3:
		for x in 3:
			lit.append([corner.x + x, corner.y + y])
	return {"stage_id": stage_id(n), "width": WIDTH, "height": HEIGHT, "moves": moves_for(n), "star_moves": ceili(moves_for(n) * 0.4), "colors": colors, "tiles": tiles,
		"spawn": {"bomb": 20, "rainbow": 25}, "objective": {"type": "light"}, "lit": lit, "marks": _buds(buds_for(n), Rect2i(corner, Vector2i(3, 3)), rng)}


## Flowers asleep at least two steps from the light and from each other, so each asks for its own way.
static func _buds(count: int, patch: Rect2i, rng: RandomNumberGenerator) -> Array:
	var best: Array = []
	for attempt in 40:
		var free: Array = []
		for y in HEIGHT:
			for x in WIDTH:
				var c := Vector2i(x, y)
				var d := c - c.clamp(patch.position, patch.end - Vector2i.ONE)
				if absi(d.x) + absi(d.y) >= 2:
					free.append(c)
		var got: Array = []
		while got.size() < count and not free.is_empty():
			var c: Vector2i = free[rng.randi_range(0, free.size() - 1)]
			got.append([c.x, c.y])
			free = free.filter(func(o: Vector2i) -> bool: return absi(o.x - c.x) + absi(o.y - c.y) >= 3)
		if got.size() > best.size():
			best = got
		if best.size() >= count:
			break
	return best
