class_name NotifyDot
extends Control
## The one "something is waiting" dot: a round warning-colour disc with a white rim, always placed inside its
## parent's top-right corner so it can never stick out of a button. Use NotifyDot.attach everywhere.


## Adds a dot inside `parent`'s top-right corner. `parent.size` must already be set.
static func attach(parent: Control, d: float = 22.0, inset: float = 8.0) -> NotifyDot:
	var dot := NotifyDot.new()
	dot.size = Vector2(d, d)
	dot.position = Vector2(parent.size.x - d - inset, inset)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(dot)
	return dot


func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, size.x * 0.5, Color.WHITE)
	draw_circle(c, size.x * 0.5 - 3.0, Palette.WARN)
