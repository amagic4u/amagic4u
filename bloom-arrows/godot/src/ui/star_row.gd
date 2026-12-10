class_name StarRow
extends RefCounted
## Five-point stars drawn in code (the UI font may lack star glyphs): `filled` of `total` are lit.


static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var rr := r if k % 2 == 0 else r * 0.45
		var a := -PI * 0.5 + TAU * float(k) / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)


## Draws the row with its left edge at `left` and its vertical centre at `cy`. Returns the row width.
static func draw(ci: CanvasItem, left: float, cy: float, filled: int, total: int, r: float, on: Color = Color("F2B01E"), off: Color = Color(0.45, 0.38, 0.3, 0.28)) -> float:
	var step := r * 2.2
	for i in total:
		star(ci, Vector2(left + r + step * float(i), cy), r, on if i < filled else off)
	return step * float(total)
