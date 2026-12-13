extends SceneTree
## godot --path . --rendering-driver opengl3 -s tools/bench_board.gd -- <stage>   (use xvfb-run)
## Redraws the board 120 frames with an active path and prints the average frame time + script time.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var stage := int(a[0]) if a.size() > 0 else 30
	var audio := GameAudio.new()
	root.add_child(audio)
	var meta := MetaService.new("user://_bench_save.json", func() -> float: return 1_800_000_000.0)
	meta.load_or_new()
	for k in Tips.TIPS.keys():
		meta.profile.seen_tips[k] = true
	meta.profile.seen_tips["combo"] = true
	meta.profile.seen_tips["mission"] = true
	var gb := GameScreen.new()
	root.add_child(gb)
	gb.start(LevelLoader.load_stage(stage)["level"], audio, meta)
	await create_timer(0.5).timeout
	var cells: Array[Vector2i] = [Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4)]
	gb.view.set_path(cells)
	var t0 := Time.get_ticks_usec()
	var script0 := Performance.get_monitor(Performance.TIME_PROCESS)
	var frames := 120
	var script_sum := 0.0
	for i in frames:
		await process_frame
		script_sum += Performance.get_monitor(Performance.TIME_PROCESS)
	var dt := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	print("BENCH stage %d: frame %.2f ms, process %.2f ms, draw calls %d" % [stage, dt, script_sum / frames * 1000.0, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))])
	quit()
