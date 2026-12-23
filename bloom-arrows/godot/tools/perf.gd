extends SceneTree
## Draw calls and picture memory of the main screens (needs a window; use a throwaway save folder):
## XDG_DATA_HOME=/tmp/x xvfb-run -a godot --path godot --rendering-driver opengl3 --resolution 720x1280 -s tools/perf.gd
## Goal: at most 200 draw calls. New drawings with more than a few shapes collect them in an Ink (src/ui/ink.gd); a frame rate measured without
## a graphics chip says nothing about a phone (compressed pictures are unpacked by the processor there).
func _m(tag: String) -> void:
	var dc := 0.0; var pt := 0.0; var pr := 0.0
	for i in 20:
		await process_frame
		dc = maxf(dc, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)); pt += Performance.get_monitor(Performance.TIME_PROCESS)
		pr = maxf(pr, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("PERF %-14s draw %4d prim %6d nodes %4d video %.0fMB tex %.0fMB" % [tag, dc, pr, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6])
func _tex(tag: String) -> void:
	var by := {}
	for n in ArtLib._cache:
		var t = ArtLib._cache[n]
		if t == null: continue
		var k: String = str(n).rstrip("0123456789").get_slice("_", 0)
		var img: Image = t.get_image()
		var b := img.get_data_size() if img != null else 0
		if not by.has(k): by[k] = [0, 0, "%dx%d" % [t.get_width(), t.get_height()], img.get_format() if img else -1, img.has_mipmaps() if img else false]
		by[k][0] += b; by[k][1] += 1
	var ks := by.keys(); ks.sort_custom(func(a, b): return by[a][0] > by[b][0])
	var tot := 0
	for k in ks: tot += by[k][0]
	print("  TEX %s ArtLib total %.0fMB in %d" % [tag, tot / 1e6, ArtLib._cache.size()])
	for k in ks.slice(0, 12): print("  TEX %s %-16s %6.1fMB x%d e.g. %s fmt %d mip %s" % [tag, k, by[k][0] / 1e6, by[k][1], by[k][2], by[k][3], by[k][4]])
func _init() -> void:
	await process_frame
	var main = load("res://src/screens/main.gd").new()
	root.add_child(main)
	for i in 900:
		await process_frame
		if main.meta != null and main._screen != null: break
	if main._intro != null: main._intro.queue_free()
	var m = main.meta
	for k in Tips.TIPS.keys(): m.profile.seen_tips[k] = true
	m.profile.highest_cleared = 60; m.profile.garden.best_level = 10; m.profile.secret["best"] = 100; m.profile.seeds = 50
	main._show_home()
	await create_timer(1.0).timeout
	await _m("home"); _tex("home")
	main._start_game_now(45); await create_timer(5.0).timeout; await _m("stage45")
	main._start_secret(3); await create_timer(5.0).timeout; await _m("dream1")
	for i in 12: m.profile.garden.plant(i, 0.0, true)
	main._show_garden_now(); await create_timer(1.5).timeout; await _m("garden")
	for it in Yard.ITEMS:
		m.yard()["items"].append(it["id"]); m.yard_place(it["id"])
	main._show_yard(); await create_timer(3.0).timeout; await _m("yard all"); _tex("yard")
	main._show_home(); await create_timer(2.0).timeout; await _m("home again")
	quit()
