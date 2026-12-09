class_name VineBar
extends Control
## Goal progress as a growing vine: soil trough, green vine with leaves, and a flower (in the goal colour)
## at the growing tip. Replaces the plain progress bar. `ratio` is tweened by the owner.

var ratio := 0.0:
	set(v):
		ratio = clampf(v, 0.0, 1.0)
		queue_redraw()
var flower_color := Color("F2A7C3")
var _pulse := 0.0


func pulse() -> void:
	_pulse = 1.0
	set_process(true)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _process(delta: float) -> void:
	_pulse = maxf(0.0, _pulse - delta * 2.5)
	queue_redraw()
	if _pulse <= 0.0:
		set_process(false)


func _box(r: Rect2, col: Color, rad: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


## Illustrated frame (flowers and wood from the art); the gauge inside is redrawn so it can show progress.
func _draw_art(art: Texture2D) -> void:
	var s := size.x / art.get_width()
	var cy := size.y * 0.5
	var top := cy - 91.0 * s          # capsule centre sits at y = 91 in the picture
	draw_texture_rect(art, Rect2(0, top, art.get_width() * s, art.get_height() * s), false)
	var cap := Rect2(55.0 * s, top + 67.0 * s, 358.0 * s, 48.0 * s)
	_box(cap, Color("F3EBC8"), cap.size.y * 0.5)
	var run := cap.size.x * ratio
	if run > 2.0:
		var fill := Rect2(cap.position, Vector2(maxf(run, cap.size.y), cap.size.y))
		_box(fill, Color("6CB85A"), cap.size.y * 0.5)
		_box(Rect2(fill.position + Vector2(4, 4), Vector2(fill.size.x - 8, fill.size.y * 0.38)), Color("A5DB7C"), cap.size.y * 0.2)
	var c := Vector2(cap.position.x + maxf(run, cap.size.y * 0.5), cap.get_center().y)
	if ratio > 0.02:
		var r := (cap.size.y * 0.42) * (1.0 + 0.25 * sin(_pulse * PI))
		for i in 6:
			var a := TAU * i / 6.0 + 0.3
			draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.62, r * 0.46, flower_color)
		draw_circle(c, r * 0.42, Color("FFD35A"))


func _draw() -> void:
	var art := ArtLib.tex("hud_bar")
	if art != null:
		_draw_art(art)
		return
	var w := size.x
	var cy := size.y * 0.5
	var th := 26.0
	_box(Rect2(0, cy - th * 0.5, w, th), Color("2A1D12"), 13)
	_box(Rect2(2, cy - th * 0.5 + 2, w - 4, th - 4), Color("4A3A2A"), 11)
	for i in 9:   # soil specks
		draw_circle(Vector2(30 + i * (w - 60) / 8.0, cy + (3 if i % 2 == 0 else -3)), 2.0, Color("6B5640"))
	var run := (w - 12.0) * ratio
	var x_end := 8.0 + run
	if run > 2.0:
		_box(Rect2(5, cy - 9, run + 6, 18), Color("2F7A4B"), 9)
		_box(Rect2(5, cy - 9, run + 6, 8), Color("57B86A"), 8)
		var k := 0
		var lx := 46.0
		while lx < x_end - 22.0:
			var up := 1.0 if k % 2 == 0 else -1.0
			_leaf(Vector2(lx, cy + up * 6.0), up, 16.0)
			lx += 48.0
			k += 1
	else:
		draw_circle(Vector2(12, cy), 7.0, Color("8A5A34"))   # a seed waiting to sprout
	# flower at the growing tip
	var r := (12.0 + 8.0 * ratio) * (1.0 + 0.25 * sin(_pulse * PI))
	var c := Vector2(maxf(x_end, 16.0), cy)
	if ratio > 0.02:
		for i in 6:
			var a := TAU * i / 6.0 + 0.3
			draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.62, r * 0.46, flower_color)
		draw_circle(c, r * 0.42, Color("FFD35A"))
		draw_arc(c, r * 0.42, 0.0, TAU, 16, Color("B07A00"), 1.5, true)


func _leaf(base: Vector2, up: float, len: float) -> void:
	var pts := PackedVector2Array()
	for i in 7:
		var a := float(i) / 6.0
		pts.append(base + Vector2(a * len * 1.2, up * (sin(PI * a) * len * 0.45 + a * len * 0.25)))
	for i in range(6, -1, -1):
		var a := float(i) / 6.0
		pts.append(base + Vector2(a * len * 1.2, up * (-sin(PI * a) * len * 0.0 + a * len * 0.25)))
	draw_colored_polygon(pts, Color("3FA05A"))
