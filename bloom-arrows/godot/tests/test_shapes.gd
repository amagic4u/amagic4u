extends TestCase
## Bonus-mission shapes, the rake item and the session's mission bonus.


func _line(n: int) -> Array:
	var p: Array = []
	for i in n:
		p.append(v(i, 2))
	return p


func test_line_needs_exactly_five_straight_cells() -> void:
	eq(Shapes.detect(_line(5)), Shapes.Kind.LINE)
	eq(Shapes.detect(_line(4)), Shapes.Kind.NONE)
	eq(Shapes.detect(_line(6)), Shapes.Kind.NONE)
	eq(Shapes.detect([v(1, 0), v(1, 1), v(1, 2), v(1, 3), v(1, 4)]), Shapes.Kind.LINE)
	eq(Shapes.detect([v(4, 2), v(3, 2), v(2, 2), v(1, 2), v(0, 2)]), Shapes.Kind.LINE)


func test_l_shape_all_orientations() -> void:
	eq(Shapes.detect([v(0, 0), v(0, 1), v(0, 2), v(1, 2), v(2, 2)]), Shapes.Kind.L)
	eq(Shapes.detect([v(2, 0), v(1, 0), v(0, 0), v(0, 1), v(0, 2)]), Shapes.Kind.L)
	eq(Shapes.detect([v(0, 2), v(1, 2), v(2, 2), v(2, 1), v(2, 0)]), Shapes.Kind.L)
	eq(Shapes.detect([v(2, 2), v(2, 1), v(2, 0), v(1, 0), v(0, 0)]), Shapes.Kind.L)


func test_bends_that_are_not_an_l() -> void:
	eq(Shapes.detect([v(0, 0), v(1, 0), v(1, 1), v(2, 1), v(2, 2)]), Shapes.Kind.NONE, "staircase")
	eq(Shapes.detect([v(0, 0), v(1, 0), v(2, 0), v(2, 1), v(3, 1)]), Shapes.Kind.NONE, "two bends")
	eq(Shapes.detect([v(0, 0), v(1, 0), v(2, 0), v(3, 0), v(3, 1)]), Shapes.Kind.NONE, "4+1 hook")


func test_square_both_directions_and_not_a_zigzag() -> void:
	eq(Shapes.detect([v(0, 0), v(1, 0), v(1, 1), v(0, 1)]), Shapes.Kind.SQUARE)
	eq(Shapes.detect([v(0, 0), v(0, 1), v(1, 1), v(1, 0)]), Shapes.Kind.SQUARE)
	eq(Shapes.detect([v(0, 0), v(1, 0), v(1, 1), v(2, 1)]), Shapes.Kind.NONE)


func test_jumps_never_count() -> void:
	eq(Shapes.detect([v(0, 2), v(2, 2), v(3, 2), v(4, 2), v(5, 2)]), Shapes.Kind.NONE)


func test_rake_sweeps_row_and_column_without_chaining() -> void:
	var b := Board.new(5, 5)
	for x in 5:
		for y in 5:
			b.set_tile(v(x, y), Tile.arrow(1))
	b.set_tile(v(2, 2), Tile.of(Tile.Type.RAKE))
	b.set_tile(v(4, 2), Tile.of(Tile.Type.BOMB))   # bomb in the rake line: removed, but its 3x3 blast must NOT happen
	var fx := PathRules.resolve_effects(b, [v(1, 2), v(2, 2), v(3, 2)])
	check(fx.removed.has(v(0, 2)) and fx.removed.has(v(4, 2)), "whole row")
	check(fx.removed.has(v(2, 0)) and fx.removed.has(v(2, 4)), "whole column")
	check(not fx.removed.has(v(4, 1)), "bomb in the line did not chain")
	check(not fx.removed.has(v(0, 0)), "corners untouched")


func _mission_session(shape: int, target: int) -> PuzzleSession:
	var b := Board.new(6, 6)
	for x in 6:
		for y in 6:
			b.set_tile(v(x, y), Tile.arrow(0))
	var sp := SpawnConfig.new()
	sp.color_count = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var s := PuzzleSession.new(b, PuzzleSession.Objective.make(PuzzleSession.ObjectiveType.SCORE, 0, 100000), 20, sp, rng)
	s.mission_shape = shape
	s.mission_target = target
	return s


func test_mission_completion_gives_bonus_and_reward_on_last_cell() -> void:
	var s := _mission_session(Shapes.Kind.LINE, 1)
	var r := s.try_apply_path(_line(5))
	check(r.applied and r.mission_done)
	eq(r.mission_reward_cell, v(4, 2))
	eq(r.mission_reward_type, Tile.Type.RAKE)
	eq(s.board.get_tile(v(4, 2)).type, Tile.Type.RAKE)
	eq(r.mission_bonus, PuzzleSession.MISSION_BONUS)
	eq(s.mission_count, 1)


func test_mission_is_capped_and_wrong_shape_gives_nothing() -> void:
	var s := _mission_session(Shapes.Kind.SQUARE, 1)
	var r0 := s.try_apply_path(_line(5))
	check(r0.applied and not r0.mission_done)
	var r1 := s.try_apply_path([v(0, 0), v(1, 0), v(1, 1), v(0, 1)])
	check(r1.mission_done)
	eq(r1.mission_reward_type, Tile.Type.RAINBOW)
	var r2 := s.try_apply_path([v(3, 3), v(4, 3), v(4, 4), v(3, 4)])
	check(r2.applied and not r2.mission_done, "target of 1 already reached")


func test_no_mission_means_no_bonus() -> void:
	var s := _mission_session(Shapes.Kind.NONE, 0)
	var r := s.try_apply_path(_line(5))
	check(r.applied and not r.mission_done)
	eq(r.mission_bonus, 0)


func test_loader_reads_mission_and_rake() -> void:
	var d := {"stage_id": 7, "width": 3, "height": 1, "moves": 5, "colors": 2,
		"mission": {"shape": "L", "count": 2},
		"objective": {"type": "score", "count": 10},
		"tiles": [{"x": 0, "y": 0, "type": "rake"}, {"x": 1, "y": 0}, {"x": 2, "y": 0}]}
	var r := LevelLoader.parse(d)
	check(r["ok"])
	var lv: LevelDef = r["level"]
	eq(lv.mission_shape, Shapes.Kind.L)
	eq(lv.mission_count, 2)
	eq(lv.build_board().get_tile(v(0, 0)).type, Tile.Type.RAKE)
	var bad := LevelLoader.parse({"stage_id": 1, "width": 1, "height": 1, "moves": 1, "mission": {"shape": "zigzag"}})
	eq(bad["level"].mission_shape, Shapes.Kind.NONE)
	check(not bad["warnings"].is_empty())


func test_contains_allows_extra_cells() -> void:
	check(Shapes.contains(_line(6), Shapes.Kind.LINE), "6 in a row contains a line of 5")
	check(Shapes.contains(_line(8), Shapes.Kind.LINE))
	check(not Shapes.contains(_line(4), Shapes.Kind.LINE))
	# square with extra cells before, after and on both sides
	check(Shapes.contains([v(0, 0), v(1, 0), v(1, 1), v(0, 1), v(0, 2)], Shapes.Kind.SQUARE))
	check(Shapes.contains([v(3, 0), v(0, 0), v(1, 0), v(1, 1), v(0, 1)], Shapes.Kind.SQUARE))
	check(Shapes.contains([v(0, 0), v(1, 0), v(2, 0), v(2, 1), v(1, 1), v(0, 1)], Shapes.Kind.SQUARE))
	# L with an extra tail
	check(Shapes.contains([v(0, 0), v(0, 1), v(0, 2), v(1, 2), v(2, 2), v(3, 2)], Shapes.Kind.L))
	check(Shapes.contains([v(0, 0), v(1, 0), v(2, 0), v(2, 1), v(2, 2), v(1, 2)], Shapes.Kind.L))


func test_contains_rejects_near_misses() -> void:
	check(not Shapes.contains([v(0, 0), v(1, 0), v(1, 1), v(2, 1), v(2, 2), v(3, 2)], Shapes.Kind.SQUARE), "staircase")
	check(not Shapes.contains([v(0, 0), v(1, 0), v(2, 0), v(3, 0), v(3, 1), v(3, 2)], Shapes.Kind.LINE), "4 + turn is not 5 straight")
	check(not Shapes.contains([v(0, 0), v(1, 0), v(2, 0), v(3, 0), v(3, 1)], Shapes.Kind.L), "4+1 hook")
	check(not Shapes.contains([v(0, 0), v(1, 0), v(1, 1)], Shapes.Kind.SQUARE))
	check(not Shapes.contains(_line(6), Shapes.Kind.NONE))
	check(not Shapes.contains([v(0, 2), v(2, 2), v(3, 2), v(4, 2), v(5, 2)], Shapes.Kind.LINE), "a skipped cell breaks the run")


func test_mission_counts_longer_path() -> void:
	var s := _mission_session(Shapes.Kind.SQUARE, 1)
	var r := s.try_apply_path([v(0, 0), v(1, 0), v(1, 1), v(0, 1), v(0, 2)])
	check(r.applied and r.mission_done, "square plus one extra cell")
	eq(r.mission_reward_cell, v(0, 2))
	eq(r.mission_reward_type, Tile.Type.RAINBOW)
