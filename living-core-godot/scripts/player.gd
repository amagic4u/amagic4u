class_name Player
extends CharacterBody3D

## M1 player: moves relative to the fixed camera yaw. Aim policy arrives in M2.

const SPEED := 5.0          # m/s [임시]
const TURN_RATE := 14.0     # rad/s toward move direction [임시]

var camera_yaw := 0.0
var stick: TouchStick
var test_input := Vector2.ZERO     # set by tests; overrides other input when non-zero
var facing_yaw := 0.0

func move_vector() -> Vector2:
	if test_input != Vector2.ZERO:
		return test_input
	var v := Vector2.ZERO
	if stick != null:
		v = stick.value
	if v == Vector2.ZERO:
		v = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	return v

## Screen-space input (x right, y down) to world XZ, relative to the camera yaw.
static func input_to_world(v: Vector2, yaw: float) -> Vector3:
	var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	return right * v.x + fwd * (-v.y)

func _physics_process(delta: float) -> void:
	var w := input_to_world(move_vector(), camera_yaw)
	velocity.x = w.x * SPEED
	velocity.z = w.z * SPEED
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	if w.length() > 0.01:
		var target_yaw := atan2(w.x, w.z)
		facing_yaw = lerp_angle(facing_yaw, target_yaw, clampf(TURN_RATE * delta, 0.0, 1.0))
		rotation.y = facing_yaw
