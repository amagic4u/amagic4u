extends TestCase
## Garden completion opens "나비 길" boards; each board pays once, some give a decoration that is sold nowhere.

const SAVE := "user://_test_secret.json"
var _now := 1_800_000_000.0


func _clean() -> void:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)


func after_each() -> void:
	Loc.set_pref("ko")
	_clean()


func _meta(percent := 0) -> MetaService:
	_clean()
	_now = 1_800_000_000.0
	var m := MetaService.new(SAVE, func() -> float: return _now)
	m.load_or_new()
	m.profile.secret["best"] = percent
	return m


func test_completion_counts_flowers_yard_and_secret_pieces() -> void:
	var p := PlayerProfile.new()
	var last := GardenProgress.percent(p.garden, p.yard)
	check(last <= 3, "a new garden is almost empty (the book starts at flower 1 of 10)")
	p.garden.best_level = 4
	check(GardenProgress.percent(p.garden, p.yard) > last, "flowers count")
	last = GardenProgress.percent(p.garden, p.yard)
	(p.yard["items"] as Array).append_array(["bench", "bush", "pond"])
	check(GardenProgress.percent(p.garden, p.yard) > last, "decorations count")
	p.garden.best_level = GardenState.MAX_LEVEL
	for l in range(1, GardenState.MAX_LEVEL):
		p.garden.variants_seen[str(l)] = true
	for it in Yard.ITEMS:
		if not p.yard["items"].has(it["id"]):
			p.yard["items"].append(it["id"])
	check(GardenProgress.percent(p.garden, p.yard) < 100, "coziness is still missing")
	for lv in [10, 9, 8]:
		for i in 3:
			Yard.place(p.yard, "bg_default", "flower_%d" % lv, 10)
	check(Yard.best_cozy(p.yard) >= GardenProgress.COZY_FULL, "fixture is cozy enough")
	eq(GardenProgress.percent(p.garden, p.yard), 100, "everything done is exactly 100")
	var sum := 0
	for r in GardenProgress.rows(p.garden, p.yard):
		sum += int(r["weight"])
		check(int(r["have"]) <= int(r["need"]))
	eq(sum, 100)


func test_first_board_opens_at_20_and_never_closes_again() -> void:
	var m := _meta(19)
	check(not m.secret_status()["open"])
	eq(int(m.secret_status()["need"]), 20)
	m.profile.secret["best"] = 20
	check(m.secret_status()["open"])
	eq(m.garden_percent(), 20, "the best value is kept even when the garden is emptier now")


func test_needs_rise_and_stay_reachable() -> void:
	var before := 0
	for n in range(1, SecretGarden.NEEDS.size() + 1):
		check(SecretGarden.need(n) > before)
		before = SecretGarden.need(n)
	check(before <= 100 - GardenProgress.SECRET_WEIGHT, "the last one opens without its own reward")


func test_clear_pays_once_and_moves_on() -> void:
	var m := _meta(0)
	m.profile.garden.best_level = 7   # a real garden of 21 percent, so the reward can be seen in the number
	m.unlock_badges()   # flower badges pay coins of their own; take them first
	check(m.secret_status()["open"], "21 percent opens the first board")
	var stage := m.secret_stage()
	eq(stage, ButterflyLevels.stage_id(1))
	var coins := m.profile.coins
	var r := m.on_secret_result(stage, true)
	eq(m.profile.coins, coins + int(r["coins"]))
	check(int(r["coins"]) > 0 and int(r["seeds"]) > 0)
	eq(str(r["yard_gift"]["id"]), SecretGarden.gift_item(1))
	check(m.yard()["items"].has(SecretGarden.gift_item(1)), "the decoration is in the yard storage")
	check(m.on_secret_result(stage, true).is_empty(), "the same board never pays twice")
	eq(m.profile.highest_cleared, 0, "stage progress untouched")
	check(int(r["percent"][1]) > int(r["percent"][0]), "the garden grew: the loop closes")
	eq(int(m.secret_status()["number"]), 2)
	var m2 := MetaService.new(SAVE, func() -> float: return _now)
	m2.load_or_new()
	eq(int(m2.secret_status()["number"]), 2, "saved")
	check(m2.yard()["items"].has(SecretGarden.gift_item(1)))


func test_failed_or_locked_board_pays_nothing() -> void:
	var m := _meta(20)
	check(m.on_secret_result(m.secret_stage(), false).is_empty())
	eq(int(m.secret_status()["number"]), 1)
	m = _meta(0)
	check(m.on_secret_result(m.secret_stage(), true).is_empty(), "a locked board pays nothing")


func test_after_the_ladder_one_new_board_a_day() -> void:
	var m := _meta(100)
	for i in SecretGarden.NEEDS.size():
		check(not m.on_secret_result(m.secret_stage(), true).is_empty(), "ladder board %d" % (i + 1))
	check(m.secret_status()["open"], "the first daily one follows at once")
	check(not m.on_secret_result(m.secret_stage(), true).is_empty())
	check(not m.secret_status()["open"] and m.secret_status()["tomorrow"], "then tomorrow")
	check(m.on_secret_result(m.secret_stage(), true).is_empty())
	_now += 86400.0
	check(m.secret_status()["open"])


func test_dot_shows_until_the_board_was_looked_at() -> void:
	var m := _meta(0)
	check(not m.secret_news())
	m.profile.secret["best"] = 20
	check(m.secret_news())
	m.secret_seen()
	check(not m.secret_news(), "no nagging")
	m.profile.secret["best"] = 35
	m.on_secret_result(m.secret_stage(), true)
	check(m.secret_news(), "the next open board is news again")


func test_sanitize_and_old_saves() -> void:
	eq(SecretGarden.sanitize("junk"), SecretGarden.fresh())
	var s := SecretGarden.sanitize({"best": 900, "cleared": -4, "day": 7, "seen": "x"})
	eq(int(s["best"]), 100)
	eq(int(s["cleared"]), 0)
	eq(PlayerProfile.from_dict({"coins": 5}).secret, SecretGarden.fresh())


func test_exclusive_pieces_are_not_sold_or_thrown_away() -> void:
	var m := _meta(100)
	m.profile.coins = 99999
	var gifts := 0
	for n in range(1, SecretGarden.NEEDS.size() + 1):
		var id := SecretGarden.gift_item(n)
		if id == "":
			continue
		gifts += 1
		check(Yard.is_secret(id) and not Yard.sellable(id, "bg_default") and not m.yard_buy_item(id), "%s cannot be bought" % id)
		m.yard()["items"].append(id)
		check(m.yard_place(id) >= 0, "%s can be placed" % id)
		check(not m.yard_discard(id), "%s cannot be lost for good" % id)
	eq(gifts, 3)
	var n_secret := 0
	for it in Yard.ITEMS:
		n_secret += 1 if Yard.is_secret(str(it["id"])) else 0
	eq(n_secret, gifts, "every exclusive piece has a board that gives it")
	for o in Yard.ORDERS:
		check(not Yard.is_secret(str(o.get("a", ""))) and not Yard.is_secret(str(o.get("b", ""))), "no order needs one")


func _game(m: MetaService) -> GameScreen:
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	var gs := GameScreen.new()
	gs.challenge = true
	gs.secret = true
	TestCase.tree.root.add_child(gs)
	gs.start(LevelLoader.load_stage(m.secret_stage())["level"], audio, m)
	return gs


func test_game_screen_plays_a_secret_board() -> void:
	var m := _meta(20)
	var gs := _game(m)
	eq(gs._stage_label.text, Loc.t("나비 길 %d") % 1)
	check(gs._vine.caption.begins_with("0 / "), "the bar counts butterflies")
	check(gs._overlay != null and gs._paused, "the first board explains the rule")
	gs._resume()
	var before := gs.session.marks.size()
	var mark: Vector2i = gs.session.marks.keys()[0]
	var path: Array[Vector2i] = []
	for x in 3:
		path.append(Vector2i(x, mark.y) if mark.x < 3 else Vector2i(gs.session.board.width - 1 - x, mark.y))
	for c in path:
		gs.session.board.set_tile(c, Tile.arrow(0))
	gs._path = path
	gs._commit()
	check(gs.session.marks.size() < before, "a drawn path meets a butterfly")
	eq(gs.view.marks, gs.session.marks, "the board shows the same butterflies")
	gs._end(true)
	eq(m.profile.highest_cleared, 0)
	eq(int(m.secret_status()["number"]), 2)
	check(not gs._reward.is_empty(), "the reward goes to the result card")
	gs._show_result(true)
	gs._finish_result_text()
	for line in PopupAudit.run(gs, gs._overlay):
		check(false, line)
	gs.free()


func test_garden_shows_completion_and_opens_the_panel() -> void:
	for lang in ["ko", "en"]:
		for percent in [5, 20, 100]:
			var m := _meta(percent)
			Loc.set_pref(lang)
			var audio := GameAudio.new()
			TestCase.tree.root.add_child(audio)
			var g := GardenScreen.new()
			TestCase.tree.root.add_child(g)
			g.start(m, audio)
			var b := g.find_child("SecretButton", true, false) as Button
			check(b != null)
			check(b.position.x + b.size.x <= g._merge_btn.position.x, "clear of the merge button")
			eq(g._secret_dot.visible, percent >= 20)
			var asked := [false]
			g.secret_requested.connect(func(): asked[0] = true)
			b.pressed.emit()
			check(g._secret != null, "the panel opens")
			for line in PopupAudit.run(g, g._secret):
				check(false, "%s %d: %s" % [lang, percent, line])
			var go := g._secret.find_child("SecretGo", true, false) as Button
			eq(go.disabled, percent < 20)
			var seeds := m.profile.seeds
			m.profile.seeds = 3
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = true
			ev.position = g.slot_rect(4).get_center() + g.position
			g._input(ev)
			eq(m.profile.seeds, 3, "a tap on the panel plants nothing behind it")
			if percent >= 20:
				go.pressed.emit()
				check(asked[0], "play is requested")
			check(g.handle_back() and g._secret == null, "back closes the panel first")
			g.free()


## The 3-2-1 must never be painted over a card: it waits out of sight and goes on afterwards.
func test_countdown_hides_behind_cards() -> void:
	var gs := _game(_meta(20))
	check(gs.counting() and gs._overlay != null, "the rule card is open while the count waits")
	gs._process(0.016)
	check(not gs._count.visible, "hidden behind the rule card")
	gs._resume()
	gs._process(0.016)
	check(gs._count.visible, "back once the card is closed")
	gs._on_pause()
	gs._process(0.016)
	check(not gs._count.visible, "hidden behind the pause menu")
	gs.free()


func test_yard_cards_say_where_a_secret_piece_comes_from() -> void:
	for lang in ["ko", "en"]:
		var m := _meta(20)
		Loc.set_pref(lang)
		var audio := GameAudio.new()
		TestCase.tree.root.add_child(audio)
		var y := YardScreen.new()
		TestCase.tree.root.add_child(y)
		y.start(m, audio)
		for n in SecretGarden.GIFTS:
			var b := y.find_child("Secret_" + str(SecretGarden.GIFTS[n]), true, false) as Button
			check(b != null, "%s has a card" % SecretGarden.GIFTS[n])
			if b != null:
				b.pressed.emit()
				check(y._toast_label.text.contains(str(n)), "the card names board %d" % n)
		for line in PopupAudit.run(y, y._tray_clip):   # a sideways list: only the text width rule applies here
			check(not line.contains("wider than its box"), "%s: %s" % [lang, line])
		y.free()
