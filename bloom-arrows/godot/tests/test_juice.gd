extends TestCase
## Presentation scaling: intensity curve, combo chord, boss stage flag, particle cap.


func test_intensity_is_monotonic_and_bounded() -> void:
	eq(Fx.intensity(3, 0), 0.0)
	eq(Fx.intensity(10, 10), 1.0)
	eq(Fx.intensity(50, 99), 1.0)
	eq(Fx.intensity(0, -4), 0.0)
	var prev := -1.0
	for n in range(3, 14):
		var v := Fx.intensity(n, 0)
		check(v >= prev, "longer path never weaker")
		prev = v
	check(Fx.intensity(5, 6) > Fx.intensity(5, 0), "combo adds strength")


func test_combo_chord_is_longer_than_plain_chime() -> void:
	check(Synth.combo_chime(6).data.size() > Synth.combo_chime(5).data.size(), "combo 8+ adds a third voice")
	check(Synth.combo_chime(20) == Synth.combo_chime(9), "capped")


func test_boss_stages() -> void:
	check(Boss.is_boss(10) and Boss.is_boss(100))
	check(not Boss.is_boss(0) and not Boss.is_boss(15) and not Boss.is_boss(-10))


func test_particle_cap_holds_at_full_intensity() -> void:
	var fx := Fx.new()
	TestCase.tree.root.add_child(fx)
	for i in 40:
		fx.burst(Vector2.ZERO, Color.WHITE, 3 + int(round(Fx.intensity(12, 12) * 4.0)))
	fx.confetti(720.0, 200)
	check(fx._parts.size() <= Fx.MAX_PARTICLES)
	fx.queue_free()
