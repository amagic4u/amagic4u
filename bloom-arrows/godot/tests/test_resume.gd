extends TestCase
## Returning to the app mid-puzzle must land on the pause menu with a clean input state (phone report: touch dead after an app switch).


func _make() -> GameScreen:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var m := MetaService.new("user://_test_resume.json", func() -> float: return 1000.0)
	m.load_or_new()
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(LevelLoader.load_stage(1)["level"], audio, m)
	return gs


func test_return_shows_pause_menu_and_resets_input() -> void:
	var gs := _make()
	gs._dragging = true
	gs._path = [Vector2i(0, 0), Vector2i(1, 0)]
	gs.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(gs._paused, "paused after returning")
	check(gs._overlay != null, "pause menu shown")
	check(not gs._dragging and gs._path.is_empty(), "drag state reset")
	gs._resume()
	check(not gs._paused and gs._overlay == null, "resume closes menu")
	gs.free()


func test_leaving_pauses_once() -> void:
	var gs := _make()
	gs.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var first: Control = gs._overlay
	check(gs._paused and first != null, "paused on leaving")
	gs.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(gs._overlay == first, "returning while already paused keeps the same menu")
	gs.free()


func test_ended_game_is_left_alone() -> void:
	var gs := _make()
	gs._ended = true
	gs.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not gs._paused, "no pause menu over the result screen")
	gs.free()


func _timed() -> GameScreen:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var m := MetaService.new("user://_test_count.json", func() -> float: return 1000.0)
	m.load_or_new()
	for id in ["basic", "time", "mission", "combo", "thorn", "bomb", "ice", "rainbow", "score", "jump", "portal", "color_change"]:
		m.mark_seen(id)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(LevelLoader.load_stage(20)["level"], audio, m)
	return gs


func test_the_stage_clock_waits_for_the_count_and_a_press_starts_at_once() -> void:
	var gs := _timed()
	check(gs.counting(), "3-2-1 is on")
	var full := gs.session.time_left
	for i in 10:
		gs._process(0.1)
	eq(gs.session.time_left, full, "no second is lost while counting")
	gs._paused = true
	gs._overlay = Control.new()
	gs.add_child(gs._overlay)
	for i in 60:
		gs._process(0.1)
	check(gs.counting(), "a pause freezes the count")
	gs._resume()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = gs.view.cell_center(Vector2i(0, 0)) + gs.position
	gs._input(press)
	check(not gs.counting(), "a press skips it")
	check(gs._dragging, "and the same press already draws")
	gs._process(0.1)
	check(gs.session.time_left < full, "the clock runs after it")
	gs._on_pause()
	gs._resume()
	check(gs.counting(), "coming back to a timed stage counts again")
	gs.free()
