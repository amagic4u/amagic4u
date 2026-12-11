extends TestCase
## Weekly challenge: deterministic board per week, own record/rewards, no effect on stage progress.

const SAVE := "user://_test_challenge.json"
const T0 := 1_800_000_000.0   # 2027-01-15 (Friday)


func _cleanup() -> void:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_stage_for_changes_each_monday() -> void:
	var a := WeeklyChallenge.stage_for(WeeklyGoals.week_key("2027-01-11"))
	eq(WeeklyChallenge.stage_for(WeeklyGoals.week_key("2027-01-17")), a, "Sunday is still the same week")
	eq(WeeklyChallenge.stage_for(WeeklyGoals.week_key("2027-01-18")), a + 1, "next Monday -> next board")
	check(a > EndlessLevels.LAST_FIXED, "challenge stages are generated ones")


func test_days_left() -> void:
	eq(WeeklyChallenge.days_left("2027-01-11"), 7)
	eq(WeeklyChallenge.days_left("2027-01-17"), 1)


func test_boards_are_valid_and_identical() -> void:
	var key := WeeklyGoals.week_key("2027-01-15")
	for i in 100:
		var stage := WeeklyChallenge.stage_for(key) + i
		var r1 := LevelLoader.load_stage(stage)
		check(r1["ok"], "week %d loads" % i)
		if not r1["ok"]:
			continue
		check(Availability.has_any_valid_path(r1["level"].build_board()), "week %d is playable" % i)
		if i < 5:
			var r2 := LevelLoader.load_stage(stage)
			eq(r1["level"].tiles, r2["level"].tiles, "same board on every device")


func test_week_rollover_keeps_last_best() -> void:
	var s := WeeklyChallenge.fresh()
	WeeklyChallenge.ensure(s, "2027-01-15")
	check(WeeklyChallenge.record(s, true, 3000, 2), "first clear is a new best")
	check(not WeeklyChallenge.record(s, true, 2500, 3), "lower score is not a new best")
	eq(int(s["best_score"]), 3000)
	eq(int(s["best_stars"]), 3, "stars keep their best too")
	eq(int(s["attempts"]), 2)
	WeeklyChallenge.ensure(s, "2027-01-17")
	eq(int(s["best_score"]), 3000, "same week untouched")
	WeeklyChallenge.ensure(s, "2027-01-18")
	eq(int(s["prev_best"]), 3000)
	eq(int(s["best_score"]), 0)
	eq(int(s["attempts"]), 0)
	WeeklyChallenge.ensure(s, "2027-01-26")
	eq(int(s["prev_best"]), 0, "only the previous week is remembered")


func test_failed_try_counts_but_does_not_record() -> void:
	var s := WeeklyChallenge.fresh()
	WeeklyChallenge.ensure(s, "2027-01-15")
	check(not WeeklyChallenge.record(s, false, 900, 0))
	eq(int(s["attempts"]), 1)
	eq(int(s["best_stars"]), 0)
	check(not WeeklyChallenge.any_claimable(s))


func test_tiers_claim_once() -> void:
	var s := WeeklyChallenge.fresh()
	WeeklyChallenge.ensure(s, "2027-01-15")
	WeeklyChallenge.record(s, true, 100, 2)
	check(WeeklyChallenge.claimable(s, 1) and WeeklyChallenge.claimable(s, 2))
	check(not WeeklyChallenge.claimable(s, 3), "3 stars not reached")
	check(WeeklyChallenge.claim(s, 2)["ok"])
	check(not WeeklyChallenge.claim(s, 2)["ok"], "once per week")
	check(not WeeklyChallenge.claim(s, 3)["ok"])


func test_sanitize_garbage_and_old_saves() -> void:
	eq(WeeklyChallenge.sanitize("junk"), WeeklyChallenge.fresh())
	var s := WeeklyChallenge.sanitize({"best_score": -5, "best_stars": 9, "attempts": "x", "claimed": {"1": "yes", "2": true}})
	eq(int(s["best_score"]), 0)
	eq(int(s["best_stars"]), 3)
	check(not WeeklyChallenge.is_claimed(s, 1), "non-bool claimed is false")
	check(WeeklyChallenge.is_claimed(s, 2))
	var p := PlayerProfile.from_dict({"coins": 5})
	eq(p.challenge, WeeklyChallenge.fresh(), "old saves load with an empty challenge")


func test_meta_wiring_leaves_stage_progress_alone() -> void:
	_cleanup()
	var m := MetaService.new(SAVE, func(): return T0)
	m.load_or_new()
	m.profile.highest_cleared = 7
	var clears := int(m.profile.stats["clears"])
	var stage := m.challenge_stage()
	check(stage > EndlessLevels.LAST_FIXED)
	check(m.on_challenge_result(true, 4000, 3, {"longest_path": 9, "max_combo": 4}))
	eq(m.profile.highest_cleared, 7, "stage progress untouched")
	eq(int(m.profile.stats["clears"]), clears, "normal clear stats untouched")
	eq(int(m.profile.stats["longest_path"]), 9, "play records still count for badges")
	var coins := m.profile.coins
	var r := m.claim_challenge(3)
	check(r["ok"])
	eq(m.profile.coins, coins + int(r["coins"]))
	check(not m.claim_challenge(3)["ok"])
	var m2 := MetaService.new(SAVE, func(): return T0)
	m2.load_or_new()
	eq(int(m2.challenge_state()["best_score"]), 4000, "saved and reloaded")
	check(WeeklyChallenge.is_claimed(m2.challenge_state(), 3))
	_cleanup()


func test_game_screen_challenge_keeps_progress_separate() -> void:
	_cleanup()
	var m := MetaService.new(SAVE, func(): return T0)
	m.load_or_new()
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	var gs := GameScreen.new()
	gs.challenge = true
	TestCase.tree.root.add_child(gs)
	gs.start(LevelLoader.load_stage(m.challenge_stage())["level"], audio, m)
	eq(gs._stage_label.text, Loc.t("이번 주 챌린지"))
	check(gs._demo == null, "no tutorial on the challenge board")
	gs.session.score = 1234
	gs._end(true)
	eq(m.profile.highest_cleared, 0, "stage progress untouched")
	eq(int(m.profile.stats["clears"]), 0)
	eq(int(m.challenge_state()["best_score"]), 1234)
	eq(int(m.challenge_state()["attempts"]), 1)
	gs.queue_free()
	audio.queue_free()
	_cleanup()
