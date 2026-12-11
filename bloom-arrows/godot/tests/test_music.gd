extends TestCase
## Imported BGM routing: home/garden/result ("calm") -> trellis, in-game ("garden") -> marbles, synth fallback otherwise.


func test_resolve_routes_imported_tracks() -> void:
	eq(Music.resolve("calm"), "trellis", "menus use the imported trellis loop")
	eq(Music.resolve("garden"), "marbles", "gameplay keeps the marbles loop")
	eq(Music.resolve("something_else"), "something_else")


func test_imported_streams_loop() -> void:
	for n in ["trellis", "sunbeams", "marbles"]:
		var s := Music.get_stream(n)
		check(s is AudioStreamWAV, n + " loads as a pre-decoded WAV stream")
		var w := s as AudioStreamWAV
		check(w.loop_mode == AudioStreamWAV.LOOP_FORWARD, n + " loops")
		check(w.loop_begin > 0 and w.loop_begin < w.loop_end, n + " loop begin inside the loop end")
		var secs := float(w.loop_end) / float(w.mix_rate)
		check(absf(secs - s.get_length()) < 0.05, n + " loop end is the end of the file (%.3f vs %.3f)" % [secs, s.get_length()])


func test_track_gain_defined() -> void:
	for n in ["trellis", "sunbeams", "marbles", "garden", "calm"]:
		check(Music.gain_for(n) > 0.0 and Music.gain_for(n) <= 1.0, n)
