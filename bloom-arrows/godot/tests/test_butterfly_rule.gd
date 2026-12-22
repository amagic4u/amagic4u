extends TestCase
## "나비 길": every marked cell must be passed by a path. Rule, level data, generated boards, hint and bot.


func _session(marks: Array, moves := 10) -> PuzzleSession:
	var tiles: Array = []
	for y in 4:
		for x in 4:
			tiles.append({"x": x, "y": y, "type": "arrow", "color": y % 2})   # rows of one colour
	var r := LevelLoader.parse({"stage_id": 1, "width": 4, "height": 4, "moves": moves, "colors": 2, "tiles": tiles,
		"objective": {"type": "visit"}, "marks": marks})
	check(r["ok"], str(r["error"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return (r["level"] as LevelDef).new_session(rng)


func test_path_over_a_mark_collects_it_and_only_it() -> void:
	var s := _session([[1, 0], [2, 2]])
	var r := s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
	eq(r.visited, [v(1, 0)] as Array[Vector2i], "the butterfly on the path is met")
	eq(s.collected, 1)
	check(not s.marks.has(v(1, 0)) and s.marks.has(v(2, 2)), "the other one stays")
	eq(s.state, PuzzleSession.State.IN_PROGRESS)


func test_all_marks_visited_clears() -> void:
	var s := _session([[1, 0], [2, 2]])
	s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
	s.board.set_tile(v(1, 2), Tile.arrow(0))
	s.board.set_tile(v(2, 2), Tile.arrow(0))
	s.board.set_tile(v(3, 2), Tile.arrow(0))
	s.try_apply_path([v(1, 2), v(2, 2), v(3, 2)])
	eq(s.state, PuzzleSession.State.CLEARED)


func test_score_alone_never_clears_and_no_moves_fails() -> void:
	var s := _session([[3, 3]], 1)
	s.score = 1000000
	s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
	eq(s.state, PuzzleSession.State.FAILED)


func test_rejected_path_keeps_marks() -> void:
	var s := _session([[0, 0]])
	var r := s.try_apply_path([v(0, 0), v(0, 1), v(0, 2)])   # two colours
	check(not r.applied and r.visited.is_empty() and s.marks.has(v(0, 0)))


func test_attempts_do_not_share_marks() -> void:
	var lv: LevelDef = ButterflyLevels.make(1)["level"]
	var a := lv.new_session(RandomNumberGenerator.new())
	a.marks.clear()
	check(not lv.new_session(RandomNumberGenerator.new()).marks.is_empty(), "a retry starts with every butterfly")


func test_loader_drops_bad_marks() -> void:
	var tiles := [{"x": 0, "y": 0, "type": "arrow", "obstacle": "thorn"}, {"x": 1, "y": 0, "type": "arrow"}, {"x": 2, "y": 0, "type": "empty"}]
	var d := {"width": 3, "height": 1, "moves": 5, "tiles": tiles, "objective": {"type": "visit"}, "marks": [[0, 0], [1, 0], [1, 0], [2, 0], [9, 9], "x"]}
	var r := LevelLoader.parse(d)
	check(r["ok"])
	eq(r["level"].marks, [v(1, 0)] as Array[Vector2i], "thorn, empty, duplicate, outside and garbage are dropped")
	eq(r["level"].objective.target_count, 1)
	d["marks"] = []
	check(not LevelLoader.parse(d)["ok"], "a visit level without marks can never be cleared: refused")


func test_generated_boards_are_valid_and_the_same_everywhere() -> void:
	for n in range(1, 61):
		var id := ButterflyLevels.stage_id(n)
		check(ButterflyLevels.is_stage(id) and ButterflyLevels.number(id) == n)
		var r := LevelLoader.load_stage(id)
		check(r["ok"] and (r["warnings"] as Array).is_empty(), "board %d parses cleanly" % n)
		var lv: LevelDef = r["level"]
		eq(lv.objective.type, PuzzleSession.ObjectiveType.VISIT)
		check(lv.marks.size() >= 5, "board %d has butterflies" % n)
		check(Availability.has_any_valid_path(lv.build_board()), "board %d opens with a move" % n)
		for i in lv.marks.size():
			for j in range(i + 1, lv.marks.size()):
				check(absi(lv.marks[i].x - lv.marks[j].x) + absi(lv.marks[i].y - lv.marks[j].y) >= 2, "board %d: butterflies do not sit side by side" % n)
		if n <= 5:
			var again: LevelDef = LevelLoader.load_stage(id)["level"]
			eq(again.tiles, lv.tiles)
			eq(again.marks, lv.marks)
	check(not ButterflyLevels.is_stage(100) and not ButterflyLevels.is_stage(WeeklyChallenge.stage_for("2027-01-11")) and not ButterflyLevels.is_stage(DailyBoard.stage_for("2027-01-15")), "no clash with the other boards")
	check(LevelLoader.load_stage(ButterflyLevels.stage_id(1))["level"].marks.size() < LevelLoader.load_stage(ButterflyLevels.stage_id(12))["level"].marks.size(), "later boards ask for more")


func test_bot_clears_the_first_boards_often_and_none_are_hopeless() -> void:
	for n in [1, 2, 5, 9, 20]:
		var rate := GreedyBot.win_rate(LevelLoader.load_stage(ButterflyLevels.stage_id(n))["level"], 12, 77)
		check(rate >= (0.7 if n == 1 else 0.35), "board %d: bot wins %.2f" % [n, rate])


func test_hint_leads_over_a_butterfly() -> void:
	var s := _session([[1, 2]])
	var p := Hint.find(s.board, Shapes.Kind.NONE, s.marks)
	check(p.has(v(1, 2)), "the hint shows a way to a butterfly")
	check(Hint.find(s.board).size() >= 3, "without marks the hint works as before")


## Clearing the tiles beside a butterfly is the right move, so it must pay off: new tiles there often match its own colour.
func test_tiles_refilled_beside_a_butterfly_often_match_it() -> void:
	var same := 0
	var total := 0
	for i in 60:
		var s := _session([[1, 1]])
		s._spawn.color_count = 4
		s._rng.seed = 100 + i
		s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
		total += 1
		same += 1 if s.board.get_tile(v(1, 0)).type == Tile.Type.ARROW and s.board.get_tile(v(1, 0)).color_id == s.board.get_tile(v(1, 1)).color_id else 0
	check(float(same) / total > 0.45, "%d of %d match (chance alone would give a quarter)" % [same, total])
	check(same < total, "but not always")
