extends TestCase
## Validates the shipped level files.

const LEVEL_COUNT := 100


func test_all_levels_load_without_warnings_and_have_a_move() -> void:
	for stage in range(1, LEVEL_COUNT + 1):
		var r := LevelLoader.load_stage(stage)
		check(r["ok"], "stage %d: %s" % [stage, r["error"]])
		if not r["ok"]:
			continue
		check(r["warnings"].is_empty(), "stage %d warnings: %s" % [stage, str(r["warnings"])])
		var lv: LevelDef = r["level"]
		eq(lv.stage_id, stage)
		check(Availability.has_any_valid_path(lv.build_board()), "stage %d has no initial move" % stage)
		check(lv.moves >= 8 and lv.moves <= 30, "stage %d moves %d" % [stage, lv.moves])


func test_each_mechanic_is_introduced_once_in_order() -> void:
	var order: Array[String] = []
	for stage in range(1, LEVEL_COUNT + 1):
		var lv: LevelDef = LevelLoader.load_stage(stage)["level"]
		if lv.intro != "":
			order.append(lv.intro)
	eq(order, ["bomb", "ice", "rainbow", "score", "jump", "portal", "thorn", "color_change"] as Array[String])


func test_bot_can_beat_early_levels_most_of_the_time() -> void:
	for stage in [1, 2, 3]:
		var lv: LevelDef = LevelLoader.load_stage(stage)["level"]
		check(GreedyBot.win_rate(lv, 5, 424242) >= 0.6, "stage %d too hard for the bot" % stage)
