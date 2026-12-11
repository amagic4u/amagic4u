extends TestCase
## Dragging onto a tile that cannot join the path must not extend the line.


func _make() -> GameScreen:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var m := MetaService.new("user://_test_drag.json", func() -> float: return 1000.0)
	m.load_or_new()
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(LevelLoader.load_stage(1)["level"], audio, m)
	return gs


func _find_pair(gs: GameScreen, same: bool) -> Array:
	var b: Board = gs.session.board
	for y in b.height:
		for x in b.width:
			var a := Vector2i(x, y)
			for d in PathRules.DIRS4:
				var n: Vector2i = a + d
				if not b.in_bounds(n):
					continue
				var ta := b.get_tile(a)
				var tn := b.get_tile(n)
				if ta.type == Tile.Type.ARROW and tn.type == Tile.Type.ARROW and ((ta.color_id == tn.color_id) == same):
					return [a, n]
	return []


func test_mismatch_is_blocked_and_match_is_allowed() -> void:
	var gs := _make()
	var diff := _find_pair(gs, false)
	check(not diff.is_empty(), "board has a mismatching neighbour")
	gs._path = [diff[0]]
	gs._drag_to(gs.view.cell_center(diff[1]))
	check(gs._path.size() == 1, "different colour does not extend the line")
	var same := _find_pair(gs, true)
	if not same.is_empty():
		gs._path = [same[0]]
		gs._drag_to(gs.view.cell_center(same[1]))
		check(gs._path.size() == 2, "same colour extends the line")
	gs.free()


func _jump_board(a_color: int, b_color: int) -> Board:
	var b := Board.new(5, 1)
	b.set_tile(v(0, 0), Tile.of(Tile.Type.JUMP))
	b.set_tile(v(1, 0), Tile.arrow(a_color))
	b.set_tile(v(2, 0), Tile.arrow(b_color))
	b.set_tile(v(3, 0), Tile.arrow(b_color))
	return b


func test_jump_overshoot_swaps_middle_cell() -> void:
	var b := _jump_board(0, 1)   # A and B differ: A then B is invalid, jump over A is valid
	var r := PathRules.resolve_jump_overshoot(b, [v(0, 0), v(1, 0)], v(2, 0))
	check(r == [v(0, 0), v(2, 0)], "A is replaced by B")
	check(PathRules.validate_path(b, r + [v(3, 0)]) == PathRules.Result.VALID, "the jump path continues")


func test_jump_overshoot_prefers_ordinary_move() -> void:
	var b := _jump_board(1, 1)   # through A works already
	check(PathRules.resolve_jump_overshoot(b, [v(0, 0), v(1, 0)], v(2, 0)).is_empty(), "no swap when A to B is valid")


func test_jump_overshoot_needs_jump_tile_and_line() -> void:
	var b := _jump_board(0, 1)
	b.set_tile(v(0, 0), Tile.arrow(0))
	check(PathRules.resolve_jump_overshoot(b, [v(0, 0), v(1, 0)], v(2, 0)).is_empty(), "plain tile never jumps")
	var b2 := _jump_board(0, 1)
	check(PathRules.resolve_jump_overshoot(b2, [v(0, 0), v(1, 0)], v(3, 0)).is_empty(), "three away is no jump")
