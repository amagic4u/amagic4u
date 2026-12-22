class_name DreamArt
extends RefCounted
## The sign of "꿈의 정원": a flower whose three petals carry the colours of the three puzzles it joins.

const PETALS := [Color("8E6BE8"), Color("FFD35A"), Color("F0525A")]        # butterfly, moonflower, tulip
const EDGES := [Color("4B3390"), Color("9A6A10"), Color("7A1C28")]
const HEART := Color("FFF6DF")
const HEART_EDGE := Color("7A5230")


## `done`: with a star at its heart.
static func flower(ci: CanvasItem, at: Vector2, r: float, alpha: float = 1.0, done: bool = false) -> void:
	var w := maxf(1.5, r * 0.09)
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI / 6.0
		MoonArt.oval(ci, at + Vector2(cos(a), sin(a)) * r * 0.62, Vector2(0.26, 0.12) * r, a + PI * 0.5, Color("6DB553"), Color("3C6E2C"), w * 0.8, alpha)
	for i in 3:
		var a := TAU * float(i) / 3.0 - PI * 0.5
		var d := Vector2(cos(a), sin(a))
		MoonArt.oval(ci, at + d * r * 0.52, Vector2(0.46, 0.4) * r, a, PETALS[i], EDGES[i], w, alpha)
		MoonArt.oval(ci, at + d * r * 0.62 + Vector2(-0.08, -0.1) * r, Vector2(0.15, 0.09) * r, -0.5, Color(PETALS[i]).lightened(0.45), Color.TRANSPARENT, 0.0, alpha)
	ci.draw_circle(at, r * 0.27 + w, Color(HEART_EDGE, alpha))
	ci.draw_circle(at, r * 0.27, Color(HEART, alpha))
	if done:
		ci.draw_colored_polygon(VineBar.star_poly(at, r * 0.25), Color(Color("F2A71B"), alpha))
