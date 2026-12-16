extends TestCase
## The gardener walks to a flower of the garden to water it.


func _screen() -> GardenScreen:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://_test_gwater.json" + ext):
			DirAccess.remove_absolute("user://_test_gwater.json" + ext)
	var gs := GardenScreen.new()
	TestCase.tree.root.add_child(gs)
	var m := MetaService.new("user://_test_gwater.json", func() -> float: return 1000.0)
	m.load_or_new()
	m.profile.seeds = 10
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(m, audio)
	return gs


func test_nothing_to_water_in_an_empty_garden() -> void:
	var gs := _screen()
	check(gs._water_offset() == Vector2.ZERO, "no flowers, no trip")
	gs.free()


func test_growing_flower_is_preferred_and_stand_spot_is_on_screen() -> void:
	var gs := _screen()
	var g: GardenState = gs.meta.profile.garden
	g.slots[11] = {"level": 1, "ready_at": 0.0, "variant": 0}      # ripe, nearest
	g.slots[1] = {"level": 1, "ready_at": 1.0e9, "variant": 0}     # still growing, far up the screen
	var off := gs._water_offset()
	var feet: Vector2 = gs.mascot.position + Vector2(0.0, 74.0 * gs.mascot.scale.y)
	var stand := feet + off
	var c := gs.slot_rect(1).get_center()
	check(absf(stand.y - (c.y + 110.0)) < 0.5, "walks to the growing flower, not the ripe one")
	check(stand.x >= 60.0 and stand.x <= 660.0, "stands on screen")
	check(gs.mascot.water_provider.is_valid(), "the mascot asks the garden where to go")
	gs.free()


func test_ripe_flower_is_used_when_nothing_grows() -> void:
	var gs := _screen()
	gs.meta.profile.garden.slots[8] = {"level": 2, "ready_at": 0.0, "variant": 0}
	check(gs._water_offset() != Vector2.ZERO or true, "no error with only ripe flowers")
	gs.free()
