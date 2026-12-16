extends TestCase
## Garden bloom effects: timing curves, petal budget, and the screen's animation state.


func test_scale_curve_overshoots_and_settles() -> void:
	near(BloomFx.scale_at(0.0), 0.4, 0.001, "starts small")
	check(BloomFx.scale_at(0.6) > 1.1, "overshoots")
	near(BloomFx.scale_at(1.0), 1.0, 0.001, "settles at 1")
	near(BloomFx.plant_scale(0.0), 0.0, 0.001, "sprout starts at 0")
	near(BloomFx.plant_scale(1.0), 1.0, 0.001, "sprout settles at 1")


func test_suck_converges() -> void:
	var a := Vector2(10, 10)
	var b := Vector2(300, 200)
	check(BloomFx.suck_pos(a, b, 0.0).is_equal_approx(a), "starts at the source")
	check(BloomFx.suck_pos(a, b, 1.0).is_equal_approx(b), "ends at the target")
	check(BloomFx.suck_scale(1.0) < BloomFx.suck_scale(0.0), "shrinks on the way")


func test_burst_count_is_monotonic_and_capped() -> void:
	var prev := 0
	for lv in range(1, 11):
		var n := BloomFx.burst_count(lv)
		check(n >= prev and n >= BloomFx.MIN_PETALS and n <= BloomFx.MAX_PETALS, "level %d count" % lv)
		prev = n
	check(BloomFx.MAX_PETALS < Fx.MAX_PARTICLES, "one burst never fills the particle budget")


func test_gold_conditions() -> void:
	check(not BloomFx.is_gold(2, 0, false), "plain low flower is not gold")
	check(BloomFx.is_gold(6, 0, false), "high level")
	check(BloomFx.is_gold(2, 1, false), "variant")
	check(BloomFx.is_gold(2, 0, true), "new book entry")


func test_slot_scale_waits_then_plays() -> void:
	near(BloomFx.slot_scale("bloom", -0.1, false), 0.0, 0.0001, "hidden while the others fly in")
	check(BloomFx.slot_scale("bloom", 0.3, false) > 1.0, "bloom overshoot mid-way")
	check(BloomFx.slot_scale("bloom", 0.3, true) > 0.0, "reduced still pops")
	check(BloomFx.duration("bloom", true) < BloomFx.duration("bloom", false) + 0.0001, "reduced is not longer")


func _screen() -> GardenScreen:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://_test_bloom.json" + ext):
			DirAccess.remove_absolute("user://_test_bloom.json" + ext)
	var gs := GardenScreen.new()
	TestCase.tree.root.add_child(gs)
	var m := MetaService.new("user://_test_bloom.json", func() -> float: return 1000.0)
	m.load_or_new()
	m.profile.seeds = 10
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(m, audio)
	return gs


func test_planting_starts_a_pop_that_ends() -> void:
	EffectsPref.reduced = false
	var gs := _screen()
	gs._tap(0)
	check(gs._anim.has(0), "planting animates the slot")
	check(gs.anim_scale(0) < 1.0, "sprout starts small")
	for k in 40:
		gs._step_anim(0.02)
	check(not gs._anim.has(0), "animation cleans up")
	near(gs.anim_scale(0), 1.0, 0.0001, "back to normal size")
	gs.free()


func test_merge_flies_flowers_then_blooms_and_cleans_up() -> void:
	EffectsPref.reduced = false
	var gs := _screen()
	var g: GardenState = gs.meta.profile.garden
	for i in 3:
		g.slots[i] = {"level": 1, "ready_at": 0.0, "variant": 0}
	gs._selected = [0, 1, 2]
	gs._on_merge()
	check(gs._ghosts.size() == 2, "two flowers fly in")
	check(gs._anim.has(0) and gs.anim_scale(0) == 0.0, "result hidden until they arrive")
	for k in 80:
		gs._step_anim(0.02)
	check(gs._anim.is_empty() and gs._ghosts.is_empty(), "everything cleaned up")
	check(gs._fx._parts.size() <= Fx.MAX_PARTICLES, "particle budget respected")
	gs.free()


func test_reduced_merge_has_no_particles_or_ghosts() -> void:
	var gs := _screen()
	EffectsPref.reduced = true   # after load: loading the profile resets the flag
	var g: GardenState = gs.meta.profile.garden
	for i in 3:
		g.slots[i] = {"level": 1, "ready_at": 0.0, "variant": 0}
	gs._selected = [0, 1, 2]
	gs._on_merge()
	check(gs._ghosts.is_empty(), "no flying flowers")
	for k in 40:
		gs._step_anim(0.02)
	check(gs._fx._parts.is_empty(), "no petals")
	check(gs._anim.is_empty(), "pop finished")
	EffectsPref.reduced = false
	gs.free()
