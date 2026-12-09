class_name Gardener
extends Node2D
## Round gardener portrait (straw hat, braids) for the HUD, drawn in code. Origin is the portrait centre.

const R := 46.0


func _draw() -> void:
	var art := ArtLib.tex("hud_portrait")
	if art != null:
		var k := 2.0 * (R + 14.0) / maxf(art.get_width(), art.get_height())
		var sz := Vector2(art.get_width(), art.get_height()) * k
		draw_texture_rect(art, Rect2(-sz * 0.5, sz), false)
		return
	draw_circle(Vector2.ZERO, R + 5, Color(0, 0, 0, 0.2))
	draw_circle(Vector2.ZERO, R + 3, Palette.PAPER)
	draw_circle(Vector2.ZERO, R, Color("BFE3A8"))
	# braids and hair
	draw_circle(Vector2(-30, 16), 11, Color("6B4430"))
	draw_circle(Vector2(30, 16), 11, Color("6B4430"))
		# shoulders / overalls
	draw_colored_polygon(_shoulders(), Color("4F86C6"))
	# face
	draw_circle(Vector2(0, 6), 27, Color("F8D3B0"))
	draw_circle(Vector2(-14, 14), 6, Color("F4A6A0", 0.75))
	draw_circle(Vector2(14, 14), 6, Color("F4A6A0", 0.75))
	draw_circle(Vector2(-10, 4), 3.4, Palette.INK)
	draw_circle(Vector2(10, 4), 3.4, Palette.INK)
	draw_arc(Vector2(0, 12), 9, 0.25, PI - 0.25, 10, Color("B5524A"), 3.0, true)
	# straw hat
	var brim := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		brim.append(Vector2(0, -14) + Vector2(cos(a) * 46, sin(a) * 13))
	draw_colored_polygon(brim, Color("E8C97A"))
	draw_colored_polygon(_dome(), Color("F0D88E"))
	draw_rect(Rect2(-24, -24, 48, 8), Color("B5524A"))
	draw_circle(Vector2(20, -22), 6, Palette.ACCENT)
	draw_circle(Vector2(20, -22), 2.5, Color("FFD35A"))


func _dome() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(Vector2(0, -14) + Vector2(cos(a) * 26, sin(a) * 26))
	return pts


## Lower segment of the portrait circle, so the clothes never leave the ring.
func _shoulders() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var a0 := asin(30.0 / R)
	for i in 13:
		var a := a0 + (PI - 2.0 * a0) * i / 12.0
		pts.append(Vector2(cos(a), sin(a)) * R)
	return pts
