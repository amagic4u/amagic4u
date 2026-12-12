extends TestCase
## Every popup keeps its text inside the card, on the centre axis, without overlaps (Korean and English).

const SAVE := "user://_test_popup_audit.json"


func after_each() -> void:
	Loc.set_pref("ko")
	Layout.debug_insets = null


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.garden.best_level = 6
	m.profile.highest_cleared = 20
	return m


func _game(stage: int) -> GameScreen:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(LevelLoader.load_stage(stage)["level"], audio, _meta())
	return gs


func _home() -> HomeScreen:
	var hs := HomeScreen.new()
	TestCase.tree.root.add_child(hs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	hs.start(_meta(), audio)
	return hs


func _report(label: String, v: Array[String]) -> void:
	check(PopupAudit.last_count >= 2, "%s: audit inspected %d controls (must not be empty)" % [label, PopupAudit.last_count])
	for line in v:
		check(false, "%s: %s" % [label, line])


func test_home_popups() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		for popup in ["_show_missions", "_show_weekly", "_show_challenge", "_show_daily", "_show_attendance", "_show_how_to", "_show_settings"]:
			var hs := _home()
			hs.call(popup)
			_report("%s %s" % [lang, popup], PopupAudit.run(hs, hs._overlay))
			hs.free()


func test_game_popups() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		var gs := _game(15)
		gs._on_pause()
		_report("%s pause" % lang, PopupAudit.run(gs, gs._overlay))
		gs.free()
		gs = _game(15)
		gs._show_how_to()
		_report("%s how-to" % lang, PopupAudit.run(gs, gs._overlay))
		gs.free()
		gs = _game(15)
		gs._show_hint_shop()
		_report("%s hint shop" % lang, PopupAudit.run(gs, gs._overlay))
		gs.free()
		for id in Tips.TIPS:
			gs = _game(15)
			gs._show_tip(id)
			_report("%s tip %s" % [lang, id], PopupAudit.run(gs, gs._overlay))
			gs.free()


func test_result_popups() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		for variant in ["clear", "fail", "fail0", "timeout"]:
			var gs := _game(15)
			gs._reward = {"coins": 1298, "seeds": 19}
			gs.session.score = 672
			gs.session.moves_left = 0 if variant == "fail0" else (4 if variant != "clear" else 8)
			gs.session.timed_out = variant == "timeout"
			gs._show_result(variant == "clear")
			gs._finish_result_text()
			_report("%s result %s" % [lang, variant], PopupAudit.run(gs, gs._overlay))
			check(gs._stat_label != null and gs._stat_label.text.contains("672"), "%s result %s: stat line was built with the final score" % [lang, variant])
			check(PopupAudit.last_count >= 4, "%s result %s: audited %d controls" % [lang, variant, PopupAudit.last_count])
			gs.free()



## A card must not leave a hollow strip under its last control (user report: weekly challenge card).
func test_card_bottom_gap() -> void:
	for popup in ["_show_challenge", "_show_daily"]:
		for lang in ["ko", "en"]:
			Loc.set_pref(lang)
			var hs := _home()
			hs.call(popup)
			var card: Control = null
			for c in hs._overlay.get_children():
				if c is SignPanel:
					card = c
			check(card != null, "%s %s: card found" % [lang, popup])
			if card == null:
				hs.free()
				continue
			var bottom := 0.0
			for c in hs._overlay.get_children():
				if c is Control and c != card and not (c is ColorRect) and c.visible:
					bottom = maxf(bottom, c.position.y + c.size.y)
			var gap := card.position.y + card.size.y - bottom
			check(gap >= 60.0 and gap <= 110.0, "%s %s: bottom gap %.0f px must be 60-110" % [lang, popup, gap])
			hs.free()


func test_yard_popups() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		for popup in ["_show_plots", "_show_milestones"]:
			var m := _meta()
			var ys := YardScreen.new()
			TestCase.tree.root.add_child(ys)
			var audio := GameAudio.new()
			TestCase.tree.root.add_child(audio)
			ys.start(m, audio)
			ys.call(popup)
			_report("%s yard %s" % [lang, popup], PopupAudit.run(ys, ys._overlay))
			ys.free()
