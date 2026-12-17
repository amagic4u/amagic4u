class_name TouchStick
extends Control

## Virtual stick (left half of the screen, floating). Reads touch events only.
## value: Vector2 in [-1, 1]; screen up is negative y.

const RADIUS := 110.0       # px in viewport units [임시]
const DEADZONE := 0.12      # [임시]

var value := Vector2.ZERO
var _index := -1
var _origin := Vector2.ZERO
var _pos := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _index == -1 and event.position.x < get_viewport_rect().size.x * 0.5:
			_index = event.index
			_origin = event.position
			_pos = event.position
			_update()
		elif not event.pressed and event.index == _index:
			_reset()
	elif event is InputEventScreenDrag and event.index == _index:
		_pos = event.position
		_update()

func _update() -> void:
	var d := _pos - _origin
	var v := d / RADIUS
	if v.length() > 1.0:
		v = v.normalized()
	value = Vector2.ZERO if v.length() < DEADZONE else v
	queue_redraw()

func _reset() -> void:
	_index = -1
	value = Vector2.ZERO
	queue_redraw()

func _draw() -> void:
	if _index == -1:
		return
	var o := _origin
	var k := _origin + (_pos - _origin).limit_length(RADIUS)
	draw_circle(o, RADIUS, Color(1, 1, 1, 0.12))
	draw_arc(o, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 3.0)
	draw_circle(k, 38.0, Color(1, 1, 1, 0.55))
