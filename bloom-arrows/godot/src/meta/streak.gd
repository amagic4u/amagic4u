class_name Streak
extends RefCounted
## Consecutive days with at least one cleared stage. A missed day restarts at 1 (and re-arms the milestone rewards).
## Separate from Attendance (which only needs the app opened). State: {count, last_day, claimed: Array[int]}.

const MILESTONES := {   # streak day -> [coins, seeds, hints]   [추정]
	3: [60, 1, 0],
	7: [150, 2, 1],
	14: [300, 3, 1],
	30: [800, 6, 2],
}


static func _day_number(day_key: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day_key + "T00:00:00") / 86400.0)


static func fresh() -> Dictionary:
	return {"count": 0, "last_day": "", "claimed": []}


## Call after a stage clear. Going back in time (today earlier than last_day) changes nothing.
static func record_clear(state: Dictionary, today: String) -> void:
	var last := str(state.get("last_day", ""))
	if last == today:
		return
	if last != "" and _day_number(today) < _day_number(last):
		return
	if last != "" and _day_number(today) - _day_number(last) == 1:
		state["count"] = int(state.get("count", 0)) + 1
	else:
		state["count"] = 1
		state["claimed"] = []
	state["last_day"] = today


## The streak shown to the player: it already ended when a whole day was skipped (until the next clear restarts it).
static func current(state: Dictionary, today: String) -> int:
	var last := str(state.get("last_day", ""))
	if last == "":
		return 0
	var gap := _day_number(today) - _day_number(last)
	return int(state.get("count", 0)) if gap <= 1 else 0


static func next_milestone(count: int) -> int:
	var days: Array = MILESTONES.keys()
	days.sort()
	for d in days:
		if int(d) > count:
			return int(d)
	return -1


## The smallest reached-but-unclaimed milestone, or -1.
static func claimable(state: Dictionary, today: String) -> int:
	var count := current(state, today)
	var days: Array = MILESTONES.keys()
	days.sort()
	for d in days:
		if int(d) <= count and not (state.get("claimed", []) as Array).has(int(d)):
			return int(d)
	return -1


## Returns {ok, day, coins, seeds, hints}.
static func claim(state: Dictionary, today: String) -> Dictionary:
	var d := claimable(state, today)
	if d < 0:
		return {"ok": false, "day": 0, "coins": 0, "seeds": 0, "hints": 0}
	(state["claimed"] as Array).append(d)
	var r: Array = MILESTONES[d]
	return {"ok": true, "day": d, "coins": r[0], "seeds": r[1], "hints": r[2]}


static func sanitize(raw: Variant) -> Dictionary:
	var s := fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return s
	s["count"] = clampi(int(raw.get("count", 0)), 0, 100000)
	s["last_day"] = str(raw.get("last_day", ""))
	if typeof(raw.get("claimed")) == TYPE_ARRAY:
		for d in raw["claimed"]:
			if MILESTONES.has(int(d)) and not (s["claimed"] as Array).has(int(d)):
				(s["claimed"] as Array).append(int(d))
	return s
