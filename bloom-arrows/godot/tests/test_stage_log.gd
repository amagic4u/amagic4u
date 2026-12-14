extends TestCase
## Funnel record and the struggle assist.


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://_test_funnel.json" + ext):
			DirAccess.remove_absolute("user://_test_funnel.json" + ext)
	var m := MetaService.new("user://_test_funnel.json", func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	return m


func test_counts_per_stage() -> void:
	var s := StageLog.fresh()
	StageLog.record_start(s, 7)
	StageLog.record_fail(s, 7)
	StageLog.record_start(s, 7)
	StageLog.record_clear(s, 7)
	eq(s["stages"]["7"], [2, 1, 1])
	StageLog.record_ad(s, 2)
	StageLog.record_ad(s, 2)
	StageLog.record_ad(s, 0)
	eq(StageLog.total_ads(s), 3)


func test_assist_after_three_failures_on_one_stage() -> void:
	var s := StageLog.fresh()
	var day := "2026-12-14"
	for i in 2:
		StageLog.record_fail(s, 12)
	check(not StageLog.assist_ready(s, 12, day), "two failures are not enough")
	StageLog.record_fail(s, 12)
	check(StageLog.assist_ready(s, 12, day))
	check(not StageLog.assist_ready(s, 13, day), "only for the stage that was failed")
	eq(StageLog.use_assist(s, day), StageLog.ASSIST_MOVES)
	check(not StageLog.assist_ready(s, 12, day), "the count restarts after the assist")
	for i in 3:
		StageLog.record_fail(s, 12)
	check(StageLog.assist_ready(s, 12, day), "three more failures earn it again")


func test_a_clear_or_another_stage_resets_the_run() -> void:
	var s := StageLog.fresh()
	for i in 3:
		StageLog.record_fail(s, 5)
	StageLog.record_clear(s, 5)
	check(not StageLog.assist_ready(s, 5, "d"))
	StageLog.record_fail(s, 5)
	StageLog.record_fail(s, 5)
	StageLog.record_fail(s, 6)
	check(not StageLog.assist_ready(s, 5, "d"), "failing another stage breaks the run")


func test_assist_daily_limit() -> void:
	var s := StageLog.fresh()
	var day := "2026-12-14"
	for n in StageLog.ASSIST_PER_DAY:
		for i in 3:
			StageLog.record_fail(s, 20 + n)
		check(StageLog.assist_ready(s, 20 + n, day), "assist %d" % n)
		StageLog.use_assist(s, day)
	for i in 3:
		StageLog.record_fail(s, 30)
	check(not StageLog.assist_ready(s, 30, day), "no more today")
	check(StageLog.assist_ready(s, 30, "2026-12-15"), "available again tomorrow")


func test_hardest_ranks_by_fail_rate() -> void:
	var s := StageLog.fresh()
	s["stages"]["3"] = [10, 9, 1]
	s["stages"]["8"] = [4, 1, 3]
	s["stages"]["9"] = [1, 0, 1]   # too few starts
	var h := StageLog.hardest(s, 3)
	eq(h.size(), 2)
	eq(h[0][0], 8)


func test_sanitize_and_save_round_trip() -> void:
	eq(StageLog.sanitize(null)["assist_total"], 0)
	var bad := StageLog.sanitize({"stages": {"x": [1, 2], "4": [-1, 3, 2]}, "fail_run": {"stage": -2, "count": 99999}})
	eq(bad["stages"].size(), 1)
	eq(bad["stages"]["4"], [0, 3, 2])
	eq(bad["fail_run"]["count"], 1000)
	var m := _meta()
	m.funnel_start(3)
	m.funnel_end(3, false)
	var back := PlayerProfile.from_dict(m.profile.to_dict())
	eq(back.funnel["stages"]["3"], [1, 0, 1])


func test_take_assist_through_the_meta_service() -> void:
	var m := _meta()
	eq(m.take_assist(9), 0)
	for i in 3:
		m.funnel_end(9, false)
	eq(m.take_assist(9), StageLog.ASSIST_MOVES)
	eq(m.take_assist(9), 0, "used once")
	eq(m.profile.funnel["assist_total"], 1)


func test_game_screen_records_start_and_end_and_shows_assist_moves() -> void:
	var m := _meta()
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	var lvl: LevelDef = LevelLoader.load_stage(4)["level"]
	gs.assist_moves = 2
	gs.booster_moves = 2
	gs.start(lvl, audio, m)
	eq(m.profile.funnel["stages"]["4"][0], 1, "start recorded")
	eq(gs.session.moves_left, lvl.moves + 2)
	gs.free()
