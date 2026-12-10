class_name DailyMissions
extends RefCounted
## Three missions per day, derived deterministically from the date so every launch of the day agrees.

enum Kind { CLEAR_STAGES, BLOOM_PATHS, SCORE_TOTAL, PLANT_SEEDS }

# kind -> [min_target, max_target, coins, seeds]   [추정]
const TABLE := {
	Kind.CLEAR_STAGES: [2, 4, 40, 1],
	Kind.BLOOM_PATHS: [3, 6, 50, 1],
	Kind.SCORE_TOTAL: [500, 1200, 40, 1],
	Kind.PLANT_SEEDS: [1, 2, 30, 0],
}
const COUNT := 3


## state: {day_key: String, items: Array[{kind, target, progress, claimed, coins, seeds}]}
static func ensure_today(state: Dictionary, day_key: String) -> void:
	if state.get("day_key", "") == day_key and typeof(state.get("items")) == TYPE_ARRAY and state["items"].size() == COUNT:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day_key.hash()
	var kinds: Array = Kind.values()
	for i in range(kinds.size() - 1, 0, -1):  # Fisher-Yates with the day seed
		var j := rng.randi_range(0, i)
		var t: Variant = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = t
	var items: Array = []
	for n in COUNT:
		var k: int = kinds[n]
		var row: Array = TABLE[k]
		var target: int = rng.randi_range(row[0], row[1])
		if k == Kind.SCORE_TOTAL:
			target = int(round(target / 100.0)) * 100
		items.append({"kind": k, "target": target, "progress": 0, "claimed": false, "coins": row[2], "seeds": row[3]})
	state["day_key"] = day_key
	state["items"] = items


static func add_progress(state: Dictionary, kind: int, amount: int) -> void:
	if amount <= 0 or typeof(state.get("items")) != TYPE_ARRAY:
		return
	for it in state["items"]:
		if int(it["kind"]) == kind and not it["claimed"]:
			it["progress"] = mini(int(it["progress"]) + amount, int(it["target"]))


static func is_complete(item: Dictionary) -> bool:
	return int(item["progress"]) >= int(item["target"])


## Returns {ok, coins, seeds}. A mission can be claimed only once and only when complete.
static func claim(state: Dictionary, index: int) -> Dictionary:
	var items: Array = state.get("items", [])
	if index < 0 or index >= items.size():
		return {"ok": false, "coins": 0, "seeds": 0}
	var it: Dictionary = items[index]
	if it["claimed"] or not is_complete(it):
		return {"ok": false, "coins": 0, "seeds": 0}
	it["claimed"] = true
	return {"ok": true, "coins": int(it["coins"]), "seeds": int(it["seeds"])}


static func title(item: Dictionary) -> String:
	var t: int = item["target"]
	match int(item["kind"]):
		Kind.CLEAR_STAGES:
			return Loc.t("스테이지 %d번 클리어") % t
		Kind.BLOOM_PATHS:
			return Loc.t("5칸 이상 경로 %d번") % t
		Kind.SCORE_TOTAL:
			return Loc.t("점수 %d점 모으기") % t
		_:
			return Loc.t("씨앗 %d개 심기") % t
