extends Node3D

## M1 scene: floor, light, cube player, fixed camera, touch stick, build label.
## Everything is built in code so the scene file stays minimal.

var player: Player
var rig: CameraRig
var stick: TouchStick
var label: Label

func _ready() -> void:
	_build_world()
	_build_ui()

func _build_world() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0, -0.5, 0)
	var floor_mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(60, 1, 60)
	floor_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.28, 0.33, 0.30)
	floor_mesh.material_override = floor_mat
	floor_body.add_child(floor_mesh)
	add_child(floor_body)

	# Reference pillars so camera movement is readable on a flat floor.
	for p in [Vector3(6, 0, 6), Vector3(-6, 0, 6), Vector3(6, 0, -6), Vector3(-6, 0, -6), Vector3(0, 0, 10)]:
		add_child(_pillar(p))

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.10, 0.12, 0.16)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.environment = e
	add_child(env)

	player = Player.new()
	var shape := CollisionShape3D.new()
	var capsule := BoxShape3D.new()
	capsule.size = Vector3(0.9, 1.8, 0.9)
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	player.add_child(shape)
	var body := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3(0.9, 1.8, 0.9)
	body.mesh = cube
	body.position = Vector3(0, 0.9, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.55, 0.20)
	body.material_override = mat
	player.add_child(body)
	var nose := MeshInstance3D.new()      # shows facing direction (+Z local)
	var nm := BoxMesh.new()
	nm.size = Vector3(0.3, 0.3, 0.5)
	nose.mesh = nm
	nose.position = Vector3(0, 1.2, 0.6)
	nose.material_override = mat
	player.add_child(nose)
	add_child(player)

	rig = CameraRig.new()
	add_child(rig)
	rig.target = player
	player.camera_yaw = rig.yaw()

func _pillar(pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(1, 3, 1)
	m.mesh = b
	m.position = pos + Vector3(0, 1.5, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.50, 0.70)
	m.material_override = mat
	return m

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	stick = TouchStick.new()
	layer.add_child(stick)
	player.stick = stick
	label = Label.new()
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	var margin := Vector2(24, 16)
	if win.x > 0 and safe.size.x > 0:
		margin.x += maxf(0.0, float(safe.position.x))
	label.position = margin
	label.add_theme_font_size_override("font_size", 22)
	layer.add_child(label)

func _process(_delta: float) -> void:
	label.text = "%s  |  %d FPS  |  Godot %s" % [BuildInfo.BUILD_ID, Engine.get_frames_per_second(), Engine.get_version_info().string]
