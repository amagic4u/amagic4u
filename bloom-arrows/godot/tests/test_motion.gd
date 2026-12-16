extends TestCase
## Motion variety: idle behaviours, portrait motion, butterflies/birds, jelly tile.


func test_next_idle_never_repeats_and_reaches_every_behaviour() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var last := Mascot.Idle.NONE
	var seen := {}
	for i in 300:
		var k := Mascot.next_idle(rng, last, true)
		check(k != last and k != Mascot.Idle.NONE, "step %d differs from the last" % i)
		seen[k] = true
		last = k
	eq(seen.size(), 5, "all five behaviours show up")


func test_idle_motion_starts_and_ends_at_rest() -> void:
	for k in [Mascot.Idle.LOOK, Mascot.Idle.WAVE, Mascot.Idle.STRETCH, Mascot.Idle.WATER, Mascot.Idle.SKIP]:
		var a := Mascot.idle_motion(k, 0.0)
		var b := Mascot.idle_motion(k, Mascot.IDLE_LEN[k])
		near(a["rot"], 0.0, 0.001, "rest at start (%d)" % k)
		near(b["rot"], 0.0, 0.001, "rest at end (%d)" % k)
		near(a["lift"], 0.0, 0.001)
		near(b["lift"], 0.0, 0.001)
		near(a["scale"].y, 1.0, 0.001)
		near(b["scale"].y, 1.0, 0.001)
		var mid := Mascot.idle_motion(k, Mascot.IDLE_LEN[k] * 0.5)
		check(absf(mid["rot"]) > 0.0 or absf(mid["lift"]) > 0.0 or absf(mid["scale"].y - 1.0) > 0.0, "something moves in the middle (%d)" % k)


func test_portrait_motion_calm_vs_urgent() -> void:
	var calm := Gardener.motion(1.7, 0, 0.0)
	var urgent_max := 0.0
	var calm_max := 0.0
	for i in 200:
		var t := i * 0.01
		calm_max = maxf(calm_max, absf(Gardener.motion(t, 0, 0.0)["off"].x))
		urgent_max = maxf(urgent_max, absf(Gardener.motion(t, 2, 0.0)["off"].x))
	check(urgent_max > calm_max + 0.5, "the last move trembles")
	check(Gardener.motion(0.0, 0, 0.5)["off"].y < 0.0, "a cheer lifts the portrait")
	check(calm["scale"].x > 0.97 and calm["scale"].x < 1.03, "breathing stays small")


func test_butterflies_and_bird_stay_near_the_screen() -> void:
	var bd := Backdrop.new()
	bd.vw = 720.0
	bd.vh = 1280.0
	for i in Backdrop.MAX_BUGS:
		bd._bugs.append({"p": Vector2(100 + i * 200, 600), "to": Vector2(300, 500), "ph": 0.0, "col": Color.WHITE, "wait": 0.0})
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	bd._bird_wait = 0.0
	var saw_bird := false
	for i in 3000:
		bd.step_critters(0.033, rng)
		for b in bd._bugs:
			check(b["p"].x > -20.0 and b["p"].x < 740.0 and b["p"].y > 100.0 and b["p"].y < 1300.0, "butterfly stays on screen")
		if not bd._bird.is_empty():
			saw_bird = true
			check(bd._bird["p"].y < 400.0, "the bird flies high")
	check(saw_bird, "a bird crossed")
	bd.free()


func test_tile_wiggle_curve() -> void:
	near(BoardView.wiggle_factors(0.0).x, 1.0, 0.001)
	near(BoardView.wiggle_factors(BoardView.WIGGLE_LEN).x, 1.0, 0.001, "ends at rest")
	var peak := 0.0
	for i in 70:
		peak = maxf(peak, absf(BoardView.wiggle_factors(i * 0.01).x - 1.0))
	check(peak > 0.04 and peak < 0.13, "a visible but small squash")


func test_portrait_mood_and_texture_fallback() -> void:
	eq(Gardener.mood_name(0, 0.0), "idle")
	eq(Gardener.mood_name(0, 0.5), "cheer")
	eq(Gardener.mood_name(1, 0.5), "worried")
	eq(Gardener.mood_name(2, 0.0), "worried")
	var base := ArtLib.tex("hud_portrait")
	if base != null:
		check(Gardener.portrait_texture("worried") != null, "falls back to the single portrait")


func test_watering_needs_a_target() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 200:
		check(Mascot.next_idle(rng, Mascot.Idle.NONE, false) != Mascot.Idle.WATER, "no flowers -> no watering")


func test_water_trip_walks_pours_and_returns() -> void:
	var d := -150.0
	var a := Mascot.water_trip(0.0, d)
	var end := Mascot.water_trip(Mascot.IDLE_LEN[Mascot.Idle.WATER], d)
	near(a["dx"], 0.0, 0.001, "starts at home")
	near(end["dx"], 0.0, 0.001, "ends at home")
	var pour := Mascot.water_trip(Mascot.TRIP_TURN + Mascot.TRIP_OUT + 0.5, d)
	near(pour["dx"], d, 0.001, "stands at the flowers while pouring")
	eq(pour["pose"], "water", "pours there")
	check(pour["flip"], "faces the flowers (left)")
	var walking := Mascot.water_trip(0.8, d)
	eq(walking["pose"], "", "walks with the normal picture")
	check(float(walking["dx"]) < 0.0 and float(walking["dx"]) > d, "on the way out")
	var back := Mascot.water_trip(Mascot.TRIP_TURN + Mascot.TRIP_OUT + Mascot.TRIP_POUR + 0.6, d)
	check(not back["flip"], "faces home on the way back")
	var prev := 0.0
	for i in 600:
		var x := float(Mascot.water_trip(float(i) * 0.01, d)["dx"])
		check(absf(x - prev) < 6.0, "no jumps at %d" % i)
		prev = x
	eq(Mascot.IDLE_LEN[Mascot.Idle.WATER], Mascot.TRIP_TURN + Mascot.TRIP_OUT + Mascot.TRIP_POUR + Mascot.TRIP_BACK + 0.15, "legs add up to the length")
