extends TestCase


func test_hitch_records_only_long_frames() -> void:
	Hitch.count = 0
	Hitch.recent.clear()
	Trace.enabled = false
	Hitch.feed(0.016, 1.0)
	eq(Hitch.count, 0)
	Hitch.feed(0.2, 12.5)
	eq(Hitch.count, 1)
	eq(Hitch.recent[0], "12.5s:200ms")
	for i in 10:
		Hitch.feed(0.1, 20.0 + i)
	check(Hitch.recent.size() <= Hitch.KEEP, "keeps only the latest few")
	check(Hitch.summary().begins_with("hitch 11"), Hitch.summary())
	Trace.enabled = true
	Hitch.count = 0
	Hitch.recent.clear()
