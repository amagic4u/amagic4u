extends TestCase
## Tutorial content: every level intro has a card, how-to pages are complete, seen flags persist, demo path is valid.

const SAVE := "user://_test_tips.json"


func _clean() -> void:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_every_level_intro_has_a_card() -> void:
	var seen := {}
	for s in range(1, 41):
		var res := LevelLoader.load_stage(s)
		if not res.has("level"):
			continue
		var intro: String = res["level"].intro
		if intro != "":
			seen[intro] = true
			check(Tips.TIPS.has(intro), "stage %d intro '%s' has no tip" % [s, intro])
	check(seen.size() >= 6, "levels should introduce several mechanics")


func test_cards_and_pages_are_complete() -> void:
	for id in Tips.TIPS:
		var t: Dictionary = Tips.TIPS[id]
		check(str(t["title"]) != "" and str(t["body"]) != "", id)
		for spec in t["tiles"]:
			check(Tips.make_tile(spec) != null, id + " tile")
	eq(HowToPanel.page_count(), Tips.PAGES.size() + 1)
	for i in HowToPanel.page_count():
		var p := HowToPanel.page(i)
		check(str(p["title"]) != "" and str(p["body"]) != "", "page %d" % i)


func test_seen_tips_persist() -> void:
	_clean()
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	check(not m.has_seen("bomb"))
	m.mark_seen("bomb")
	check(m.has_seen("bomb"))
	var m2 := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m2.load_or_new()
	check(m2.has_seen("bomb"), "saved across restarts")
	check(not m2.has_seen("ice"))
	var old := PlayerProfile.from_dict({"coins": 5})   # save written before tips existed
	check(old.seen_tips.is_empty())
	_clean()


func test_first_puzzle_demo_path_is_valid() -> void:
	for stage in [1, 2]:
		var lv: LevelDef = LevelLoader.load_stage(stage)["level"]
		var session := lv.new_session(RandomNumberGenerator.new())
		var r := RandomNumberGenerator.new()
		r.seed = stage * 7919
		var p := GreedyBot.choose_path(session, r, 400)
		check(p.size() >= 3, "stage %d has a demo path" % stage)
		eq(PathRules.validate_path(session.board, p), PathRules.Result.VALID)


func test_how_to_text_fits_in_both_languages() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		for i in HowToPanel.page_count():
			var holder := Control.new()
			HowToPanel.build(holder, Rect2(0, 0, 512, 580), i)
			var body: Label = null
			for ch in holder.get_child(0).get_children():
				if ch is Label and ch.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART:
					body = ch
			check(body != null)
			if body != null:
				var px := body.get_theme_font_size("font_size")
				var h := float(body.get_line_count()) * (UIKit.font().get_height(px) + 6.0)
				check(h <= body.size.y + 1.0, "%s page %d: text %.0f px fits %.0f px" % [lang, i, h, body.size.y])
			holder.free()
	Loc.set_pref("ko")


func test_timed_stage_page_is_in_the_how_to() -> void:
	var found := false
	for i in HowToPanel.page_count():
		if HowToPanel.page(i)["title"] == "시간 제한 판":
			found = true
	check(found)


func test_info_page_shows_story_and_ending_buttons_side_by_side() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		var holder := Control.new()
		var hits := {"story": 0, "ending": 0}
		HowToPanel.build(holder, Rect2(0, 0, 512, 580), HowToPanel.page_count() - 1,
			func(): hits["story"] += 1, func(): hits["ending"] += 1)
		var root := holder.get_child(0)
		var s: Button = root.get_node("StoryButton")
		var e: Button = root.get_node("EndingButton")
		check(s.visible and e.visible, "%s both buttons shown on the info page" % lang)
		check(not Rect2(s.position, s.size).intersects(Rect2(e.position, e.size)), "buttons do not overlap")
		check(s.position.x >= 0.0 and e.position.x + e.size.x <= 512.0, "buttons inside the panel")
		e.pressed.emit()
		s.pressed.emit()
		eq(hits["ending"], 1)
		eq(hits["story"], 1)
		holder.free()
	var first := Control.new()
	HowToPanel.build(first, Rect2(0, 0, 512, 580), 0, func(): pass, func(): pass)
	check(not first.get_child(0).get_node("EndingButton").visible, "hidden on page 1")
	first.free()
	Loc.set_pref("ko")


func test_ending_has_meadow_backdrop_and_slides() -> void:
	var m := MetaService.new("user://_test_ending.json", func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.garden.best_level = 3
	var s := IntroStory.new()
	s.pages = Story.ENDING
	s.backdrop_meta = m
	TestCase.tree.root.add_child(s)
	s.start()
	check(s._scenery != null, "ending shows the player's meadow behind the cards")
	m.profile.reduced_effects = true
	s._advance()
	near(s._scenery.position.x, IntroStory.SLIDE_X[1], 0.01, "reduced effects: jumps to the page's slide position")
	s._advance()
	near(s._scenery.position.x, IntroStory.SLIDE_X[2], 0.01, "next card slides the meadow sideways")
	s.queue_free()
	var plain := IntroStory.new()
	TestCase.tree.root.add_child(plain)
	plain.start()
	check(plain._scenery == null, "intro keeps the plain dark backdrop")
	plain.queue_free()
