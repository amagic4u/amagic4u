extends SceneTree
## godot -s tools/shot_views.gd -- <out.png> [phase]   Standing (top) and walking at one phase (bottom) in all 16 facing directions.

class Sheet:
	extends Node2D
	var phase := 0.0
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 2400, 1000), Color("789F64"))
		for row in 2:
			for i in 16:
				var pk := GardenerRig.set_for(22.5 * i)
				var sc := Vector2(1.45 * (-1.0 if bool(pk["mirror"]) else 1.0), 1.45)
				var base := Transform2D(0.0, sc, 0.0, Vector2(80.0 + 145.0 * i, 470.0 + 480.0 * row))
				GardenerRig.draw(self, base, phase, 0.0, 0, 0.0, 0.0, 1.0, {"wave": 0.0, "droop": 0.0} if row == 0 else {}, String(pk["view"]))

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	await create_timer(0.2).timeout
	var s := Sheet.new()
	if args.size() > 1:
		s.phase = float(args[1])
	root.add_child(s)
	root.size = Vector2i(2400, 1000)
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png(args[0])
	quit()
