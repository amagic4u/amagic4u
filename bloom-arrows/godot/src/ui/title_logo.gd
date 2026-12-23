class_name TitleLogo
extends Control
## Home title: soft "clay" lettering (pink + green words with a cream outline, a darker under-edge and a light top
## edge), on a cream scalloped plaque with a ribbon under it that carries the subtitle, and a few code-drawn flowers
## and leaves. `ArtLib.tex("title_logo")` (a painted logo) replaces it when the file exists. Drawn once: no redraws.

const SIZE_PX := Vector2(660, 190)
const CREAM := Color("FBF1D8")
const CREAM_EDGE := Color("E3CFA0")
const PINK := Color("EE6F86")
const PINK_DARK := Color("C74A64")
const GREEN := Color("6BB542")
const GREEN_DARK := Color("46902B")
const RIBBON := Color("F3DFAE")
const RIBBON_EDGE := Color("B9894B")
const BROWN := Color("5A3A1E")
const WORD_PX := 104
const MIN_WORD_PX := 56

var subtitle := ""
var _ink: Ink


func _init() -> void:
	size = SIZE_PX
	custom_minimum_size = SIZE_PX
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The two words of the app name (a single word is returned alone).
static func words(name_text: String) -> Array:
	var parts := name_text.strip_edges().split(" ", false)
	return Array(parts)


## Pixel size that fits both words and the gap in `max_w`.
static func word_px(ws: Array, max_w: float, gap: float, f: Font) -> int:
	var px := WORD_PX
	while px > MIN_WORD_PX:
		var total := gap * float(maxi(ws.size() - 1, 0))
		for w in ws:
			total += f.get_string_size(String(w), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if total <= max_w:
			break
		px -= 4
	return px


func _draw() -> void:
	var logo := ArtLib.tex("title_logo")
	if logo != null:
		var k := minf(size.x / logo.get_width(), size.y / logo.get_height())
		var s := Vector2(logo.get_width(), logo.get_height()) * k
		draw_texture_rect(logo, Rect2((size - s) * 0.5, s), false)
		return
	_ink = Ink.new(self)
	_draw_plaque()
	_draw_ribbon()
	_draw_words()
	_draw_flower(Vector2(64, 38), 17.0, PINK, Color("FFE08A"))
	_draw_flower(Vector2(size.x - 62, 40), 13.0, Color("FFFFFF"), Color("F6C23E"))
	_draw_leaf(Vector2(92, 30), 26.0, -0.5)
	_draw_leaf(Vector2(40, 58), 24.0, 2.6)
	_draw_leaf(Vector2(size.x - 92, 34), 24.0, -2.6)
	_draw_flower(Vector2(34, 132), 12.0, Color("FFFFFF"), Color("F6C23E"))
	_draw_flower(Vector2(size.x - 40, 126), 15.0, PINK, Color("FFE08A"))
	_ink.flush()


func _draw_plaque() -> void:
	var r := Rect2(24, 6, size.x - 48, 128)
	var sh := StyleBoxFlat.new()
	sh.bg_color = Color(0.2, 0.1, 0.0, 0.22)
	sh.set_corner_radius_all(40)
	sh.anti_aliasing = true
	_ink.draw_style_box(sh, Rect2(r.position + Vector2(0, 7), r.size))
	# scalloped edge: a row of bumps along the top and bottom
	var n := int(r.size.x / 46.0)
	for i in n + 1:
		var x := r.position.x + 20.0 + (r.size.x - 40.0) * float(i) / float(n)
		_ink.draw_circle(Vector2(x, r.position.y + 4.0), 19.0, CREAM_EDGE)
		_ink.draw_circle(Vector2(x, r.end.y - 4.0), 19.0, CREAM_EDGE)
	var body := StyleBoxFlat.new()
	body.bg_color = CREAM_EDGE
	body.set_corner_radius_all(40)
	body.anti_aliasing = true
	_ink.draw_style_box(body, r)
	for i in n + 1:
		var x := r.position.x + 20.0 + (r.size.x - 40.0) * float(i) / float(n)
		_ink.draw_circle(Vector2(x, r.position.y + 4.0), 17.0, CREAM)
		_ink.draw_circle(Vector2(x, r.end.y - 4.0), 17.0, CREAM)
	var face := StyleBoxFlat.new()
	face.bg_color = CREAM
	face.set_corner_radius_all(38)
	face.anti_aliasing = true
	_ink.draw_style_box(face, r.grow(-3.0))


func _draw_ribbon() -> void:
	var y := 124.0
	var h := 50.0
	var x0 := 52.0
	var x1 := size.x - 52.0
	# tails first (behind the band), swallowtail ends
	for side in [0, 1]:
		var sx: float = x0 if side == 0 else x1
		var d: float = -1.0 if side == 0 else 1.0
		var tail := PackedVector2Array([Vector2(sx, y + 8), Vector2(sx + d * 34, y + 8), Vector2(sx + d * 20, y + h * 0.5 + 8), Vector2(sx + d * 34, y + h + 8), Vector2(sx, y + h + 8)])
		_ink.draw_colored_polygon(tail, Color(RIBBON, 1.0).darkened(0.08))
		_ink.draw_polyline(tail, RIBBON_EDGE, 2.0, true)
	var band := Rect2(x0, y, x1 - x0, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = RIBBON
	sb.border_color = RIBBON_EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true
	_ink.flush()
	draw_style_box(sb, band)
	if subtitle != "":
		var f := UIKit.bold_font()
		var px := UIKit.fit_font(subtitle, 26, band.size.x - 40.0, 16, f)
		var tw := f.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(f, Vector2((size.x - tw) * 0.5, y + h * 0.5 + float(px) * 0.34), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, px, BROWN)


func _draw_words() -> void:
	_ink.flush()
	var f := UIKit.bold_font()
	var ws := words(Loc.t(Tips.APP_NAME))
	if ws.is_empty():
		return
	var gap := 22.0
	var px := word_px(ws, size.x - 130.0, gap, f)
	var total := gap * float(ws.size() - 1)
	var widths := []
	for w in ws:
		var wd := f.get_string_size(String(w), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		widths.append(wd)
		total += wd
	var x := (size.x - total) * 0.5
	var base_y := 6.0 + 128.0 * 0.5 + float(px) * 0.34
	for i in ws.size():
		var word := String(ws[i])
		var col := PINK if i % 2 == 0 else GREEN
		var dark := PINK_DARK if i % 2 == 0 else GREEN_DARK
		var at := Vector2(x, base_y)
		f.draw_string_outline(get_canvas_item(), at + Vector2(0, 3), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 20, Color(0.62, 0.45, 0.22, 0.55))   # soft drop edge
		f.draw_string_outline(get_canvas_item(), at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 16, Color("FFF8E6"))   # cream outline
		draw_string(f, at + Vector2(0, 5), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, dark)   # under edge: thickness
		draw_string(f, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		draw_string(f, at + Vector2(0, -2), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, 0.22))   # light top edge
		x += float(widths[i]) + gap


func _draw_flower(c: Vector2, r: float, petal: Color, center: Color) -> void:
	for i in 5:
		var a := TAU * float(i) / 5.0 - PI * 0.5
		_ink.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.62, r * 0.5, petal.darkened(0.12))
	for i in 5:
		var a := TAU * float(i) / 5.0 - PI * 0.5
		_ink.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.6, r * 0.44, petal)
	_ink.draw_circle(c, r * 0.36, center)


func _draw_leaf(c: Vector2, len: float, ang: float) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		var w := sin(t * PI) * len * 0.22
		pts.append(Vector2(t * len, -w))
	for i in range(12, -1, -1):
		var t := float(i) / 12.0
		var w := sin(t * PI) * len * 0.22
		pts.append(Vector2(t * len, w))
	var xf := Transform2D(ang, c)
	var out := PackedVector2Array()
	for p in pts:
		out.append(xf * p)
	_ink.draw_colored_polygon(out, Color("6BB542"))
	_ink.draw_polyline(out, Color("3F7F2A"), 1.5, true)
