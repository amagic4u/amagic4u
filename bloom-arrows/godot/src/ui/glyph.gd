class_name Glyph
extends Control
## Code-drawn button symbols (chevrons, pause) so buttons read as icons in every language and font.
## `Glyph.attach(button, kind)` empties the button text and centres the symbol on it; it dims with the button when disabled.

enum Kind { CHEV_L, CHEV_R, PAUSE, CLOSE, EYE, SUN, MOON, LEAF, FLOWER, MAPLE, SNOW, ROT_L, ROT_R }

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
	btn.resized.connect(func(): g.size = btn.size)   # buttons that are resized later (tool row) keep the symbol centred
	return g


## The glyph attached to `btn` (or null).
static func of(btn: Button) -> Glyph:
	for ch in btn.get_children():
		if ch is Glyph:
			return ch
	return null


func set_kind(k: Kind) -> void:
	kind = k
	queue_redraw()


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


## The area the symbol is centred in: the button's current size (the button may be resized after the glyph is attached).
func _area() -> Vector2:
	return _btn.size if _btn != null else size


func _draw() -> void:
	var c := _area() * 0.5
	var u := minf(_area().x, _area().y)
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
		_:
			var hl2 := Color(1.0, 0.96, 0.84, 0.75 * col.a)
			for pass_i in 2:   # same engraved look: cream highlight 1.5 px lower, then the brown stroke
				_draw_icon(c + (Vector2(0, 1.5) if pass_i == 0 else Vector2.ZERO), u, w, hl2 if pass_i == 0 else col, pass_i == 1)


## Icons of the yard buttons (eye, sun / moon, season leaves, turn arrows). `top` is true on the brown pass.
func _draw_icon(c: Vector2, u: float, w: float, cl: Color, top: bool) -> void:
	match kind:
		Kind.EYE:
			var pts_u := PackedVector2Array()
			var pts_l := PackedVector2Array()
			for i in 17:
				var t := float(i) / 16.0
				var x := (t - 0.5) * 0.62 * u
				var y := 0.17 * u * (1.0 - pow(2.0 * t - 1.0, 2.0))
				pts_u.append(c + Vector2(x, -y))
				pts_l.append(c + Vector2(x, y))
			draw_polyline(pts_u, cl, w, true)
			draw_polyline(pts_l, cl, w, true)
			draw_circle(c, u * 0.095, cl)
			if top:
				draw_circle(c + Vector2(-u * 0.03, -u * 0.03), u * 0.03, Color(1.0, 0.96, 0.84, 0.9 * cl.a))
		Kind.SUN:
			draw_arc(c, u * 0.12, 0.0, TAU, 32, cl, w, true)
			for i in 8:
				var a := TAU * float(i) / 8.0
				var d := Vector2(cos(a), sin(a))
				draw_line(c + d * u * 0.2, c + d * u * 0.29, cl, w, true)
		Kind.MOON:
			draw_colored_polygon(_crescent(c, u * 0.25, c + Vector2(u * 0.12, -u * 0.08), u * 0.21), cl)
		Kind.LEAF:   # spring: a young leaf with a stem
			var up := PackedVector2Array()
			var lo := PackedVector2Array()
			var a0 := c + Vector2(-0.2, 0.2) * u
			var a1 := c + Vector2(0.2, -0.2) * u
			var ax := (a1 - a0)
			var nx := Vector2(ax.y, -ax.x).normalized()
			for i in 13:
				var t := float(i) / 12.0
				var wd := sin(PI * t) * 0.15 * u
				up.append(a0 + ax * t + nx * wd)
				lo.append(a0 + ax * t - nx * wd)
			draw_polyline(up, cl, w, true)
			draw_polyline(lo, cl, w, true)
			draw_line(a0 - ax.normalized() * u * 0.08, a0 + ax * 0.7, cl, w * 0.7, true)
		Kind.FLOWER:   # summer: five petals round a centre
			for i in 5:
				var a := TAU * float(i) / 5.0 - PI * 0.5
				draw_circle(c + Vector2(cos(a), sin(a)) * u * 0.14, u * 0.09, cl)
			if top:
				draw_circle(c, u * 0.06, Color(1.0, 0.96, 0.84, 0.95 * cl.a))
			else:
				draw_circle(c, u * 0.06, cl)
		Kind.MAPLE:   # autumn: a star-shaped maple leaf with a short stem
			var pts := PackedVector2Array()
			for lobe in 5:   # five pointed lobes, each with two small side points
				for e in [[-34.0, 0.11], [-22.0, 0.2], [-12.0, 0.14], [0.0, 0.27], [12.0, 0.14], [22.0, 0.2]]:
					var a := deg_to_rad(float(lobe) * 72.0 + float(e[0]) - 90.0)
					pts.append(c + Vector2(cos(a), sin(a)) * u * float(e[1]) - Vector2(0, u * 0.02))
			draw_colored_polygon(pts, cl)
			draw_line(c + Vector2(0, u * 0.1), c + Vector2(0, u * 0.28), cl, w, true)
		Kind.SNOW:   # winter: a snowflake
			for i in 3:
				var a := PI * float(i) / 3.0
				var d := Vector2(cos(a), sin(a)) * u * 0.25
				draw_line(c - d, c + d, cl, w * 0.85, true)
				draw_circle(c + d, w * 0.55, cl)
				draw_circle(c - d, w * 0.55, cl)
		Kind.ROT_L, Kind.ROT_R:   # turn arrow: three quarters of a circle with an arrow head
			var sgn := -1.0 if kind == Kind.ROT_L else 1.0
			var r := u * 0.22
			var a_start := deg_to_rad(-120.0)
			var a_end := deg_to_rad(95.0)
			var pts := PackedVector2Array()
			for i in 25:
				var a := lerpf(a_start, a_end, float(i) / 24.0)
				pts.append(c + Vector2(sgn * cos(a), sin(a)) * r)
			draw_polyline(pts, cl, w, true)
			var tip_p := c + Vector2(sgn * cos(a_end), sin(a_end)) * r
			var tang := Vector2(sgn * -sin(a_end), cos(a_end))
			var rad := Vector2(sgn * cos(a_end), sin(a_end))
			draw_colored_polygon(PackedVector2Array([tip_p + tang * u * 0.12, tip_p + rad * u * 0.09, tip_p - rad * u * 0.09]), cl)


## A crescent: the disc (c, r) minus the disc (c2, r2), as one polygon.
static func _crescent(c: Vector2, r: float, c2: Vector2, r2: float) -> PackedVector2Array:
	var n := 72
	var outer: Array = []
	for i in n:
		var a := TAU * float(i) / float(n)
		var p := c + Vector2(cos(a), sin(a)) * r
		outer.append([p, p.distance_to(c2) > r2])
	var start := 0   # rotate so the kept arc is contiguous from a dropped point
	for i in n:
		if not outer[i][1] and outer[(i + 1) % n][1]:
			start = (i + 1) % n
			break
	var out := PackedVector2Array()
	for k in n:
		var e: Array = outer[(start + k) % n]
		if e[1]:
			out.append(e[0])
	var inner: Array = []
	for i in n:
		var a := TAU * float(i) / float(n)
		var p := c2 + Vector2(cos(a), sin(a)) * r2
		if p.distance_to(c) < r:
			inner.append(p)
	if out.size() > 0 and inner.size() > 1:
		if inner[0].distance_to(out[out.size() - 1]) > inner[inner.size() - 1].distance_to(out[out.size() - 1]):
			inner.reverse()
		for p in inner:
			out.append(p)
	return out
