class_name UrgencyEdge
extends Control
## Soft red glow along the screen edges while the stage is about to be lost (few moves or little time left).
## level 0 = off, 1 = warning (slow breathing), 2 = last chance (fast). With reduced effects the glow is static.

const THICK := 120.0

var level := 0:
	set(v):
		level = v
		queue_redraw()
var reduced := false
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if level <= 0:
		return
	_t += delta
	if not reduced:
		queue_redraw()


static func strength(p_level: int, t: float, p_reduced: bool) -> float:
	if p_level <= 0:
		return 0.0
	var base := 0.16 if p_level == 1 else 0.30
	if p_reduced:
		return base
	var speed := 3.2 if p_level == 1 else 6.5
	return base * (0.55 + 0.45 * (0.5 + 0.5 * sin(t * speed)))


func _draw() -> void:
	var a := strength(level, _t, reduced)
	if a <= 0.001:
		return
	var col := Color(0.93, 0.22, 0.12, a)
	var clear := Color(col, 0.0)
	var w := size.x
	var h := size.y
	var t := THICK
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, t), Vector2(0, t)]), PackedColorArray([col, col, clear, clear]))
	draw_polygon(PackedVector2Array([Vector2(0, h), Vector2(w, h), Vector2(w, h - t), Vector2(0, h - t)]), PackedColorArray([col, col, clear, clear]))
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(0, h), Vector2(t, h), Vector2(t, 0)]), PackedColorArray([col, col, clear, clear]))
	draw_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w, h), Vector2(w - t, h), Vector2(w - t, 0)]), PackedColorArray([col, col, clear, clear]))
