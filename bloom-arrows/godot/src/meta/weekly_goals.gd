class_name WeeklyGoals
extends RefCounted
## Three fixed goals per calendar week (Monday start, device date). Progress is shared by every attempt in the week.
## State: {week_key: String (the Monday's date), items: Array[{kind, target, progress, claimed, coins, seeds}]}

enum Kind { CLEARS, BLOOMS, BONUS_MISSIONS }

# kind -> [target, coins, seeds]   [추정]
const TABLE := {
	Kind.CLEARS: [15, 120, 2],
	Kind.BLOOMS: [30, 120, 2],
	Kind.BONUS_MISSIONS: [6, 150, 3],
}
const ORDER := [Kind.CLEARS, Kind.BLOOMS, Kind.BONUS_MISSIONS]


## Date string (YYYY-MM-DD) of the Monday that starts the week containing `day_key`.
static func week_key(day_key: String) -> String:
	var days := int(Time.get_unix_time_from_datetime_string(day_key + "T00:00:00") / 86400.0)
	var monday := days - (days + 3) % 7   # 1970-01-01 was a Thursday
	return Time.get_date_string_from_unix_time(monday * 86400)


static func ensure_week(state: Dictionary, day_key: String) -> void:
	var key := week_key(day_key)
	if state.get("week_key", "") == key and typeof(state.get("items")) == TYPE_ARRAY and state["items"].size() == ORDER.size():
		return
	var items: Array = []
	for k in ORDER:
		var row: Array = TABLE[k]
		items.append({"kind": int(k), "target": row[0], "progress": 0, "claimed": false, "coins": row[1], "seeds": row[2]})
	state["week_key"] = key
	state["items"] = items


static func add_progress(state: Dictionary, kind: int, amount: int) -> void:
	if amount <= 0 or typeof(state.get("items")) != TYPE_ARRAY:
		return
	for it in state["items"]:
		if int(it["kind"]) == kind:
			it["progress"] = mini(int(it["progress"]) + amount, int(it["target"]))


static func is_complete(item: Dictionary) -> bool:
	return int(item["progress"]) >= int(item["target"])


static func any_claimable(state: Dictionary) -> bool:
	for it in state.get("items", []):
		if is_complete(it) and not it["claimed"]:
			return true
	return false


static func title(item: Dictionary) -> String:
	var t: int = item["target"]
	match int(item["kind"]):
		Kind.CLEARS:
			return Loc.t("스테이지 %d판 클리어") % t
		Kind.BLOOMS:
			return Loc.t("5칸 이상 경로 %d번 만들기") % t
		_:
			return Loc.t("보너스 미션 %d번 달성") % t


## Returns {ok, coins, seeds}. Claimable once, only when complete.
static func claim(state: Dictionary, index: int) -> Dictionary:
	var items: Array = state.get("items", [])
	if index < 0 or index >= items.size():
		return {"ok": false, "coins": 0, "seeds": 0}
	var it: Dictionary = items[index]
	if it["claimed"] or not is_complete(it):
		return {"ok": false, "coins": 0, "seeds": 0}
	it["claimed"] = true
	return {"ok": true, "coins": int(it["coins"]), "seeds": int(it["seeds"])}


## Defensive copy for loading a save: shape/targets come from TABLE, only progress/claimed are taken from the file.
static func sanitize(raw: Variant) -> Dictionary:
	var s := {"week_key": "", "items": []}
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("items")) != TYPE_ARRAY or raw["items"].size() != ORDER.size():
		return s
	s["week_key"] = str(raw.get("week_key", ""))
	for i in ORDER.size():
		var src: Variant = raw["items"][i]
		var row: Array = TABLE[ORDER[i]]
		var prog := 0
		var claimed := false
		if typeof(src) == TYPE_DICTIONARY:
			prog = clampi(int(src.get("progress", 0)), 0, int(row[0]))
			claimed = typeof(src.get("claimed")) == TYPE_BOOL and src["claimed"]
		s["items"].append({"kind": int(ORDER[i]), "target": row[0], "progress": prog, "claimed": claimed, "coins": row[1], "seeds": row[2]})
	return s
