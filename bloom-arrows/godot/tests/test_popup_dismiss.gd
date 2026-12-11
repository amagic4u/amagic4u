extends TestCase
## Popups have no close button: a tap on the dimmed area outside the card dismisses them, a tap on the card does not.
## Result popups force a choice, so they ignore outside taps.

const SAVE := "user://_test_popup_dismiss.json"
const CLOSE_WORDS := ["닫기", "Close", "돌아가기", "알겠어요", "Got it", "계속하기", "Resume"]


func after_each() -> void:
	Loc.set_pref("ko")


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.garden.best_level = 6
	m.profile.highest_cleared = 20
	return m


func _press(at: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = at
	return ev


func _no_close_buttons(root: Node, label: String) -> void:
	var items: Array[Control] = []
	PopupAudit._collect(root, items)
	for c in items:
		if c is Button:
			check(not CLOSE_WORDS.has((c as Button).text), "%s: has a '%s' button" % [label, (c as Button).text])


func _home() -> HomeScreen:
	var hs := HomeScreen.new()
	TestCase.tree.root.add_child(hs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	hs.start(_meta(), audio)
	return hs


func _game(stage: int) -> GameScreen:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(LevelLoader.load_stage(stage)["level"], audio, _meta())
	return gs


func test_home_panels_close_on_outside_tap_only() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		for popup in ["_show_missions", "_show_weekly", "_show_challenge", "_show_daily", "_show_attendance", "_show_how_to", "_show_settings"]:
			var hs := _home()
			hs.call(popup)
			var ov: Control = hs._overlay
			_no_close_buttons(ov, "%s %s" % [lang, popup])
			var dim: Control = ov.get_child(0)
			var card: Control = ov.get_child(1)
			dim.gui_input.emit(_press(card.position + card.size * 0.5 - dim.position))
			check(hs._overlay != null, "%s %s: a tap on the card keeps it open" % [lang, popup])
			dim.gui_input.emit(_press(Vector2(6, 6)))
			check(hs._overlay == null, "%s %s: a tap outside closes it" % [lang, popup])
			hs.free()


func _outside_and_inside(gs: GameScreen) -> Array:
	var dim: Control = gs._overlay.get_child(0)
	var content: Control = gs._overlay.get_child(1)
	var card: Control = content.get_child(0)
	return [dim, content.position + card.position + card.size * 0.5]


func test_pause_resumes_on_outside_tap() -> void:
	var gs := _game(15)
	gs._on_pause()
	_no_close_buttons(gs._overlay, "pause")
	check(gs._overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE and gs._overlay.get_child(1).mouse_filter == Control.MOUSE_FILTER_IGNORE, "the 720x1280 content box must not swallow taps meant for the dim")
	var d := _outside_and_inside(gs)
	d[0].gui_input.emit(_press(d[1]))
	check(gs._paused, "tap on the card keeps the pause menu")
	d[0].gui_input.emit(_press(Vector2(6, 6)))
	check(not gs._paused and gs._overlay == null, "tap outside resumes")
	gs.free()


func test_tip_is_acknowledged_by_outside_tap() -> void:
	var gs := _game(15)
	gs._show_tip("bomb")
	_no_close_buttons(gs._overlay, "tip")
	check(not gs.meta.has_seen("bomb"), "not seen yet")
	var d := _outside_and_inside(gs)
	d[0].gui_input.emit(_press(Vector2(6, 6)))
	check(gs.meta.has_seen("bomb") and not gs._paused, "outside tap marks the tip seen and resumes")
	gs.free()
	gs = _game(15)
	gs._show_tip("bomb")
	var catcher: Control = gs._overlay.find_child("TipCatcher", true, false)
	check(catcher != null, "tip has a full-screen tap catcher")
	catcher.gui_input.emit(_press(Vector2(360, 600)))   # on the card itself
	check(gs.meta.has_seen("bomb") and not gs._paused and gs._overlay == null, "a tap on the card closes the tip too")
	gs.free()


func test_how_to_returns_to_pause_and_hint_shop_resumes() -> void:
	var gs := _game(15)
	gs._show_how_to()
	_no_close_buttons(gs._overlay, "how-to")
	var d := _outside_and_inside(gs)
	d[0].gui_input.emit(_press(Vector2(6, 6)))
	check(gs._paused and gs._overlay != null, "outside tap on how-to goes back to the pause menu")
	gs._show_hint_shop()
	_no_close_buttons(gs._overlay, "hint shop")
	d = _outside_and_inside(gs)
	d[0].gui_input.emit(_press(Vector2(6, 6)))
	check(not gs._paused, "outside tap closes the hint shop")
	gs.free()


func test_result_popup_ignores_outside_taps() -> void:
	var gs := _game(15)
	gs._reward = {"coins": 10, "seeds": 1}
	gs._show_result(false)
	var ov: Control = gs._overlay
	var dim: Control = ov.get_child(0)
	dim.gui_input.emit(_press(Vector2(6, 6)))
	check(gs._overlay == ov and not ov.is_queued_for_deletion(), "result popup stays")
	gs.free()


func test_flower_book_and_showcase() -> void:
	var m := _meta()
	var book := FlowerBook.new()
	TestCase.tree.root.add_child(book)
	var closed := [false]
	book.closed.connect(func(): closed[0] = true)
	book.setup(m, 1280.0, {"ox": 0.0, "w": 720.0, "h": 1280.0, "top": 0.0, "bottom": 0.0})
	_no_close_buttons(book, "book")
	var dim: Control = book.get_child(0)
	dim.gui_input.emit(_press(Vector2(6, 6)))
	check(closed[0], "outside tap closes the flower book")
	var sc := GardenShowcase.new()
	sc.setup(m, {"ox": 0.0, "w": 720.0, "h": 1280.0, "top": 0.0, "bottom": 0.0}, 3)
	_no_close_buttons(sc, "showcase")
	var shut := [false]
	sc.closed.connect(func(): shut[0] = true)
	var bg: Control = sc.get_child(0)
	bg.gui_input.emit(_press(Vector2(360, 600)))
	check(not shut[0], "a tap on the meadow does not close the showcase")
	bg.gui_input.emit(_press(Vector2(360, 60)))
	check(shut[0], "a tap on the header strip closes the showcase")
	book.free()
	sc.free()
