extends TestCase
## Presentation scaling: intensity curve, combo chord, boss stage flag, particle cap.


func test_the_show_grows_with_the_points_of_a_move() -> void:
	for pair in [[0, 0], [30, 0], [59, 0], [60, 1], [119, 1], [120, 2], [199, 2], [200, 3], [999, 3]]:
		eq(Fx.score_tier(pair[0]), pair[1], "%d points" % pair[0])
	for table in [Fx.TIER_PETALS, Fx.TIER_BUDGET, Fx.TIER_ORBS, Fx.TIER_SHAKE, Fx.TIER_ZOOM, Fx.TIER_HOLD, Fx.TIER_HAPTIC, Fx.TIER_TEXT]:
		eq((table as Array).size(), Fx.SCORE_TIERS.size() + 1)
		for i in range(1, (table as Array).size()):
			check(table[i] >= table[i - 1], "a higher tier is never weaker")


func test_the_biggest_move_fits_the_particle_budget() -> void:
	for tier in 4:
		for tiles in range(3, 43):
			var petals := tiles * Fx.petals_per_tile(tiles, tier)
			check(petals + ceili(tiles / 2.0) + 36 <= Fx.MAX_PARTICLES + 6, "tier %d, %d tiles: %d petals" % [tier, tiles, petals])


func test_lights_land_once_and_everything_ends() -> void:
	var fx := Fx.new()
	TestCase.tree.root.add_child(fx)
	var hits := [0]
	fx.fly(Vector2(10, 10), Vector2(300, 20), Color.WHITE, 10, func(): hits[0] += 1)
	fx.fly(Vector2(10, 10), Vector2(300, 20), Color.WHITE, 10)
	check(fx._flies.size() <= Fx.MAX_FLIES)
	fx.bloom(Vector2.ZERO, Color.WHITE, 100.0)
	for i in 60:
		fx._process(0.05)
	eq(hits[0], 1, "the score is bumped once per move")
	check(not fx.is_busy())
	check(Fx.fly_pos(Vector2.ZERO, Vector2(5, 9), Vector2(30, 4), 1.0).is_equal_approx(Vector2(30, 4)))
	fx.free()


func test_countdown_beats_once_each_and_ends() -> void:
	eq([Countdown.number_at(0.0), Countdown.number_at(0.6), Countdown.number_at(1.2), Countdown.number_at(1.7), Countdown.number_at(9.0)], [3, 2, 1, 0, -1])
	check(Countdown.TOTAL <= 2.5, "short enough to see on every stage")
	var c := Countdown.new()
	var beats: Array = []
	var ends := [0]
	c.beat.connect(func(n): beats.append(n))
	c.finished.connect(func(): ends[0] += 1)
	for i in 80:
		c.advance(0.05)
	eq(beats, [3, 2, 1, 0])
	eq(ends[0], 1)
	c.skip()
	eq(ends[0], 1, "it ends only once")
	c.free()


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
		fx.burst(Vector2.ZERO, Color.WHITE, Fx.petals_per_tile(3, 3))
	fx.confetti(720.0, 200)
	check(fx._parts.size() <= Fx.MAX_PARTICLES)
	fx.queue_free()
