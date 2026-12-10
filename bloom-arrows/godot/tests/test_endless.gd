extends TestCase
## Endless stages (101+): deterministic, valid, playable, and keep the template's difficulty.


func test_same_stage_is_identical() -> void:
	var a := EndlessLevels.make(137)
	var b := EndlessLevels.make(137)
	check(a["ok"] and b["ok"], "parses")
	check(JSON.stringify(a["level"].tiles) == JSON.stringify(b["level"].tiles), "deterministic layout")


func test_many_stages_are_valid() -> void:
	for st in [101, 102, 105, 110, 133, 250, 500, 1000, 5000]:
		var r := LevelLoader.load_stage(st)
		check(r["ok"], "stage %d loads" % st)
		var lv: LevelDef = r["level"]
		check(lv.stage_id == st and lv.moves > 0 and lv.objective.target_count > 0, "stage %d fields" % st)
		check(Availability.has_any_valid_path(lv.build_board()), "stage %d has a move" % st)
		check(lv.width * lv.height == lv.tiles.size(), "stage %d full board" % st)


func test_challenge_pool_and_time_limit() -> void:
	check(EndlessLevels.template_for(105) % 5 == 0, "5th stages use challenge templates")
	check(EndlessLevels.template_for(106) % 5 != 0, "others use normal templates")
	check(LevelLoader.load_stage(105)["level"].time_limit > 0, "every 5th is time limited")
	check(LevelLoader.load_stage(106)["level"].time_limit == 0, "others are not")


func test_fixed_stages_untouched_and_target_grows_capped() -> void:
	check(not EndlessLevels.is_endless(100) and EndlessLevels.is_endless(101), "boundary")
	var t := EndlessLevels.template_for(1000)
	var base: int = LevelLoader.load_stage(t)["level"].objective.target_count
	var got: int = LevelLoader.load_stage(1000)["level"].objective.target_count
	check(got <= int(ceil(base * 1.25)) + 1 and got >= base, "target grows at most 25 percent")
