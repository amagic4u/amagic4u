extends SceneTree
## xvfb-run -a godot --path godot --rendering-driver opengl3 -s tools/screenshot.gd -- <stage> <out.png> [pathlen]
## Renders a stage's board with a sample path and saves a PNG for visual review.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var stage := int(args[0]) if args.size() > 0 else 1
	var out := args[1] if args.size() > 1 else "/tmp/shot.png"
	var plen := int(args[2]) if args.size() > 2 else 0
	var res := LevelLoader.load_stage(stage)
	var lv: LevelDef = res["level"]
	var board := lv.build_board()
	root.size = Vector2i(720, 1280)
	var bg := ColorRect.new()
	bg.color = Palette.BG
	bg.size = Vector2(720, 1280)
	root.add_child(bg)
	var view := BoardView.new()
	root.add_child(view)
	view.setup(board, Vector2(24, 300), 672.0)
	if plen > 0:
		var p: Array[Vector2i] = []
		var cur := Vector2i(0, 0)
		for i in plen:
			p.append(cur)
			cur += Vector2i(1, 0) if cur.x < board.width - 1 and i % 3 != 2 else Vector2i(0, 1)
		view.set_path(p)
	await process_frame
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("saved ", out, " ", img.get_size())
	quit(0)
