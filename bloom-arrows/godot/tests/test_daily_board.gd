extends TestCase
## Daily fixed board: day rollover, records, one reward per day, isolation from stage progress.

const SAVE := "user://_test_daily.json"


func _meta() -> MetaService:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	return m


func test_stage_is_deterministic_and_changes_daily() -> void:
	eq(DailyBoard.stage_for("2027-01-15"), DailyBoard.stage_for("2027-01-15"))
	eq(DailyBoard.stage_for("2027-01-16"), DailyBoard.stage_for("2027-01-15") + 1)
	check(DailyBoard.stage_for("2027-01-15") >= DailyBoard.STAGE_BASE)


func test_boards_load_and_have_a_move() -> void:
	for d in 20:
		var res := LevelLoader.load_stage(DailyBoard.stage_for("2027-02-%02d" % (d + 1)))
		check(res["ok"], "load day %d" % d)


func test_ensure_resets_on_new_day() -> void:
	var s := DailyBoard.fresh()
	DailyBoard.ensure(s, "2027-01-15")
	DailyBoard.record(s, true, 500, 2)
	DailyBoard.ensure(s, "2027-01-15")
	eq(s["best_score"], 500)
	DailyBoard.ensure(s, "2027-01-16")
	eq(s["best_score"], 0)
	eq(s["attempts"], 0)


func test_record_only_clears_improve() -> void:
	var s := DailyBoard.fresh()
	check(not DailyBoard.record(s, false, 900, 0))
	eq(s["attempts"], 1)
	check(DailyBoard.record(s, true, 400, 1))
	check(not DailyBoard.record(s, true, 300, 3))
	eq(s["best_score"], 400)
	eq(s["best_stars"], 3)


func test_claim_once_and_hint_needs_three_stars() -> void:
	var s := DailyBoard.fresh()
	check(not DailyBoard.claimable(s))
	DailyBoard.record(s, true, 100, 2)
	var r := DailyBoard.claim(s)
	check(r["ok"])
	eq(r["hints"], 0)
	check(not DailyBoard.claim(s)["ok"])
	var s3 := DailyBoard.fresh()
	DailyBoard.record(s3, true, 100, 3)
	eq(DailyBoard.claim(s3)["hints"], DailyBoard.HINTS_AT_3)


func test_sanitize_and_profile_roundtrip() -> void:
	eq(DailyBoard.sanitize("junk"), DailyBoard.fresh())
	var m := _meta()
	m.on_daily_result(true, 777, 3, {})
	var hc := m.profile.highest_cleared
	check(m.claim_daily_board()["ok"])
	var back := PlayerProfile.from_dict(m.profile.to_dict())
	eq(back.daily_board["best_score"], 777)
	eq(back.daily_board["claimed"], true)
	eq(m.profile.highest_cleared, hc)
	eq(m.profile.stats["clears"], 0)
