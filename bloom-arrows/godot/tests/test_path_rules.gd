extends TestCase


func _row(colors: Array) -> Board:
	var b := Board.new(colors.size(), 1)
	for i in colors.size():
		b.set_tile(v(i, 0), Tile.arrow(colors[i]))
	return b


func test_valid_straight_path() -> void:
	eq(PathRules.validate_path(_row([1, 1, 1]), [v(0, 0), v(1, 0), v(2, 0)]), PathRules.Result.VALID)


func test_too_short_rejected() -> void:
	eq(PathRules.validate_path(_row([1, 1, 1]), [v(0, 0), v(1, 0)]), PathRules.Result.TOO_SHORT)


func test_color_mismatch() -> void:
	eq(PathRules.validate_path(_row([1, 2, 1]), [v(0, 0), v(1, 0), v(2, 0)]), PathRules.Result.COLOR_MISMATCH)


func test_rainbow_is_wildcard() -> void:
	var b := _row([1, 1, 1])
	b.set_tile(v(1, 0), Tile.of(Tile.Type.RAINBOW))
	eq(PathRules.validate_path(b, [v(0, 0), v(1, 0), v(2, 0)]), PathRules.Result.VALID)


func test_not_connected_revisit_bounds_empty() -> void:
	var b := _row([1, 1, 1, 1])
	eq(PathRules.validate_path(b, [v(0, 0), v(2, 0), v(3, 0)]), PathRules.Result.NOT_CONNECTED)
	eq(PathRules.validate_path(b, [v(0, 0), v(1, 0), v(0, 0)]), PathRules.Result.REVISIT)
	eq(PathRules.validate_path(b, [v(3, 0), v(4, 0), v(5, 0)]), PathRules.Result.OUT_OF_BOUNDS)
	eq(PathRules.validate_path(b, []), PathRules.Result.EMPTY)


func test_thorn_blocks_path() -> void:
	var b := _row([1, 1, 1])
	b.get_tile(v(1, 0)).obstacle = Tile.Obstacle.THORN
	eq(PathRules.validate_path(b, [v(0, 0), v(1, 0), v(2, 0)]), PathRules.Result.THORN_BLOCKED)


func test_jump_allows_two_cell_step_only_after_jump() -> void:
	var b := _row([1, 1, 1, 1])
	b.set_tile(v(0, 0), Tile.of(Tile.Type.JUMP))
	eq(PathRules.validate_path(b, [v(0, 0), v(2, 0), v(3, 0)]), PathRules.Result.VALID)
	var b2 := _row([1, 1, 1, 1])
	eq(PathRules.validate_path(b2, [v(0, 0), v(2, 0), v(3, 0)]), PathRules.Result.NOT_CONNECTED)


func test_portal_is_an_adjacent_colourless_link_and_never_teleports() -> void:
	var b := Board.new(5, 1)
	b.set_tile(v(0, 0), Tile.arrow(1))
	b.set_tile(v(1, 0), Tile.portal(7))
	b.set_tile(v(2, 0), Tile.portal(9))
	b.set_tile(v(3, 0), Tile.portal(7))
	b.set_tile(v(4, 0), Tile.arrow(1))
	eq(PathRules.validate_path(b, [v(0, 0), v(1, 0), v(3, 0), v(4, 0)]), PathRules.Result.NOT_CONNECTED, "no jump to the matching portal")
	eq(PathRules.validate_path(b, [v(0, 0), v(1, 0), v(2, 0), v(3, 0), v(4, 0)]), PathRules.Result.VALID, "walking through neighbouring portals works")
	eq(PathRules.validate_path(b, [v(0, 0), v(1, 0), v(4, 0)]), PathRules.Result.NOT_CONNECTED)


func test_well_melts_adjacent_ice_once() -> void:
	var b := Board.new(3, 3)
	for x in 3:
		for y in 3:
			b.set_tile(v(x, y), Tile.arrow(1))
	b.set_tile(v(1, 1), Tile.portal(1))
	var ice := Tile.arrow(2)
	ice.obstacle = Tile.Obstacle.ICE
	ice.durability = 2
	b.set_tile(v(1, 0), ice)   # beside the well, not on the path
	var far := Tile.arrow(2)
	far.obstacle = Tile.Obstacle.ICE
	far.durability = 2
	b.set_tile(v(2, 2), far)   # diagonal: untouched
	var fx := PathRules.resolve_effects(b, [v(0, 1), v(1, 1), v(2, 1)])
	check(fx.ice_cracked.has(v(1, 0)), "ice next to the well melts one layer")
	eq(fx.ice_cracked.count(v(1, 0)), 1, "only once")
	check(not fx.ice_cracked.has(v(2, 2)), "diagonal ice is not affected")


func test_bomb_clears_3x3_and_chains() -> void:
	var b := Board.new(5, 3)
	for x in 5:
		for y in 3:
			b.set_tile(v(x, y), Tile.arrow(2))
	b.set_tile(v(1, 1), Tile.of(Tile.Type.BOMB))
	b.set_tile(v(2, 1), Tile.of(Tile.Type.BOMB))  # inside first blast, chains
	b.set_tile(v(3, 1), Tile.of(Tile.Type.BOMB))  # inside second blast, reaches x=4
	var fx := PathRules.resolve_effects(b, [v(1, 1), v(1, 0), v(0, 0)])
	check(fx.removed.has(v(4, 2)), "chain should reach the far corner")
	check(not fx.truncated)


func test_rainbow_clears_path_color() -> void:
	var b := Board.new(3, 2)
	b.set_tile(v(0, 0), Tile.arrow(1))
	b.set_tile(v(1, 0), Tile.of(Tile.Type.RAINBOW))
	b.set_tile(v(2, 0), Tile.arrow(1))
	b.set_tile(v(0, 1), Tile.arrow(2))
	b.set_tile(v(1, 1), Tile.arrow(1))
	b.set_tile(v(2, 1), Tile.arrow(2))
	var fx := PathRules.resolve_effects(b, [v(0, 0), v(1, 0), v(2, 0)])
	check(fx.removed.has(v(1, 1)))
	check(not fx.removed.has(v(0, 1)))


func test_ice_cracks_and_portal_never_removed() -> void:
	var b := _row([1, 1, 1])
	b.get_tile(v(1, 0)).obstacle = Tile.Obstacle.ICE
	b.get_tile(v(1, 0)).durability = 2
	var fx := PathRules.resolve_effects(b, [v(0, 0), v(1, 0), v(2, 0)])
	check(not fx.removed.has(v(1, 0)))
	eq(fx.ice_cracked.size(), 1)
	var b2 := Board.new(3, 1)
	b2.set_tile(v(0, 0), Tile.arrow(1))
	b2.set_tile(v(1, 0), Tile.portal(1))
	b2.set_tile(v(2, 0), Tile.portal(1))
	var fx2 := PathRules.resolve_effects(b2, [v(0, 0), v(1, 0), v(2, 0)])
	eq(fx2.removed.size(), 1)


func test_availability_dead_board_and_single_soft_refresh() -> void:
	var b := Board.new(3, 3)
	var c := [[0, 1, 0], [1, 0, 1], [0, 1, 0]]  # checkerboard: no 3 same-colour connected
	for x in 3:
		for y in 3:
			b.set_tile(v(x, y), Tile.arrow(c[x][y]))
	check(not Availability.has_any_valid_path(b))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var outcome := Availability.check_and_soft_refresh(b, rng)
	check(outcome != Availability.Outcome.HAD_MOVE)
	eq(outcome == Availability.Outcome.REFRESHED_WITH_MOVE, Availability.has_any_valid_path(b))


func test_availability_agrees_with_validator_on_random_boards() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for n in 200:
		var b := Board.new(4, 4)
		for x in 4:
			for y in 4:
				b.set_tile(v(x, y), Tile.arrow(rng.randi_range(0, 2)))
		eq(Availability.has_any_valid_path(b), _brute_force(b), "board %d" % n)


func _brute_force(b: Board) -> bool:
	var cells: Array[Vector2i] = []
	for x in b.width:
		for y in b.height:
			cells.append(v(x, y))
	for a in cells:
		for c in cells:
			for d in cells:
				if PathRules.validate_path(b, [a, c, d]) == PathRules.Result.VALID:
					return true
	return false
