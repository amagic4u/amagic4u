extends TestCase


func _new_session(moves: int, target: int) -> PuzzleSession:
	var b := Board.new(4, 4)
	for x in 4:
		for y in 4:
			b.set_tile(v(x, y), Tile.arrow(0))
	var sp := SpawnConfig.new()
	sp.color_count = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	return PuzzleSession.new(b, PuzzleSession.Objective.make(PuzzleSession.ObjectiveType.COLLECT_COLOR, 0, target), moves, sp, rng)


func test_invalid_path_is_soft_fail() -> void:
	var s := _new_session(5, 100)
	var r := s.try_apply_path([v(0, 0), v(1, 0)])
	check(not r.applied)
	eq(s.moves_left, 5)
	eq(s.combo.combo, 0)


func test_valid_path_consumes_move_scores_and_refills() -> void:
	var s := _new_session(5, 100)
	var r := s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
	check(r.applied)
	eq(s.moves_left, 4)
	eq(r.removed_count, 3)
	eq(s.collected, 3)
	for x in 4:
		for y in 4:
			var t := s.board.get_tile(v(x, y))
			check(t.type != Tile.Type.EMPTY)
			eq(t.obstacle, Tile.Obstacle.NONE)


func test_clear_fail_and_revive() -> void:
	var win := _new_session(3, 3)
	eq(win.try_apply_path([v(0, 0), v(1, 0), v(2, 0)]).state, PuzzleSession.State.CLEARED)
	var lose := _new_session(1, 999)
	eq(lose.try_apply_path([v(0, 0), v(1, 0), v(2, 0)]).state, PuzzleSession.State.FAILED)
	check(lose.try_revive(3))
	eq(lose.state, PuzzleSession.State.IN_PROGRESS)
	eq(lose.moves_left, 3)
	check(not _new_session(3, 3).try_revive(3), "cannot revive a running session")


func test_ice_takes_durability_hits() -> void:
	var s := _new_session(5, 999)
	var t := s.board.get_tile(v(1, 0))
	t.obstacle = Tile.Obstacle.ICE
	t.durability = 2
	s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
	eq(s.board.get_tile(v(1, 0)).durability, 1)
	eq(s.board.get_tile(v(1, 0)).obstacle, Tile.Obstacle.ICE)


func test_combo_builds_and_resets() -> void:
	var c := Combo.new()
	near(c.register_success(4), 1.1)
	near(c.register_success(5), 1.2)
	near(c.register_success(3), 1.0)
	for i in 30:
		c.register_success(6)
	near(Combo.multiplier_for(c.combo), 2.0)
	eq(Combo.tier_for(8), Combo.Tier.FULL_BLOOM)
	eq(Combo.tier_for(5), Combo.Tier.BLOOM)
	eq(Combo.tier_for(4), Combo.Tier.NONE)


func test_offline_reward() -> void:
	var t0 := 1767225600.0  # 2026-01-01 UTC
	eq(OfflineReward.calculate(t0, t0 + 4 * 60)["seeds"], 0)
	eq(OfflineReward.calculate(t0, t0 + 60 * 60)["seeds"], 2)
	var capped := OfflineReward.calculate(t0, t0 + 5 * 86400)
	check(capped["capped"])
	eq(capped["elapsed_minutes"], 720)
	eq(capped["seeds"], 24)
	var rewound := OfflineReward.calculate(t0, t0 - 3 * 3600)
	check(rewound["clock_rewound"])
	eq(rewound["seeds"], 0)


func test_ad_policy_gates_caps_cooldown_attempts_day_rollover() -> void:
	var now := [1767268800.0]  # 2026-01-01 12:00 UTC
	var p := AdPolicy.new(func() -> float: return now[0])
	eq(p.can_offer(AdPolicy.Placement.DOUBLE_REWARD, 3)["reason"], AdPolicy.Deny.TUTORIAL_GATE)
	check(p.can_offer(AdPolicy.Placement.DOUBLE_REWARD, 5, "a1")["allowed"])
	p.record_watched(AdPolicy.Placement.DOUBLE_REWARD, "a1")
	eq(p.can_offer(AdPolicy.Placement.DOUBLE_REWARD, 5, "a1")["reason"], AdPolicy.Deny.PER_ATTEMPT_LIMIT)
	check(p.can_offer(AdPolicy.Placement.DOUBLE_REWARD, 5, "a2")["allowed"])

	p.record_watched(AdPolicy.Placement.HINT)
	eq(p.can_offer(AdPolicy.Placement.HINT, 10)["reason"], AdPolicy.Deny.COOLDOWN)
	now[0] += 31
	check(p.can_offer(AdPolicy.Placement.HINT, 10)["allowed"])
	for i in 4:
		now[0] += 60
		p.record_watched(AdPolicy.Placement.HINT)
	now[0] += 60
	eq(p.can_offer(AdPolicy.Placement.HINT, 10)["reason"], AdPolicy.Deny.DAILY_CAP)
	now[0] += 86400
	check(p.can_offer(AdPolicy.Placement.HINT, 10)["allowed"])
	p.ads_removed = true
	eq(p.can_offer(AdPolicy.Placement.HINT, 10)["reason"], AdPolicy.Deny.ADS_REMOVED)


func test_rewound_clock_does_not_bypass_cooldown() -> void:
	var now := [1767268800.0]
	var p := AdPolicy.new(func() -> float: return now[0])
	p.record_watched(AdPolicy.Placement.DAILY_BOX)
	now[0] -= 1800
	eq(p.can_offer(AdPolicy.Placement.DAILY_BOX, 10)["reason"], AdPolicy.Deny.COOLDOWN)
