class_name SecretGarden
extends RefCounted
## The secret puzzles the garden opens, one ladder per kind. Board n opens at NEEDS[kind][n-1] percent garden completion;
## after the ladder one new board of that kind opens per day. Each board pays once. Normal stages never depend on this.
## All numbers are [추정].
## State: {best: highest completion reached, cleared: boards cleared, day: day of the last daily board, seen: last board
## looked at, moon: {cleared, day, seen}}. The butterfly fields stay at the top level, as in the first saves.

enum Kind { BUTTERFLY, MOON }
const KINDS := [Kind.BUTTERFLY, Kind.MOON]
const LADDER := 5
const NEEDS := [[20, 35, 50, 65, 80], [40, 50, 60, 70, 80]]
const GIFTS := [   # board -> decoration that is sold nowhere
	{1: "butterfly_house", 3: "butterfly_lamp", 5: "flower_arch"},
	{1: "moon_rabbit", 3: "primrose_bed", 5: "moon_swing"},
]
const COINS := 120
const SEEDS := 3
const DAILY_COINS := 60
const DAILY_SEEDS := 2


static func fresh() -> Dictionary:
	return {"best": 0, "cleared": 0, "day": "", "seen": 0, "moon": {"cleared": 0, "day": "", "seen": 0}}


## The part of the state that belongs to one kind: {cleared, day, seen}.
static func track(st: Dictionary, kind: int) -> Dictionary:
	return st["moon"] if kind == Kind.MOON else st


static func name_of(kind: int) -> String:
	return Loc.t("달빛 정원") if kind == Kind.MOON else Loc.t("나비 길")


static func stage_id(n: int, kind: int) -> int:
	return MoonlightLevels.stage_id(n) if kind == Kind.MOON else ButterflyLevels.stage_id(n)


static func kind_of_stage(id: int) -> int:
	return Kind.MOON if MoonlightLevels.is_stage(id) else Kind.BUTTERFLY


static func number(st: Dictionary, kind: int = Kind.BUTTERFLY) -> int:
	return int(track(st, kind)["cleared"]) + 1


static func need(n: int, kind: int = Kind.BUTTERFLY) -> int:
	return int(NEEDS[kind][clampi(n, 1, LADDER) - 1])


static func is_daily(n: int) -> bool:
	return n > LADDER


static func gift_item(n: int, kind: int = Kind.BUTTERFLY) -> String:
	return str(GIFTS[kind].get(n, ""))


## Where a decoration comes from: (kind, board); board 0 = no secret puzzle gives it.
static func source_of(id: String) -> Vector2i:
	for kind in KINDS:
		for n in GIFTS[kind]:
			if GIFTS[kind][n] == id:
				return Vector2i(kind, n)
	return Vector2i.ZERO


static func is_open(st: Dictionary, today: String, kind: int = Kind.BUTTERFLY) -> bool:
	var n := number(st, kind)
	return int(st["best"]) >= need(n, kind) and not (is_daily(n) and track(st, kind)["day"] == today)


static func reward(n: int, kind: int = Kind.BUTTERFLY) -> Dictionary:
	return {"coins": DAILY_COINS if is_daily(n) else COINS, "seeds": DAILY_SEEDS if is_daily(n) else SEEDS, "gift": gift_item(n, kind)}


## Marks the open board as cleared and returns its reward; {} when it is not open.
static func clear(st: Dictionary, today: String, kind: int = Kind.BUTTERFLY) -> Dictionary:
	if not is_open(st, today, kind):
		return {}
	var n := number(st, kind)
	if is_daily(n):
		track(st, kind)["day"] = today
	track(st, kind)["cleared"] = n
	return reward(n, kind)


static func sanitize(raw: Variant) -> Dictionary:
	var s := fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return s
	s["best"] = clampi(_int(raw.get("best")), 0, 100)
	_read_track(s, raw)
	if typeof(raw.get("moon")) == TYPE_DICTIONARY:
		_read_track(s["moon"], raw["moon"])
	return s


static func _read_track(t: Dictionary, raw: Dictionary) -> void:
	t["cleared"] = clampi(_int(raw.get("cleared")), 0, ButterflyLevels.LAST - 1)
	t["day"] = str(raw.get("day", ""))
	t["seen"] = clampi(_int(raw.get("seen")), 0, ButterflyLevels.LAST)


static func _int(v: Variant) -> int:
	return int(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else 0
