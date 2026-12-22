class_name SecretGarden
extends RefCounted
## The secret puzzles the garden opens. Board n opens at NEEDS[n-1] percent garden completion; after the ladder one new
## board opens per day. Each board pays once. Normal stages never depend on this. All numbers are [추정].
## State: {best: highest completion reached, cleared: boards cleared, day: day of the last daily board, seen: last board looked at}

const NEEDS := [20, 35, 50, 65, 80]
const GIFTS := {1: "butterfly_house", 3: "butterfly_lamp", 5: "flower_arch"}   # board -> decoration that is sold nowhere
const COINS := 120
const SEEDS := 3
const DAILY_COINS := 60
const DAILY_SEEDS := 2


static func fresh() -> Dictionary:
	return {"best": 0, "cleared": 0, "day": "", "seen": 0}


static func number(st: Dictionary) -> int:
	return int(st["cleared"]) + 1


static func need(n: int) -> int:
	return int(NEEDS[clampi(n, 1, NEEDS.size()) - 1])


static func is_daily(n: int) -> bool:
	return n > NEEDS.size()


static func gift_item(n: int) -> String:
	return str(GIFTS.get(n, ""))


## The board that gives this decoration (0 = none does).
static func board_of(id: String) -> int:
	for n in GIFTS:
		if GIFTS[n] == id:
			return n
	return 0


static func is_open(st: Dictionary, today: String) -> bool:
	var n := number(st)
	return int(st["best"]) >= need(n) and not (is_daily(n) and st["day"] == today)


static func reward(n: int) -> Dictionary:
	return {"coins": DAILY_COINS if is_daily(n) else COINS, "seeds": DAILY_SEEDS if is_daily(n) else SEEDS, "gift": gift_item(n)}


## Marks the open board as cleared and returns its reward; {} when it is not open.
static func clear(st: Dictionary, today: String) -> Dictionary:
	if not is_open(st, today):
		return {}
	var n := number(st)
	if is_daily(n):
		st["day"] = today
	st["cleared"] = n
	return reward(n)


static func sanitize(raw: Variant) -> Dictionary:
	var s := fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return s
	s["best"] = clampi(_int(raw.get("best")), 0, 100)
	s["cleared"] = clampi(_int(raw.get("cleared")), 0, ButterflyLevels.LAST - 1)
	s["day"] = str(raw.get("day", ""))
	s["seen"] = clampi(_int(raw.get("seen")), 0, ButterflyLevels.LAST)
	return s


static func _int(v: Variant) -> int:
	return int(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else 0
