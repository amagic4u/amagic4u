extends TestCase
## "달빛 정원": most of the board is dark. A path lights its own cells and the four beside each; dark cells cannot be linked
## and nothing reaches them. Every sleeping moonflower has to be lit.


func _session(lit: Array, buds: Array, moves := 10, color := -1) -> PuzzleSession:
	var tiles: Array = []
	for y in 5:
		for x in 5:
			tiles.append({"x": x, "y": y, "type": "arrow", "color": y % 2 if color < 0 else color})
	var r := LevelLoader.parse({"stage_id": 1, "width": 5, "height": 5, "moves": moves, "colors": 4, "tiles": tiles,
		"objective": {"type": "light"}, "marks": buds, "lit": lit})
	check(r["ok"], str(r["error"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return (r["level"] as LevelDef).new_session(rng)


const ROW := [[0, 0], [1, 0], [2, 0]]


func test_a_path_lights_itself_and_the_four_beside_each_cell() -> void:
	var s := _session(ROW, [[4, 4]])
	eq(s.board.dark.size(), 22)
	var r := s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
	check(r.applied)
	for c in [v(0, 1), v(1, 1), v(2, 1), v(3, 0)]:
		check(r.lit.has(c) and not s.board.is_dark(c), "%s is lit now" % c)
	eq(r.lit.size(), 4, "only what was dark is reported")
	check(s.board.is_dark(v(3, 1)) and s.board.is_dark(v(0, 2)), "no light over the corner or two cells away")
	eq(s.state, PuzzleSession.State.IN_PROGRESS)


func test_dark_cells_cannot_be_linked() -> void:
	var s := _session(ROW, [[4, 4]])
	eq(PathRules.validate_path(s.board, [v(1, 0), v(2, 0), v(3, 0)]), PathRules.Result.DARK)
	var r := s.try_apply_path([v(1, 0), v(2, 0), v(3, 0)])
	check(not r.applied and r.lit.is_empty() and s.moves_left == 10, "refused without costing a move")


func test_lighting_every_flower_clears() -> void:
	var s := _session(ROW, [[1, 1], [3, 0]])
	var r := s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
	eq(r.visited.size(), 2, "both flowers open")
	eq(s.collected, 2)
	eq(s.state, PuzzleSession.State.CLEARED)


func test_blasts_do_not_reach_into_the_dark() -> void:
	var s := _session(ROW, [[4, 4]])
	s.board.set_tile(v(1, 0), Tile.of(Tile.Type.BOMB))
	var before := s.board.get_tile(v(1, 1))
	var r := s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
	check(s.board.get_tile(v(1, 1)) == before and not r.removed_cells.has(v(1, 1)), "the sleeping tile stays")
	s = _session(ROW, [[4, 4]], 10, 2)
	s.board.set_tile(v(1, 0), Tile.of(Tile.Type.RAINBOW))
	r = s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)])
	eq(r.removed_cells.size(), 3, "a rainbow takes only lit tiles")


func test_a_small_lit_patch_never_ends_the_game_without_a_move() -> void:
	for i in 40:
		var s := _session(ROW, [[4, 4]])
		s._rng.seed = i
		s.board.set_tile(v(0, 0), Tile.arrow(0))
		s.board.set_tile(v(1, 0), Tile.arrow(1))
		s.board.set_tile(v(2, 0), Tile.arrow(2))
		var hidden := s.board.get_tile(v(4, 4))
		eq(Availability.check_and_soft_refresh(s.board, s._rng), Availability.Outcome.REFRESHED_WITH_MOVE, "three lit tiles of three colours still get a move")
		check(Availability.has_any_valid_path(s.board))
		check(s.board.get_tile(v(4, 4)) == hidden and s.board.is_dark(v(4, 4)), "the dark part is left alone")


func test_loader_refuses_boards_that_make_no_sense() -> void:
	var tiles: Array = []
	for x in 5:
		tiles.append({"x": x, "y": 0, "type": "arrow"})
	var d := {"width": 5, "height": 1, "moves": 5, "tiles": tiles, "objective": {"type": "light"}, "marks": [[4, 0], [0, 0]], "lit": [[0, 0], [1, 0], [2, 0], [9, 9]]}
	var r := LevelLoader.parse(d)
	check(r["ok"])
	eq(r["level"].marks, [v(4, 0)] as Array[Vector2i], "a flower that is already lit does not count")
	d["marks"] = [[0, 0]]
	check(not LevelLoader.parse(d)["ok"], "nothing left to light")
	d["marks"] = [[4, 0]]
	d["lit"] = []
	check(not LevelLoader.parse(d)["ok"], "no lit cell to start from")


func test_generated_boards() -> void:
	for n in range(1, 61):
		var id := MoonlightLevels.stage_id(n)
		check(MoonlightLevels.is_stage(id) and MoonlightLevels.number(id) == n and not ButterflyLevels.is_stage(id))
		var r := LevelLoader.load_stage(id)
		check(r["ok"] and (r["warnings"] as Array).is_empty(), "board %d parses cleanly" % n)
		var lv: LevelDef = r["level"]
		eq(lv.objective.type, PuzzleSession.ObjectiveType.LIGHT)
		eq(lv.marks.size(), MoonlightLevels.buds_for(n), "board %d has its flowers" % n)
		var b := lv.build_board()
		check(Availability.has_any_valid_path(b), "board %d opens with a move" % n)
		for m in lv.marks:
			check(b.is_dark(m), "board %d: flowers sleep in the dark" % n)
			for c in lv.lit:
				check(absi(m.x - c.x) + absi(m.y - c.y) >= 2, "board %d: no flower opens by itself at the edge" % n)
		if n <= 5:
			var again: LevelDef = LevelLoader.load_stage(id)["level"]
			eq(again.tiles, lv.tiles)
			eq(again.marks, lv.marks)
			eq(again.lit, lv.lit)
	check(not MoonlightLevels.is_stage(100) and not MoonlightLevels.is_stage(WeeklyChallenge.stage_for("2027-01-11")) and not MoonlightLevels.is_stage(DailyBoard.stage_for("2026-01-01")), "no clash with the other boards")
	check(MoonlightLevels.buds_for(12) > MoonlightLevels.buds_for(1), "later boards ask for more")


func test_bot_win_rate_is_fair() -> void:
	for n in [1, 2, 5, 9, 20]:
		var rate := GreedyBot.win_rate(LevelLoader.load_stage(MoonlightLevels.stage_id(n))["level"], 12, 77)
		check(rate >= (0.7 if n == 1 else 0.4), "board %d: bot wins %.2f" % [n, rate])


func test_hint_leads_towards_a_flower() -> void:
	var s := _session([[0, 0], [1, 0], [2, 0], [0, 4], [1, 4], [2, 4]], [[2, 3]])
	var p := Hint.find(s.board, Shapes.Kind.NONE, s.marks)
	check(p.has(v(2, 4)), "of two rows the hint picks the one beside the flower")


func test_attempts_start_dark_again() -> void:
	var lv: LevelDef = MoonlightLevels.make(1)["level"]
	var a := lv.new_session(RandomNumberGenerator.new())
	a.board.dark.clear()
	check(not lv.new_session(RandomNumberGenerator.new()).board.dark.is_empty())


## The light must be able to travel: a cell that has just been lit often matches a lit neighbour (its colour was hidden before).
func test_new_light_often_matches_its_neighbour() -> void:
	var same := 0
	var total := 0
	for i in 60:
		var s := _session(ROW, [[4, 4]])
		for x in 5:
			s.board.set_tile(v(x, 1), Tile.arrow(3))
		s._spawn.color_count = 3   # new tiles are never colour 3, so chance alone gives no match
		s._rng.seed = 100 + i
		for c in s.try_apply_path([v(0, 0), v(1, 0), v(2, 0)]).lit:
			total += 1
			var hit := false
			for d in PathRules.DIRS4:
				var q: Vector2i = c + d
				hit = hit or (s.board.in_bounds(q) and not s.board.is_dark(q) and q.y == 0 and s.board.get_tile(q).color_id == s.board.get_tile(c).color_id)
			same += 1 if hit else 0
	check(float(same) / total > 0.25 and same < total, "%d of %d match the row above (about 11 percent by chance)" % [same, total])


## Both shapes of the crescent must fill (a crossing outline draws nothing and only the dark rim stays visible).
func test_crescent_outline_can_be_filled() -> void:
	for r in [15.6, 19.7, 36.0]:
		for grow in [0.0, r * 0.11]:
			check(not Geometry2D.triangulate_polygon(MoonArt.crescent_outline(r, grow)).is_empty(), "r %.1f grow %.1f" % [r, grow])
