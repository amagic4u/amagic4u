extends SceneTree
## godot -s tools/shot_boot.gd -- <out_prefix>   Runs the real main scene and saves frames during boot and after it (fresh profile).

func _init() -> void:
	var prefix: String = OS.get_cmdline_user_args()[0]
	if FileAccess.file_exists("user://bloom_save.json"):
		DirAccess.remove_absolute("user://bloom_save.json")
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var t0 := Time.get_ticks_msec()
	var marks := [0.05, 0.3, 1.2, 3.0]
	for m in marks:
		while (Time.get_ticks_msec() - t0) / 1000.0 < m:
			await process_frame
		root.get_texture().get_image().save_png("%s_%d.png" % [prefix, int(m * 1000)])
	print("boot frames saved")
	quit()
