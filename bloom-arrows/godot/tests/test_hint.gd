extends TestCase
## Hint.find: always returns a valid path, prefers the mission shape, returns [] on a dead board.


func _filled(w: int, h: int) -> Board:
	var b := Board.new(w, h)
	for y in h:
		for x in w:
			b.set_tile(v(x, y), Tile.arrow((x + y * 2) % 5))   # no two neighbours share a colour
	return b


func test_dead_board_returns_empty() -> void:
	eq(Hint.find(_filled(4, 4)).size(), 0)


func test_finds_valid_path() -> void:
	var b := _filled(5, 5)
	for x in 4:
		b.set_tile(v(x, 2), Tile.arrow(1))
	var p := Hint.find(b)
	check(p.size() >= 3, "found a path")
	eq(PathRules.validate_path(b, p), PathRules.Result.VALID)


func test_prefers_mission_shape() -> void:
	var b := _filled(6, 6)
	for x in 5:   # a straight 5-cell row of colour 1 ...
		b.set_tile(v(x, 1), Tile.arrow(1))
	for c in [v(0, 4), v(1, 4), v(2, 4), v(3, 4), v(3, 5), v(2, 5)]:   # ... and a longer 6-cell blob of colour 2 elsewhere
		b.set_tile(c, Tile.arrow(2))
	var plain := Hint.find(b)
	var p := Hint.find(b, Shapes.Kind.LINE)
	eq(Shapes.detect(p), Shapes.Kind.LINE, "mission shape path chosen")
	check(plain.size() >= 5, "plain search still returns the longest")
	eq(PathRules.validate_path(b, p), PathRules.Result.VALID)


func test_real_levels_always_hintable_or_empty() -> void:
	for stage in [1, 7, 20, 55, 100]:
		var s: PuzzleSession = LevelLoader.load_stage(stage)["level"].new_session(RandomNumberGenerator.new())
		var p := Hint.find(s.board, s.mission_shape)
		if not p.is_empty():
			eq(PathRules.validate_path(s.board, p), PathRules.Result.VALID, "stage %d" % stage)
