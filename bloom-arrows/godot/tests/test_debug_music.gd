extends TestCase
## TEMPORARY: the A/B/C music diagnostic returns a stream for each choice.


func test_debug_play_streams() -> void:
	var a := GameAudio.new()
	for w in ["A", "B", "C"]:
		var s := a.debug_play(w)
		check(s != null, "stream for " + w)
	a.free()
