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
