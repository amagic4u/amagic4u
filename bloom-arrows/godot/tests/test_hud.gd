extends TestCase
## Game HUD: urgency glow, the star preview on the progress bar, the objective inside the bar.


func _make(stage := 1) -> GameScreen:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var m := MetaService.new("user://_test_hud.json", func() -> float: return 1000.0)
	m.load_or_new()
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(LevelLoader.load_stage(stage)["level"], audio, m)
	return gs


func test_edge_glow_strength() -> void:
	eq(UrgencyEdge.strength(0, 1.0, false), 0.0, "off at level 0")
	check(UrgencyEdge.strength(2, 0.0, true) > UrgencyEdge.strength(1, 0.0, true), "last chance glows stronger than a warning")
	eq(UrgencyEdge.strength(1, 0.0, true), UrgencyEdge.strength(1, 7.3, true), "reduced effects: static glow")
	var lo := 1.0
	var hi := 0.0
	for i in 200:
		var v := UrgencyEdge.strength(2, i * 0.05, false)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	check(hi > lo + 0.02, "the glow breathes without reduced effects")
	check(lo > 0.0, "and never disappears while urgent")


func test_urgency_follows_moves_left() -> void:
	var gs := _make()
	gs.session.moves_left = 10
	gs._refresh_hud()
	eq(gs._urgency, 0, "calm with many moves")
	gs.session.moves_left = 3
	gs._refresh_hud()
	eq(gs._urgency, 1, "warning at three moves")
	eq(gs._edge.level, 1, "the screen edge glows")
	gs.session.moves_left = 1
	gs._refresh_hud()
	eq(gs._urgency, 2, "last move")
	eq(gs._moves_title.text, Loc.t("마지막 이동!"), "the plate names the last move")
	gs.session.moves_left = 9
	gs._refresh_hud()
	eq(gs._urgency, 0, "an extra-moves item calms the HUD again")
	eq(gs._moves_title.text, Loc.t("남은 이동"), "title restored")
	gs.queue_free()


func test_urgency_follows_time_left() -> void:
	var gs := _make(15)
	check(gs.session.time_limit > 0.0, "stage 15 is timed")
	gs.session.moves_left = 20
	gs.session.time_left = TimeLimit.WARN_SECONDS - 1.0
	gs._update_urgency()
	eq(gs._urgency, 1, "warning when the clock turns red")
	gs.session.time_left = 5.0
	gs._update_urgency()
	eq(gs._urgency, 2, "last seconds")
	gs.queue_free()


func test_stars_preview_and_caption() -> void:
	var gs := _make()
	gs._refresh_hud()
	check(gs._vine.stars[0], "the first star is always on track")
	var third := Stars.need_for_third(gs._start_moves, gs.level.star_moves)
	gs.session.moves_left = third - 1
	gs._refresh_hud()
	check(not gs._vine.stars[2], "spending too many moves drops the third star")
	check(gs._vine.caption != "", "the bar names the goal")
	gs.queue_free()


func test_vine_bar_first_stars_do_not_pop() -> void:
	var bar := VineBar.new()
	bar.set_stars([true, false, true])
	eq(bar._star_pop[1], 0.0, "start state is silent")
	bar.set_stars([true, true, true])
	check(bar._star_pop[2] > 0.0, "a newly lit star pops")
	bar.set_stars([true, true, false])
	check(bar._star_pop[2] < 0.0, "a lost star shakes")
	bar.free()


func test_vine_bar_stars_fill_from_the_left() -> void:
	eq(VineBar.fill_left([true, false, true]), [true, true, false], "goals 1 and 3 show as two filled stars")
	eq(VineBar.fill_left([true, false, false]), [true, false, false], "one star")
	eq(VineBar.fill_left([true, true, true]), [true, true, true], "three stars")
	eq(VineBar.fill_left([false, false, false]), [false, false, false], "none")


func test_hud_star_count_matches_the_result_count() -> void:
	var gs := _make()
	gs._refresh_hud()
	var lit := 0
	for v in gs._vine.stars:
		if v:
			lit += 1
	eq(lit, gs._star_count(), "the HUD shows as many stars as the stage would award now")
	check(not (gs._vine.stars[2] and not gs._vine.stars[1]), "stars are filled from the left")
	gs.queue_free()


func test_vine_bar_reduced_has_no_petals() -> void:
	var bar := VineBar.new()
	bar.size = Vector2(568, 46)
	bar.reduced = true
	bar.pulse()
	eq(bar._petals.size(), 0, "no drifting petals with reduced effects")
	bar.reduced = false
	bar.pulse()
	check(bar._petals.size() > 0 and bar._petals.size() <= VineBar.MAX_PETALS, "petals appear, capped")
	bar.free()


func test_caption_stays_clear_of_the_growing_flower() -> void:
	var track := Rect2(29.0, 0.0, 400.0, 46.0)
	var text_w := 130.0
	for r in [0.03, 0.2, 0.39, 0.61, 0.8, 1.0]:
		var x := VineBar.caption_x(track, text_w, r, false)
		var tip := track.position.x + maxf(track.size.y, track.size.x * r) - track.size.y * 0.5
		var flower_r := track.size.y * 0.42 * 1.4
		check(tip + flower_r < x or tip - flower_r > x + text_w or r < 0.05, "ratio %.2f: flower clear of the text" % r)
		check(x >= track.position.x and x + text_w <= track.end.x, "ratio %.2f: text stays inside the track" % r)


func test_combo_text_fits_inside_its_pill() -> void:
	var gs := _make()
	for t in [Loc.t("콤보 x1.5"), Loc.t("콤보 x10.5")]:
		gs._combo_label.text = t
		UIKit.fit(gs._combo_label, 16)
		UIKit.recenter(gs._combo_label)
		var px := gs._combo_label.get_theme_font_size("font_size")
		var w := UIKit.bold_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		check(w <= gs._combo_pill.size.x - 10.0, "'%s' fits the pill with room for the outline (%d of %d)" % [t, int(w), int(gs._combo_pill.size.x)])
	gs.queue_free()
