class_name EconomyLog
extends RefCounted
## Running totals of coins earned and spent (all time and per day), so the coin balance can be tuned from real play.
## State: {earned, spent, day, earned_today, spent_today, spent_by: {tag: coins}}


static func fresh() -> Dictionary:
	return {"earned": 0, "spent": 0, "day": "", "earned_today": 0, "spent_today": 0}


static func sanitize(raw: Variant) -> Dictionary:
	var s := fresh()
	if typeof(raw) == TYPE_DICTIONARY:
		for k in ["earned", "spent", "earned_today", "spent_today"]:
			s[k] = maxi(0, int(raw.get(k, 0)))
		s["day"] = str(raw.get("day", ""))
	return s


## Records a change of the coin balance (positive = earned, negative = spent) on `day`.
static func track(s: Dictionary, delta: int, day: String) -> void:
	if delta == 0:
		return
	if s["day"] != day:
		s["day"] = day
		s["earned_today"] = 0
		s["spent_today"] = 0
	if delta > 0:
		s["earned"] += delta
		s["earned_today"] += delta
	else:
		s["spent"] -= delta
		s["spent_today"] -= delta


static func summary(s: Dictionary) -> String:
	return Loc.t("코인 수입 %d / 지출 %d (오늘 %d / %d)") % [s["earned"], s["spent"], s["earned_today"], s["spent_today"]]
