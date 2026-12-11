extends TestCase
## Clear streak, weekly goals and their MetaService wiring.

const SAVE := "user://_test_streak.json"
const T0 := 1_800_000_000.0   # 2027-01-15 (Friday) 08:00 UTC


func _cleanup() -> void:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_streak_counts_consecutive_days_and_resets() -> void:
	var s := Streak.fresh()
	Streak.record_clear(s, "2027-01-15")
	Streak.record_clear(s, "2027-01-15")   # same day twice: no change
	eq(Streak.current(s, "2027-01-15"), 1)
	Streak.record_clear(s, "2027-01-16")
	Streak.record_clear(s, "2027-01-17")
	eq(Streak.current(s, "2027-01-17"), 3)
	eq(Streak.current(s, "2027-01-18"), 3, "still alive the day after the last clear")
	eq(Streak.current(s, "2027-01-19"), 3, "one skipped day is covered by the weekly rest day")
	eq(Streak.current(s, "2027-01-20"), 0, "two skipped days end it")
	Streak.record_clear(s, "2027-01-20")
	eq(Streak.current(s, "2027-01-20"), 1)


func test_streak_clock_rewound_changes_nothing() -> void:
	var s := Streak.fresh()
	Streak.record_clear(s, "2027-01-15")
	Streak.record_clear(s, "2027-01-16")
	Streak.record_clear(s, "2027-01-10")
	eq(int(s["count"]), 2)
	eq(str(s["last_day"]), "2027-01-16")


func test_streak_milestones_claim_once_and_rearm() -> void:
	var s := Streak.fresh()
	for d in ["2027-01-15", "2027-01-16", "2027-01-17"]:
		Streak.record_clear(s, d)
	eq(Streak.claimable(s, "2027-01-17"), 3)
	var r := Streak.claim(s, "2027-01-17")
	check(r["ok"] and int(r["coins"]) > 0, "day 3 reward")
	check(not Streak.claim(s, "2027-01-17")["ok"], "claimed once")
	eq(Streak.next_milestone(3), 7)
	eq(Streak.next_milestone(30), -1)
	Streak.record_clear(s, "2027-01-25")   # streak broke -> milestones armed again
	eq((s["claimed"] as Array).size(), 0)


func test_streak_sanitize_drops_garbage() -> void:
	var s := Streak.sanitize({"count": -5, "last_day": 7, "claimed": [3, 3, 99, "x"]})
	eq(int(s["count"]), 0)
	eq((s["claimed"] as Array).size(), 1)
	eq(Streak.sanitize("junk"), Streak.fresh())


func test_week_key_is_monday() -> void:
	eq(WeeklyGoals.week_key("2027-01-15"), "2027-01-11")   # Friday -> Monday
	eq(WeeklyGoals.week_key("2027-01-11"), "2027-01-11")
	eq(WeeklyGoals.week_key("2027-01-17"), "2027-01-11")   # Sunday still belongs to that week
	eq(WeeklyGoals.week_key("2027-01-18"), "2027-01-18")
	eq(WeeklyGoals.week_key("2027-01-01"), "2026-12-28")   # across the year boundary


func test_weekly_goals_progress_claim_and_new_week() -> void:
	var st := {}
	WeeklyGoals.ensure_week(st, "2027-01-15")
	eq(st["items"].size(), 3)
	WeeklyGoals.add_progress(st, WeeklyGoals.Kind.CLEARS, 100)
	eq(int(st["items"][0]["progress"]), 15, "progress capped at the target")
	check(WeeklyGoals.claim(st, 0)["ok"])
	check(not WeeklyGoals.claim(st, 0)["ok"], "claimed once")
	check(not WeeklyGoals.claim(st, 1)["ok"], "incomplete goal")
	WeeklyGoals.ensure_week(st, "2027-01-17")   # same week keeps progress
	check(bool(st["items"][0]["claimed"]))
	WeeklyGoals.ensure_week(st, "2027-01-18")   # next week resets
	eq(int(st["items"][0]["progress"]), 0)
	check(not bool(st["items"][0]["claimed"]))


func test_weekly_sanitize_uses_table_targets() -> void:
	var raw := {"week_key": "2027-01-11", "items": [
		{"kind": 0, "target": 1, "progress": 999, "claimed": true},
		{"kind": 1, "target": 1, "progress": -4, "claimed": false},
		{"kind": 2, "target": 1, "progress": 2, "claimed": "yes"},
	]}
	var s := WeeklyGoals.sanitize(raw)
	eq(int(s["items"][0]["target"]), 15)
	eq(int(s["items"][0]["progress"]), 15)
	eq(int(s["items"][1]["progress"]), 0)
	eq(WeeklyGoals.sanitize({"items": []})["items"].size(), 0)


func test_meta_wiring_saves_and_loads() -> void:
	_cleanup()
	var clock := [T0]
	var meta := MetaService.new(SAVE, func() -> float: return clock[0])
	meta.load_or_new()
	for i in 15:
		meta.on_stage_cleared(i + 1, 100, 2)
	eq(int(meta.profile.weekly["items"][0]["progress"]), 15)
	eq(int(meta.profile.weekly["items"][1]["progress"]), 30)
	eq(Streak.current(meta.profile.streak, meta.today()), 1)
	var coins := meta.profile.coins
	check(meta.claim_weekly(0)["ok"])
	eq(meta.profile.coins, coins + int(WeeklyGoals.TABLE[WeeklyGoals.Kind.CLEARS][1]))
	clock[0] = T0 + 86400.0 * 3.0
	meta.on_stage_cleared(16, 100, 0)
	clock[0] = T0 + 86400.0 * 4.0
	meta.on_stage_cleared(17, 100, 0)
	var meta2 := MetaService.new(SAVE, func() -> float: return clock[0])
	meta2.load_or_new()
	eq(int(meta2.profile.streak["count"]), 2)   # the T0 -> T0+3d gap restarted it, T0+4d continued
	eq(str(meta2.profile.weekly["week_key"]), "2027-01-18")   # T0+4d is in the next week
	eq(int(meta2.profile.weekly["items"][0]["progress"]), 2)   # new week: the Monday and Tuesday clears
	check(not bool(meta2.profile.weekly["items"][0]["claimed"]))
	_cleanup()


func test_old_save_without_new_fields_loads() -> void:
	var p := PlayerProfile.from_dict({"coins": 5})
	eq(int(p.streak["count"]), 0)
	eq(p.weekly["items"].size(), 0)


func test_bonus_mission_counts_for_weekly() -> void:
	_cleanup()
	var meta := MetaService.new(SAVE, func() -> float: return T0)
	meta.load_or_new()
	meta.on_bonus_mission_done()
	eq(int(meta.profile.weekly["items"][2]["progress"]), 1)
	_cleanup()


func test_rest_day_forgives_one_skipped_day_per_week() -> void:
	var s := Streak.fresh()
	Streak.record_clear(s, "2027-01-12")   # Tue
	Streak.record_clear(s, "2027-01-13")   # Wed
	check(Streak.record_clear(s, "2027-01-15"), "Thu skipped -> rest day used")
	eq(int(s["count"]), 3)
	check(not Streak.shield_ready(s, "2027-01-15"))
	check(not Streak.record_clear(s, "2027-01-15"), "same day: nothing")
	Streak.record_clear(s, "2027-01-16")
	Streak.record_clear(s, "2027-01-18")   # Sun skipped but same week? 18 is Monday -> new week; gap 2
	eq(int(s["count"]), 5, "next week the rest day is back")
	var t := Streak.fresh()
	Streak.record_clear(t, "2027-01-11")
	Streak.record_clear(t, "2027-01-13")   # rest day (Mon->Wed)
	Streak.record_clear(t, "2027-01-15")   # second skip in the same week
	eq(int(t["count"]), 1, "only one rest day per week")


func test_rest_day_display_and_long_gap() -> void:
	var s := Streak.fresh()
	Streak.record_clear(s, "2027-01-12")
	Streak.record_clear(s, "2027-01-13")
	eq(Streak.current(s, "2027-01-15"), 2, "one skipped day still shows the streak")
	eq(Streak.current(s, "2027-01-16"), 0, "two skipped days end it")
	Streak.record_clear(s, "2027-01-16")
	eq(int(s["count"]), 1)
	var u := Streak.fresh()
	Streak.record_clear(u, "2027-01-12")
	Streak.record_clear(u, "2027-01-12")
	Streak.record_clear(u, "2027-01-10")   # clock rewound
	eq(int(u["count"]), 1)


func test_rest_day_sanitize_old_save() -> void:
	var s := Streak.sanitize({"count": 4, "last_day": "2027-01-12", "claimed": []})
	eq(str(s["shield_week"]), "")
	check(Streak.shield_ready(s, "2027-01-14"))
