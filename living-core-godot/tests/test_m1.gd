extends SceneTree

## Headless logic test for M1. Run: godot --headless --path . -s tests/test_m1.gd
## Exit code 0 = all checks passed.

var fails := 0

func check(name: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("  " + detail if detail != "" else ""))
	if not ok:
		fails += 1

func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	var player: Player = main.player
	var rig: CameraRig = main.rig
	var yaw := rig.yaw()

	# 1. Screen-up stick moves away from the camera (camera forward on XZ).
	var up := Player.input_to_world(Vector2(0, -1), yaw)
	var cam_fwd := (-rig.camera.global_transform.basis.z)
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()
	check("stick up equals camera forward", up.distance_to(cam_fwd) < 1e-4, str(up) + " vs " + str(cam_fwd))

	# 2. Stick right is perpendicular and to the camera right.
	var rt := Player.input_to_world(Vector2(1, 0), yaw)
	var cam_right := rig.camera.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()
	check("stick right equals camera right", rt.distance_to(cam_right) < 1e-4, str(rt) + " vs " + str(cam_right))

	# 3. Movement speed and direction over 60 physics ticks (1 s).
	var start := player.global_position
	player.test_input = Vector2(0, -1)
	for i in 60:
		await physics_frame
	var moved := player.global_position - start
	moved.y = 0.0
	check("moves along camera forward", moved.normalized().distance_to(cam_fwd) < 0.02, str(moved))
	check("speed near 5 m/s", absf(moved.length() - Player.SPEED) < 0.3, "len=%.3f" % moved.length())

	# 4. Camera yaw/pitch constant while moving (no drift).
	var e0 := rig.global_transform.basis.get_euler()
	player.test_input = Vector2(1, 0)
	for i in 120:
		await physics_frame
	var e1 := rig.global_transform.basis.get_euler()
	check("camera rotation constant", e0.distance_to(e1) < 1e-5, str(e0) + " -> " + str(e1))
	check("camera follows player", rig.global_position.distance_to(player.global_position) < 0.01)

	# 5. Zero input stops the player.
	player.test_input = Vector2.ZERO
	await physics_frame
	await physics_frame
	var p0 := player.global_position
	for i in 10:
		await physics_frame
	check("stops with no input", player.global_position.distance_to(p0) < 1e-3)

	# 6. Player stays on the floor.
	check("on floor height", absf(player.global_position.y) < 0.05, "y=%.3f" % player.global_position.y)

	print("RESULT fails=%d" % fails)
	quit(fails)
