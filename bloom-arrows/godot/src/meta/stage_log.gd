class_name StageLog
extends RefCounted
## Local funnel record (nothing leaves the phone): per stage starts / clears / fails, rewarded-ad views, and the
## "struggle assist" that gives a few free moves after repeated failures on one stage.
## State: {stages: {id: [starts, clears, fails]}, fail_run: {stage, count}, assist_total, assist_day, assist_today, ads: {placement: n}}

const ASSIST_AFTER := 3        # failed attempts in a row on the same stage before the assist is offered [추정]
const ASSIST_MOVES := 2        # free extra moves [추정]
const ASSIST_PER_DAY := 3      # keeps the assist from replacing the revive / booster purchases [추정]
const MAX_STAGES := 600        # entries kept; endless stages beyond this are not tracked


static func fresh() -> Dictionary:
	return {"stages": {}, "fail_run": {"stage": 0, "count": 0}, "assist_total": 0, "assist_day": "", "assist_today": 0, "ads": {}}


static func sanitize(raw: Variant) -> Dictionary:
	var s := fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return s
	if typeof(raw.get("stages")) == TYPE_DICTIONARY:
		for k in raw["stages"]:
			var v: Variant = raw["stages"][k]
			if s["stages"].size() >= MAX_STAGES or typeof(v) != TYPE_ARRAY or v.size() != 3:
				continue
			s["stages"][str(int(str(k)))] = [maxi(0, int(v[0])), maxi(0, int(v[1])), maxi(0, int(v[2]))]
	var fr: Variant = raw.get("fail_run")
	if typeof(fr) == TYPE_DICTIONARY:
		s["fail_run"] = {"stage": maxi(0, int(fr.get("stage", 0))), "count": clampi(int(fr.get("count", 0)), 0, 1000)}
	s["assist_total"] = maxi(0, int(raw.get("assist_total", 0)))
	s["assist_day"] = str(raw.get("assist_day", ""))
	s["assist_today"] = maxi(0, int(raw.get("assist_today", 0)))
	if typeof(raw.get("ads")) == TYPE_DICTIONARY:
		for k in raw["ads"]:
			s["ads"][str(k)] = maxi(0, int(raw["ads"][k]))
	return s


static func _row(s: Dictionary, stage: int) -> Array:
	var key := str(stage)
	if not s["stages"].has(key):
		if s["stages"].size() >= MAX_STAGES:
			return [0, 0, 0]   # scratch row, not stored
		s["stages"][key] = [0, 0, 0]
	return s["stages"][key]


static func record_start(s: Dictionary, stage: int) -> void:
	_row(s, stage)[0] += 1


static func record_clear(s: Dictionary, stage: int) -> void:
	_row(s, stage)[1] += 1
	s["fail_run"] = {"stage": 0, "count": 0}


static func record_fail(s: Dictionary, stage: int) -> void:
	_row(s, stage)[2] += 1
	var fr: Dictionary = s["fail_run"]
	if fr["stage"] == stage:
		fr["count"] += 1
	else:
		s["fail_run"] = {"stage": stage, "count": 1}


static func record_ad(s: Dictionary, placement: int) -> void:
	var k := str(placement)
	s["ads"][k] = int(s["ads"].get(k, 0)) + 1


## True when the next start of `stage` should get the free moves.
static func assist_ready(s: Dictionary, stage: int, day: String) -> bool:
	var fr: Dictionary = s["fail_run"]
	if fr["stage"] != stage or fr["count"] < ASSIST_AFTER:
		return false
	return s["assist_day"] != day or s["assist_today"] < ASSIST_PER_DAY


## Uses the assist: restarts the failure count and returns the free moves.
static func use_assist(s: Dictionary, day: String) -> int:
	if s["assist_day"] != day:
		s["assist_day"] = day
		s["assist_today"] = 0
	s["assist_today"] += 1
	s["assist_total"] += 1
	s["fail_run"] = {"stage": s["fail_run"]["stage"], "count": 0}
	return ASSIST_MOVES


## The `n` stages with the highest fail rate (at least `min_starts` starts): [[stage, starts, clears, fails], ...].
static func hardest(s: Dictionary, n: int, min_starts: int = 2) -> Array:
	var rows: Array = []
	for k in s["stages"]:
		var v: Array = s["stages"][k]
		if v[0] >= min_starts:
			rows.append([int(k), v[0], v[1], v[2]])
	rows.sort_custom(func(a, b):
		var ra := float(a[3]) / float(a[1])
		var rb := float(b[3]) / float(b[1])
		return ra > rb or (ra == rb and a[1] > b[1]))
	return rows.slice(0, n)


static func total_ads(s: Dictionary) -> int:
	var t := 0
	for k in s["ads"]:
		t += int(s["ads"][k])
	return t


## Text pages for the hidden diagnostic view. page 1 = hardest stages, page 2 = ads and assists.
static func report(s: Dictionary, page: int) -> String:
	if page == 1:
		var lines: PackedStringArray = []
		for r in hardest(s, 4):
			lines.append("#%d  %d/%d/%d" % [r[0], r[1], r[2], r[3]])
		return Loc.t("시작/클리어/실패") + "\n" + ("\n".join(lines) if not lines.is_empty() else "-")
	var parts: PackedStringArray = []
	for k in s["ads"]:
		parts.append("%s:%d" % [k, s["ads"][k]])
	return Loc.t("광고 시청 %d") % total_ads(s) + "  (" + ", ".join(parts) + ")\n" + Loc.t("도움 이동 %d회") % int(s["assist_total"])
