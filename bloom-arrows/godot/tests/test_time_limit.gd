extends TestCase
## Time-limited stages: which stages, how long, clock rules, revive, level data.


func _session(seconds: float) -> PuzzleSession:
	var s: PuzzleSession = LevelLoader.load_stage(15)["level"].new_session(RandomNumberGenerator.new())
	s.set_time_limit(seconds)
	return s


func test_which_stages_have_a_limit() -> void:
	eq(TimeLimit.seconds_for(14, 20), 0)
	eq(TimeLimit.seconds_for(16, 20), 0)
	check(TimeLimit.seconds_for(15, 10) > 0, "stage 15")
	check(TimeLimit.seconds_for(20, 10) > 0, "stage 20")
	eq(TimeLimit.seconds_for(15, 1), TimeLimit.MIN_SECONDS, "clamped up")
	eq(TimeLimit.seconds_for(30, 99), TimeLimit.MAX_SECONDS, "clamped down")


func test_format_rounds_up() -> void:
	eq(TimeLimit.format(65.0), "1:05")
	eq(TimeLimit.format(0.2), "0:01")
	eq(TimeLimit.format(0.0), "0:00")
	check(TimeLimit.is_warning(10.0) and not TimeLimit.is_warning(40.0) and not TimeLimit.is_warning(0.0), "warning window")


func test_clock_counts_down_and_fails_once() -> void:
	var s := _session(2.0)
	check(not s.tick(1.0), "still running")
	near(s.time_left, 1.0, 1e-6)
	check(s.tick(1.5), "expires on this tick")
	eq(s.state, PuzzleSession.State.FAILED)
	check(s.timed_out, "flag set")
	check(not s.tick(1.0), "a failed session does not tick again")


func test_no_limit_never_expires() -> void:
	var s := _session(0.0)
	check(not s.tick(9999.0), "no limit")
	eq(s.state, PuzzleSession.State.IN_PROGRESS)


func test_revive_after_timeout_restores_time_and_moves() -> void:
	var s := _session(5.0)
	var before := s.moves_left
	s.tick(6.0)
	check(s.try_revive(3, 15.0), "revive")
	near(s.time_left, 15.0, 1e-6)
	eq(s.moves_left, before + 3)
	eq(s.state, PuzzleSession.State.IN_PROGRESS)
	check(not s.timed_out, "flag cleared")


func test_revive_still_works_for_moves_and_refuses_otherwise() -> void:
	var s := _session(0.0)
	check(not s.try_revive(3), "not failed yet")
	s.moves_left = 0
	s.state = PuzzleSession.State.FAILED
	check(s.try_revive(3), "out of moves")
	eq(s.moves_left, 3)


func test_level_data_has_limits_exactly_where_expected() -> void:
	for stage in range(1, 101):
		var lv: LevelDef = LevelLoader.load_stage(stage)["level"]
		eq(lv.time_limit, TimeLimit.seconds_for(stage, lv.moves), "stage %d" % stage)


func test_loader_clamps_time_limit() -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/level_015.json"))
	raw["time_limit"] = 99999
	var r := LevelLoader.parse(raw)
	check(r["ok"], "parses")
	eq(r["level"].time_limit, 600)
	raw["time_limit"] = -5
	eq(LevelLoader.parse(raw)["level"].time_limit, 0)
