extends TestCase
## Coin economy: income flattens after stage 50, sinks never run out (yard expansion, bomb tool, rising prices).


func _meta(coins := 0) -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://_test_econ.json" + ext):
			DirAccess.remove_absolute("user://_test_econ.json" + ext)
	var m := MetaService.new("user://_test_econ.json", func() -> float: return 1000.0)
	m.load_or_new()
	m.profile.coins = coins
	return m


func test_income_flattens_after_stage_50() -> void:
	var at50: int = StageRewards.for_clear(50, 3000, true)["coins"]
	var at100: int = StageRewards.for_clear(101, 3000, true)["coins"]
	var at400: int = StageRewards.for_clear(401, 3000, true)["coins"]
	eq(at50, at100, "stage 100 pays what stage 50 pays")
	eq(at100, at400, "endless stages do not pay more")
	check(StageRewards.for_clear(1, 300, true)["coins"] < at50, "early stages still pay less")
	check(StageRewards.for_clear(100, 100000, true)["coins"] <= 170, "score bonus is capped (income <= 170 per clear)")


func test_total_income_to_stage_100_is_below_the_catalog_and_ad_pays_off() -> void:
	var total := 0
	for s in range(1, 101):
		total += int(StageRewards.for_clear(s, 2200, true)["coins"])
	check(total < 14000, "stage rewards alone: %d" % total)
	var catalog := 0
	for it in Cosmetics.ITEMS:
		catalog += int(it["price"])
	for it in Yard.ITEMS:
		catalog += int(it["price"]) * int(it["max"])
	check(catalog > 20000, "there is plenty to buy (%d)" % catalog)


func test_chapter_bonus_smaller() -> void:
	eq(Chapters.bonus(10)["coins"], 120)
	eq(Chapters.bonus(100)["coins"], 300)


func test_yard_expansion_steps() -> void:
	var m := _meta(10000)
	eq(Yard.max_placed(m.profile.yard), 40)
	eq(Yard.next_expand_price(m.profile.yard), 800)
	check(m.yard_expand())
	eq(Yard.max_placed(m.profile.yard), 50)
	eq(m.profile.coins, 10000 - 800)
	for i in 3:
		check(m.yard_expand(), "step %d" % (i + 2))
	eq(Yard.max_placed(m.profile.yard), 80)
	check(not m.yard_expand(), "nothing left to buy")
	eq(Yard.next_expand_price(m.profile.yard), -1)
	var poor := _meta(100)
	check(not poor.yard_expand(), "too poor")
	eq(poor.profile.coins, 100)


func test_expansion_survives_save_and_old_saves_default() -> void:
	var st := Yard.sanitize({"items": [], "slots": 2})
	eq(Yard.max_placed(st), 60)
	eq(Yard.max_placed(Yard.sanitize({"items": []})), 40, "old saves have no slots")
	eq(Yard.max_placed(Yard.sanitize({"slots": 99})), 80, "clamped")
	eq(Yard.max_placed(Yard.sanitize({"slots": -3})), 40)


func test_more_places_after_expansion() -> void:
	var st := Yard.fresh()
	st["items"].append("stones")
	var lay: Array = Yard.layout(st, "bg_default")
	for i in 40:
		lay.append({"id": "stones", "x": 0.5, "y": 0.5, "rot": 0})
	check(not Yard.can_place(st, "bg_default", "stones", 1), "full at 40")
	st["slots"] = 1
	st["layouts"]["bg_default"] = lay.slice(0, 40)
	check(Yard.layout(st, "bg_default").size() < Yard.max_placed(st), "room after the expansion")


func test_bomb_tool_drops_a_bomb_and_charges_coins() -> void:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	var m := _meta(1000)
	gs.start(LevelLoader.load_stage(12)["level"], audio, m)
	gs._paused = false   # an intro card may be open
	check(gs._bomb_btn != null, "the tool shows from stage 10")
	var bombs := func() -> int:
		var n := 0
		for y in gs.session.board.height:
			for x in gs.session.board.width:
				if gs.session.board.get_tile(Vector2i(x, y)).type == Tile.Type.BOMB:
					n += 1
		return n
	var before: int = bombs.call()
	gs._on_bomb()
	eq(bombs.call(), before + 1, "one bomb appeared")
	eq(m.profile.coins, 1000 - MetaService.BOMB_TOOL_PRICE)
	gs._on_bomb()
	gs._on_bomb()
	eq(m.profile.coins, 1000 - MetaService.BOMB_TOOL_PRICE * MetaService.BOMB_TOOL_PER_ATTEMPT, "at most two per stage")
	gs.free()


func test_bomb_tool_not_in_early_stages_or_when_poor() -> void:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(LevelLoader.load_stage(3)["level"], audio, _meta(1000))
	check(gs._bomb_btn == null, "no tool before stage 10")
	gs.free()
	var gs2 := GameScreen.new()
	TestCase.tree.root.add_child(gs2)
	var m := _meta(10)
	gs2.start(LevelLoader.load_stage(12)["level"], audio, m)
	gs2._paused = false
	gs2._on_bomb()
	eq(m.profile.coins, 10, "nothing taken when poor")
	gs2.free()


func test_economy_log_tracks_income_and_spending_through_save() -> void:
	var m := _meta(0)
	m.profile.coins += 500
	m.save()
	check(m.spend_coins(120))
	eq(m.profile.economy["earned"], 500)
	eq(m.profile.economy["spent"], 120)
	eq(m.profile.economy["earned_today"], 500)
	eq(m.profile.economy["spent_today"], 120)
	var back := PlayerProfile.from_dict(m.profile.to_dict())
	eq(back.economy["earned"], 500, "survives save and load")
	eq(PlayerProfile.from_dict({}).economy["spent"], 0, "old saves start at zero")


func test_economy_log_rolls_over_the_day() -> void:
	var s := EconomyLog.fresh()
	EconomyLog.track(s, 100, "2026-12-01")
	EconomyLog.track(s, -30, "2026-12-01")
	EconomyLog.track(s, 50, "2026-12-02")
	eq(s["earned"], 150)
	eq(s["spent"], 30)
	eq(s["earned_today"], 50, "the day totals restart")
	eq(s["spent_today"], 0)
	EconomyLog.track(s, 0, "2026-12-03")
	eq(s["day"], "2026-12-02", "a zero change is ignored")
	var bad := EconomyLog.sanitize({"earned": -5, "spent": "x"})
	eq(bad["earned"], 0)


func test_booster_charges_when_the_stage_starts() -> void:
	var m := _meta(1000)
	check(not m.booster_available(9) and m.booster_available(10))
	eq(m.take_booster(), 0, "not armed")
	check(m.arm_booster())
	eq(m.profile.coins, 1000, "nothing is taken while armed")
	eq(m.take_booster(), MetaService.BOOSTER_MOVES)
	eq(m.profile.coins, 1000 - MetaService.BOOSTER_PRICE)
	check(not m.booster_armed, "used up")
	eq(m.take_booster(), 0)


func test_booster_needs_coins_unless_an_ad_paid() -> void:
	var m := _meta(100)
	check(not m.arm_booster(), "too poor")
	check(m.arm_booster(true), "ad reward")
	eq(m.take_booster(), MetaService.BOOSTER_MOVES)
	eq(m.profile.coins, 100, "the ad booster is free")
	var m2 := _meta(300)
	m2.arm_booster()
	m2.profile.coins = 10   # spent elsewhere before the start
	eq(m2.take_booster(), 0, "no free ride when the coins are gone")
	m2.arm_booster(true)
	m2.disarm_booster()
	eq(m2.take_booster(), 0)


func test_booster_moves_never_help_the_stars() -> void:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	var lvl: LevelDef = LevelLoader.load_stage(12)["level"]
	gs.booster_moves = 3
	gs.start(lvl, audio, _meta(0))
	eq(gs.session.moves_left, lvl.moves + 3, "the booster adds moves")
	eq(gs._start_moves, lvl.moves, "the star baseline ignores them")
	eq(gs._eff_moves(), lvl.moves, "unused booster moves do not count")
	gs.session.moves_left = 2
	eq(gs._eff_moves(), 0)
	gs.free()


func test_booster_ad_placement_has_a_cap() -> void:
	check(AdPolicy.DEFAULT_RULES.has(AdPolicy.Placement.BOOSTER))
	eq(AdPolicy.DEFAULT_RULES[AdPolicy.Placement.BOOSTER]["cap"], 3)
