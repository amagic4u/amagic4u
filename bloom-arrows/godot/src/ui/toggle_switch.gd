class_name ToggleSwitch
extends Control
## Code-drawn on/off pill switch: green with the knob on the right when ON, grey with the knob on the left when OFF.
## Purely visual; the owner decides what a tap does (the settings row calls `set_on`).

const SIZE_PX := Vector2(110, 56)
const ON_COLOR := Color("5FA55A")
const ON_EDGE := Color("3E7A3B")
const OFF_COLOR := Color("B9B2A2")
const OFF_EDGE := Color("8F8878")

var on := false


func _init() -> void:
	custom_minimum_size = SIZE_PX
	size = SIZE_PX
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_on(value: bool) -> void:
	on = value
	queue_redraw()


func knob_center() -> Vector2:
	var r := SIZE_PX.y * 0.5
	return Vector2(SIZE_PX.x - r if on else r, r)


func _draw() -> void:
	var r := SIZE_PX.y * 0.5
	var fill := ON_COLOR if on else OFF_COLOR
	var edge := ON_EDGE if on else OFF_EDGE
	# Pill = two end circles plus a middle rectangle.
	draw_circle(Vector2(r, r), r, edge)
	draw_circle(Vector2(SIZE_PX.x - r, r), r, edge)
	draw_rect(Rect2(r, 0, SIZE_PX.x - 2.0 * r, SIZE_PX.y), edge)
	var i := 4.0
	draw_circle(Vector2(r, r), r - i, fill)
	draw_circle(Vector2(SIZE_PX.x - r, r), r - i, fill)
	draw_rect(Rect2(r, i, SIZE_PX.x - 2.0 * r, SIZE_PX.y - 2.0 * i), fill)
	var kc := knob_center()
	draw_circle(kc + Vector2(0, 2), r - 8.0, Color(0, 0, 0, 0.18))
	draw_circle(kc, r - 8.0, Palette.PAPER)
