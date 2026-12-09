class_name ToolIcons
extends Node2D
## Garden tool icons (watering can, shears, seed bag) drawn in code; decor now, boosters later.


func _draw() -> void:
	_can(Vector2(0, 0))
	_shears(Vector2(100, 0))
	_bag(Vector2(200, 0))


func _can(c: Vector2) -> void:
	draw_circle(c + Vector2(2, 34), 30, Color(0, 0, 0, 0.18))
	var body := PackedVector2Array([c + Vector2(-26, -10), c + Vector2(22, -10), c + Vector2(26, 30), c + Vector2(-22, 30)])
	draw_colored_polygon(body, Color("5C9BD1"))
	draw_rect(Rect2(c + Vector2(-26, -14), Vector2(48, 8)), Color("7DB6E6"))
	draw_line(c + Vector2(22, 4), c + Vector2(50, -22), Color("4A82B5"), 7.0, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(46, -30), c + Vector2(60, -24), c + Vector2(52, -14)]), Color("4A82B5"))
	draw_arc(c + Vector2(-26, 8), 20, PI * 0.5, PI * 1.5, 14, Color("4A82B5"), 6.0, true)
	for i in 3:
		draw_circle(c + Vector2(62 + i * 3, -14 + i * 9), 3.0, Color("BFE3F5"))


func _shears(c: Vector2) -> void:
	draw_circle(c + Vector2(0, 34), 28, Color(0, 0, 0, 0.14))
	draw_line(c + Vector2(-14, -28), c + Vector2(10, 14), Color("C9CED6"), 8.0, true)
	draw_line(c + Vector2(14, -28), c + Vector2(-10, 14), Color("B3B9C2"), 8.0, true)
	draw_arc(c + Vector2(-16, 26), 13, 0, TAU, 16, Color("D9534F"), 7.0, true)
	draw_arc(c + Vector2(16, 26), 13, 0, TAU, 16, Color("D9534F"), 7.0, true)


func _bag(c: Vector2) -> void:
	draw_circle(c + Vector2(0, 34), 28, Color(0, 0, 0, 0.14))
	var bag := PackedVector2Array([c + Vector2(-24, -14), c + Vector2(24, -14), c + Vector2(30, 32), c + Vector2(-30, 32)])
	draw_colored_polygon(bag, Color("D9B77E"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-24, -14), c + Vector2(-14, -28), c + Vector2(-4, -16), c + Vector2(6, -28), c + Vector2(16, -16), c + Vector2(24, -14)]), Color("C79C5A"))
	draw_circle(c + Vector2(0, 8), 13, Palette.PAPER)
	for i in 5:
		var a := TAU * i / 5.0
		draw_circle(c + Vector2(0, 8) + Vector2(cos(a), sin(a)) * 6, 3.6, Palette.ACCENT)
	draw_circle(c + Vector2(0, 8), 3, Color("FFD35A"))
