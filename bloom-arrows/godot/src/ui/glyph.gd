class_name Glyph
extends Control
## Code-drawn button symbols (chevrons, pause) so buttons read as icons in every language and font.
## `Glyph.attach(button, kind)` empties the button text and centres the symbol on it; it dims with the button when disabled.

enum Kind { CHEV_L, CHEV_R, PAUSE, CLOSE, EYE, SUN, MOON, ROT_L, ROT_R, TREE, FLOWER, FENCE, GIFT, STORE, TRASH, GRID_PLUS, MERGE, BOOK, HOUSE, PALETTE, BOOST }

var kind := Kind.CHEV_L
var _btn: Button
## When above 0 the symbol is centred in a square of this width at the button's left edge (a button that also carries a price).
var region_w := 0.0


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
	if region_w > 0.0 and _btn != null:
		return Vector2(region_w, _btn.size.y)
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
		Kind.TREE:   # items: a round tree
			draw_circle(c + Vector2(0, -u * 0.07), u * 0.2, cl)
			draw_line(c + Vector2(0, u * 0.1), c + Vector2(0, u * 0.28), cl, w * 1.3, true)
			if top:
				draw_circle(c + Vector2(-u * 0.07, -u * 0.13), u * 0.045, Color(1.0, 0.96, 0.84, 0.55 * cl.a))
		Kind.FLOWER:   # flowers: five petals round a centre
			for i in 5:
				var a := TAU * float(i) / 5.0 - PI * 0.5
				draw_circle(c + Vector2(cos(a), sin(a)) * u * 0.14, u * 0.09, cl)
			draw_circle(c, u * 0.06, Color(1.0, 0.96, 0.84, 0.95 * cl.a) if top else cl)
		Kind.FENCE:   # change the yard: a picket fence
			for i in 3:
				var x := (float(i) - 1.0) * u * 0.17
				var pk := PackedVector2Array([c + Vector2(x - u * 0.06, u * 0.22), c + Vector2(x - u * 0.06, -u * 0.08), c + Vector2(x, -u * 0.2), c + Vector2(x + u * 0.06, -u * 0.08), c + Vector2(x + u * 0.06, u * 0.22)])
				draw_colored_polygon(pk, cl)
			if top:
				draw_line(c + Vector2(-u * 0.3, u * 0.0), c + Vector2(u * 0.3, u * 0.0), Color(1.0, 0.96, 0.84, 0.9 * cl.a), w * 0.7, true)
			else:
				draw_line(c + Vector2(-u * 0.3, u * 0.0), c + Vector2(u * 0.3, u * 0.0), cl, w * 0.7, true)
		Kind.GIFT:   # rewards: a gift box with a ribbon
			draw_rect(Rect2(c + Vector2(-u * 0.2, -u * 0.02), Vector2(u * 0.4, u * 0.24)), cl)
			draw_rect(Rect2(c + Vector2(-u * 0.24, -u * 0.12), Vector2(u * 0.48, u * 0.11)), cl)
			var rb := Color(1.0, 0.96, 0.84, 0.95 * cl.a) if top else cl
			draw_rect(Rect2(c + Vector2(-u * 0.025, -u * 0.12), Vector2(u * 0.05, u * 0.34)), rb)
			draw_arc(c + Vector2(-u * 0.07, -u * 0.17), u * 0.06, 0.0, TAU, 16, cl, w * 0.8, true)
			draw_arc(c + Vector2(u * 0.07, -u * 0.17), u * 0.06, 0.0, TAU, 16, cl, w * 0.8, true)
		Kind.STORE:   # put away: an open box with an arrow going in
			draw_polyline(PackedVector2Array([c + Vector2(-u * 0.24, u * 0.02), c + Vector2(-u * 0.24, u * 0.24), c + Vector2(u * 0.24, u * 0.24), c + Vector2(u * 0.24, u * 0.02)]), cl, w, true)
			draw_line(c + Vector2(0, -u * 0.26), c + Vector2(0, u * 0.1), cl, w, true)
			draw_polyline(PackedVector2Array([c + Vector2(-u * 0.11, -u * 0.03), c + Vector2(0, u * 0.1), c + Vector2(u * 0.11, -u * 0.03)]), cl, w, true)
		Kind.TRASH:   # throw away: a bin
			draw_line(c + Vector2(-u * 0.24, -u * 0.15), c + Vector2(u * 0.24, -u * 0.15), cl, w, true)
			draw_polyline(PackedVector2Array([c + Vector2(-u * 0.07, -u * 0.15), c + Vector2(-u * 0.07, -u * 0.25), c + Vector2(u * 0.07, -u * 0.25), c + Vector2(u * 0.07, -u * 0.15)]), cl, w * 0.8, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.19, -u * 0.09), c + Vector2(u * 0.19, -u * 0.09), c + Vector2(u * 0.15, u * 0.26), c + Vector2(-u * 0.15, u * 0.26)]), cl)
			if top:
				for sx in [-1.0, 0.0, 1.0]:
					draw_line(c + Vector2(sx * u * 0.06, -u * 0.03), c + Vector2(sx * u * 0.05, u * 0.19), Color(1.0, 0.96, 0.84, 0.9 * cl.a), w * 0.5, true)
		Kind.GRID_PLUS:   # more room: a 2x2 grid of plots with a plus
			for gx in 2:
				for gy in 2:
					if gx == 1 and gy == 1:
						continue
					var o := Vector2((float(gx) - 0.5) * u * 0.28, (float(gy) - 0.5) * u * 0.28)
					draw_rect(Rect2(c + o - Vector2(u * 0.09, u * 0.09), Vector2(u * 0.18, u * 0.18)), cl)
			var pc := c + Vector2(u * 0.14, u * 0.14)
			draw_line(pc + Vector2(-u * 0.09, 0), pc + Vector2(u * 0.09, 0), cl, w, true)
			draw_line(pc + Vector2(0, -u * 0.09), pc + Vector2(0, u * 0.09), cl, w, true)
		Kind.MERGE:   # two small flowers flowing into one bigger one
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * u * 0.17, -u * 0.19), u * 0.085, cl)
				draw_line(c + Vector2(sx * u * 0.15, -u * 0.09), c + Vector2(sx * u * 0.05, u * 0.01), cl, w, true)
			draw_circle(c + Vector2(0, u * 0.17), u * 0.14, cl)
			if top:
				draw_circle(c + Vector2(-u * 0.04, u * 0.13), u * 0.04, Color(1.0, 0.96, 0.84, 0.9 * cl.a))
		Kind.BOOK:   # flower book: an open book
			var bl := PackedVector2Array([c + Vector2(-u * 0.27, -u * 0.17), c + Vector2(0, -u * 0.11), c + Vector2(0, u * 0.25), c + Vector2(-u * 0.27, u * 0.19)])
			var br2 := PackedVector2Array([c + Vector2(u * 0.27, -u * 0.17), c + Vector2(0, -u * 0.11), c + Vector2(0, u * 0.25), c + Vector2(u * 0.27, u * 0.19)])
			draw_colored_polygon(bl, cl)
			draw_colored_polygon(br2, cl)
			if top:
				for sx in [-1.0, 1.0]:
					for ly in [-0.03, 0.07, 0.17]:
						draw_line(c + Vector2(sx * u * 0.05, u * ly), c + Vector2(sx * u * 0.21, u * (ly - 0.03)), Color(1.0, 0.96, 0.84, 0.9 * cl.a), w * 0.4, true)
		Kind.HOUSE:   # my yard: a little cottage
			draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.3, -u * 0.02), c + Vector2(0, -u * 0.3), c + Vector2(u * 0.3, -u * 0.02)]), cl)
			draw_rect(Rect2(c + Vector2(-u * 0.2, -u * 0.02), Vector2(u * 0.4, u * 0.28)), cl)
			if top:
				draw_rect(Rect2(c + Vector2(-u * 0.05, u * 0.09), Vector2(u * 0.1, u * 0.17)), Color(1.0, 0.96, 0.84, 0.9 * cl.a))
		Kind.PALETTE:   # style: a paint palette
			draw_circle(c, u * 0.27, cl)
			if top:
				for pp in [Vector2(-0.12, -0.08), Vector2(0.0, -0.15), Vector2(0.12, -0.08), Vector2(-0.14, 0.07)]:
					draw_circle(c + pp * u, u * 0.04, Color(1.0, 0.96, 0.84, 0.9 * cl.a))
				draw_circle(c + Vector2(u * 0.12, u * 0.1), u * 0.06, Color(1.0, 0.96, 0.84, 0.9 * cl.a))
		Kind.BOOST:   # watch a video, grow x2: a TV box holding a clock and "x2"
			var tv := Rect2(c + Vector2(-u * 0.36, -u * 0.18), Vector2(u * 0.72, u * 0.5))
			draw_line(c + Vector2(-u * 0.08, -u * 0.18), c + Vector2(-u * 0.2, -u * 0.32), cl, w * 0.7, true)
			draw_line(c + Vector2(u * 0.08, -u * 0.18), c + Vector2(u * 0.2, -u * 0.32), cl, w * 0.7, true)
			var sb := StyleBoxFlat.new()
			sb.bg_color = cl
			sb.set_corner_radius_all(int(u * 0.1))
			draw_style_box(sb, tv)
			var sb2 := StyleBoxFlat.new()
			sb2.bg_color = Color(1.0, 0.97, 0.88, cl.a)
			sb2.set_corner_radius_all(int(u * 0.07))
			draw_style_box(sb2, tv.grow(-u * 0.04))
			var cc: Vector2 = tv.position + Vector2(u * 0.2, tv.size.y * 0.5)
			draw_circle(cc, u * 0.13, Color(0.36, 0.7, 0.24, cl.a))
			draw_circle(cc, u * 0.1, Color(1.0, 0.97, 0.88, cl.a))
			draw_line(cc, cc + Vector2(0, -u * 0.075), cl, w * 0.4, true)
			draw_line(cc, cc + Vector2(u * 0.055, u * 0.02), cl, w * 0.4, true)
			draw_string(UIKit.font(), tv.position + Vector2(u * 0.35, tv.size.y * 0.5 + u * 0.075), "x2", HORIZONTAL_ALIGNMENT_LEFT, u * 0.3, int(u * 0.22), Color(0.85, 0.3, 0.1, cl.a))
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
