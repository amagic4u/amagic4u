extends SceneTree
## Bakes every facing of every 3D yard piece into assets/art/y3d_<id>.png (one atlas per piece).
## Needs a real renderer:  xvfb-run -a godot --path godot --rendering-driver opengl3 --resolution 720x1280 -s tools/bake_yard_3d.gd [-- id id ...]
## Rendering is done at twice the frame size and shrunk, which gives clean edges without relying on the phone.

func _init() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var baker := Yard3D.new()
	root.add_child(baker)
	await process_frame
	for id in Yard3D.DIMS.keys():
		if not only.is_empty() and not only.has(id):
			continue
		var fp := Yard3D.frame_px(id)
		var size := Yard3D.atlas_size(id)
		var atlas := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		for phase in Yard3D.phases_of(id):
			for yaw in Yard3D.FRAMES_PER_PHASE:
				var img: Image = await baker.render_image(id, yaw, phase, fp * 2)
				if img == null or img.is_empty():
					push_error("no image for %s %d %d" % [id, yaw, phase])
					quit(1)
					return
				img.convert(Image.FORMAT_RGBA8)
				img.resize(fp, fp, Image.INTERPOLATE_LANCZOS)
				var i: int = phase * Yard3D.FRAMES_PER_PHASE + yaw
				atlas.blit_rect(img, Rect2i(0, 0, fp, fp), Vector2i((i % Yard3D.atlas_cols(id)) * fp, (i / Yard3D.atlas_cols(id)) * fp))
		atlas.save_png("res://assets/art/y3d_%s.png" % id)
		print("baked %s %dx%d" % [id, size.x, size.y])
	quit()
