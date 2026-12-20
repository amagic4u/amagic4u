extends SceneTree
## godot -s tools/shot_turntable.gd -- <out.png>   The 16 directions of the turntable next to the jointed body standing (size check).

class Sheet:
	extends Node2D
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 2400, 700), Color("789F64"))
		var base0 := Transform2D(0.0, Vector2(1.5, 1.5), 0.0, Vector2(100.0, 640.0))
		GardenerRig.draw(self, base0, 0.0, 0.0, 0, 0.0, 0.0, 1.0, {"wave": 0.0, "droop": 0.0}, "front")
		for i in 16:
			var base := Transform2D(0.0, Vector2(1.5, 1.5), 0.0, Vector2(250.0 + 135.0 * i, 640.0))
			Turntable.draw(self, base, Turntable.STEP_DEG * i)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_line(Vector2(0, 640), Vector2(2400, 640), Color(1, 0, 0, 0.6), 1.0)

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await create_timer(0.2).timeout
	var s := Sheet.new()
	root.add_child(s)
	root.size = Vector2i(2400, 700)
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png(out)
	quit()
