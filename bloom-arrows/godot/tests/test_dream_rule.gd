extends TestCase
## "꿈의 정원": the three secret rules on one board. Butterflies and seeds wait in the light, moonflowers sleep in the dark.
## One path can serve several goals at once; every goal of every kind has to be done.


## Rows 0-2 are lit, rows 3 and 4 are dark. All tiles of one row share a colour.
func _session(marks: Array, seeds: Array, moves := 10) -> PuzzleSession:
	var tiles: Array = []
	var lit: Array = []
	for y in 5:
		for x in 5:
			tiles.append({"x": x, "y": y, "type": "arrow", "color": y % 2})
			if y < 3:
				lit.append([x, y])
	var r := LevelLoader.parse({"stage_id": 1, "width": 5, "height": 5, "moves": moves, "colors": 4, "tiles": tiles,
		"objective": {"type": "mix"}, "marks": marks, "seeds": seeds, "lit": lit})
	check(r["ok"], str(r["error"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return (r["level"] as LevelDef).new_session(rng)


func test_all_three_kinds_count_together() -> void:
	var s := _session([[0, 0], [4, 4]], [[2, 1]])
	eq(s.objective.target_count, 3)
	eq(s.board.seeds, {v(2, 1): 0})
	check(s.board.is_dark(v(4, 4)) and not s.board.is_dark(v(0, 0)))


func test_one_path_serves_a_butterfly_a_seed_and_the_light() -> void:
	var s := _session([[1, 2], [2, 3]], [[0, 1], [4, 0]])
	s.board.seeds[v(0, 1)] = 2
	var r := s.try_apply_path([v(0, 2), v(1, 2), v(2, 2)])
	eq(r.visited.size(), 3, "butterfly met, flower lit, seed in bloom: %s" % str(r.visited))
	check(r.lit.has(v(2, 3)) and r.watered.has(v(0, 1)))
	eq(s.collected, 3)
	eq(s.state, PuzzleSession.State.IN_PROGRESS, "one seed is still dry")


func test_a_flower_in_the_dark_is_not_a_butterfly() -> void:
	var s := _session([[2, 3], [4, 0]], [[0, 0]])
	var r := s.try_apply_path([v(1, 2), v(2, 2), v(3, 2)])
	eq(r.visited, [v(2, 3)] as Array[Vector2i], "light alone wakes it")
	eq(s.marks, {v(4, 0): true})


func test_clears_only_when_every_kind_is_done() -> void:
	var s := _session([[1, 2], [2, 3]], [[0, 1]])
	s.board.seeds[v(0, 1)] = 1
	s.try_apply_path([v(0, 2), v(1, 2), v(2, 2)])
	eq(s.state, PuzzleSession.State.IN_PROGRESS)
	for x in 5:
		s.board.set_tile(v(x, 2), Tile.arrow(0))
	s.try_apply_path([v(0, 2), v(1, 2), v(2, 2)])
	eq(s.state, PuzzleSession.State.CLEARED)


func test_stepping_on_a_seed_still_starts_it_again() -> void:
	var s := _session([[0, 0], [4, 4]], [[2, 1]])
	s.board.seeds[v(2, 1)] = 2
	eq(s.try_apply_path([v(1, 1), v(2, 1), v(3, 1)]).trampled, [v(2, 1)] as Array[Vector2i])


func test_loader_refuses_boards_without_all_three() -> void:
	var tiles: Array = []
	for x in 6:
		tiles.append({"x": x, "y": 0, "type": "arrow"})
	var d := {"width": 6, "height": 1, "moves": 5, "tiles": tiles, "objective": {"type": "mix"}, "marks": [[0, 0], [5, 0]], "seeds": [[2, 0]], "lit": [[0, 0], [1, 0], [2, 0]]}
	check(LevelLoader.parse(d)["ok"])
	for bad in [{"seeds": []}, {"seeds": [[0, 0]]}, {"seeds": [[4, 0]]}, {"marks": [[0, 0]]}, {"marks": [[5, 0]]}, {"lit": []}]:
		var e := d.duplicate(true)
		e.merge(bad, true)
		check(not LevelLoader.parse(e)["ok"], "refused: %s" % str(bad))


func test_generated_boards() -> void:
	for n in range(1, 61):
		var id := DreamLevels.stage_id(n)
		check(DreamLevels.is_stage(id) and DreamLevels.number(id) == n)
		for other in [ButterflyLevels, MoonlightLevels, SeedLevels]:
			check(not other.is_stage(id))
		var r := LevelLoader.load_stage(id)
		check(r["ok"] and (r["warnings"] as Array).is_empty(), "board %d parses cleanly" % n)
		var lv: LevelDef = r["level"]
		eq(lv.objective.type, PuzzleSession.ObjectiveType.MIX)
		var b := lv.build_board()
		var each := DreamLevels.each_for(n)
		eq(lv.marks.filter(func(c: Vector2i) -> bool: return b.is_dark(c)).size(), each, "board %d: moonflowers" % n)
		eq(lv.marks.filter(func(c: Vector2i) -> bool: return not b.is_dark(c)).size(), each, "board %d: butterflies" % n)
		eq(lv.seeds.size(), each, "board %d: seeds" % n)
		check(Availability.has_any_valid_path(b), "board %d opens with a move" % n)
		if n <= 5:
			var again: LevelDef = LevelLoader.load_stage(id)["level"]
			eq([again.tiles, again.marks, again.seeds, again.lit], [lv.tiles, lv.marks, lv.seeds, lv.lit])
	for id in [100, WeeklyChallenge.stage_for("2027-01-11"), DailyBoard.stage_for("2026-01-01"), SeedLevels.stage_id(SeedLevels.LAST), ButterflyLevels.stage_id(1)]:
		check(not DreamLevels.is_stage(id), "no clash with stage %d" % id)
	check(DreamLevels.each_for(12) > DreamLevels.each_for(1), "later boards ask for more")


func test_bot_win_rate_is_fair() -> void:
	for n in [1, 2, 5, 9, 20]:
		var rate := GreedyBot.win_rate(LevelLoader.load_stage(DreamLevels.stage_id(n))["level"], 12, 77)
		check(rate >= (0.7 if n == 1 else 0.4), "board %d: bot wins %.2f" % [n, rate])


func test_hint_works_for_whatever_is_left() -> void:
	var s := _session([[1, 0], [4, 4]], [[0, 2]])
	check(Hint.find(s.board, Shapes.Kind.NONE, s.marks).has(v(1, 0)), "the butterfly in reach")
	s.marks.erase(v(1, 0))
	s.board.seeds.clear()
	var p := Hint.find(s.board, Shapes.Kind.NONE, s.marks)
	check(not Moonlight.lit_by(s.board, p).is_empty(), "only the moonflower is left: towards the dark")
