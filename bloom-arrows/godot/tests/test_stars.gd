extends TestCase
## Stars are three separate goals (clear, bonus shape, moves left); every level carries a calibrated threshold.


func test_count_rules_with_a_bonus_shape() -> void:
	eq(Stars.count(0, 20, 6, 1, 0), 1, "just cleared")
	eq(Stars.count(2, 20, 6, 1, 1), 2, "bonus shape made")
	eq(Stars.count(6, 20, 6, 1, 0), 2, "enough moves left, no shape")
	eq(Stars.count(6, 20, 6, 1, 1), 3, "both")
	eq(Stars.count(5, 20, 6, 1, 1), 2, "one move short of the threshold")
	eq(Stars.count(10, 20, 6, 2, 1), 2, "two shapes needed, one made")
	eq(Stars.count(10, 20, 6, 2, 2), 3)


func test_count_rules_without_a_bonus_shape() -> void:
	eq(Stars.count(1, 12, 0, 0, 0), 1)
	eq(Stars.count(3, 12, 0, 0, 0), 2, "a quarter of the moves left")
	eq(Stars.count(6, 12, 0, 0, 0), 3, "half of the moves is the default third-star threshold")
	eq(Stars.count(4, 12, 4, 0, 0), 3, "explicit threshold")


func test_every_level_has_a_threshold_inside_its_moves() -> void:
	for s in range(1, 101):
		var lv: LevelDef = LevelLoader.load_stage(s)["level"]
		check(lv.star_moves >= 1 and lv.star_moves < lv.moves, "stage %d star_moves %d of %d moves" % [s, lv.star_moves, lv.moves])


func test_loader_clamps_star_moves() -> void:
	var res := LevelLoader.load_stage(5)
	var lv: LevelDef = res["level"]
	check(lv.star_moves > 0)
