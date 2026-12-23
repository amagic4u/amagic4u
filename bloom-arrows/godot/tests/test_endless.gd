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
	check(got <= int(ceil(base * 1.15)) + 1 and got >= base, "target grows at most 15 percent")


func test_chapters_waves_and_moves() -> void:
	check(EndlessLevels.is_chapter_start(101) and EndlessLevels.is_chapter_start(111) and not EndlessLevels.is_chapter_start(102), "chapters start every 10")
	check(EndlessLevels.chapter(101) == 1 and EndlessLevels.chapter(111) == 2, "chapter numbers")
	check(EndlessLevels.pressure(101) == 0.0 and EndlessLevels.pressure(108) == 1.0, "ramp 0..1 inside a chapter")
	check(EndlessLevels.pressure(109) == 0.0 and EndlessLevels.pressure(110) == 0.0, "last two stages of a chapter are breathers")
	check(not EndlessLevels.is_chapter_start(20000) and EndlessLevels.moves_for(20000, 20) == 20, "daily/weekly boards keep the legacy curve")
	var prev_ok := true
	for st in range(101, 401):
		var res := LevelLoader.load_stage(st)
		if not res["ok"] or not Availability.has_any_valid_path(res["level"].build_board()) or res["level"].moves < EndlessLevels.MIN_MOVES:
			prev_ok = false
			break
	check(prev_ok, "stages 101-400 load, have a path and keep at least MIN_MOVES")
	check(EndlessLevels.moves_for(300, 20) <= 20 and EndlessLevels.moves_for(300, 20) >= 18, "hard stages lose at most 2 moves")
	check(EndlessLevels.moves_for(109, 20) == 20, "breather keeps all moves")


func test_milestone_rewards() -> void:
	check(EndlessLevels.is_milestone(125) and EndlessLevels.is_milestone(150) and not EndlessLevels.is_milestone(100) and not EndlessLevels.is_milestone(126), "milestones every 25 after 100")
	var a := StageRewards.for_clear(125, 0, true)
	var b := StageRewards.for_clear(126, 0, true)
	check(a["coins"] >= b["coins"] + 150 and a["seeds"] == b["seeds"] + 1, "milestone pays extra on first clear")
	check(StageRewards.for_clear(125, 0, false)["coins"] < a["coins"], "replays do not repeat the bonus")


func test_rounded_rect_cache_matches_fresh_build() -> void:
	var a := TileArt._rounded_rect(0.4, 0.38, 0.17, Vector2(0, 0.02))
	var b := TileArt._build_rounded_rect(0.4, 0.38, 0.17, Vector2(0, 0.02))
	check(a == b and a.size() == 28, "cached rounded rect equals a fresh one")
	check(TileArt._rounded_rect(0.4, 0.38, 0.17, Vector2(0, 0.02)) == a, "second call hits the cache")


func test_perf_overlay_five_taps() -> void:
	var o := PerfOverlay.new()
	var hit := false
	for i in 5:
		hit = o.register_tap(1000 + i * 200)
	check(hit, "5 quick taps toggle")
	check(not o.register_tap(9000), "single later tap does not")
	check(PerfOverlay.is_corner(Vector2(50, 50)) and not PerfOverlay.is_corner(Vector2(400, 50)), "corner hit test")
	o.free()


func test_watering_once_per_flower() -> void:
	var g := GardenState.new()
	g.plant(0, 1000.0)
	check(g.water(0, 1000.0), "first watering helps")
	check(not g.water(0, 1000.0), "second watering does nothing")
	check(not g.water(1, 1000.0), "empty slot cannot be watered")
	check(float(g.slots[0]["ready_at"]) == 1000.0 + GardenState.GROW_SECONDS - GardenState.WATER_SECONDS, "ready time shortened by 60s")
	var back := GardenState.from_dict(g.to_dict())
	check(not back.water(0, 1000.0), "watered flag survives save/load")


func test_moonlit_background_never_turns_to_day() -> void:
	check(YardSky.phase_for_plot("bg_night", YardSky.Phase.DAY) == YardSky.Phase.NIGHT, "night background stays night")


## Ice, thorns, portals and jump tiles of the template must survive the remix: type and obstacle used to be handed back to
## the loader as numbers, which it does not know, so every generated board came out as plain arrows.
func test_remix_keeps_the_template_tiles() -> void:
	var mix := func(lv: LevelDef) -> Dictionary:
		var m := {}
		for t in lv.tiles:
			var k := "%d/%d/%d/%d" % [t["type"], t["obstacle"], t["durability"], t["dir"]]
			m[k] = int(m.get(k, 0)) + 1
		return m
	var special := 0
	for st in [101, 102, 103, 104, 105, 118, 133, 160, 250, 6000, 20000]:
		var r := EndlessLevels.make(st)
		check(r["warnings"].is_empty(), "stage %d has no loader warnings, got %d (%s)" % [st, r["warnings"].size(), r["warnings"].slice(0, 1)])
		var src: LevelDef = LevelLoader.load_stage(EndlessLevels.template_for(st))["level"]
		var a: Dictionary = mix.call(r["level"])
		check(a.hash() == mix.call(src).hash() or a == mix.call(src), "stage %d keeps the tile mix of its template" % st)
		for k in a:
			if not String(k).begins_with("%d/%d" % [Tile.Type.ARROW, Tile.Obstacle.NONE]):
				special += a[k]
	check(special > 50, "the generated boards have special tiles and obstacles, got %d" % special)


func test_remix_keeps_spawns_and_star_goal() -> void:
	for st in [101, 118, 250]:
		var lv: LevelDef = EndlessLevels.make(st)["level"]
		var src: LevelDef = LevelLoader.load_stage(EndlessLevels.template_for(st))["level"]
		check(lv.spawn.jump_permille == src.spawn.jump_permille and lv.spawn.rotate_permille == src.spawn.rotate_permille, "stage %d spawns like its template" % st)
		check(lv.star_moves > 0 and lv.star_moves < lv.moves, "stage %d has its own 3-star goal, got %d of %d" % [st, lv.star_moves, lv.moves])


## With their obstacles back, the daily and weekly boards need a smaller target raise to stay as hard as they were:
## the bot won 0.52 / 0.46 of them before, 0.58 / 0.49 at +12 percent, 0.42 / 0.31 at the old +25 percent.
func test_daily_and_weekly_targets_are_raised_only_a_little() -> void:
	for st in [12972, 40810]:
		check(EndlessLevels.growth(st) > 1.0 and EndlessLevels.growth(st) <= 1.12, "stage %d grows by %.2f" % [st, EndlessLevels.growth(st)])


## Boards that came out of the shuffle far too hard or too easy have measured demands of their own.
func test_tuned_stages_use_their_measured_demands() -> void:
	check(EndlessLevels.TUNED.size() > 40, "the outliers are listed")
	for st in EndlessLevels.TUNED:
		var ask: Array = EndlessLevels.TUNED[st]
		check(EndlessLevels.is_endless(st) and st < EndlessLevels.PROGRESS_LIMIT, "stage %d is in the progression" % st)
		check(ask[0] >= EndlessLevels.MIN_MOVES and ask[0] <= 36 and ask[1] > 0 and ask[2] >= 1 and ask[2] < ask[0], "stage %d: %s" % [st, ask])
	var lv: LevelDef = LevelLoader.load_stage(208)["level"]
	eq([lv.moves, lv.objective.target_count, lv.star_moves], EndlessLevels.TUNED[208], "stage 208")
	var timed: LevelDef = LevelLoader.load_stage(215)["level"]
	eq(timed.time_limit, TimeLimit.seconds_for(215, timed.moves), "the clock follows the moves")
