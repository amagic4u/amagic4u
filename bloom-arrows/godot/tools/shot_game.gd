extends SceneTree
## godot -s tools/shot_game.gd -- <stage> <out.png> [play|pause|result]
## Renders the real GameScreen; "play" previews a valid path found by the greedy bot.

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var stage := int(a[0])
	var out: String = a[1]
	var mode: String = a[2] if a.size() > 2 else ""
	await process_frame   # let the window reach its real size before Layout is computed
	await process_frame
	var audio := GameAudio.new()
	root.add_child(audio)
	var gs := GameScreen.new()
	root.add_child(gs)
	gs.start(LevelLoader.load_stage(stage)["level"], audio)
	await process_frame
	if mode == "play":
		var p: Array = GreedyBot.choose_path(gs.session, gs.rng)
		var cl: Array[Vector2i] = []
		for c in p:
			cl.append(c)
		gs.view.set_path(cl)
	elif mode == "commit":
		for n in 3:
			var q: Array = GreedyBot.choose_path(gs.session, gs.rng)
			var typed: Array[Vector2i] = []
			for c in q:
				typed.append(c)
			gs._path = typed
			gs._commit()
			await process_frame
		print("moves_left=", gs.session.moves_left, " score=", gs.session.score)
	elif mode == "pause":
		gs._on_pause()
	elif mode == "result":
		gs._show_result(true)
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(out)
	print("saved ", out)
	quit(0)
