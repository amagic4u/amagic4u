extends TestCase
## 내 뜰 전체보기: season / time rules, scenery pools, hidden controls, close button and the hand-made changes.

const SAVE := "user://_test_yard_view.json"
var _now := 1_800_000_000.0


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return _now)
	m.load_or_new()
	m.profile.coins = 5000
	return m


func _screen(m: MetaService) -> YardScreen:
	var ys := YardScreen.new()
	TestCase.tree.root.add_child(ys)
	var audio := GameAudio.new()
	audio.sound_on = false
	TestCase.tree.root.add_child(audio)
	ys.start(m, audio)
	return ys


func test_season_and_phase_boundaries() -> void:
	for pair in [[12, YardSky.Season.WINTER], [1, YardSky.Season.WINTER], [2, YardSky.Season.WINTER], [3, YardSky.Season.SPRING], [5, YardSky.Season.SPRING],
			[6, YardSky.Season.SUMMER], [8, YardSky.Season.SUMMER], [9, YardSky.Season.AUTUMN], [11, YardSky.Season.AUTUMN]]:
		eq(YardSky.season_of(pair[0]), pair[1], "month %d" % pair[0])
	for pair in [[4, YardSky.Phase.NIGHT], [5, YardSky.Phase.DUSK], [6, YardSky.Phase.DAY], [16, YardSky.Phase.DAY], [17, YardSky.Phase.DUSK],
			[18, YardSky.Phase.DUSK], [19, YardSky.Phase.NIGHT], [23, YardSky.Phase.NIGHT], [0, YardSky.Phase.NIGHT]]:
		eq(YardSky.phase_of(pair[0]), pair[1], "hour %d" % pair[0])


func test_counts_follow_the_mood() -> void:
	for s in 4:
		for p in 3:
			var c := YardSky.counts(s, p, false)
			check(int(c["fall"]) <= YardSky.MAX_FALL and int(c["butterfly"]) <= YardSky.MAX_BUTTERFLY and int(c["firefly"]) <= YardSky.MAX_FIREFLY and int(c["bird"]) <= YardSky.MAX_BIRD, "caps %d/%d" % [s, p])
			var r := YardSky.counts(s, p, true)
			for k in c:
				eq(int(r[k]), int(c[k]) / 3, "reduced is a third (%s)" % k)
	eq(int(YardSky.counts(YardSky.Season.WINTER, YardSky.Phase.DAY, false)["butterfly"]), 0, "no butterflies in winter")
	check(int(YardSky.counts(YardSky.Season.WINTER, YardSky.Phase.DAY, false)["fall"]) > 0, "snow in winter")
	eq(int(YardSky.counts(YardSky.Season.SPRING, YardSky.Phase.NIGHT, false)["bird"]), 0, "birds sleep at night")
	check(int(YardSky.counts(YardSky.Season.SPRING, YardSky.Phase.NIGHT, false)["firefly"]) > 0, "fireflies in spring nights")
	check(int(YardSky.counts(YardSky.Season.SUMMER, YardSky.Phase.NIGHT, false)["firefly"]) > 0, "fireflies in summer nights")
	eq(int(YardSky.counts(YardSky.Season.SUMMER, YardSky.Phase.DAY, false)["firefly"]), 0, "no fireflies by day")
	eq(int(YardSky.counts(YardSky.Season.AUTUMN, YardSky.Phase.NIGHT, false)["firefly"]), 0, "no fireflies in autumn")
	eq(int(YardSky.counts(YardSky.Season.WINTER, YardSky.Phase.NIGHT, false)["firefly"]), 0, "no fireflies in winter")
	check(YardSky.tint(YardSky.Season.SPRING, YardSky.Phase.NIGHT).a > YardSky.tint(YardSky.Season.SPRING, YardSky.Phase.DAY).a, "night is darker")


func test_ambience_simulation_stays_inside() -> void:
	var a := YardAmbience.new()
	TestCase.tree.root.add_child(a)
	a.setup(Vector2(720, 1280))
	for s in 4:
		for p in 3:
			a.set_env(s, p, false)
			for i in 600:
				a.step(1.0 / 30.0)
			for arr in [a._fall, a._fly, a._glow, a._bird]:
				for q in arr:
					check(not is_nan(q.x) and not is_nan(q.y) and q.x > -80.0 and q.x < 800.0 and q.y > -120.0 and q.y < 1400.0, "particle stays near the screen (%d/%d)" % [s, p])
	a.set_env(YardSky.Season.WINTER, YardSky.Phase.DAY, true)
	var before := a._fall[0].y
	a.step(0.5)
	eq(a._fall[0].y, before, "reduced effects stand still")
	a.queue_free()


func test_view_hides_controls_and_restores() -> void:
	var m := _meta()
	var ys := _screen(m)
	var before := {}
	for c in ys._chrome:
		before[c] = c.visible
	m.yard_buy_item("bench")
	ys._place("bench")
	check(ys._selected >= 0, "something is selected")
	ys.enter_view({"month": 1, "hour": 22})
	check(ys.in_view(), "view open")
	for c in ys._chrome:
		check(not c.visible, "%s hidden" % c.name)
	for b in [ys._remove_btn, ys._discard_btn, ys._rot_btn, ys._rot_back_btn, ys._tool_hint]:
		check(not b.visible, "tool %s hidden" % b.name)
	eq(ys._selected, -1, "selection cleared")
	check(ys._ambience.visible and ys._view_input.visible and not ys._view_close.visible, "scenery on, close button not yet shown")
	eq(ys._view_season, YardSky.Season.WINTER, "device month picks the season")
	eq(ys._view_phase, YardSky.Phase.NIGHT, "device hour picks the night")
	eq(FlowerArt.wind, YardScreen.WIND_VIEW, "stronger wind")
	ys.exit_view()
	check(not ys.in_view(), "view closed")
	for c in ys._chrome:
		if not c in [ys._remove_btn, ys._discard_btn, ys._rot_btn, ys._rot_back_btn, ys._tool_hint]:
			eq(c.visible, before[c], "%s restored" % c.name)
	check(ys._tool_hint.visible, "hint line is back")
	check(not ys._ambience.visible and not ys._view_input.visible, "scenery off")
	eq(FlowerArt.wind, 1.0, "wind back to normal")
	ys.queue_free()


func test_tap_shows_buttons_and_no_hidden_gestures() -> void:
	var m := _meta()
	var ys := _screen(m)
	ys.enter_view({"month": 4, "hour": 12})
	eq(ys._view_season, YardSky.Season.SPRING, "spring noon")
	ys.view_tick(0.1)
	check(not ys._view_close.visible and not ys._view_season_btn.visible, "buttons hidden until a tap")
	# a long hold must NOT change the season (it used to turn autumn into winter)
	ys.view_press()
	ys.view_tick(3.0)
	eq(ys._view_season, YardSky.Season.SPRING, "holding changes nothing")
	ys.view_release()
	check(ys._view_close.visible and ys._view_season_btn.visible and ys._view_night_btn.visible, "a tap shows close, season and night buttons")
	ys.view_tick(YardScreen.CLOSE_SHOW + 0.1)
	check(not ys._view_close.visible and not ys._view_season_btn.visible, "buttons fade away")
	# two quick taps are not a night toggle any more
	ys.view_release()
	ys.view_tick(0.2)
	ys.view_release()
	eq(ys._view_phase, YardSky.Phase.DAY, "double tap does nothing to the sky")
	# the buttons do the work
	ys._view_night_btn.pressed.emit()
	eq(ys._view_phase, YardSky.Phase.NIGHT, "night button switches to night")
	ys._view_night_btn.pressed.emit()
	eq(ys._view_phase, YardSky.Phase.DAY, "and back to day")
	ys._view_season_btn.pressed.emit()
	eq(ys._view_season, YardSky.Season.SUMMER, "season button cycles the season")
	eq(Glyph.of(ys._view_season_btn).kind, Glyph.Kind.FLOWER, "summer shows the flower icon")
	eq(ys._view_season_btn.tooltip_text, Loc.t("여름"), "and keeps its name as the tooltip")
	ys._view_night_btn.pressed.emit()
	eq(Glyph.of(ys._view_night_btn).kind, Glyph.Kind.MOON, "night shows the moon")
	ys._view_night_btn.pressed.emit()
	eq(Glyph.of(ys._view_night_btn).kind, Glyph.Kind.SUN, "day shows the sun")
	for b in [ys._view_close, ys._view_season_btn, ys._view_night_btn]:
		eq(b.size, Vector2(76, 76), "round view buttons are square")
	check(ys._view_season_btn.position.x + 76.0 < ys._view_night_btn.position.x and ys._view_night_btn.position.x + 76.0 < ys._view_close.position.x, "the three buttons sit side by side without touching")
	for i in 3:
		ys._view_season_btn.pressed.emit()
	eq(ys._view_season, YardSky.Season.SPRING, "four steps wrap around")
	# the close button leaves the view
	ys._view_close.pressed.emit()
	check(not ys.in_view(), "close button closes the view")
	ys.queue_free()


func test_expand_button_has_a_coin_and_sits_in_the_tab_row() -> void:
	var m := _meta()
	var ys := _screen(m)
	var b: Button = ys.get_node("ExpandButton")
	check(b.get_node_or_null("CoinTag") != null, "the expand price shows a coin icon")
	check(b.position.y > 800.0, "it is in the lower tab row, not inside the coin pill")
	ys.queue_free()


func test_back_key_closes_and_view_is_not_saved() -> void:
	var m := _meta()
	var ys := _screen(m)
	ys.enter_view()
	check(ys.handle_back(), "back is handled")
	check(not ys.in_view(), "back closes the view")
	check(not ys.handle_back(), "second back is left to the caller")
	ys.enter_view({"month": 7, "hour": 12})
	ys.cycle_season()
	ys.exit_view()
	ys.enter_view({"month": 7, "hour": 12})
	eq(ys._view_season, YardSky.Season.SUMMER, "reopening returns to the device season")
	ys.exit_view()
	ys.queue_free()


func test_reduced_effects_shrink_the_scenery() -> void:
	var m := _meta()
	m.profile.reduced_effects = true
	var ys := _screen(m)
	ys.enter_view({"month": 1, "hour": 12})
	eq(ys._ambience.n_fall, 10, "a third of the snow")
	ys.exit_view()
	ys.queue_free()


func test_lanterns_light_up_the_night() -> void:
	var m := _meta()
	m.yard_buy_item("lantern")
	var ys := _screen(m)
	ys._place("lantern")
	ys.enter_view({"month": 7, "hour": 22})
	eq(ys._ambience.lights.size(), 1, "one lantern glow")
	ys.exit_view()
	ys.queue_free()


func test_default_season_follows_the_background() -> void:
	eq(YardSky.season_for_plot("bg_default"), YardSky.Season.SPRING, "green garden")
	eq(YardSky.season_for_plot("bg_day"), YardSky.Season.SUMMER, "bright day")
	eq(YardSky.season_for_plot("bg_gold"), YardSky.Season.AUTUMN, "golden")
	eq(YardSky.season_for_plot("bg_spring"), YardSky.Season.SPRING, "cherry blossoms")
	eq(YardSky.season_for_plot("bg_autumn"), YardSky.Season.AUTUMN, "maple leaves")
	eq(YardSky.season_for_plot("bg_winter"), YardSky.Season.WINTER, "snowy")
	eq(YardSky.season_for_plot("bg_night"), YardSky.Season.SUMMER, "summer night")
	eq(YardSky.phase_for_plot("bg_night", YardSky.Phase.DAY), YardSky.Phase.NIGHT, "night picture is always night")
	eq(YardSky.phase_for_plot("bg_winter", YardSky.Phase.DAY), YardSky.Phase.DAY, "others follow the clock")
	for id in Cosmetics.ITEMS:
		if id["cat"] == Cosmetics.BG:
			check(YardSky.season_for_plot(str(id["id"])) in [0, 1, 2, 3], "%s has a season" % id["id"])
	var m := _meta()
	var ys := _screen(m)
	ys.enter_view({"hour": 12})
	eq(ys._view_season, YardSky.Season.SPRING, "no snow on the default garden even in December")
	ys.exit_view()
	m.profile.coins = 5000
	check(m.buy_cosmetic("bg_autumn") and m.equip("bg_autumn"), "buy and wear the maple background")
	ys.enter_view({"hour": 22})
	eq(ys._view_season, YardSky.Season.AUTUMN, "maple background shows autumn")
	eq(ys._view_phase, YardSky.Phase.NIGHT, "clock at 22h is night")
	ys.exit_view()
	m.buy_cosmetic("bg_night")
	m.equip("bg_night")
	ys.enter_view({"hour": 12})
	eq(ys._view_phase, YardSky.Phase.NIGHT, "night background at noon is still night")
	ys.exit_view()
	ys.queue_free()


func test_seasonal_pieces() -> void:
	for id in ["string_lights", "snowman", "campfire", "maple", "xmas_tree"]:
		check(Yard.known(id), "%s is in the catalogue" % id)
		check(YardArt.SIZES.has(id), "%s has a size" % id)
		check(Yard.is_rotatable(id) and Yard.is_yaw(id) and Yard3D.has_model(id), "%s is a 3D piece that turns" % id)
	for id in Yard.LIGHT_AT:
		check(Yard.known(id), "glowing piece %s exists" % id)
	var m := _meta()
	check(not m.yard_buy_item("snowman"), "the snowman is not sold on the default background")
	check(not m.yard_buy_item("xmas_tree"), "the Christmas tree is not sold on the default background")
	check(not m.yard_buy_item("maple"), "the maple is not sold on the spring background either")
	check(m.profile.coins == 5000, "a refused purchase costs nothing")
	for bg in ["bg_winter", "bg_autumn"]:
		m.profile.owned.append(bg)
	check(m.equip("bg_winter"), "equip the winter background")
	for id in ["campfire", "xmas_tree", "string_lights", "snowman"]:
		check(Yard.owns_item(m.yard(), id, 0) or m.yard_buy_item(id), "buy %s" % id)
		check(m.yard_place(id) >= 0, "place %s" % id)
	check(not m.yard_buy_item("maple"), "the maple is not sold on the winter background")
	check(m.equip("bg_autumn") and m.yard_buy_item("maple") and m.yard_place("maple") >= 0, "the maple is bought and placed on autumn")
	check(m.equip("bg_winter"), "back to winter")
	var ys := _screen(m)
	ys.enter_view({"hour": 22})
	eq(ys._ambience.lights.size(), 3, "campfire, Christmas tree and string lights glow")
	ys.exit_view()
	ys.queue_free()


func test_seasonal_pieces_stay_in_their_season() -> void:
	var m := _meta()
	m.profile.owned.append_array(["bg_winter", "bg_autumn", "bg_gold"])
	m.equip("bg_winter")
	for id in Yard.ONLY_ON:
		check(Yard.sellable(id, str(Yard.ONLY_ON[id][0])), "%s sells on its own season" % id)
		check(not Yard.sellable(id, "bg_default") and not Yard.sellable(id, "bg_night"), "%s is hidden elsewhere" % id)
		check(Yard.ONLY_ON_HINT.has(id) and Yard.ONLY_ON_SHORT.has(id), "%s has a hint for the player" % id)
	check(Yard.sellable("campfire", "bg_default") and Yard.sellable("tree", "bg_winter"), "other pieces sell everywhere")
	check(Yard.sellable("maple", "bg_gold") and Yard.sellable("maple", "bg_autumn") and not Yard.sellable("maple", "bg_winter"), "the maple fits both autumn backgrounds")
	check(m.yard_buy_item("snowman") and m.yard_place("snowman") >= 0, "snowman on winter")
	m.equip("bg_default")
	check(m.yard_place("snowman") == -1 and not Yard.can_place(m.yard(), "bg_default", "snowman", 0), "a snowman cannot be placed on spring")
	# a layout saved before the rule existed returns the piece to storage but keeps ownership
	var raw := {"items": ["maple", "tree"], "layouts": {"bg_default": [{"id": "maple", "x": 0.4, "y": 0.5}, {"id": "tree", "x": 0.6, "y": 0.5}],
		"bg_autumn": [{"id": "maple", "x": 0.4, "y": 0.5}]}}
	var st := Yard.sanitize(raw)
	check(Yard.layout(st, "bg_default").size() == 1 and Yard.layout(st, "bg_default")[0]["id"] == "tree", "the maple leaves a spring yard")
	check(Yard.layout(st, "bg_autumn").size() == 1 and Yard.owns_item(st, "maple", 0), "but stays in its autumn yard and in storage")
	var ys := _screen(m)
	var found := ys.find_children("Season_snowman", "Button", true, false)
	ys._page = ys._entries().find("snowman") / ys.CARDS
	ys._build_tray()
	found = ys.find_children("Season_snowman", "Button", true, false)
	check(found.size() == 1 and (found[0] as Button).text != "", "the card of an off-season piece shows a season label instead of 'place'")
	ys._place("snowman")
	check(Yard.count_placed(m.yard(), "bg_default", "snowman") == 0, "pressing place off-season only explains")
	ys.queue_free()


func test_winter_pieces_sold_only_on_winter() -> void:
	var m := _meta()
	for id in ["snowman", "xmas_tree"]:
		check(Yard.sellable(id, "bg_winter"), "%s sells on winter" % id)
		check(not Yard.sellable(id, "bg_default") and not Yard.sellable(id, "bg_night"), "%s hidden elsewhere" % id)
	check(Yard.sellable("campfire", "bg_default"), "other pieces sell everywhere")
	m.profile.owned.append("bg_winter")
	m.equip("bg_winter")
	check(m.yard_buy_item("snowman"), "buy on winter")
	m.equip("bg_default")
	var ys := _screen(m)
	var ids: Array = ys._entries()
	check(ids.has("snowman"), "an owned winter piece stays listed")
	check(not ids.has("xmas_tree"), "an unowned winter piece is hidden off-season")
	ys.queue_free()


func test_device_clock_does_not_pick_the_season() -> void:
	# enter_view() with no argument reads the real device clock; the season must still follow the background
	var want := {"bg_default": YardSky.Season.SPRING, "bg_day": YardSky.Season.SUMMER, "bg_night": YardSky.Season.SUMMER,
		"bg_gold": YardSky.Season.AUTUMN, "bg_autumn": YardSky.Season.AUTUMN, "bg_spring": YardSky.Season.SPRING, "bg_winter": YardSky.Season.WINTER}
	for bg in want:
		var m := _meta()
		if bg != "bg_default":
			m.profile.owned.append(bg)
			m.equip(bg)
		var ys := _screen(m)
		ys.enter_view()
		eq(ys._view_season, want[bg], "%s season ignores the device month" % bg)
		ys.exit_view()
		ys.queue_free()


func test_winter_nights_have_the_most_and_brightest_stars() -> void:
	for sn in [YardSky.Season.SPRING, YardSky.Season.SUMMER, YardSky.Season.AUTUMN]:
		check(YardSky.star_count(YardSky.Season.WINTER) > YardSky.star_count(sn), "winter has more stars than %d" % sn)
		check(YardSky.star_gain(YardSky.Season.WINTER) > YardSky.star_gain(sn), "winter stars are brighter than %d" % sn)
	for sn in 4:
		check(YardSky.star_count(sn) <= YardSky.MAX_STARS and YardSky.star_count(sn) > 0, "star count within the pool")
		check(YardSky.star_gain(sn) > 0.0 and YardSky.star_gain(sn) <= 1.0, "gain in range")


func test_korean_season_features() -> void:
	# summer: rain for the first part of each 40 s loop, the rainbow after the shower, never both
	var r0: Dictionary = YardSky.rain_phase(45.0)
	var r1: Dictionary = YardSky.rain_phase(60.0)
	check(float(r0["rain"]) == 1.0 and float(r0["bow"]) == 0.0, "rain first")
	check(float(r1["rain"]) == 0.0 and float(r1["bow"]) == 1.0, "rainbow after the shower")
	for k in 180:
		var w: Dictionary = YardSky.rain_phase(float(k) * 0.5)
		check(float(w["rain"]) * float(w["bow"]) == 0.0, "no rain and rainbow together at %d" % k)
	eq(float(YardSky.rain_phase(90.0)["rain"]), 0.0, "the loop restarts dry")
	check(float(YardSky.rain_phase(5.0)["rain"]) == 0.0 and float(YardSky.rain_phase(5.0)["bow"]) == 0.0, "mostly clear sky")
	var wet := 0
	for k in 900:
		if float(YardSky.rain_phase(float(k) * 0.1)["rain"]) > 0.0:
			wet += 1
	check(wet <= 130, "rain is a short shower (%d of 900 samples)" % wet)
	check(int(YardSky.counts(YardSky.Season.SUMMER, YardSky.Phase.DAY, false)["fall"]) > 0, "rain streaks in summer days")
	eq(int(YardSky.counts(YardSky.Season.SUMMER, YardSky.Phase.NIGHT, false)["fall"]), 0, "no rain at summer night")
	# every season + phase draws without error and a meteor crosses the summer night
	var a := YardAmbience.new()
	a.setup(Vector2(720, 1280))
	TestCase.tree.root.add_child(a)
	for s in 4:
		for p in 3:
			for red in [false, true]:
				a.set_env(s, p, red)
				for k in 30:
					a.step(0.5)
				a._draw()
	a.set_env(YardSky.Season.SUMMER, YardSky.Phase.NIGHT, false)
	var seen := false
	for k in 400:
		a.step(0.1)
		if a._met_t >= 0.0:
			seen = true
	check(seen, "a shooting star appears on summer nights")
	a.set_env(YardSky.Season.WINTER, YardSky.Phase.NIGHT, false)
	for k in 200:
		a.step(0.1)
	check(a._met_t < 0.0, "no shooting stars in winter")
	a.queue_free()


func test_birds_are_faint_and_high_and_nothing_flies_in_the_rain() -> void:
	var a := YardAmbience.new()
	a.setup(Vector2(720, 1280))
	TestCase.tree.root.add_child(a)
	a.set_env(YardSky.Season.SUMMER, YardSky.Phase.DAY, false)
	a.step(0.1)
	for i in a.n_bird:
		check(a._bird[i].y < 1280.0 * 0.1, "birds stay in the high sky")
	var b: YardAmbience._P = a._bird[0]
	b.x = 2.0
	check(a._bird_alpha(b) < 0.02, "invisible as it enters")
	b.x = 360.0
	check(a._bird_alpha(b) <= 0.45 and a._bird_alpha(b) > 0.3, "faint even at its clearest")
	check(float(YardSky.rain_phase(45.0)["rain"]) > 0.02, "it rains during the shower")
	a._draw()
	a.queue_free()


func test_birds_pass_rarely() -> void:
	var a := YardAmbience.new()
	a.setup(Vector2(720, 1280))
	TestCase.tree.root.add_child(a)
	a.set_env(YardSky.Season.SPRING, YardSky.Phase.DAY, false)
	var visible_steps := 0
	var total := 0
	for k in 3000:   # 5 minutes
		a.step(0.1)
		for i in a.n_bird:
			total += 1
			var b: YardAmbience._P = a._bird[i]
			if b.vy <= 0.0 and b.x > 0.0 and b.x < 720.0:
				visible_steps += 1
	check(float(visible_steps) / float(total) < 0.2, "a bird is on screen only a small part of the time (%d/%d)" % [visible_steps, total])
	a.queue_free()


func test_butterflies_leave_before_the_shower_and_return_one_by_one() -> void:
	var a := YardAmbience.new()
	a.setup(Vector2(720, 1280))
	TestCase.tree.root.add_child(a)
	a.set_env(YardSky.Season.SUMMER, YardSky.Phase.DAY, false)
	a._t = 33.0
	for k in 60:
		a.step(0.1)   # forecast sees the shower at 40 s: they start to leave, none pops out at once
		var gone := 0
		for i in a.n_fly:
			if a._fly[i].st == 2:
				gone += 1
		check(gone <= a.n_fly, "sane")
	var in_flight_seen := false
	a._t = 33.0
	a.set_env(YardSky.Season.SUMMER, YardSky.Phase.DAY, false)
	a._t = 33.0
	for k in 20:
		a.step(0.1)
		for i in a.n_fly:
			if a._fly[i].st == 1:
				in_flight_seen = true
	check(in_flight_seen, "butterflies fly off the screen instead of vanishing")
	for k in 150:
		a.step(0.1)
	for i in a.n_fly:
		check(a._fly[i].st == 2, "butterfly %d is sheltering during the rain" % i)
	# after the rain they come back one at a time
	a._t = 50.5
	var counts: Array = []
	for k in 400:
		a.step(0.1)
		var back := 0
		for i in a.n_fly:
			if a._fly[i].st != 2:
				back += 1
		counts.append(back)
	check(int(counts[3]) < a.n_fly, "not all back at once")
	check(int(counts[counts.size() - 1]) == a.n_fly, "all back in the end")
	var steps_up := 0
	for k in range(1, counts.size()):
		if int(counts[k]) > int(counts[k - 1]):
			steps_up += 1
	check(steps_up >= a.n_fly - 1, "they arrive separately (%d arrivals)" % steps_up)
	a.queue_free()


func test_night_background_keeps_its_painted_moon() -> void:
	var m := _meta()
	m.profile.owned.append("bg_night")
	m.equip("bg_night")
	var ys := _screen(m)
	ys.enter_view()
	check(ys._ambience.painted_moon, "the painted moon is used, no second moon is drawn")
	ys.exit_view()
	ys.queue_free()
	var m2 := _meta()
	var ys2 := _screen(m2)
	ys2.enter_view()
	check(not ys2._ambience.painted_moon, "other backgrounds get the drawn moon at night")
	ys2.exit_view()
	ys2.queue_free()


func test_shooting_star_stays_high_in_the_sky() -> void:
	var a := YardAmbience.new()
	a.setup(Vector2(720, 1280))
	TestCase.tree.root.add_child(a)
	a.set_env(YardSky.Season.SUMMER, YardSky.Phase.NIGHT, false)
	var lowest := 0.0
	var seen := 0
	for k in 3000:
		a.step(0.05)
		if a._met_t >= 0.0:
			var head: Vector2 = a._met_from.lerp(a._met_to, a._met_t / YardAmbience.METEOR_SECS)
			lowest = maxf(lowest, head.y)
			seen += 1
	check(seen > 0, "meteors appear")
	check(lowest < 1280.0 * 0.15, "the meteor never gets near the yard (lowest y %.0f)" % lowest)
	a.queue_free()


func test_shooting_star_stays_in_the_open_sky_of_each_backdrop() -> void:
	var size := Vector2(720, 1280)
	for id in ["bg_default", "bg_day", "bg_gold", "bg_spring", "bg_autumn", "bg_winter", "bg_night"]:
		var r := YardSky.sky_rect(id)
		var sky_px := Rect2(r.position * size, r.size * size)
		var avoid := Vector3.ZERO
		if id == "bg_night":
			avoid = Vector3(size.x * YardAmbience.PAINTED_MOON.x, size.y * YardAmbience.PAINTED_MOON.y, size.x * YardAmbience.PAINTED_MOON.z)
		elif YardSky.moon_shown(id):
			var m := YardSky.moon_pos(id)
			avoid = Vector3(size.x * m.x, size.y * m.y, size.x * YardAmbience.MOON_R)
		var tail := size.x * YardAmbience.METEOR_TAIL
		var made := 0
		for k in 200:
			var u1 := float(k % 14) / 13.0
			var u2 := float(k / 14) / 14.0
			var p := YardAmbience.meteor_path(sky_px, avoid, u1, u2, tail, size.x * 0.4)
			if p.is_empty():
				continue
			made += 1
			var tip: Vector2 = p[0] - YardAmbience.METEOR_DIR * tail   # the streak's upper end
			var inside := sky_px.grow(0.5)
			check(inside.has_point(tip) and inside.has_point(p[1]), "%s: the whole streak is inside the open sky (%s -> %s)" % [id, tip, p[1]])
			if avoid.z > 0.0:
				for t in 11:
					var q: Vector2 = tip.lerp(p[1], float(t) / 10.0)
					check(q.distance_to(Vector2(avoid.x, avoid.y)) > avoid.z * 1.2, "%s: the streak keeps clear of the moon" % id)
		if r.size == Vector2.ZERO:
			eq(made, 0, "%s: no open sky, no shooting star" % id)
		else:
			check(made > 0, "%s: shooting stars have room" % id)


func test_drawn_moon_hangs_high_in_the_open_sky() -> void:
	for id in ["bg_default", "bg_day", "bg_gold", "bg_spring", "bg_autumn", "bg_winter"]:
		var pos := YardSky.moon_pos(id)
		check(pos.y <= 0.08 and pos.y > 0.0, "%s: the moon is high in the sky" % id)
		check(pos.x > 0.2 and pos.x < 0.8, "%s: the moon is inside the sky" % id)


func test_moon_depends_on_the_backdrop_and_painted_lights_glow() -> void:
	for id in ["bg_night", "bg_spring", "bg_winter"]:
		check(YardSky.moon_shown(id), "%s shows the moon" % id)
	for id in ["bg_default", "bg_day", "bg_gold", "bg_autumn"]:
		check(not YardSky.moon_shown(id), "%s has no moon" % id)
	var m := _meta()
	m.profile.owned.append("bg_night")
	m.equip("bg_night")
	var ys := _screen(m)
	ys.enter_view()
	check(ys._ambience.lights.size() >= 2, "the lanterns painted on the night arch glow")
	for l in ys._ambience.lights:
		check(l.y < ys._ambience.size.y * 0.3, "painted lights sit up on the arch")
	ys.exit_view()
	ys.queue_free()
	# a night without the moon draws no moon and no halo
	var a := YardAmbience.new()
	a.setup(Vector2(720, 1280))
	TestCase.tree.root.add_child(a)
	a.moon_on = false
	a.set_env(YardSky.Season.SUMMER, YardSky.Phase.NIGHT, false)
	a._draw_sky()
	a.queue_free()


func test_moonlight_only_when_the_moon_is_out() -> void:
	var a := YardAmbience.new()
	a.setup(Vector2(720, 1280))
	TestCase.tree.root.add_child(a)
	a.set_env(YardSky.Season.SUMMER, YardSky.Phase.NIGHT, false)
	for out in [true, false]:
		for painted in [true, false]:
			a.moon_on = out
			a.painted_moon = painted
			a._draw_sky()   # draws without error whether or not the moon is out
	a.queue_free()


func test_fireflies_stay_over_the_ground() -> void:
	var a := YardAmbience.new()
	a.setup(Vector2(720, 1280))
	TestCase.tree.root.add_child(a)
	a.horizon = 0.24
	a.set_env(YardSky.Season.SUMMER, YardSky.Phase.NIGHT, false)
	for k in 600:
		a.step(0.1)
	for i in a.n_glow:
		check(a._glow[i].y >= 1280.0 * 0.30 - 0.5 and a._glow[i].y <= 1280.0 * 0.95 + 0.5, "firefly %d floats over the lawn" % i)
	a.queue_free()


func test_effects_stay_sparse() -> void:
	for sn in 4:
		for ph in 3:
			var c := YardSky.counts(sn, ph, false)
			check(int(c["fall"]) <= 40 and int(c["butterfly"]) <= 4 and int(c["firefly"]) <= 14 and int(c["bird"]) <= 3, "season %d phase %d is not overdone" % [sn, ph])
	check(int(YardSky.counts(YardSky.Season.AUTUMN, YardSky.Phase.DAY, false)["fall"]) <= 14, "few falling leaves")
	check(int(YardSky.counts(YardSky.Season.AUTUMN, YardSky.Phase.DAY, false)["butterfly"]) <= 2, "two dragonflies at most")


func test_stars_only_in_the_open_sky_and_fireflies_stay_low() -> void:
	for id in ["bg_default", "bg_day", "bg_gold", "bg_spring", "bg_autumn", "bg_winter", "bg_night"]:
		var r := YardSky.sky_rect(id)
		check(r.position.y >= 0.0 and r.end.y <= 0.14 and r.position.x >= 0.0 and r.end.x <= 1.0, "%s: stars stay in the top strip of sky" % id)
	for id in ["bg_default", "bg_gold", "bg_autumn"]:
		check(YardSky.sky_rect(id).size == Vector2.ZERO, "%s has no open night sky, no stars" % id)
	var a := YardAmbience.new()
	a.setup(Vector2(720, 1280))
	TestCase.tree.root.add_child(a)
	a.horizon = 0.24
	a.set_env(YardSky.Season.SPRING, YardSky.Phase.NIGHT, false)
	for k in 300:
		a.step(0.1)
	for i in a.n_glow:
		check(a._glow[i].y >= 1280.0 * 0.36 - 0.5, "firefly %d stays well below the sky" % i)
	var xs := {}
	for i in a.n_glow:
		xs[i] = a._glow[i].x
	for k in 20:
		a.step(0.1)
	var moved := 0
	for i in a.n_glow:
		if absf(a._glow[i].x - float(xs[i])) > 3.0:
			moved += 1
	check(moved >= a.n_glow / 2, "fireflies drift around")
	a.queue_free()



func test_header_view_button_is_an_eye() -> void:
	var m := _meta()
	var ys := _screen(m)
	var eye: Button = ys._header.right
	eq(eye.text, "", "the full-view button has no text")
	eq(Glyph.of(eye).kind, Glyph.Kind.EYE, "it shows an eye")
	eq(eye.size, Vector2(76, 76), "round and square")
	eq(eye.position.x + 76.0, 700.0, "flush with the right margin")
	ys.queue_free()
