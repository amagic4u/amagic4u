class_name FlowerArt
extends RefCounted
## Procedural flowers. Level 1 = daisy-like, each level adds petals, size and a distinct centre,
## so levels are readable by SHAPE (petal count) as well as colour.

const PETAL_COLORS := [Color("F2A7C3"), Color("FFD35A"), Color("B79CED"), Color("FF8FA3"), Color("7FD8E8")]


static func petal_count(level: int) -> int:
	return 4 + clampi(level, 1, 5) * 2 - 2  # 4, 6, 8, 10, 12


## Painted flowers per level: [colour, stage, relative size]. Levels differ by shape (half bloom, daisy, cosmos, rose),
## by colour and by size, so they stay readable without colour.
const LEVEL_ART := [
	["yellow", "half", 0.78], ["yellow", "full", 0.88], ["purple", "full", 0.96], ["pink", "full", 1.0], ["pink", "full", 1.1],
	["purple", "full", 1.12], ["yellow", "full", 1.15], ["purple", "full", 1.18], ["pink", "full", 1.2], ["pink", "full", 1.24],
]   # levels 6-10 reuse the painted flowers and add glow, sparkles, a gold ring and a crown in code


## Illustrated version. Returns false (nothing drawn) when the images are missing, so the caller falls back to code.
static func draw_art(ci: CanvasItem, center: Vector2, size: float, level: int, growth: float, t: float) -> bool:
	var lv := clampi(level, 1, LEVEL_ART.size())
	var spec: Array = LEVEL_ART[lv - 1]
	var stage: String = spec[1]
	var k := spec[2] as float
	if growth < 0.2:
		stage = "seed"
		k = 0.8
	elif growth < 0.6:
		stage = "sprout"
		k = 0.85
	elif growth < 0.999:
		stage = "bud"
		k = 0.9
	var tex := ArtLib.tex("flower_%s_%s" % [spec[0], stage])
	if tex == null:
		return false
	var scale := size * 1.12 / 256.0 * k
	var w := tex.get_width() * scale
	var h := tex.get_height() * scale
	var base := center + Vector2(0, size * 0.52)
	var sway := sin(t * 1.6 + center.x * 0.01) * 0.04 if stage != "seed" else 0.0
	var bloom := base + Vector2(0, -h * 0.72)
	var mature := growth >= 0.999
	if lv >= 6 and mature:   # soft golden glow behind the flower
		ci.draw_circle(bloom, size * (0.46 + 0.02 * (lv - 6)), Color(1.0, 0.88, 0.4, 0.14 + 0.03 * (lv - 6)))
	ci.draw_set_transform(base, sway, Vector2.ONE)
	ci.draw_texture_rect(tex, Rect2(-w * 0.5, -h, w, h), false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if lv >= 5 and mature:
		var n := 6 + maxi(0, lv - 5) * 2
		for i in n:
			var sa := TAU * i / float(n) + t * (1.0 + 0.1 * (lv - 5))
			ci.draw_circle(bloom + Vector2(cos(sa), sin(sa)) * size * 0.42, 3.5, Color(1, 1, 1, 0.85))
	if lv >= 8 and mature:   # gold ring
		ci.draw_arc(bloom, size * 0.5, 0.0, TAU, 40, Color(1.0, 0.84, 0.3, 0.8), 3.0, false)
	if lv >= 10 and mature:  # crown mark
		var tip := bloom + Vector2(0, -size * 0.56)
		ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-14, 8), tip + Vector2(-9, -8), tip + Vector2(-3, 2), tip + Vector2(0, -12), tip + Vector2(3, 2), tip + Vector2(9, -8), tip + Vector2(14, 8)]), Color("FFD54A"))
	return true


## growth 0..1 (sprout -> flower). `t` is time in seconds for a gentle sway.
static func draw(ci: CanvasItem, center: Vector2, size: float, level: int, growth: float, t: float) -> void:
	if draw_art(ci, center, size, level, growth, t):
		return
	var lv := clampi(level, 1, 5)
	var sway := sin(t * 1.6 + center.x * 0.01) * 0.05
	var stem_h := size * (0.18 + 0.2 * growth)
	var base := center + Vector2(0, size * 0.32)
	var top := base + Vector2(sin(sway) * 14.0, -stem_h * 2.0)
	ci.draw_line(base, top, Color("2F7A4B"), maxf(4.0, size * 0.045), true)
	_leaf(ci, base.lerp(top, 0.45), -0.9 + sway, size * 0.2 * (0.5 + 0.5 * growth), Color("57B86A"))
	_leaf(ci, base.lerp(top, 0.6), 0.9 + sway, size * 0.17 * (0.5 + 0.5 * growth), Color("3FA05A"))
	if growth < 0.999:
		# Bud/sprout while growing
		ci.draw_circle(top, size * (0.05 + 0.07 * growth), Color("57B86A"))
		return
	var n := petal_count(lv)
	var r := size * (0.17 + 0.03 * lv)
	var col: Color = PETAL_COLORS[lv - 1]
	for i in n:
		var a := TAU * i / n + t * 0.15
		ci.draw_circle(top + Vector2(cos(a), sin(a)) * r * 0.78, r * 0.52, col)
	ci.draw_circle(top, r * 0.62, col.lightened(0.25))
	ci.draw_circle(top, r * 0.4, Color("FFC94D"))
	if lv >= 3:
		ci.draw_circle(top + Vector2(-r * 0.12, -r * 0.12), r * 0.12, Color(1, 1, 1, 0.7))
	if lv >= 5:
		for k in 6:
			var sa := TAU * k / 6.0 + t
			ci.draw_circle(top + Vector2(cos(sa), sin(sa)) * r * 1.5, 3.5, Color(1, 1, 1, 0.8))


static func _leaf(ci: CanvasItem, pos: Vector2, angle: float, len: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var a := float(i) / 8.0
		pts.append(Vector2(sin(PI * a) * len * 0.32, -a * len))
	for i in range(8, -1, -1):
		var a := float(i) / 8.0
		pts.append(Vector2(-sin(PI * a) * len * 0.32, -a * len))
	var xf := Transform2D(angle, pos)
	var out := PackedVector2Array()
	for p in pts:
		out.append(xf * p)
	ci.draw_colored_polygon(out, col)
