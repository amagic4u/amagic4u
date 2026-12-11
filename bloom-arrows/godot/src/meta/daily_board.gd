class_name DailyBoard
extends RefCounted
## One fixed board per calendar day (device date). The stage number comes from the day, so every device plays the same
## layout (EndlessLevels is deterministic). One reward per day after the first clear; three stars add a hint.
## State: {day_key, best_score, best_stars, attempts, claimed}

const STAGE_BASE := 20000
const COINS := 60      # [추정]
const SEEDS := 1
const HINTS_AT_3 := 1


static func fresh() -> Dictionary:
	return {"day_key": "", "best_score": 0, "best_stars": 0, "attempts": 0, "claimed": false}


static func day_number(day_key: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day_key + "T00:00:00") / 86400.0)


static func stage_for(day_key: String) -> int:
	return STAGE_BASE + day_number(day_key)


static func ensure(state: Dictionary, day_key: String) -> void:
	if state.get("day_key", "") == day_key:
		return
	var f := fresh()
	f["day_key"] = day_key
	state.clear()
	state.merge(f)


## Returns true when `score` is a new best (only clears improve the record; a failed try only counts).
static func record(state: Dictionary, cleared: bool, score: int, stars: int) -> bool:
	state["attempts"] = int(state.get("attempts", 0)) + 1
	if not cleared:
		return false
	var improved := score > int(state.get("best_score", 0))
	if improved:
		state["best_score"] = score
	state["best_stars"] = maxi(int(state.get("best_stars", 0)), clampi(stars, 1, 3))
	return improved


static func claimable(state: Dictionary) -> bool:
	return int(state.get("best_stars", 0)) >= 1 and state.get("claimed", false) != true


## {ok, coins, seeds, hints}. Hints depend on the stars reached when claiming.
static func claim(state: Dictionary) -> Dictionary:
	if not claimable(state):
		return {"ok": false, "coins": 0, "seeds": 0, "hints": 0}
	state["claimed"] = true
	return {"ok": true, "coins": COINS, "seeds": SEEDS, "hints": HINTS_AT_3 if int(state["best_stars"]) >= 3 else 0}


static func sanitize(raw: Variant) -> Dictionary:
	var s := fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return s
	s["day_key"] = str(raw.get("day_key", ""))
	s["best_score"] = clampi(int(raw.get("best_score", 0)), 0, 100000000)
	s["best_stars"] = clampi(int(raw.get("best_stars", 0)), 0, 3)
	s["attempts"] = clampi(int(raw.get("attempts", 0)), 0, 1000000)
	s["claimed"] = typeof(raw.get("claimed")) == TYPE_BOOL and raw["claimed"]
	return s
