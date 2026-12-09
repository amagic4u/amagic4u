extends TestCase


func _base() -> Dictionary:
	return {"stage_id": 1, "width": 3, "height": 2, "moves": 5, "colors": 3,
		"objective": {"type": "collect_color", "color": 1, "count": 6}, "tiles": []}


func test_hard_failures_only_for_size_and_moves() -> void:
	for key in ["width", "height", "moves"]:
		var d := _base()
		d[key] = 0
		check(not LevelLoader.parse(d)["ok"], key)
	check(not LevelLoader.parse("nope")["ok"])
	check(LevelLoader.parse(_base())["ok"])


func test_out_of_range_duplicate_and_unknown_values_are_corrected() -> void:
	var d := _base()
	d["tiles"] = [
		{"x": 9, "y": 0, "type": "arrow"},
		{"x": 0, "y": 0, "type": "arrow", "color": 1},
		{"x": 0, "y": 0, "type": "bomb"},
		{"x": 1, "y": 0, "type": "banana", "color": 7, "dir": "sideways"},
	]
	var r := LevelLoader.parse(d)
	check(r["ok"])
	var lv: LevelDef = r["level"]
	eq(lv.tiles.size(), 2)
	eq(lv.tiles[0]["type"], Tile.Type.ARROW, "first duplicate wins")
	eq(lv.tiles[1]["type"], Tile.Type.ARROW, "unknown type defaults to arrow")
	eq(lv.tiles[1]["color"], 2, "color clamped")
	check(r["warnings"].size() >= 4)


func test_ice_rules() -> void:
	var d := _base()
	d["tiles"] = [
		{"x": 0, "y": 0, "type": "arrow", "obstacle": "ice", "durability": 0},
		{"x": 1, "y": 0, "type": "bomb", "obstacle": "ice", "durability": 2},
	]
	var lv: LevelDef = LevelLoader.parse(d)["level"]
	eq(lv.tiles[0]["durability"], 1, "ice durability <= 0 becomes 1")
	eq(lv.tiles[1]["obstacle"], Tile.Obstacle.NONE, "ice only on arrows")


func test_portal_pair_must_have_exactly_two() -> void:
	var d := _base()
	d["tiles"] = [
		{"x": 0, "y": 0, "type": "portal", "portal_pair": 1},
		{"x": 1, "y": 0, "type": "portal", "portal_pair": 1},
		{"x": 2, "y": 0, "type": "portal", "portal_pair": 2},
	]
	var lv: LevelDef = LevelLoader.parse(d)["level"]
	eq(lv.tiles[0]["type"], Tile.Type.PORTAL)
	eq(lv.tiles[1]["type"], Tile.Type.PORTAL)
	eq(lv.tiles[2]["type"], Tile.Type.EMPTY, "orphan portal removed")


func test_build_board_and_session() -> void:
	var d := _base()
	d["tiles"] = [{"x": 0, "y": 0, "type": "arrow", "color": 2}]
	var lv: LevelDef = LevelLoader.parse(d)["level"]
	var b := lv.build_board()
	eq(b.get_tile(Vector2i(0, 0)).color_id, 2)
	eq(b.get_tile(Vector2i(1, 0)).type, Tile.Type.EMPTY)
	var rng := RandomNumberGenerator.new()
	eq(lv.new_session(rng).moves_left, 5)
