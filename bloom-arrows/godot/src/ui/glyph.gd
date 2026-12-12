class_name Glyph
extends Control
## Code-drawn button symbols (chevrons, pause) so buttons read as icons in every language and font.
## `Glyph.attach(button, kind)` empties the button text and centres the symbol on it; it dims with the button when disabled.

enum Kind { CHEV_L, CHEV_R, PAUSE, CLOSE }

var kind := Kind.CHEV_L
var _btn: Button


static func attach(btn: Button, k: Kind) -> Glyph:
	btn.text = ""
	var g := Glyph.new()
	g.kind = k
	g._btn = btn
	g.size = btn.size
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(g)
	btn.draw.connect(g.queue_redraw)   # a disabled / pressed change repaints the symbol
	return g


## A round painted button face (e.g. the gear) that still behaves like a Button.
static func picture_button(art_name: String, px: float) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(px, px)
	b.size = Vector2(px, px)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var t := ArtLib.tex(art_name)
	if t != null:
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.size = Vector2(px, px)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(r)
		b.button_down.connect(func(): r.modulate = Color(0.85, 0.85, 0.85))
		b.button_up.connect(func(): r.modulate = Color.WHITE)
	return b


func _draw() -> void:
	var c := size * 0.5
	var u := minf(size.x, size.y)
	var col := Color("6B4423")   # wood brown, matches the button rim
	if _btn != null and _btn.disabled:
		col.a = 0.35
	if _btn != null and _btn.button_pressed:
		c += Vector2(0, 2)
	var w := maxf(5.0, u * 0.07)
	match kind:
		Kind.CHEV_L, Kind.CHEV_R:
			var d := -1.0 if kind == Kind.CHEV_L else 1.0
			var h := u * 0.22
			var cc := c + Vector2(d * u * 0.03, 0)
			var hi := Color(1.0, 0.96, 0.84, 0.75 * col.a / 1.0)
			for pass_i in 2:   # first pass: cream highlight 1.5 px lower (engraved look), then the brown stroke
				var o := Vector2(0, 1.5) if pass_i == 0 else Vector2.ZERO
				var cl := hi if pass_i == 0 else col
				var pts := PackedVector2Array([cc + o + Vector2(-d * h * 0.55, -h), cc + o + Vector2(d * h * 0.55, 0), cc + o + Vector2(-d * h * 0.55, h)])
				draw_polyline(pts, cl, w, true)
				for p in [pts[0], pts[2]]:
					draw_circle(p, w * 0.5, cl)
		Kind.PAUSE:
			var bw := u * 0.12
			var bh := u * 0.38
			for sx in [-1.0, 1.0]:
				draw_style_box(UIKit.box(col, int(bw * 0.5)), Rect2(c + Vector2(sx * u * 0.12 - bw * 0.5, -bh * 0.5), Vector2(bw, bh)))
		Kind.CLOSE:
			var r := u * 0.2
			var hl := Color(1.0, 0.96, 0.84, 0.75 * col.a)
			for pass_i in 2:   # same engraved look as the chevrons
				var o2 := Vector2(0, 1.5) if pass_i == 0 else Vector2.ZERO
				var c2 := hl if pass_i == 0 else col
				draw_line(c + o2 + Vector2(-r, -r), c + o2 + Vector2(r, r), c2, w, true)
				draw_line(c + o2 + Vector2(r, -r), c + o2 + Vector2(-r, r), c2, w, true)
				for q in [Vector2(-r, -r), Vector2(r, r), Vector2(r, -r), Vector2(-r, r)]:
					draw_circle(c + o2 + q, w * 0.5, c2)
