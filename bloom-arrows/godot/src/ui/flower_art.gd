class_name FlowerArt
extends RefCounted
## Procedural flowers. Level 1 = daisy-like, each level adds petals, size and a distinct centre,
## so levels are readable by SHAPE (petal count) as well as colour.

## Gust strength: 1 normally, higher while the yard's full view is open (trees, bushes and flowers sway more).
static var wind := 1.0

const PETAL_COLORS := [Color("F2A7C3"), Color("FFD35A"), Color("B79CED"), Color("FF8FA3"), Color("7FD8E8")]


static func petal_count(level: int) -> int:
	return 4 + clampi(level, 1, 5) * 2 - 2  # 4, 6, 8, 10, 12


## Painted flowers per level: [colour, stage, relative size]. Levels differ by shape (half bloom, daisy, cosmos, rose),
## by colour and by size, so they stay readable without colour.
const LEVEL_ART := [
	["yellow", "half", 0.78], ["yellow", "full", 0.88], ["purple", "full", 0.96], ["pink", "full", 1.0], ["pink", "full", 1.1],
	["purple", "full", 1.12], ["yellow", "full", 1.15], ["purple", "full", 1.18], ["pink", "full", 1.2], ["pink", "full", 1.24],
]   # levels 6-10 reuse the painted flowers and add glow, sparkles, a gold ring and a crown in code


## The glow behind a mature flower of level 6 and up. The garden and the yard both call this, so a level looks the same
## in both. `size` is the garden's flower size (a flower's picture is about 1.1 x size tall).
static func aura_back(ci: CanvasItem, bloom: Vector2, size: float, lv: int) -> void:
	if lv >= 6:
		ci.draw_circle(bloom, size * (0.46 + 0.02 * (lv - 6)), Color(1.0, 0.88, 0.4, 0.14 + 0.03 * (lv - 6)))


## White sparkles circling the level 5 flower (levels 6 and up have their own painting, so they only get the glow).
static func aura_front(ci: CanvasItem, bloom: Vector2, size: float, lv: int, t: float, custom: bool) -> void:
	if lv >= 5 and not custom:
		var n := 6 + maxi(0, lv - 5) * 2
		for i in n:
			var sa := TAU * i / float(n) + t * (1.0 + 0.1 * (lv - 5))
			ci.draw_circle(bloom + Vector2(cos(sa), sin(sa)) * size * 0.42, 3.5, Color(1, 1, 1, 0.85))


## Tint that turns a painted flower into its variant (multiplies the picture, so it shifts the hue).
static func variant_tint(colour: String) -> Color:
	match colour:
		"yellow": return Color(1.0, 0.55, 0.45)
		"purple": return Color(0.55, 0.75, 1.0)
		_: return Color(0.75, 0.85, 1.0)


## Illustrated version. Returns false (nothing drawn) when the images are missing, so the caller falls back to code.
static func draw_art(ci: CanvasItem, center: Vector2, size: float, level: int, growth: float, t: float, variant: int = 0, tilt: float = 0.0) -> bool:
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
	var custom := false   # mature flower painted for this level (variant, or levels 6-10) instead of a recoloured shared one
	if growth >= 0.999:
		var own: Texture2D = ArtLib.tex("flower_v%d" % lv) if variant > 0 else (ArtLib.tex("flower_l%d" % lv) if lv >= 6 else null)
		if own != null:
			tex = own
			custom = true
	if tex == null:
		return false
	var scale := size * 1.12 / 256.0 * k
	var w := tex.get_width() * scale
	var h := tex.get_height() * scale
	var base := center + Vector2(0, size * 0.52)
	var sway := sin(t * 1.6 + center.x * 0.01) * 0.04 * wind if stage != "seed" else 0.0
	var bloom := base + Vector2(0, -h * 0.72).rotated(tilt)
	var mature := growth >= 0.999
	var tint := variant_tint(spec[0]) if (variant > 0 and not custom) else Color.WHITE
	var aura := variant_tint(spec[0]).lerp(Color(1, 0.95, 0.7), 0.55)
	if mature:
		aura_back(ci, bloom, size, lv)
	if variant > 0 and mature:   # pulsing halo behind a variant
		var pulse := 0.5 + 0.5 * sin(t * 2.2 + center.x * 0.02)
		ci.draw_circle(bloom, size * 0.6, Color(aura.r, aura.g, aura.b, 0.12 + 0.07 * pulse))
		ci.draw_circle(bloom, size * 0.4, Color(aura.r, aura.g, aura.b, 0.16 + 0.1 * pulse))
	ci.draw_set_transform(base, sway + tilt, Vector2.ONE)
	ci.draw_texture_rect(tex, Rect2(-w * 0.5, -h, w, h), false, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if mature:
		aura_front(ci, bloom, size, lv, t, custom)
	if variant > 0 and mature and not custom:   # four-point twinkles circling a variant
		for q in 3:
			var ang := float(q) * 2.09 + t * 0.7
			var sp := bloom + Vector2(cos(ang), sin(ang) * 0.85) * size * 0.46
			var tw := maxf(0.0, sin(t * 3.0 + float(q) * 2.1))
			var rr := size * 0.07 * (0.4 + tw)
			var sc := Color(1, 0.97, 0.8, 0.3 + 0.7 * tw)
			ci.draw_line(sp - Vector2(rr, 0), sp + Vector2(rr, 0), sc, 2.0, true)
			ci.draw_line(sp - Vector2(0, rr), sp + Vector2(0, rr), sc, 2.0, true)
	if lv >= 8 and mature and not custom:   # gold ring
		ci.draw_arc(bloom, size * 0.5, 0.0, TAU, 40, Color(1.0, 0.84, 0.3, 0.8), 3.0, false)
	if lv >= 10 and mature and not custom:  # crown mark
		var tip := bloom + Vector2(0, -size * 0.56).rotated(tilt)
		ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-14, 8), tip + Vector2(-9, -8), tip + Vector2(-3, 2), tip + Vector2(0, -12), tip + Vector2(3, 2), tip + Vector2(9, -8), tip + Vector2(14, 8)]), Color("FFD54A"))
	return true


## growth 0..1 (sprout -> flower). `t` is time in seconds for a gentle sway. `tilt` (radians, painted flowers only) leans
## the flower about its base.
static func draw(ci: CanvasItem, center: Vector2, size: float, level: int, growth: float, t: float, variant: int = 0, tilt: float = 0.0) -> void:
	if draw_art(ci, center, size, level, growth, t, variant, tilt):
		return
	var lv := clampi(level, 1, 5)
	var sway := sin(t * 1.6 + center.x * 0.01) * 0.05 * wind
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
