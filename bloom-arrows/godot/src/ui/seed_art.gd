class_name SeedArt
extends RefCounted
## Code-drawn pieces of "씨앗 지키기": a plant that grows from a seed to a flower, the ring that counts its growth, a drop.

const SOIL := Color("8A5A34")
const SOIL_DK := Color("5A3518")
const LEAF := Color("7CC455")
const LEAF_EDGE := Color("2F5A34")
const PETAL := Color("F0525A")   # a red tulip: no tile of the board has this shape or colour
const PETAL_LIGHT := Color("FF9C98")
const PETAL_DARK := Color("C93440")
const EDGE := Color("7A1C28")
const SEED := Color("E0AE6A")
const DROP := Color("58B7F2")
const DRY := Color("CDB48A")
const DANGER := Color("E2503C")


## A plant in its little mound of soil, `g` = growth 0 (seed) .. SeedCare.GROWN (open flower); any value between is fine.
## `at` is the middle of the picture, `r` half its height.
static func plant(ci, at: Vector2, r: float, g: float, alpha: float = 1.0, sway: float = 0.0) -> void:
	g = clampf(g, 0.0, float(SeedCare.GROWN))
	var ground := at + Vector2(0, r * 0.62)
	var k := g / float(SeedCare.GROWN)
	if g < 1.0:   # the seed sinks into the soil while the sprout comes up
		MoonArt.oval(ci, ground + Vector2(0, -r * (0.34 - 0.3 * g)), Vector2(0.34, 0.45) * r, 0.35, SEED, SOIL_DK, r * 0.09, alpha)
		MoonArt.oval(ci, ground + Vector2(-r * 0.07, -r * (0.42 - 0.3 * g)), Vector2(0.09, 0.18) * r, 0.35, Color("F8DDAE"), Color.TRANSPARENT, 0.0, alpha)
	if g > 0.05:
		var grow := minf(1.0, g)
		var top := ground + Vector2(sway * r * k, -r * (0.55 * grow + 0.62 * maxf(0.0, k - 0.33)))
		ci.draw_line(ground, top, Color(LEAF_EDGE, alpha), maxf(2.0, r * 0.2))
		ci.draw_line(ground, top, Color(LEAF, alpha), maxf(1.0, r * 0.1))
		for sx in [-1.0, 1.0]:
			var leaf := top.lerp(ground, 0.0 if g <= 1.0 else minf(0.55, (g - 1.0) * 0.55))
			MoonArt.oval(ci, leaf + Vector2(0.36 * sx, -0.14) * r * grow, Vector2(0.38, 0.2) * r * grow, -0.5 * sx, LEAF, LEAF_EDGE, r * 0.08 * grow, alpha)
		if g > 1.0:
			var bud := clampf(g - 1.0, 0.0, 1.0)
			var open := clampf(g - 2.0, 0.0, 1.0)
			if open < 0.6:
				MoonArt.oval(ci, top + Vector2(0, -0.08) * r, Vector2(0.27, 0.4) * r * bud, 0.0, PETAL, EDGE, r * 0.08 * bud, alpha)
				MoonArt.oval(ci, top + Vector2(-0.06, -0.14) * r, Vector2(0.06, 0.15) * r * bud, 0.15, PETAL_LIGHT, Color.TRANSPARENT, 0.0, alpha)
			if open > 0.05:
				flower(ci, top - Vector2(0, r * 0.12), r * 0.66 * open, alpha)
	MoonArt.oval(ci, ground + Vector2(0, r * 0.1), Vector2(0.52, 0.17) * r, 0.0, SOIL, SOIL_DK, r * 0.08, alpha)


## The open flower alone: a tulip, two petals leaning out behind and one in front.
static func flower(ci, at: Vector2, r: float, alpha: float = 1.0) -> void:
	var w := r * 0.1
	MoonArt.oval(ci, at + Vector2(0, -0.12) * r, Vector2(0.26, 0.62) * r, 0.0, PETAL_DARK, EDGE, w, alpha)
	for sx in [-1.0, 1.0]:
		MoonArt.oval(ci, at + Vector2(0.4 * sx, 0.04) * r, Vector2(0.33, 0.72) * r, 0.3 * sx, PETAL, EDGE, w, alpha)
		MoonArt.oval(ci, at + Vector2(0.52 * sx, -0.12) * r, Vector2(0.08, 0.34) * r, 0.3 * sx, PETAL_LIGHT, Color.TRANSPARENT, 0.0, alpha)
	MoonArt.oval(ci, at + Vector2(0, 0.2) * r, Vector2(0.4, 0.6) * r, 0.0, PETAL, EDGE, w, alpha)
	MoonArt.oval(ci, at + Vector2(-0.12, 0.08) * r, Vector2(0.1, 0.32) * r, 0.1, PETAL_LIGHT, Color.TRANSPARENT, 0.0, alpha)


## Round badge: one part of the ring per step of growth. `have` parts are full, the ones up to `soon` are about to be.
static func badge(ci, at: Vector2, r: float, have: int, soon: int, danger: bool) -> void:
	if ci is Ink and at != Vector2.ZERO:
		ci.stamp(["seed badge", r, have, soon, danger], at, func(i: Ink) -> void: badge(i, Vector2.ZERO, r, have, soon, danger))
		return
	ci.draw_circle(at + Vector2(0, r * 0.08), r * 1.12, Color(0, 0, 0, 0.25))
	ci.draw_circle(at, r * 1.1, SOIL_DK)
	ci.draw_circle(at, r * 0.84, Color("FFF6DF") if not danger else Color("FFD9CF"))
	var part := TAU / float(SeedCare.GROWN)
	for i in SeedCare.GROWN:
		var a := -PI * 0.5 + part * float(i)
		var col := DRY
		if i < have:
			col = DROP if not danger else DANGER
		elif i < soon:
			col = Color("BFE6FF")
		ci.draw_arc(at, r * 0.95, a + 0.14, a + part - 0.14, 10, col, r * 0.2, true)


static func drop(ci, at: Vector2, r: float, alpha: float = 1.0) -> void:
	for pass_i in 2:
		var g := r * 0.2 if pass_i == 0 else 0.0
		var pts := PackedVector2Array([at + Vector2(0, -r * 1.25 - g * 1.6)])
		for i in 13:
			var a := lerpf(-0.45, PI + 0.45, float(i) / 12.0)
			pts.append(at + Vector2(cos(a), sin(a)) * (r * 0.72 + g))
		ci.draw_colored_polygon(pts, Color(Color("1F6FA8") if pass_i == 0 else DROP, alpha))
	ci.draw_circle(at + Vector2(-r * 0.22, r * 0.1), r * 0.16, Color(1, 1, 1, 0.85 * alpha))
