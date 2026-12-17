class_name CameraRig
extends Node3D

## Fixed-angle follow camera. Yaw and pitch are constants and are re-applied every frame,
## so they cannot drift (the Babylon prototype drifted through ArcRotateCamera.setTarget).

const YAW_DEG := 45.0       # [임시]
const PITCH_DEG := 55.0     # [임시]
const DISTANCE := 14.0      # [임시]
const FOV_DEG := 50.0       # [임시]

var target: Node3D
var camera: Camera3D

func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = FOV_DEG
	camera.current = true
	add_child(camera)
	_apply()

func yaw() -> float:
	return deg_to_rad(YAW_DEG)

func _physics_process(_delta: float) -> void:
	_apply()

func _apply() -> void:
	rotation = Vector3(-deg_to_rad(PITCH_DEG), deg_to_rad(YAW_DEG), 0.0)
	camera.position = Vector3(0.0, 0.0, DISTANCE)
	if target != null:
		global_position = target.global_position
