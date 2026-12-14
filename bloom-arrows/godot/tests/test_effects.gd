extends TestCase
## Effects bundle: cascade timing, per-colour step sounds, new sfx, particle caps.


func test_cascade_delays_capped_and_monotonic() -> void:
	for n in [1, 3, 8, 20, 60]:
		var d := Cascade.delays(n, false)
		check(d.size() == n, "size %d" % n)
		check(d[0] == 0.0, "first tile starts at once")
		check(d[n - 1] <= Cascade.MAX_TOTAL + 0.0001, "total %f within cap for %d" % [d[n - 1], n])
		for i in range(1, n):
			check(d[i] >= d[i - 1], "monotonic")


func test_cascade_reduced_is_instant() -> void:
	var d := Cascade.delays(10, true)
	for x in d:
		check(x == 0.0, "reduced means no stagger")
	check(Cascade.delays(0, false).is_empty(), "empty for zero")


func test_step_sounds_differ_per_colour() -> void:
	var sigs := {}
	for c in 5:
		var s := Synth.step_c(3, c)
		check(s.data.size() > 100, "colour %d has audio" % c)
		var sig := hash(s.data)
		check(not sigs.has(sig), "colour %d timbre distinct" % c)
		sigs[sig] = true
	check(Synth.step_c(3, -1) == Synth.step(3), "no colour falls back to plain step")
	check(Synth.step_c(3, 7) == Synth.step_c(3, 2), "colour id wraps like the palette")


func test_new_sfx_exist_and_do_not_clip_silent() -> void:
	for name in ["boom", "sweep", "crack"]:
		var s := Synth.get_sfx(name)
		check(s.data.size() > 400, name + " has data")
		var peak := 0
		for i in s.data.size() / 2:
			var v := s.data[i * 2] | (s.data[i * 2 + 1] << 8)
			if v >= 32768:
				v -= 65536
			peak = maxi(peak, absi(v))
		check(peak > 2000, "%s audible (peak %d)" % [name, peak])


func test_fx_caps_hold_under_spam() -> void:
	var fx := Fx.new()
	fx._font = ThemeDB.fallback_font
	for i in 80:
		fx.burst(Vector2(100, 100), Color.RED, 9, 260.0, i % 4)
		fx.ring(Vector2(50, 50), Color.WHITE)
		fx.float_text(Vector2(10, 10), "x", Color.WHITE)
	check(fx._parts.size() <= Fx.MAX_PARTICLES, "particles %d" % fx._parts.size())
	check(fx._rings.size() <= Fx.MAX_RINGS, "rings")
	check(fx._texts.size() <= Fx.MAX_TEXTS, "texts")
	fx.free()


func test_warm_up_builds_every_step_tone_ahead_of_the_drag() -> void:
	Synth.warm_reset()
	var n := 0
	while Synth.warm_next():
		n += 1
	check(n == Synth.warm_total(), "built %d of %d" % [n, Synth.warm_total()])
	check(Synth.warm_done(), "warm-up finished")
	check(not Synth.warm_next(), "nothing left to build")
	for c in 5:
		for k in 12:
			check(Synth._cache.has("step%dc%d" % [k, c]), "step %d colour %d cached" % [k, c])
	check(Synth.step_c(4, 2) == Synth.step_c(4, 2), "cache hit returns the same stream")


func test_drag_sounds_write_no_trace_lines() -> void:
	var a := GameAudio.new()
	a.vibration_on = true
	var was := Trace.enabled
	Trace.enabled = true
	var before := Trace.count
	for i in 20:
		a.play_step(i % 12, i % 5)
		a.haptic(8)
	check(Trace.count == before, "per-step sound/haptic must not touch the trace file")
	Trace.enabled = was
	a.free()


func test_candidate_pulse_redraws_at_half_rate() -> void:
	check(BoardView.needs_full_rate(true, 0.0), "animating tiles redraw every frame")
	check(not BoardView.needs_full_rate(false, 0.016), "pulse only: skip a 60 fps frame")
	check(BoardView.needs_full_rate(false, 0.034), "pulse only: redraw once 33 ms passed")
