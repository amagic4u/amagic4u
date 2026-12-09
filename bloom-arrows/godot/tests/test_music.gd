extends TestCase
## Imported BGM routing: home/garden/result ("calm") -> sunbeams, in-game ("garden") -> marbles, synth fallback otherwise.


func test_resolve_routes_imported_tracks() -> void:
	eq(Music.resolve("calm"), "sunbeams", "menus use the imported sunbeams loop")
	eq(Music.resolve("garden"), "marbles", "gameplay keeps the marbles loop")
	eq(Music.resolve("something_else"), "something_else")


func test_imported_streams_loop() -> void:
	for n in ["sunbeams", "marbles"]:
		var s := Music.get_stream(n)
		check(s is AudioStreamOggVorbis, n + " loads as Ogg Vorbis")
		check(s.loop, n + " loops")
		check(s.loop_offset > 0.0 and s.loop_offset < s.get_length(), n + " loop offset inside the file")


func test_track_gain_defined() -> void:
	for n in ["sunbeams", "marbles", "garden", "calm"]:
		check(Music.gain_for(n) > 0.0 and Music.gain_for(n) <= 1.0, n)
