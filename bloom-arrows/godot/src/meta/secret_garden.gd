class_name SecretGarden
extends RefCounted
## The secret puzzles the garden opens, one ladder per kind. Board n opens at NEEDS[kind][n-1] percent garden completion;
## after the ladder one new board of that kind opens per day. Each board pays once. Normal stages never depend on this.
## All numbers are [추정].
## State: {best: highest completion reached, cleared: boards cleared, day: day of the last daily board, seen: last board
## looked at, moon: {cleared, day, seen}, seed and dream: the same}. The butterfly fields stay at the top level, as in the first saves.

enum Kind { BUTTERFLY, MOON, SEED, DREAM }
const KINDS := [Kind.BUTTERFLY, Kind.MOON, Kind.SEED, Kind.DREAM]
const OWN_TRACK := {Kind.MOON: "moon", Kind.SEED: "seed", Kind.DREAM: "dream"}   # kinds with a part of their own in the state
const LADDER := 5
const NEEDS := [[20, 35, 50, 65, 80], [40, 50, 60, 70, 80], [60, 66, 72, 78, 84], [80, 80, 80, 80, 80]]   # the dream boards wait only for each other
const GIFTS := [   # board -> decoration that is sold nowhere
	{1: "butterfly_house", 3: "butterfly_lamp", 5: "flower_arch"},
	{1: "moon_rabbit", 3: "primrose_bed", 5: "moon_swing"},
	{1: "sprout_cart", 3: "sunflower_pot", 5: "glass_house"},
	{1: "pinwheels", 3: "rainbow_bridge", 5: "carousel"},
]
const COINS := 120
const SEEDS := 3
const DAILY_COINS := 60
const DAILY_SEEDS := 2


static func fresh() -> Dictionary:
	var s := {"best": 0, "cleared": 0, "day": "", "seen": 0}
	for key in OWN_TRACK.values():
		s[key] = {"cleared": 0, "day": "", "seen": 0}
	return s


## The part of the state that belongs to one kind: {cleared, day, seen}.
static func track(st: Dictionary, kind: int) -> Dictionary:
	return st[OWN_TRACK[kind]] if OWN_TRACK.has(kind) else st


static func name_of(kind: int) -> String:
	return [Loc.t("나비 길"), Loc.t("달빛 정원"), Loc.t("씨앗 지키기"), Loc.t("꿈의 정원")][kind]


static func stage_id(n: int, kind: int) -> int:
	match kind:
		Kind.MOON:
			return MoonlightLevels.stage_id(n)
		Kind.SEED:
			return SeedLevels.stage_id(n)
		Kind.DREAM:
			return DreamLevels.stage_id(n)
	return ButterflyLevels.stage_id(n)


static func kind_of_stage(id: int) -> int:
	if SeedLevels.is_stage(id):
		return Kind.SEED
	if DreamLevels.is_stage(id):
		return Kind.DREAM
	return Kind.MOON if MoonlightLevels.is_stage(id) else Kind.BUTTERFLY


## "나비 길 3": the name of a board, for the head of the game screen.
static func title_of(id: int) -> String:
	if SeedLevels.is_stage(id):
		return Loc.t("씨앗 지키기 %d") % SeedLevels.number(id)
	if DreamLevels.is_stage(id):
		return Loc.t("꿈의 정원 %d") % DreamLevels.number(id)
	if MoonlightLevels.is_stage(id):
		return Loc.t("달빛 정원 %d") % MoonlightLevels.number(id)
	return Loc.t("나비 길 %d") % ButterflyLevels.number(id)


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
	for key in OWN_TRACK.values():
		if typeof(raw.get(key)) == TYPE_DICTIONARY:
			_read_track(s[key], raw[key])
	return s


static func _read_track(t: Dictionary, raw: Dictionary) -> void:
	t["cleared"] = clampi(_int(raw.get("cleared")), 0, ButterflyLevels.LAST - 1)
	t["day"] = str(raw.get("day", ""))
	t["seen"] = clampi(_int(raw.get("seen")), 0, ButterflyLevels.LAST)


static func _int(v: Variant) -> int:
	return int(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else 0
