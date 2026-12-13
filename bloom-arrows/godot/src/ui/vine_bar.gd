class_name VineBar
extends Control
## Goal progress as a growing vine: soil trough, green vine with leaves, and a flower (in the goal colour)
## at the growing tip. Replaces the plain progress bar. `ratio` is tweened by the owner.

var ratio := 0.0:
	set(v):
		ratio = clampf(v, 0.0, 1.0)
		queue_redraw()
var flower_color := Color("F2A7C3")
var caption := "":   # e.g. "0/16", so an empty bar never looks broken
	set(v):
		caption = v
		queue_redraw()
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


## Illustrated frame stretched only through plain-wood stretches, so flowers and daisies keep their shape.
## [src_from, src_to, stretchable] in picture pixels (picture is 470 wide).
const _SEGS := [[0, 100, false], [100, 150, true], [150, 200, false], [200, 270, true], [270, 320, false], [320, 370, true], [370, 470, false]]


func _draw_art(art: Texture2D) -> void:
	var sy := size.y / 130.0           # frame occupies picture y 30..150; scaled to fill the control height
	var fixed := 0.0
	var flex := 0.0
	for sg in _SEGS:
		if sg[2]:
			flex += sg[1] - sg[0]
		else:
			fixed += sg[1] - sg[0]
	var sx := sy                      # fixed parts keep the picture's proportions
	var kx := maxf((size.x - fixed * sx) / flex, 0.1)   # stretch factor of the plain-wood parts
	var top := -30.0 * sy
	var x := 0.0
	var map: Array = []               # [src_from, src_to, dst_from, dst_to] per segment
	for sg in _SEGS:
		var wdt: float = (sg[1] - sg[0]) * (kx if sg[2] else sx)
		draw_texture_rect_region(art, Rect2(x, top, wdt, art.get_height() * sy), Rect2(sg[0], 0, sg[1] - sg[0], art.get_height()))
		map.append([sg[0], sg[1], x, x + wdt])
		x += wdt
	var cx0 := _map_x(map, 55.0)
	var cx1 := _map_x(map, 413.0)
	var cap := Rect2(cx0, top + 67.0 * sy, cx1 - cx0, 48.0 * sy)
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
	if caption != "":
		var f := UIKit.font()
		var fs := int(cap.size.y * 0.62)
		var tw := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var tp := Vector2(cap.get_center().x - tw.x * 0.5, cap.get_center().y + fs * 0.36)
		draw_string_outline(f, tp, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(1, 1, 1, 0.9))
		draw_string(f, tp, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("3A2A1A"))


func _map_x(map: Array, src: float) -> float:
	for m in map:
		if src <= m[1]:
			return m[2] + (src - m[0]) / (m[1] - m[0]) * (m[3] - m[2])
	return map[map.size() - 1][3]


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
