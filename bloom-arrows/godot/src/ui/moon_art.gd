class_name MoonArt
extends RefCounted
## Code-drawn pieces of "달빛 정원": the moonflower (evening primrose, four yellow petals), the crescent and a dark cell.
## `ci` is the item that draws or an Ink that collects for it.

const PETAL := Color("FFD84A")
const PETAL_LIGHT := Color("FFF2A8")
const EDGE := Color("8A5A12")
const LEAF := Color("6FAE5A")
const LEAF_EDGE := Color("2F5A34")
const NIGHT := Color("1B2450")
const NIGHT_TOP := Color("2A3670")
const MOON := Color("FFE9A0")


## `open` 0 = asleep (a closed bud), 1 = fully open.
static func flower(ci, at: Vector2, r: float, open: float = 1.0, alpha: float = 1.0) -> void:
	open = clampf(open, 0.0, 1.0)
	if ci is Ink and open == 0.0 and at != Vector2.ZERO:   # sleeping flowers all look alike
		ci.stamp(["moon bud", r, alpha], at, func(i: Ink) -> void: flower(i, Vector2.ZERO, r, 0.0, alpha))
		return
	if r * (1.0 - open) > 2.0:   # smaller than that, the outline has no area to fill
		var full := r
		r *= 1.0 - open   # the bud gives way as the open flower grows over it: both stay solid, nothing shines through
		for sx in [-1.0, 1.0]:   # two leaves
			oval(ci, at + Vector2(0.5 * sx, 0.6) * r, Vector2(0.44, 0.19) * r, -0.5 * sx, LEAF, LEAF_EDGE, r * 0.08, alpha)
		_bud(ci, at, r * 1.0, r * 0.09, EDGE, alpha)
		_bud(ci, at, r, 0.0, PETAL, alpha)
		for sx in [-1.0, 1.0]:   # the folds
			var line := PackedVector2Array()
			for i in 7:
				var k := float(i) / 6.0
				line.append(at + Vector2(sx * 0.3 * sin(k * PI * 0.62), -0.86 + 1.3 * k) * r)
			ci.draw_polyline(line, Color(EDGE, 0.75 * alpha), maxf(1.0, r * 0.07), true)
		oval(ci, at + Vector2(-0.33, 0.06) * r, Vector2(0.09, 0.26) * r, 0.25, PETAL_LIGHT, Color.TRANSPARENT, 0.0, alpha)
		r = full
	if open <= 0.03:
		return
	var a := alpha
	var k := open
	for pass_i in 2:   # all rims first, so the petals join without lines across them
		for i in 4:
			var dir := Vector2.UP.rotated(TAU * float(i) / 4.0 + 0.4 * (1.0 - open))
			var rad := Vector2(0.5, 0.46) * r * k
			oval(ci, at + dir * r * 0.46 * k, rad + Vector2.ONE * (r * 0.08 if pass_i == 0 else 0.0), dir.angle() + PI * 0.5, EDGE if pass_i == 0 else PETAL, Color.TRANSPARENT, 0.0, a)
	for i in 4:
		var d2 := Vector2.UP.rotated(TAU * float(i) / 4.0 + 0.4 * (1.0 - open))
		oval(ci, at + d2 * r * 0.52 * k, Vector2(0.26, 0.24) * r * k, d2.angle() + PI * 0.5, PETAL_LIGHT, Color.TRANSPARENT, 0.0, a * 0.9)
	ci.draw_circle(at, r * 0.2 * k, Color(Color("C9D86A"), a))
	for i in 5:
		ci.draw_circle(at + Vector2.UP.rotated(TAU * float(i) / 5.0) * r * 0.15 * k, r * 0.06 * k, Color(EDGE, a))


static func crescent(ci, at: Vector2, r: float, alpha: float = 1.0) -> void:
	for pass_i in 2:
		var pts := crescent_outline(r, r * 0.11 if pass_i == 0 else 0.0)
		for i in pts.size():
			pts[i] += at
		ci.draw_colored_polygon(pts, Color(EDGE if pass_i == 0 else MOON, alpha))


## Outline around the origin: the disc of radius r minus a disc to its right; `grow` widens it on every side.
static func crescent_outline(r: float, grow: float) -> PackedVector2Array:
	var d := r * 0.46
	var big := r + grow
	var bite := r * 0.8 - grow
	var x := (big * big - bite * bite + d * d) / (2.0 * d)   # where the two circles meet = the tips
	var y := sqrt(maxf(0.0, big * big - x * x))
	var a0 := atan2(y, x)
	var b0 := atan2(y, x - d)
	var pts := PackedVector2Array()
	for i in 25:
		pts.append(Vector2.from_angle(lerpf(a0, TAU - a0, float(i) / 24.0)) * big)
	for i in range(1, 18):
		pts.append(Vector2(d, 0) + Vector2.from_angle(lerpf(TAU - b0, b0, float(i) / 18.0)) * bite)
	return pts


## One cell without light: deep blue with two small stars. `seed_id` places the stars, `tw` 0..1 is their twinkle.
static func night_cell(ci, r: Rect2, seed_id: int, tw: float, alpha: float = 1.0) -> void:
	ci.draw_style_box(UIKit.box(Color(NIGHT, alpha), int(r.size.x * 0.22)), r)
	ci.draw_style_box(UIKit.box(Color(NIGHT_TOP, 0.55 * alpha), int(r.size.x * 0.18)), Rect2(r.position + r.size * 0.07, Vector2(r.size.x * 0.86, r.size.y * 0.42)))
	for i in 2:
		var h := (seed_id * 73 + i * 151) % 997
		var p := r.position + Vector2(0.16 + 0.68 * float(h % 31) / 30.0, 0.16 + 0.68 * float(h % 23) / 22.0) * r.size
		var a := (0.35 + 0.5 * (tw if i == 0 else 1.0 - tw)) * alpha
		ci.draw_circle(p, r.size.x * (0.022 if i == 0 else 0.015), Color(0.9, 0.93, 1.0, a))


## Filled oval with an optional rim, turned by `rot`.
static func oval(ci, c: Vector2, rad: Vector2, rot: float, col: Color, edge: Color, edge_w: float, alpha: float) -> void:
	if rad.x < 0.6 or rad.y < 0.6:
		return
	for pass_i in (2 if edge_w > 0.0 else 1):
		var rim := edge_w > 0.0 and pass_i == 0
		if ci is Ink:
			ci.oval(c, rad + Vector2.ONE * (edge_w if rim else 0.0), rot, Color(edge if rim else col, alpha))
			continue
		var pts := PackedVector2Array()
		for i in 18:
			var a := TAU * float(i) / 18.0
			pts.append(c + Vector2(cos(a) * (rad.x + (edge_w if rim else 0.0)), sin(a) * (rad.y + (edge_w if rim else 0.0))).rotated(rot))
		ci.draw_colored_polygon(pts, Color(edge if rim else col, alpha))


## A drop: pointed at the top, round below.
static func _bud(ci, at: Vector2, r: float, grow: float, col: Color, alpha: float) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0 - PI * 0.5
		var up := maxf(0.0, -sin(a))
		pts.append(at + Vector2(cos(a) * (0.56 * r * (1.0 - 0.45 * up * up) + grow), (0.12 + sin(a) * 0.52 - 0.5 * pow(up, 4.0)) * r + sin(a) * grow * 1.4))
	ci.draw_colored_polygon(pts, Color(col, alpha))
