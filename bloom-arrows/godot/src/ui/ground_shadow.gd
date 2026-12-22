class_name GroundShadow
extends Control
## Soft contact shadow under a standing character so she reads as planted on the ground, not floating.
## Position = the feet's centre point; `radius` = half the shadow width.

var radius := 120.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for i in 5:   # stacked ellipses fake a soft edge without a shader; the inner ones are darker, so the soles sit in a dark core and read as touching the ground
		var k := 1.0 - float(i) * 0.17
		var pts := PackedVector2Array()
		for a in 28:
			var ang := TAU * float(a) / 28.0
			pts.append(Vector2(cos(ang) * radius * k, sin(ang) * radius * 0.2 * k))
		draw_colored_polygon(pts, Color(0.10, 0.07, 0.03, 0.17))
