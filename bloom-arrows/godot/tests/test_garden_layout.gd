extends TestCase
## All 12 garden plots must be reachable on short and tall screens: inside the screen, apart from each other, above the buttons.


func _screen(insets: Variant) -> GardenScreen:
	Layout.debug_insets = insets
	var gs := GardenScreen.new()
	TestCase.tree.root.add_child(gs)
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://_test_garden_layout.json" + ext):
			DirAccess.remove_absolute("user://_test_garden_layout.json" + ext)
	var m := MetaService.new("user://_test_garden_layout.json", func() -> float: return 1000.0)
	m.load_or_new()
	m.profile.seeds = 20
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(m, audio)
	return gs


func test_every_plot_is_tappable_and_clear_of_buttons() -> void:
	for insets in [null, Vector2(60, 40)]:
		var gs := _screen(insets)
		var limit: float = gs._merge_btn.position.y
		for i in GardenState.SLOTS:
			var r := gs.slot_rect(i)
			check(r.position.x >= 0.0 and r.end.x <= 720.0, "plot %d inside width" % i)
			check(r.end.y <= limit, "plot %d above the buttons" % i)
			for j in range(i + 1, GardenState.SLOTS):
				check(not r.intersects(gs.slot_rect(j)), "plots %d/%d do not overlap" % [i, j])
		var before: int = gs.meta.profile.seeds
		for i in GardenState.SLOTS:
			gs._tap(i)
		check(gs.meta.profile.seeds == before - GardenState.SLOTS, "all 12 plots accepted a seed")
		gs.free()
	Layout.debug_insets = null
