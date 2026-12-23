class_name ButterflyArt
extends RefCounted
## One code-drawn butterfly for everything the secret garden shows: board marks, goal bar, panel, button, yard.
## `ci` is the item that draws or an Ink that collects for it.

const WINGS := [Color("8E6BE8"), Color("F07FB0"), Color("F5A93B")]
const EDGE := Color("3B2466")
const BODY := Color("4A3020")


## `r` = wing span / 2, `flap` 0 (closed) .. 1 (open), `angle` = direction of the head (0 = up).
static func draw(ci, at: Vector2, r: float, flap: float = 1.0, alpha: float = 1.0, kind: int = 0, angle: float = 0.0) -> void:
	var col: Color = WINGS[posmod(kind, WINGS.size())]
	var light := col.lerp(Color.WHITE, 0.45)
	var w := lerpf(0.28, 1.0, clampf(flap, 0.0, 1.0))
	for pass_i in 2:   # dark rim first, then the wings, so the rim is even on every background
		var grow := r * 0.09 if pass_i == 0 else 0.0
		for sx in [-1.0, 1.0]:
			_wing(ci, at, Vector2(0.52 * sx * w, -0.34) * r, Vector2(0.50 * w * r + grow, 0.44 * r + grow), -0.55 * sx, Color(EDGE, alpha) if pass_i == 0 else Color(col, alpha), angle)
			_wing(ci, at, Vector2(0.38 * sx * w, 0.36) * r, Vector2(0.35 * w * r + grow, 0.36 * r + grow), 0.5 * sx, Color(EDGE, alpha) if pass_i == 0 else Color(col.darkened(0.08), alpha), angle)
	for sx in [-1.0, 1.0]:
		_wing(ci, at, Vector2(0.50 * sx * w, -0.34) * r, Vector2(0.30 * w, 0.26) * r, -0.55 * sx, Color(light, alpha), angle)
		_wing(ci, at, Vector2(0.38 * sx * w, 0.38) * r, Vector2(0.17 * w, 0.18) * r, 0.0, Color(light, alpha), angle)
		var root := at + Vector2(0.03 * sx, -0.44).rotated(angle) * r
		var tip := at + Vector2(0.20 * sx, -0.80).rotated(angle) * r
		ci.draw_line(root, tip, Color(BODY, alpha), maxf(1.2, r * 0.05), true)
		ci.draw_circle(tip, maxf(1.2, r * 0.05), Color(BODY, alpha))
	_wing(ci, at, Vector2(0, 0.02) * r, Vector2(0.09, 0.46) * r, 0.0, Color(BODY, alpha), angle)


static func _wing(ci, at: Vector2, off: Vector2, rad: Vector2, tilt: float, col: Color, angle: float) -> void:
	if ci is Ink:
		ci.oval(at + off.rotated(angle), rad, tilt + angle, col)
		return
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * float(i) / 18.0
		pts.append(at + (off + Vector2(cos(a) * rad.x, sin(a) * rad.y).rotated(tilt)).rotated(angle))
	ci.draw_colored_polygon(pts, col)


## Wing opening over time: a lazy beat with a short rest, faster when `busy`.
static func flap_at(t: float, phase: float, busy: bool = false) -> float:
	if busy:
		return 0.5 + 0.5 * sin(t * 22.0 + phase)
	return 0.62 + 0.38 * sin(t * 3.2 + phase)
