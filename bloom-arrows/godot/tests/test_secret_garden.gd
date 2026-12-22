extends TestCase
## Garden completion opens "나비 길" boards; each board pays once, some give a decoration that is sold nowhere.

const DREAM := SecretGarden.Kind.DREAM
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
	for kind in SecretGarden.KINDS:
		before = 0
		for n in range(1, SecretGarden.LADDER + 1):
			check(SecretGarden.need(n, kind) > before or (kind == DREAM and n > 1), "the dream boards follow each other without waiting")
			before = SecretGarden.need(n, kind)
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
	for i in SecretGarden.LADDER:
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
	for i in SecretGarden.LADDER * SecretGarden.KINDS.size():
		var id := SecretGarden.gift_item(i % SecretGarden.LADDER + 1, i / SecretGarden.LADDER)
		if id == "":
			continue
		gifts += 1
		check(Yard.is_secret(id) and not Yard.sellable(id, "bg_default") and not m.yard_buy_item(id), "%s cannot be bought" % id)
		m.yard()["items"].append(id)
		check(m.yard_place(id) >= 0, "%s can be placed" % id)
		check(not m.yard_discard(id), "%s cannot be lost for good" % id)
	eq(gifts, 12)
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
			g.secret_requested.connect(func(_kind: int): asked[0] = true)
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
		for i in SecretGarden.LADDER * SecretGarden.KINDS.size():
			var n := i % SecretGarden.LADDER + 1
			var gift := SecretGarden.gift_item(n, i / SecretGarden.LADDER)
			if gift == "":
				continue
			var b := y.find_child("Secret_" + gift, true, false) as Button
			check(b != null, "%s has a card" % gift)
			if b != null:
				b.pressed.emit()
				check(y._toast_label.text.contains(str(n)) and y._toast_label.text.contains(SecretGarden.name_of(i / SecretGarden.LADDER)), "the card names the puzzle and board %d" % n)
		for line in PopupAudit.run(y, y._tray_clip):   # a sideways list: only the text width rule applies here
			check(not line.contains("wider than its box"), "%s: %s" % [lang, line])
		y.free()


# --- the second secret puzzle: "달빛 정원" ---------------------------------------------------------------------------------
const MOON := SecretGarden.Kind.MOON


func test_moon_boards_open_at_40_on_a_ladder_of_their_own() -> void:
	var m := _meta(39)
	check(m.secret_status()["open"] and not m.secret_status(MOON)["open"])
	eq(int(m.secret_status(MOON)["need"]), 40)
	m = _meta(40)
	check(m.secret_status(MOON)["open"], "open even when no butterfly board was played")
	eq(m.secret_stage(MOON), MoonlightLevels.stage_id(1))
	var coins := m.profile.coins
	var r := m.on_secret_result(m.secret_stage(MOON), true)
	eq(m.profile.coins, coins + int(r["coins"]))
	eq(str(r["yard_gift"]["id"]), SecretGarden.gift_item(1, MOON))
	check(m.on_secret_result(MoonlightLevels.stage_id(1), true).is_empty(), "pays once")
	eq(int(m.secret_status(MOON)["number"]), 2)
	eq(int(m.secret_status()["number"]), 1, "the butterfly ladder did not move")
	var m2 := MetaService.new(SAVE, func() -> float: return _now)
	m2.load_or_new()
	eq(int(m2.secret_status(MOON)["number"]), 2, "saved")


func test_a_save_from_before_the_moon_keeps_its_butterfly_boards() -> void:
	var s := SecretGarden.sanitize({"best": 55, "cleared": 3, "day": "", "seen": 3})
	eq(SecretGarden.number(s), 4)
	eq(SecretGarden.number(s, MOON), 1)
	check(SecretGarden.is_open(s, "2027-01-15", MOON))
	eq(SecretGarden.sanitize({"best": 55, "moon": "junk"}), SecretGarden.sanitize({"best": 55}))


func test_daily_boards_of_both_kinds_do_not_block_each_other() -> void:
	var m := _meta(100)
	m.profile.secret["cleared"] = SecretGarden.LADDER
	m.profile.secret["moon"]["cleared"] = SecretGarden.LADDER
	check(not m.on_secret_result(m.secret_stage(), true).is_empty())
	check(m.secret_status()["tomorrow"] and m.secret_status(MOON)["open"])


func test_news_dot_is_kept_per_puzzle() -> void:
	var m := _meta(40)
	m.secret_seen()
	check(m.secret_news(), "the moon board is still unseen")
	check(not m.secret_news(SecretGarden.Kind.BUTTERFLY) and m.secret_news(MOON))
	m.secret_seen(MOON)
	check(not m.secret_news())


func test_panel_switches_between_the_puzzles() -> void:
	for lang in ["ko", "en"]:
		for percent in [22, 45, 100]:
			var m := _meta(percent)
			m.profile.secret["cleared"] = 2   # butterfly board 3 needs 50
			Loc.set_pref(lang)
			var audio := GameAudio.new()
			TestCase.tree.root.add_child(audio)
			var g := GardenScreen.new()
			TestCase.tree.root.add_child(g)
			g.start(m, audio)
			g._show_secret()
			eq(g._secret.kind, SecretGarden.Kind.BUTTERFLY if percent == 100 else MOON, "%d: opens on the puzzle to play, or the one that opens next" % percent)
			var asked := [-1]
			g.secret_requested.connect(func(k: int): asked[0] = k)
			(g._secret.find_child("Tab1", true, false) as Button).pressed.emit()
			eq(g._secret.kind, MOON)
			for line in PopupAudit.run(g, g._secret):
				check(false, "%s %d: %s" % [lang, percent, line])
			var go := g._secret.find_child("SecretGo", true, false) as Button
			eq(go.disabled, percent < 40)
			if percent >= 40:
				go.pressed.emit()
				eq(asked[0], MOON)
			g.free()


func test_game_screen_plays_a_moon_board() -> void:
	var m := _meta(40)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	var gs := GameScreen.new()
	gs.challenge = true
	gs.secret = true
	TestCase.tree.root.add_child(gs)
	gs.start(LevelLoader.load_stage(m.secret_stage(MOON))["level"], audio, m)
	eq(gs._stage_label.text, Loc.t("달빛 정원 %d") % 1)
	check(gs._overlay != null and gs._paused, "the first board explains the rule")
	gs._resume()
	check(gs.view.night != null and gs.view.night.dark == gs.session.board.dark, "the view starts as dark as the board")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = gs.position + gs.view.cell_center(gs.session.board.dark.keys()[0])
	gs._input(press)
	check(not gs._dragging and gs._path.is_empty(), "a path cannot start in the dark")
	for i in 60:
		gs._bomb_uses = 0
		gs._drop_bomb()
	for y in gs.session.board.height:
		for x in gs.session.board.width:
			var c := Vector2i(x, y)
			check(not (gs.session.board.is_dark(c) and gs.session.board.get_tile(c).type == Tile.Type.BOMB), "a bought bomb never lands in the dark")
	var before := gs.session.board.dark.size()
	var path: Array[Vector2i] = []
	for c in Hint.find(gs.session.board, Shapes.Kind.NONE, gs.session.marks):
		path.append(c)
	gs._path = path
	gs._commit()
	check(gs.session.board.dark.size() < before, "the light grew")
	eq(gs.view.night.dark, gs.session.board.dark, "the view follows")
	gs._end(true)
	eq(m.profile.highest_cleared, 0)
	eq(int(m.secret_status(MOON)["number"]), 2)
	gs._show_result(true)
	gs._finish_result_text()
	for line in PopupAudit.run(gs, gs._overlay):
		check(false, line)
	gs.free()


# --- the third secret puzzle: "씨앗 지키기" ---------------------------------------------------------------------------------
const SEED := SecretGarden.Kind.SEED


func test_seed_boards_open_at_60_on_a_ladder_of_their_own() -> void:
	var m := _meta(59)
	check(m.secret_status(MOON)["open"] and not m.secret_status(SEED)["open"])
	eq(int(m.secret_status(SEED)["need"]), 60)
	m = _meta(60)
	check(m.secret_status(SEED)["open"], "open even when the others were never played")
	eq(m.secret_stage(SEED), SeedLevels.stage_id(1))
	var r := m.on_secret_result(m.secret_stage(SEED), true)
	eq(str(r["yard_gift"]["id"]), SecretGarden.gift_item(1, SEED))
	eq([m.secret_status()["number"], m.secret_status(MOON)["number"], m.secret_status(SEED)["number"]], [1, 1, 2])
	var m2 := MetaService.new(SAVE, func() -> float: return _now)
	m2.load_or_new()
	eq(int(m2.secret_status(SEED)["number"]), 2, "saved")


func test_a_save_from_before_the_seeds_keeps_the_other_boards() -> void:
	var s := SecretGarden.sanitize({"best": 65, "cleared": 3, "seen": 3, "moon": {"cleared": 2, "day": "", "seen": 3}})
	eq([SecretGarden.number(s), SecretGarden.number(s, MOON), SecretGarden.number(s, SEED)], [4, 3, 1])
	eq(SecretGarden.sanitize({"best": 65, "seed": 7}), SecretGarden.sanitize({"best": 65}))


## A board must be reachable without its own gift or any later one, or the ladder would wait for itself.
func test_every_board_can_be_reached_without_its_own_gift() -> void:
	for kind in SecretGarden.KINDS:
		for n in range(1, SecretGarden.LADDER + 1):
			var need := SecretGarden.need(n, kind)
			var m := _meta(0)
			m.profile.garden.best_level = GardenState.MAX_LEVEL
			for l in range(2, GardenState.MAX_LEVEL + 1):
				m.profile.garden.variants_seen[str(l)] = true
			for it in Yard.ITEMS:
				var from := SecretGarden.source_of(str(it["id"]))
				if from.y == 0 or SecretGarden.need(from.y, from.x) < need:
					m.profile.yard["items"].append(it["id"])
			var rows := GardenProgress.rows(m.profile.garden, m.profile.yard)
			var best := GardenProgress.percent(m.profile.garden, m.profile.yard) + int(rows[3]["weight"])   # full coziness on top
			check(best >= need, "%s %d needs %d, %d can be reached" % [SecretGarden.name_of(kind), n, need, best])


func test_game_screen_plays_a_seed_board() -> void:
	var m := _meta(60)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	var gs := GameScreen.new()
	gs.challenge = true
	gs.secret = true
	TestCase.tree.root.add_child(gs)
	gs.start(LevelLoader.load_stage(m.secret_stage(SEED))["level"], audio, m)
	eq(gs._stage_label.text, Loc.t("씨앗 지키기 %d") % 1)
	check(gs._overlay != null and gs._paused, "the first board explains the rule")
	gs._resume()
	eq(gs.view.seed_layer.growth, gs.session.board.seeds, "the view shows the seeds of the board")
	for i in 60:
		gs._bomb_uses = 0
		gs._drop_bomb()
	for c in gs.session.board.seeds:
		check(gs.session.board.get_tile(c).type != Tile.Type.BOMB, "a bought bomb never lands under a seed")
	var b := gs.session.board
	var c0: Vector2i = b.seeds.keys()[0]
	b.seeds[c0] = 2
	gs.view.seed_layer.growth[c0] = 2
	var line: Array[Vector2i] = []
	for i in 3:
		line.append(Vector2i(clampi(c0.x - 1, 0, b.width - 3) + i, c0.y))
		b.set_tile(line[i], Tile.arrow(0))
	gs._path = line
	gs._commit()
	eq(int(b.seeds[c0]), 0, "trampled")
	eq(gs.view.seed_layer.growth, b.seeds, "the view follows")
	check(gs._toast.text == Loc.t("씨앗을 밟았어요. 처음부터 다시 자라요"), "the player is told why")
	eq(gs.mascot.mood, Mascot.Mood.OOPS, "no praise for stepping on a seed")
	gs._end(true)
	eq(m.profile.highest_cleared, 0)
	eq(int(m.secret_status(SEED)["number"]), 2)
	gs._show_result(true)
	gs._finish_result_text()
	for l in PopupAudit.run(gs, gs._overlay):
		check(false, l)
	gs.free()


func test_panel_shows_three_puzzles() -> void:
	for lang in ["ko", "en"]:
		for percent in [45, 100]:
			var m := _meta(percent)
			Loc.set_pref(lang)
			var audio := GameAudio.new()
			TestCase.tree.root.add_child(audio)
			var g := GardenScreen.new()
			TestCase.tree.root.add_child(g)
			g.start(m, audio)
			g._show_secret()
			(g._secret.find_child("Tab2", true, false) as Button).pressed.emit()
			eq(g._secret.kind, SEED)
			for l in PopupAudit.run(g, g._secret):
				check(false, "%s %d: %s" % [lang, percent, l])
			var last := -1.0
			for k in SecretGarden.KINDS:
				var tab := g._secret.find_child("Tab%d" % k, true, false) as Button
				check(tab.position.x > last and tab.position.x + tab.size.x <= PopupStyle.INNER_X + PopupStyle.INNER_W + 1.0, "tab %d has its own place inside the card" % k)
				last = tab.position.x + tab.size.x
			eq((g._secret.find_child("SecretGo", true, false) as Button).disabled, percent < 60)
			g.free()


func test_dream_boards_open_at_80_one_after_another() -> void:
	var m := _meta(79)
	check(not m.secret_status(DREAM)["open"])
	eq(int(m.secret_status(DREAM)["need"]), 80)
	m = _meta(80)
	for n in range(1, SecretGarden.LADDER + 1):
		check(m.secret_status(DREAM)["open"], "board %d follows at once" % n)
		eq(m.secret_stage(DREAM), DreamLevels.stage_id(n))
		var r := m.on_secret_result(m.secret_stage(DREAM), true)
		eq(str((r.get("yard_gift", {}) as Dictionary).get("id", "")), SecretGarden.gift_item(n, DREAM))
	check(m.secret_status(DREAM)["open"], "the first daily board")
	check(not m.on_secret_result(m.secret_stage(DREAM), true).is_empty())
	check(not m.secret_status(DREAM)["open"] and m.secret_status(DREAM)["tomorrow"], "then one a day")
	eq([m.secret_status()["number"], m.secret_status(MOON)["number"], m.secret_status(SEED)["number"]], [1, 1, 1])
	var m2 := MetaService.new(SAVE, func() -> float: return _now)
	m2.load_or_new()
	eq(int(m2.secret_status(DREAM)["number"]), SecretGarden.LADDER + 2, "saved")


func test_a_save_from_before_the_dream_keeps_the_other_boards() -> void:
	var s := SecretGarden.sanitize({"best": 85, "cleared": 5, "seen": 5, "moon": {"cleared": 4, "day": "", "seen": 4}, "seed": {"cleared": 2, "day": "", "seen": 3}})
	eq(SecretGarden.KINDS.map(func(k: int) -> int: return SecretGarden.number(s, k)), [6, 5, 3, 1])
	eq(SecretGarden.sanitize({"best": 85, "dream": "x"}), SecretGarden.sanitize({"best": 85}))


func test_game_screen_plays_a_dream_board() -> void:
	var m := _meta(80)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	var gs := GameScreen.new()
	gs.challenge = true
	gs.secret = true
	TestCase.tree.root.add_child(gs)
	gs.start(LevelLoader.load_stage(m.secret_stage(DREAM))["level"], audio, m)
	eq(gs._stage_label.text, Loc.t("꿈의 정원 %d") % 1)
	check(gs._overlay != null and gs._paused, "the first board explains the rules together")
	gs._resume()
	var b := gs.session.board
	var each := DreamLevels.each_for(1)
	eq(gs.view.night.buds.size(), each, "only the moonflowers sleep in the dark")
	eq(gs.view.mark_layer.resting().size(), each, "only the butterflies rest on tiles")
	eq(gs.view.seed_layer.growth, b.seeds)
	for layer in [gs.view.night, gs.view.mark_layer, gs.view.seed_layer]:
		check(layer.goal.y < 260.0 and layer.goal == gs.view.night.goal, "all fly to the goal bar")
	# one path that meets a butterfly, lets a seed bloom and wakes a flower
	b.dark.clear()
	b.seeds.clear()
	gs.session.marks.clear()
	for x in 3:
		b.set_tile(v(x, 1), Tile.arrow(0))
		b.dark[v(x, 2)] = true
		gs.view.night.dark[v(x, 2)] = true
	b.seeds[v(0, 0)] = 2
	b.seeds[v(5, 6)] = 0
	gs.view.seed_layer.setup(gs.view, b.seeds)
	gs.session.marks[v(1, 1)] = true
	gs.session.marks[v(2, 2)] = true
	gs.view.night.buds = {v(2, 2): true}
	gs._path = [v(0, 1), v(1, 1), v(2, 1)] as Array[Vector2i]
	gs._commit()
	eq(gs.session.collected, 3)
	check(gs.view.mark_layer.resting().is_empty() and gs.view.night.buds.is_empty(), "each layer took its own goal")
	eq(gs.view.seed_layer.growth, {v(5, 6): 0})
	eq([gs.view.mark_layer._away.size(), gs.view.night._awake.size(), gs.view.seed_layer._blooms.size()], [1, 1, 1], "one of each is on its way")
	gs._end(true)
	eq(int(m.secret_status(DREAM)["number"]), 2)
	gs._show_result(true)
	gs._finish_result_text()
	for l in PopupAudit.run(gs, gs._overlay):
		check(false, l)
	gs.free()


func test_panel_shows_the_dream_tab() -> void:
	for lang in ["ko", "en"]:
		for percent in [79, 80]:
			var m := _meta(percent)
			Loc.set_pref(lang)
			var audio := GameAudio.new()
			TestCase.tree.root.add_child(audio)
			var g := GardenScreen.new()
			TestCase.tree.root.add_child(g)
			g.start(m, audio)
			g._show_secret()
			(g._secret.find_child("Tab3", true, false) as Button).pressed.emit()
			eq(g._secret.kind, DREAM)
			for l in PopupAudit.run(g, g._secret):
				check(false, "%s %d: %s" % [lang, percent, l])
			eq((g._secret.find_child("SecretGo", true, false) as Button).disabled, percent < 80)
			g.free()
