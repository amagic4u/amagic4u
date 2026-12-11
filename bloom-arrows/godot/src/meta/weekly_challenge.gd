class_name WeeklyChallenge
extends RefCounted
## One fixed board per calendar week (Monday start, device date). The stage number is derived from the week, so every
## device plays the same layout (EndlessLevels is deterministic) with no server. Rewards are tiered by stars (1-3).
## State: {week_key, best_score, best_stars, attempts, claimed: {"1": bool, "2": bool, "3": bool}, prev_best: int}

const STAGE_BASE := 10000
# stars -> [coins, seeds, hints]   [추정]
const TIERS := {1: [80, 1, 0], 2: [150, 2, 0], 3: [300, 3, 1]}


static func fresh() -> Dictionary:
	return {"week_key": "", "best_score": 0, "best_stars": 0, "attempts": 0, "claimed": {"1": false, "2": false, "3": false}, "prev_best": 0}


static func week_number(week_key: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(week_key + "T00:00:00") / 86400.0) / 7


## Stage number of the week that starts on `week_key` (a Monday date).
static func stage_for(week_key: String) -> int:
	return STAGE_BASE + week_number(week_key)


## Whole days until the next Monday, counting today (1 on a Sunday, 7 on a Monday).
static func days_left(day_key: String) -> int:
	var days := int(Time.get_unix_time_from_datetime_string(day_key + "T00:00:00") / 86400.0)
	return 7 - (days + 3) % 7


## Starts a new week: keeps last week's best score as `prev_best`.
static func ensure(state: Dictionary, day_key: String) -> void:
	var key := WeeklyGoals.week_key(day_key)
	if state.get("week_key", "") == key:
		return
	var prev := int(state.get("best_score", 0)) if state.get("week_key", "") != "" else int(state.get("prev_best", 0))
	var f := fresh()
	f["week_key"] = key
	f["prev_best"] = prev
	state.clear()
	state.merge(f)


## Records one attempt. Returns true when `score` is a new best (clears only improve the record; a failed try only counts).
static func record(state: Dictionary, cleared: bool, score: int, stars: int) -> bool:
	state["attempts"] = int(state.get("attempts", 0)) + 1
	if not cleared:
		return false
	var improved := score > int(state.get("best_score", 0))
	if improved:
		state["best_score"] = score
	state["best_stars"] = maxi(int(state.get("best_stars", 0)), clampi(stars, 1, 3))
	return improved


static func is_claimed(state: Dictionary, tier: int) -> bool:
	var c: Variant = state.get("claimed")
	return typeof(c) == TYPE_DICTIONARY and c.get(str(tier), false) == true


static func is_reached(state: Dictionary, tier: int) -> bool:
	return int(state.get("best_stars", 0)) >= tier


static func claimable(state: Dictionary, tier: int) -> bool:
	return TIERS.has(tier) and is_reached(state, tier) and not is_claimed(state, tier)


static func any_claimable(state: Dictionary) -> bool:
	for t in TIERS:
		if claimable(state, t):
			return true
	return false


## {ok, coins, seeds, hints}. Marks the tier as taken.
static func claim(state: Dictionary, tier: int) -> Dictionary:
	if not claimable(state, tier):
		return {"ok": false, "coins": 0, "seeds": 0, "hints": 0}
	state["claimed"][str(tier)] = true
	var row: Array = TIERS[tier]
	return {"ok": true, "coins": row[0], "seeds": row[1], "hints": row[2]}


static func sanitize(raw: Variant) -> Dictionary:
	var s := fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return s
	s["week_key"] = str(raw.get("week_key", ""))
	s["best_score"] = clampi(int(raw.get("best_score", 0)), 0, 100000000)
	s["best_stars"] = clampi(int(raw.get("best_stars", 0)), 0, 3)
	s["attempts"] = clampi(int(raw.get("attempts", 0)), 0, 1000000)
	s["prev_best"] = clampi(int(raw.get("prev_best", 0)), 0, 100000000)
	var c: Variant = raw.get("claimed")
	if typeof(c) == TYPE_DICTIONARY:
		for t in ["1", "2", "3"]:
			s["claimed"][t] = typeof(c.get(t)) == TYPE_BOOL and c[t]
	return s
