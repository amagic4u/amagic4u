extends TestCase
## "씨앗 지키기": a path beside a seed waters it, one step per cell of the path that touches it. A path over a seed tramples it:
## it starts again from the beginning. A seed that has grown up blooms and is safe. All seeds in bloom clear the board.


func _session(seeds: Array, moves := 10, color := -1) -> PuzzleSession:
	var tiles: Array = []
	for y in 5:
		for x in 5:
			tiles.append({"x": x, "y": y, "type": "arrow", "color": y % 2 if color < 0 else color})
	var r := LevelLoader.parse({"stage_id": 1, "width": 5, "height": 5, "moves": moves, "colors": 4, "tiles": tiles,
		"objective": {"type": "grow"}, "marks": seeds})
	check(r["ok"], str(r["error"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return (r["level"] as LevelDef).new_session(rng)


const TOP: Array = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]


func test_a_path_beside_a_seed_waters_it_once() -> void:
	var s := _session([[1, 1], [4, 4]])
	var r := s.try_apply_path(TOP)
	eq(r.watered, {v(1, 1): 1})
	eq(int(s.board.seeds[v(1, 1)]), 1)
	eq(int(s.board.seeds[v(4, 4)]), 0, "a seed far away stays dry")
	check(r.trampled.is_empty() and r.visited.is_empty())
	eq(s.state, PuzzleSession.State.IN_PROGRESS)


func test_going_around_a_seed_waters_it_more() -> void:
	var s := _session([[1, 1], [4, 4]], 10, 2)
	var r := s.try_apply_path([v(0, 1), v(0, 0), v(1, 0)])
	eq(r.watered, {v(1, 1): 2}, "two cells of the path touch it, the corner does not")


func test_a_grown_seed_blooms_and_the_last_one_clears() -> void:
	var s := _session([[1, 1], [4, 4]], 10, 2)
	var r := s.try_apply_path([v(0, 1), v(0, 0), v(1, 0), v(2, 0), v(2, 1)])
	eq(r.visited, [v(1, 1)] as Array[Vector2i])
	eq(s.collected, 1)
	check(not s.board.seeds.has(v(1, 1)), "a flower in bloom needs no more care")
	for y in 5:
		for x in 5:
			s.board.set_tile(v(x, y), Tile.arrow(1))
	r = s.try_apply_path([v(0, 1), v(1, 1), v(2, 1)])
	check(r.applied and r.trampled.is_empty(), "its cell is free again")
	for y in 5:
		for x in 5:
			s.board.set_tile(v(x, y), Tile.arrow(1))
	s.board.seeds[v(4, 4)] = SeedCare.GROWN - 1
	s.try_apply_path([v(4, 1), v(4, 2), v(4, 3)])
	eq(s.state, PuzzleSession.State.CLEARED)


func test_stepping_on_a_seed_starts_it_again_but_never_ends_the_game() -> void:
	var s := _session([[1, 0], [4, 4]])
	s.board.seeds[v(1, 0)] = 2
	var r := s.try_apply_path(TOP)
	check(r.applied)
	eq(r.trampled, [v(1, 0)] as Array[Vector2i])
	check(r.watered.is_empty(), "the same path does not water it")
	eq(int(s.board.seeds[v(1, 0)]), 0)
	eq(s.state, PuzzleSession.State.IN_PROGRESS)
	eq(s.moves_left, 9)
	s = _session([[1, 0], [4, 4]])
	check(s.try_apply_path(TOP).trampled.is_empty(), "a seed that has not grown yet loses nothing")


func test_blasts_never_hurt_or_water_a_seed() -> void:
	var s := _session([[1, 2], [4, 4]])
	s.board.seeds[v(1, 2)] = 2
	s.board.set_tile(v(1, 0), Tile.of(Tile.Type.BOMB))
	s.board.set_tile(v(1, 1), Tile.of(Tile.Type.BOMB))
	var r := s.try_apply_path(TOP)
	check(r.removed_cells.has(v(1, 2)), "the tile below goes")
	eq(int(s.board.seeds[v(1, 2)]), 2, "the seed stays as it is")


func test_no_special_tile_lands_under_a_seed() -> void:
	for i in 40:
		var s := _session([[1, 0], [4, 4]])
		s._spawn.bomb_permille = 1000
		s._rng.seed = i
		s.try_apply_path(TOP)
		eq(s.board.get_tile(v(1, 0)).type, Tile.Type.ARROW)


func test_loader_needs_a_seed() -> void:
	var tiles: Array = []
	for x in 5:
		tiles.append({"x": x, "y": 0, "type": "arrow"})
	var d := {"width": 5, "height": 1, "moves": 5, "tiles": tiles, "objective": {"type": "grow"}, "marks": [[4, 0], [4, 0], [9, 9]]}
	var r := LevelLoader.parse(d)
	check(r["ok"])
	eq(r["level"].marks, [v(4, 0)] as Array[Vector2i])
	eq(r["level"].objective.target_count, 1)
	d["marks"] = []
	check(not LevelLoader.parse(d)["ok"])


func test_generated_boards() -> void:
	for n in range(1, 61):
		var id := SeedLevels.stage_id(n)
		check(SeedLevels.is_stage(id) and SeedLevels.number(id) == n and not ButterflyLevels.is_stage(id) and not MoonlightLevels.is_stage(id))
		var r := LevelLoader.load_stage(id)
		check(r["ok"] and (r["warnings"] as Array).is_empty(), "board %d parses cleanly" % n)
		var lv: LevelDef = r["level"]
		eq(lv.objective.type, PuzzleSession.ObjectiveType.GROW)
		eq(lv.marks.size(), SeedLevels.seeds_for(n), "board %d has its seeds" % n)
		check(Availability.has_any_valid_path(lv.build_board()), "board %d opens with a move" % n)
		for a in lv.marks:
			check(not (a.x in [0, lv.width - 1] and a.y in [0, lv.height - 1]), "board %d: no seed in a corner, where only two cells touch it" % n)
			for b in lv.marks:
				check(a == b or absi(a.x - b.x) + absi(a.y - b.y) >= 2, "board %d: seeds do not block each other" % n)
		if n <= 5:
			var again: LevelDef = LevelLoader.load_stage(id)["level"]
			eq(again.tiles, lv.tiles)
			eq(again.marks, lv.marks)
	for id in [100, EndlessLevels.PROGRESS_LIMIT, WeeklyChallenge.stage_for("2027-01-11"), DailyBoard.stage_for("2026-01-01"), MoonlightLevels.stage_id(1), ButterflyLevels.stage_id(1)]:
		check(not SeedLevels.is_stage(id), "no clash with stage %d" % id)
	check(SeedLevels.seeds_for(12) > SeedLevels.seeds_for(1), "later boards ask for more")


func test_bot_win_rate_is_fair() -> void:
	for n in [1, 2, 5, 9, 20]:
		var rate := GreedyBot.win_rate(LevelLoader.load_stage(SeedLevels.stage_id(n))["level"], 12, 77)
		check(rate >= (0.7 if n == 1 else 0.4), "board %d: bot wins %.2f" % [n, rate])


func test_hint_waters_and_keeps_off_the_seed() -> void:
	var s := _session([[1, 2]])
	s.board.seeds[v(1, 2)] = 2
	var p := Hint.find(s.board)
	check(not p.has(v(1, 2)) and not SeedCare.drops(s.board, p).is_empty(), "the hint goes beside the seed: %s" % str(p))
	s = _session([[1, 0]])
	for y in 5:
		for x in 5:
			s.board.set_tile(v(x, y), Tile.arrow((x + y * 2) % 4 if y > 0 else 3))
	s.board.seeds[v(1, 0)] = 2
	for x in range(3, 5):
		s.board.set_tile(v(x, 0), Tile.arrow(x - 3))
	check(not Hint.find(s.board).is_empty(), "when the only move crosses the seed the hint still shows it")


func test_attempts_start_with_dry_seeds() -> void:
	var lv: LevelDef = SeedLevels.make(1)["level"]
	var a := lv.new_session(RandomNumberGenerator.new())
	for c in a.board.seeds:
		a.board.seeds[c] = 2
	for g in lv.new_session(RandomNumberGenerator.new()).board.seeds.values():
		eq(g, 0)


## New tiles near a seed often match a tile right beside it, so the way around the last seed is a plan and not luck.
func test_new_tiles_near_a_seed_often_match_a_tile_beside_it() -> void:
	var same := 0
	for i in 60:
		var s := _session([[1, 2], [4, 4]])
		s.board.set_tile(v(1, 1), Tile.arrow(3))
		s._spawn.color_count = 3   # new tiles are never colour 3, so chance alone gives no match
		s._rng.seed = 100 + i
		s.try_apply_path(TOP)
		same += 1 if s.board.get_tile(v(1, 0)).color_id == 3 else 0
	check(same > 15 and same < 60, "%d of 60 match" % same)
