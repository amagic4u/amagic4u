class_name HomeTab
extends Control
## Colour picture for the home tab buttons (garden / missions / attendance), drawn in code. A painted image named
## `tab_<kind>` (tab_garden, tab_missions, tab_attendance) replaces it when it exists.

enum Kind { GARDEN, MISSIONS, ATTENDANCE }
const ART := {Kind.GARDEN: "tab_garden", Kind.MISSIONS: "tab_missions", Kind.ATTENDANCE: "tab_attendance"}
const BROWN := Color("7A4A24")
const CREAM := Color("FFF6E0")

var kind := Kind.GARDEN


## Tab button: the picture above a bold label, inside the usual cream wooden button.
static func make(k: Kind, text: String, sz: Vector2) -> Button:
	var b := UIKit.button("", sz, Palette.PAPER, Palette.INK, 30)
	var icon := HomeTab.new()
	icon.kind = k
	var px := minf(sz.y * 0.4, 64.0)
	icon.size = Vector2(px, px)
	icon.position = Vector2((sz.x - px) * 0.5, 9.0)
	b.add_child(icon)
	var l := UIKit.label(text, 28, Palette.INK)
	l.add_theme_font_override("font", UIKit.bold_font())
	l.size = Vector2(sz.x - 44.0, 38.0)   # inside the wooden frame, above its thick lower rim
	l.position = Vector2(22.0, sz.y - 60.0)
	UIKit.fit(l, 20)
	b.add_child(l)
	return b


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var tex := ArtLib.tex(String(ART[kind]))
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
		return
	var u := minf(size.x, size.y)
	match kind:
		Kind.GARDEN:
			_garden(u)
		Kind.MISSIONS:
			_missions(u)
		_:
			_calendar(u)


func _garden(u: float) -> void:
	var o := Vector2(size.x * 0.5, size.y * 0.5)
	draw_rect(Rect2(o + Vector2(-0.42, 0.12) * u, Vector2(0.84, 0.3) * u), Color("E9D2A0"))   # fence
	for i in 6:
		var x := -0.4 + 0.16 * float(i)
		draw_rect(Rect2(o + Vector2(x, 0.1) * u, Vector2(0.1, 0.32) * u), Color("FFF3D6"))
		draw_colored_polygon(PackedVector2Array([o + Vector2(x, 0.1) * u, o + Vector2(x + 0.05, 0.03) * u, o + Vector2(x + 0.1, 0.1) * u]), Color("FFF3D6"))
	draw_rect(Rect2(o + Vector2(-0.26, -0.12) * u, Vector2(0.52, 0.4) * u), Color("F4D9A0"))   # cottage wall
	draw_rect(Rect2(o + Vector2(-0.26, -0.12) * u, Vector2(0.52, 0.4) * u), BROWN, false, 2.0)
	draw_colored_polygon(PackedVector2Array([o + Vector2(-0.36, -0.1) * u, o + Vector2(0, -0.44) * u, o + Vector2(0.36, -0.1) * u]), Color("E0654F"))   # roof
	draw_rect(Rect2(o + Vector2(-0.07, 0.08) * u, Vector2(0.14, 0.2) * u), Color("8A5530"))   # door
	draw_circle(o + Vector2(-0.4, 0.34) * u, 0.07 * u, Color("EE6F86"))
	draw_circle(o + Vector2(0.4, 0.34) * u, 0.07 * u, Color("F6C23E"))
	draw_circle(o + Vector2(0.0, 0.44) * u, 0.06 * u, Color("EE6F86"))


func _missions(u: float) -> void:
	var o := Vector2(size.x * 0.5, size.y * 0.5)
	var board := Rect2(o + Vector2(-0.3, -0.38) * u, Vector2(0.6, 0.8) * u)
	draw_rect(board, Color("C98A4B"))   # clipboard
	draw_rect(board, BROWN, false, 2.0)
	var paper := board.grow_individual(-0.05 * u, -0.1 * u, -0.05 * u, -0.05 * u)
	draw_rect(paper, CREAM)
	draw_rect(Rect2(o + Vector2(-0.12, -0.44) * u, Vector2(0.24, 0.1) * u), Color("9AA3AD"))   # clip
	for i in 3:
		var y := -0.2 + 0.2 * float(i)
		var p := o + Vector2(-0.17, y) * u
		draw_polyline(PackedVector2Array([p, p + Vector2(0.04, 0.05) * u, p + Vector2(0.12, -0.05) * u]), Color("4CAF50"), maxf(3.0, 0.05 * u), true)
		draw_line(o + Vector2(0.0, y) * u, o + Vector2(0.2, y) * u, Color("C9B896"), maxf(2.0, 0.04 * u), true)


func _calendar(u: float) -> void:
	var o := Vector2(size.x * 0.5, size.y * 0.5)
	var body := Rect2(o + Vector2(-0.4, -0.32) * u, Vector2(0.8, 0.76) * u)
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.border_color = BROWN
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(0.08 * u))
	sb.anti_aliasing = true
	draw_style_box(sb, body)
	var head := StyleBoxFlat.new()
	head.bg_color = Color("E0654F")
	head.corner_radius_top_left = int(0.08 * u)
	head.corner_radius_top_right = int(0.08 * u)
	head.anti_aliasing = true
	draw_style_box(head, Rect2(body.position, Vector2(body.size.x, 0.2 * u)))
	for x in [-0.22, 0.22]:
		draw_line(o + Vector2(x, -0.4) * u, o + Vector2(x, -0.26) * u, BROWN, maxf(3.0, 0.06 * u), true)
	var c := o + Vector2(0, 0.14) * u   # heart
	var r := 0.12 * u
	draw_circle(c + Vector2(-r * 0.55, -r * 0.35), r * 0.62, Color("E0405A"))
	draw_circle(c + Vector2(r * 0.55, -r * 0.35), r * 0.62, Color("E0405A"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.1, -r * 0.1), c + Vector2(0, r * 1.15), c + Vector2(r * 1.1, -r * 0.1)]), Color("E0405A"))
