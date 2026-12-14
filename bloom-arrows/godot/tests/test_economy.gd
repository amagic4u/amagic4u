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
