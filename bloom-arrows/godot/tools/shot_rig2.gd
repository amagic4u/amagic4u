extends SceneTree
## godot -s tools/shot_rig2.gd -- <out.png>   The idle picture next to the jointed body, same size (head size check).

class Sheet:
	extends Node2D
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1200, 640), Color("789F64"))
		var idle := ArtLib.tex("gardener_idle")
		draw_texture(idle, Vector2(40, 60))
		var base := Transform2D(0.0, Vector2(2.24, 2.24), 0.0, Vector2(700.0, 580.0))
		GardenerRig.draw(self, base, 0.6)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var turn := ArtLib.tex("gardener_turn_34")
		draw_texture(turn, Vector2(790, 60))

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await create_timer(0.2).timeout
	var s := Sheet.new()
	root.add_child(s)
	root.size = Vector2i(1200, 640)
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png(out)
	quit()
