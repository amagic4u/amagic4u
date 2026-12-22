extends SceneTree
## godot -s tools/shot_juice.gd -- <out_dir>: the 3-2-1 count, the four score tiers and the walking dust, as pictures for visual review.

func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await process_frame
	await process_frame
	Loc.set_pref("ko")
	var audio := GameAudio.new()
	audio.sound_on = false
	root.add_child(audio)
	var gs := GameScreen.new()
	root.add_child(gs)
	gs.start(LevelLoader.load_stage(20)["level"], audio)
	gs.set_process(false)
	for t in [0.2, 1.3, 1.8]:
		gs._count._t = t
		gs._count.queue_redraw()
		await _grab("%s/count_%d.png" % [out, int(t * 10)])
	gs._count.skip()
	await process_frame
	for tier in 4:
		gs.set_process(true)
		gs.fx.clear_all()
		var at := gs.view.cell_center(Vector2i(3, 4))
		for i in 3 + tier * 2:
			gs.fx.burst(gs.view.cell_center(Vector2i(i % 6, 3 + i / 6)), Palette.tile_color(1), Fx.petals_per_tile(3 + tier * 2, tier), 260.0 + 40.0 * tier)
		gs.fx.float_text(at - Vector2(0, 40), "+%d" % [30, 80, 150, 240][tier], GameScreen._score_color(tier), Fx.TIER_TEXT[tier])
		gs._score_show(tier, 0.0, at, Palette.tile_color(1), tier >= 2)
		await create_timer(0.28).timeout
		await _grab("%s/tier_%d.png" % [out, tier])
	gs.queue_free()
	var bg := ColorRect.new()
	bg.color = Color("8FB36B")
	bg.size = Vector2(720, 1280)
	root.add_child(bg)
	var m := Mascot.new()
	m.position = Vector2(150, 400)
	m.scale = Vector2(1.4, 1.4)
	root.add_child(m)
	m.water_provider = func() -> Vector2: return Vector2(430, 60)
	m._idle = Mascot.Idle.WATER
	m._idle_t = 0.0
	m._trip_to = Vector2(430, 60)
	for i in 4:
		await create_timer(0.35).timeout
		await _grab("%s/walk_%d.png" % [out, i])
	quit()
