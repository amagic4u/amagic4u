class_name AdPolicy
extends RefCounted
## Opt-in rewarded ads only. UI shows a button iff can_offer().allowed AND the SDK reports an ad is loaded.

enum Placement { DOUBLE_REWARD, REVIVE_MOVES, HINT, GARDEN_BOOST, DAILY_BOX, OFFLINE_DOUBLE }
enum Deny { NONE, ADS_REMOVED, TUTORIAL_GATE, PER_ATTEMPT_LIMIT, DAILY_CAP, COOLDOWN }

const FIRST_AD_LEVEL := 6  # levels 1-5: no offers [제안]

# daily_cap, cooldown_seconds, once_per_attempt   [추정: 플레이테스트로 조정]
const DEFAULT_RULES := {
	Placement.DOUBLE_REWARD: {"cap": 30, "cooldown": 0, "once": true},
	Placement.REVIVE_MOVES: {"cap": 15, "cooldown": 0, "once": true},
	Placement.HINT: {"cap": 5, "cooldown": 30, "once": false},
	Placement.GARDEN_BOOST: {"cap": 9, "cooldown": 60, "once": false},
	Placement.DAILY_BOX: {"cap": 3, "cooldown": 3600, "once": false},
	Placement.OFFLINE_DOUBLE: {"cap": 3, "cooldown": 0, "once": true},
}

var ads_removed: bool = false
## Persisted: {day_key: String, counts: {String: int}, last_watched: {String: float}}
var state: Dictionary = {"day_key": "", "counts": {}, "last_watched": {}}

var _now: Callable  # () -> float unix seconds UTC
var _rules: Dictionary
var _attempt_used: Dictionary = {}


func _init(now_fn: Callable, p_state: Dictionary = {}, p_rules: Dictionary = DEFAULT_RULES) -> void:
	_now = now_fn
	_rules = p_rules
	if not p_state.is_empty():
		state = p_state


func _roll_day() -> void:
	var key := Time.get_date_string_from_unix_time(int(_now.call()))
	if state["day_key"] != key:
		state["day_key"] = key
		state["counts"] = {}


func can_offer(placement: int, highest_level_cleared: int, attempt_id: String = "") -> Dictionary:
	if ads_removed:
		return _deny(Deny.ADS_REMOVED)
	if highest_level_cleared + 1 < FIRST_AD_LEVEL:
		return _deny(Deny.TUTORIAL_GATE)
	_roll_day()
	var rule: Dictionary = _rules[placement]
	var k := str(placement)
	if rule["once"] and attempt_id != "" and _attempt_used.has(k + "|" + attempt_id):
		return _deny(Deny.PER_ATTEMPT_LIMIT)
	if int(state["counts"].get(k, 0)) >= int(rule["cap"]):
		return _deny(Deny.DAILY_CAP)
	if rule["cooldown"] > 0 and state["last_watched"].has(k):
		# A rewound clock (negative elapsed) keeps the cooldown active.
		if float(_now.call()) - float(state["last_watched"][k]) < float(rule["cooldown"]):
			return _deny(Deny.COOLDOWN)
	return {"allowed": true, "reason": Deny.NONE}


## Call ONLY after the SDK reports the reward was earned.
func record_watched(placement: int, attempt_id: String = "") -> void:
	_roll_day()
	var k := str(placement)
	state["counts"][k] = int(state["counts"].get(k, 0)) + 1
	state["last_watched"][k] = float(_now.call())
	if attempt_id != "":
		_attempt_used[k + "|" + attempt_id] = true


func _deny(reason: int) -> Dictionary:
	return {"allowed": false, "reason": reason}
