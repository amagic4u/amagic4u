class_name GroundShadow
extends Control
## Soft contact shadow under a standing character so she reads as planted on the ground, not floating.
## Position = the feet's centre point; `radius` = half the shadow width.

var radius := 120.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for i in 4:   # stacked ellipses fake a soft edge without a shader
		var k := 1.0 - float(i) * 0.18
		var pts := PackedVector2Array()
		for a in 28:
			var ang := TAU * float(a) / 28.0
			pts.append(Vector2(cos(ang) * radius * k, sin(ang) * radius * 0.2 * k))
		draw_colored_polygon(pts, Color(0.12, 0.09, 0.04, 0.10))
