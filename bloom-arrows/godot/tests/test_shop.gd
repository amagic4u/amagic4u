extends TestCase
## Coin sinks: cosmetics shop (data, buy/equip, save compatibility, garden applies it), coin revive prices,
## the reduced-effects switch and the how-to buttons' look.

const SAVE := "user://_test_shop.json"


func after_each() -> void:
	Loc.set_pref("ko")
	Layout.debug_insets = null


func _meta(coins: int = 0) -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.coins = coins
	return m


func test_catalogue_is_consistent() -> void:
	var ids := {}
	for it in Cosmetics.ITEMS:
		check(not ids.has(it["id"]), "unique id " + str(it["id"]))
		ids[it["id"]] = true
		check(Cosmetics.CATEGORIES.has(it["cat"]), "known category")
		check(int(it["price"]) >= 0, "price")
	for cat in Cosmetics.CATEGORIES:
		var free := 0
		for it in Cosmetics.items_in(cat):
			if int(it["price"]) == 0:
				free += 1
		eq(free, 1, cat + " has exactly one free default")
		check(Cosmetics.default_id(cat) != "", cat)


func test_buy_equip_and_price_rules() -> void:
	var m := _meta(500)
	eq(m.equipped_id(Cosmetics.PLANK), "plank_wood")
	check(not m.buy_cosmetic("bg_gold"), "800 is too expensive for 500 coins")
	eq(m.profile.coins, 500)
	check(m.buy_cosmetic("plank_moss"), "300 affordable")
	eq(m.profile.coins, 200)
	check(not m.buy_cosmetic("plank_moss"), "no double purchase")
	eq(m.profile.coins, 200)
	check(m.equip("plank_moss"))
	eq(m.equipped_id(Cosmetics.PLANK), "plank_moss")
	check(not m.equip("plank_navy"), "cannot equip what is not owned")
	check(m.equip("plank_wood"), "free default can always be equipped")
	check(not m.buy_cosmetic("nope"), "unknown id")


func test_save_roundtrip_and_old_save_compat() -> void:
	var m := _meta(1000)
	m.buy_cosmetic("bed_moon")
	m.equip("bed_moon")
	m.save()
	var m2 := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m2.load_or_new()
	check(m2.is_owned("bed_moon"))
	eq(m2.equipped_id(Cosmetics.BED), "bed_moon")
	# an old save has neither field; forged data (unowned equip, unknown id) is dropped
	var p := PlayerProfile.from_dict({"coins": 5})
	eq(p.owned.size(), 0)
	eq(p.equipped.size(), 0)
	p = PlayerProfile.from_dict({"owned": ["bg_gold", "ghost", "bg_default"], "equipped": {"bg": "bg_day", "fx": "ghost", "plank": "plank_wood"}})
	eq(p.owned, ["bg_gold"] as Array[String])
	check(not p.equipped.has("bg"), "unowned bg_day ignored")
	check(not p.equipped.has("fx"), "unknown id ignored")
	eq(p.equipped.get("plank"), "plank_wood")


func test_coin_revive_prices_rise_and_cap() -> void:
	var m := _meta(2000)
	eq(m.revive_price(0), 300)   # default stage 25: 200 + 4 * 25
	eq(m.revive_price(1), 600)
	eq(m.revive_price(2), 900)
	eq(m.revive_price(3), -1)
	eq(m.revive_price(0, 3), 212, "early stages are cheap")
	eq(m.revive_price(0, 100), 600, "the price stops growing at stage 100")
	eq(m.revive_price(0, 5000), 600, "endless stages use the same ceiling")
	check(m.revive_price(0, 40) > m.revive_price(0, 10), "dearer on later stages")
	check(m.spend_coins(300))
	eq(m.profile.coins, 1700)
	var poor := _meta(100)
	check(not poor.spend_coins(300))
	eq(poor.profile.coins, 100)
	check(not poor.can_afford(300))


func _game_failed(coins: int) -> GameScreen:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	var m := _meta(coins)
	gs.start(LevelLoader.load_stage(3)["level"], audio, m)
	gs.session.moves_left = 0
	gs.session.state = PuzzleSession.State.FAILED
	gs._ended = true
	gs._show_result(false)
	return gs


func _coin_btn(gs: GameScreen) -> Button:
	return gs._overlay.find_child("CoinRevive", true, false) as Button


func test_coin_revive_button_spends_and_continues() -> void:
	var gs := _game_failed(1000)
	var b := _coin_btn(gs)
	check(b != null, "button shown on a failed card")
	check(not b.disabled)
	b.pressed.emit()
	eq(gs.meta.profile.coins, 1000 - 212)   # stage 3: 200 + 4 * 3
	check(gs.session.moves_left > 0, "moves were added")
	check(gs._overlay == null, "card closed")
	# second failure: dearer
	gs.session.moves_left = 0
	gs.session.state = PuzzleSession.State.FAILED
	gs._ended = true
	gs._show_result(false)
	var b2 := _coin_btn(gs)
	check(b2 != null and b2.get_node("CoinTag/CoinPrice").text == "424", "second revive costs twice the first")
	gs.free()


func test_coin_revive_greyed_when_poor_and_absent_on_clear() -> void:
	var gs := _game_failed(100)
	var b := _coin_btn(gs)
	check(b != null and b.disabled, "shown but disabled without coins")
	gs.free()
	var gs2 := GameScreen.new()
	TestCase.tree.root.add_child(gs2)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs2.start(LevelLoader.load_stage(3)["level"], audio, _meta(5000))
	gs2._show_result(true)
	check(_coin_btn(gs2) == null, "never on a cleared card")
	gs2.free()


func test_how_to_buttons_share_one_look() -> void:
	var holder := Control.new()
	TestCase.tree.root.add_child(holder)
	HowToPanel.build(holder, Rect2(0, 0, 520, 700))
	var btns: Array[Button] = []
	for n in ["PrevButton", "NextButton"]:
		btns.append(holder.find_child(n, true, false) as Button)
	check(btns[0].get_child_count() > 0 and btns[0].text == "", "prev is a symbol button")
	eq(btns.size(), 2)
	if btns.size() == 2:
		var a := btns[0].get_theme_stylebox("normal")
		var b := btns[1].get_theme_stylebox("normal")
		if a is StyleBoxTexture and b is StyleBoxTexture:
			check(a.texture == b.texture, "prev/next same art")
		elif a is StyleBoxFlat and b is StyleBoxFlat:
			check(a.bg_color == b.bg_color, "prev/next same colour")
		else:
			check(false, "prev/next use different style kinds")
	holder.free()


func test_how_to_dots_stay_between_the_buttons() -> void:
	for w in [484.0, 520.0, 540.0]:
		var holder := Control.new()
		TestCase.tree.root.add_child(holder)
		HowToPanel.build(holder, Rect2(0, 0, w, 600))
		var prev := holder.find_child("PrevButton", true, false) as Control
		var next := holder.find_child("NextButton", true, false) as Control
		var dots: Control = prev.get_parent().get_children().filter(func(c): return c.has_method("set_page"))[0]
		check(dots != null and prev.position.x + prev.size.x <= dots.position.x, "dots start right of prev (w %d) %s %s %s" % [int(w), str(prev.position), str(prev.size), str(dots)])
		check(dots.position.x + dots.size.x <= next.position.x, "dots end left of next (w %d)" % int(w))
		check(HowToPanel.page_count() * 22.0 <= dots.size.x, "all dots fit at a readable step (w %d)" % int(w))
		holder.free()


func _settings(meta: MetaService) -> Control:
	var host := Control.new()
	TestCase.tree.root.add_child(host)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	SettingsPanel.build(host, audio, meta, 0.0, 0.0, 520.0, true)
	return host


func test_effects_switch_toggles_and_saves() -> void:
	var m := _meta()
	var host := _settings(m)
	var row := host.find_child("EffectsRow", true, false) as Control
	var sw := host.find_child("EffectsSwitch", true, false) as ToggleSwitch
	check(row != null and sw != null)
	check(not sw.on)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	row.gui_input.emit(ev)
	check(m.profile.reduced_effects and sw.on, "on after a tap on the row")
	row.gui_input.emit(ev)
	check(not m.profile.reduced_effects and not sw.on, "off again")
	check(sw.knob_center().x < 55.0, "knob on the left when off")
	var tev := InputEventScreenTouch.new()
	tev.pressed = true
	row.gui_input.emit(tev)
	check(not m.profile.reduced_effects, "a raw touch event is ignored (its emulated mouse press already toggled)")
	row.gui_input.emit(ev)
	check(EffectsPref.reduced == m.profile.reduced_effects and EffectsPref.reduced, "the global flag follows the switch")
	row.gui_input.emit(ev)
	sw.set_on(true)
	check(sw.knob_center().x > 55.0, "knob on the right when on")
	host.free()


func _garden(coins: int) -> GardenScreen:
	var gs := GardenScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(_meta(coins), audio)
	return gs


func test_garden_applies_equipped_cosmetics() -> void:
	var gs := _garden(5000)
	gs.meta.buy_cosmetic("bed_sakura")
	gs.meta.equip("bed_sakura")
	gs.meta.buy_cosmetic("fx_petals")
	gs.meta.equip("fx_petals")
	gs.meta.buy_cosmetic("plank_navy")
	gs.meta.equip("plank_navy")
	gs.apply_cosmetics()
	eq(gs.bed_tint, Color("FFB0CA"))
	check(gs._ambient.visible, "effect visible")
	eq(gs._header._plank_box.bg_color, Color("4C6A9C"))
	gs.meta.profile.reduced_effects = true
	gs.apply_cosmetics()
	check(not gs._ambient.visible, "hidden with reduced effects")
	if ArtLib.has("showcase_bg_day"):
		gs.meta.buy_cosmetic("bg_day")
		gs.meta.equip("bg_day")
		gs.apply_cosmetics()
		check(gs._backdrop is GardenScreen._Photo, "painted backdrop")
		gs.meta.equip("bg_default")
		gs.apply_cosmetics()
		check(gs._backdrop is Backdrop, "back to the default scenery")
	gs.free()


func test_shop_popup_buys_through_buttons_and_closes_outside() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		var gs := _garden(500)
		gs._show_shop()
		var shop: CosmeticShop = gs._shop
		check(shop != null)
		var buy := shop.find_child("Btn_plank_moss", true, false) as Button
		check(buy != null and not buy.disabled, "affordable item enabled")
		var dear := shop.find_child("Btn_fx_fireflies", true, false) as Button
		check(dear.disabled, "900 coins is out of reach with 500")
		buy.pressed.emit()
		eq(gs.meta.profile.coins, 200)
		eq(gs.meta.equipped_id(Cosmetics.PLANK), "plank_moss")
		var on_btn := shop.find_child("Btn_plank_moss", true, false) as Button
		check(on_btn.disabled, "equipped item reads 사용 중 and is disabled")
		var dim: Control = shop.get_child(0)
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = Vector2(6, 6)
		dim.gui_input.emit(ev)
		check(gs._shop == null, "outside tap closes the shop")
		gs.free()


## The shop list is a ScrollContainer (laid out on the next frame), so PopupAudit cannot see it: check the text widths directly.
func test_shop_texts_fit_their_boxes() -> void:
	var f := UIKit.font()
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		var btn_room := CosmeticShop.BTN.x - 24.0
		var name_room := PopupStyle.INNER_W - 80.0 - CosmeticShop.BTN.x - 12.0
		for t in [Loc.t("사용 중"), Loc.t("장착"), Loc.t("구매")]:
			check(f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x <= btn_room, "%s button '%s'" % [lang, t])
		for it in Cosmetics.ITEMS:
			var n := Loc.t(str(it["name"]))
			var px := UIKit.fit_font(n, 28, name_room, 22)
			check(f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= name_room, "%s name '%s'" % [lang, n])
		for cat in Cosmetics.CATEGORIES:
			var c := Loc.t(Cosmetics.CATEGORY_NAMES[cat])
			check(f.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x <= PopupStyle.INNER_W, c)


func test_shop_scrolls_by_dragging_anywhere_and_a_drag_does_not_buy() -> void:
	var gs := _garden(2000)
	gs._show_shop()
	var shop: CosmeticShop = gs._shop
	var sc: ScrollContainer = shop.find_child("ShopScroll", true, false)
	var start := sc.get_global_rect().position + Vector2(300, 200)
	var down := InputEventScreenTouch.new()
	down.pressed = true
	down.position = start
	shop._input(down)
	var drag := InputEventScreenDrag.new()
	drag.position = start + Vector2(0, -60)
	drag.relative = Vector2(0, -60)
	shop._input(drag)
	check(sc.scroll_vertical > 0 or sc.get_v_scroll_bar().max_value <= sc.size.y, "dragging scrolls the list")
	var buy := shop.find_child("Btn_plank_moss", true, false) as Button
	var before: int = gs.meta.profile.coins
	buy.pressed.emit()
	eq(gs.meta.profile.coins, before, "a release after a drag does not buy")
	var up := InputEventScreenTouch.new()
	up.pressed = false
	shop._input(up)
	var down2 := InputEventScreenTouch.new()
	down2.pressed = true
	down2.position = start
	shop._input(down2)
	buy.pressed.emit()
	check(gs.meta.profile.coins < before, "a plain tap still buys")
	gs.free()


func test_screen_box_holds_depth_and_effects() -> void:
	var m := _meta()
	var host := _settings(m)
	var box := host.find_child("ScreenBox", true, false) as Control
	check(box != null, "one box for the screen settings")
	for n in ["Depth0", "Depth1", "Depth2", "EffectsRow"]:
		var c := box.find_child(n, true, false) as Control
		check(c != null, "%s is inside the box" % n)
		var r := Rect2(c.global_position - box.global_position, c.size)
		check(Rect2(Vector2.ZERO, box.size).encloses(r), "%s stays within the box" % n)
	var d0 := box.find_child("Depth0", true, false) as Button
	var d1 := box.find_child("Depth1", true, false) as Button
	var d2 := box.find_child("Depth2", true, false) as Button
	check(d0.get_rect().end.x <= d1.get_rect().position.x and d1.get_rect().end.x <= d2.get_rect().position.x, "depth buttons do not overlap")
	(box.find_child("Depth2", true, false) as Button).pressed.emit()
	eq(m.profile.tile_depth, 2)
	eq(TileArt.depth, 2)


func test_reduced_effects_freeze_the_scenery() -> void:
	EffectsPref.reduced = false
	var bd := Backdrop.new()
	TestCase.tree.root.add_child(bd)
	if bd._petals.is_empty():   # the headless window can be too small for the petal count formula
		var rng := RandomNumberGenerator.new()
		bd._petals.append(bd._new_petal(rng, true))
	bd._process(0.2)
	var before: Vector2 = bd._petals[0]["p"]
	EffectsPref.reduced = true
	bd._process(0.5)
	eq(bd._petals[0]["p"], before, "petals stand still")
	EffectsPref.reduced = false
	bd._process(0.5)
	check(bd._petals[0]["p"] != before, "and move again when switched off")
	bd.queue_free()
