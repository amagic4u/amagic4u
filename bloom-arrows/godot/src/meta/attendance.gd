class_name Attendance
extends RefCounted
## 7-day check-in. Missing a day restarts the streak; after day 7 the cycle starts again.

const REWARDS := [  # [coins, seeds] per streak day 1..7   [추정]
	[50, 1], [60, 1], [80, 2], [80, 1], [100, 2], [120, 2], [200, 5],
]


static func _day_number(day_key: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day_key + "T00:00:00") / 86400.0)


## state: {streak: int (days already claimed in the current cycle, 0-7), last_day: String}
static func can_claim(state: Dictionary, today: String) -> bool:
	return str(state.get("last_day", "")) != today


## The streak day (1-7) that claiming today would grant.
static func next_day(state: Dictionary, today: String) -> int:
	var last := str(state.get("last_day", ""))
	var streak := int(state.get("streak", 0))
	if last == "" or _day_number(today) - _day_number(last) > 1 or streak >= REWARDS.size():
		return 1
	return streak + 1


## Returns {ok, day, coins, seeds}. Going back in time (today earlier than last_day) grants nothing.
static func claim(state: Dictionary, today: String) -> Dictionary:
	var last := str(state.get("last_day", ""))
	if last != "" and _day_number(today) <= _day_number(last):
		return {"ok": false, "day": 0, "coins": 0, "seeds": 0}
	var day := next_day(state, today)
	state["streak"] = day
	state["last_day"] = today
	var r: Array = REWARDS[day - 1]
	return {"ok": true, "day": day, "coins": r[0], "seeds": r[1]}
