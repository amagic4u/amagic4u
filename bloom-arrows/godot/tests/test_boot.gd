extends TestCase
## Boot loading: asset list is complete, progress reaches 1.0, loaded art lands in ArtLib's cache.


func test_asset_paths_cover_art_and_music() -> void:
	var paths := Preloader.asset_paths()
	check(paths.size() > 40, "art png count %d" % paths.size())
	check("res://assets/art/bg_full.png" in paths, "background listed")
	check("res://assets/audio/bgm_marbles.wav" in paths, "marbles listed")
	var seen := {}
	for p in paths:
		check(not seen.has(p), "duplicate " + p)
		seen[p] = true
		check(ResourceLoader.exists(p), "missing " + p)


func test_preloader_reaches_full_progress_and_primes_cache() -> void:
	ArtLib.clear_cache()
	var pre := Preloader.new()
	pre.start()
	var t0 := Time.get_ticks_msec()
	var v := 0.0
	while v < 1.0 and Time.get_ticks_msec() - t0 < 30000:
		v = pre.poll()
		OS.delay_msec(10)
	check(v >= 1.0, "progress reached %f" % v)
	check(pre.is_done(), "all tasks done")
	check(ArtLib.has("bg_full"), "bg_full cached")


func test_loading_view_progress_is_clamped() -> void:
	var lv := LoadingView.new()
	lv.set_progress(1.7, "x")
	eq(lv.progress(), 1.0)
	lv.set_progress(-1.0)
	eq(lv.progress(), 0.0)
	lv.free()
