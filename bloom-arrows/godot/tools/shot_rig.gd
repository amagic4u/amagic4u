extends SceneTree
## godot -s tools/shot_rig.gd -- <out.png> [side|front|back]   The jointed gardener at eight walking phases side by side (visual review).

class Sheet:
	extends Node2D
	var view := "side"
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 2000, 520), Color("789F64"))
		for i in 8:
			var base := Transform2D(0.0, Vector2(1.5, 1.5), 0.0, Vector2(130.0 + 240.0 * i, 470.0))
			GardenerRig.draw(self, base, TAU * float(i) / 8.0, 0.0, 0, 0.0, 0.0, 1.0, {}, view)

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await create_timer(0.2).timeout
	var s := Sheet.new()
	if OS.get_cmdline_user_args().size() > 1:
		s.view = OS.get_cmdline_user_args()[1]
	root.add_child(s)
	root.size = Vector2i(2000, 520)
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png(out)
	quit()
