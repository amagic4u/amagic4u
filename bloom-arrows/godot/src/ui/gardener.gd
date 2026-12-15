class_name Gardener
extends Node2D
## Round gardener portrait (straw hat, braids) for the HUD, drawn in code. Origin is the portrait centre.

const R := 46.0
const TICK := 1.0 / 30.0

## 0 = calm, 1 = few moves left (trembles, sweats), 2 = last move (trembles harder).
var urgency := 0:
	set(v):
		urgency = v
		queue_redraw()
var _t := 0.0
var _acc := 0.0
var _hop := 0.0
var _sparks: Array = []   # [angle, age]


func _ready() -> void:
	set_process(not EffectsPref.reduced)


## A small happy jump with sparkles (combo grows, a star lights up).
func cheer(sparkle := true) -> void:
	if EffectsPref.reduced:
		return
	_hop = 1.0
	if sparkle:
		for i in 4:
			_sparks.append([randf() * TAU, 0.0])
	set_process(true)


## Motion of the portrait at time t: {"scale": Vector2, "rot": float, "off": Vector2}. Pure, so it can be tested.
static func motion(t: float, p_urgency: int, hop: float) -> Dictionary:
	var breath := 1.0 + 0.022 * sin(t * 2.1)
	var rot := 0.026 * sin(t * 1.3)
	var off := Vector2(0, -absf(sin(clampf(hop, 0.0, 1.0) * PI)) * 9.0)
	if p_urgency > 0:
		var amp := 1.1 if p_urgency == 1 else 2.2
		var f := 31.0 if p_urgency == 1 else 47.0
		off += Vector2(sin(t * f) * amp, cos(t * f * 0.83) * amp * 0.4)
		breath = 1.0 + 0.012 * sin(t * (6.0 if p_urgency == 1 else 11.0))
	return {"scale": Vector2(breath, breath), "rot": rot, "off": off}


## Which expression picture to use: "worried" when moves run out, "cheer" right after a happy hop, else "idle".
static func mood_name(p_urgency: int, hop: float) -> String:
	if p_urgency > 0:
		return "worried"
	return "cheer" if hop > 0.05 else "idle"


## Expression picture when the artist supplied one (hud_portrait_<mood>.png), otherwise the single portrait.
static func portrait_texture(mood: String) -> Texture2D:
	var t := ArtLib.tex("hud_portrait_" + mood)
	return t if t != null else ArtLib.tex("hud_portrait")


func _process(delta: float) -> void:
	if EffectsPref.reduced:
		return
	_t += delta
	_hop = maxf(0.0, _hop - delta * 2.4)
	for sp in _sparks:
		sp[1] += delta
	_sparks = _sparks.filter(func(sp): return sp[1] < 0.7)
	_acc += delta
	if _acc >= TICK:
		_acc = 0.0
		queue_redraw()


func _draw() -> void:
	var m := motion(_t, urgency, _hop)
	draw_set_transform(m["off"], m["rot"], m["scale"])
	_draw_portrait()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if urgency > 0:   # ring turns reddish and a sweat drop slides down the cheek
		draw_arc(Vector2.ZERO, R + 12.0, 0.0, TAU, 48, Color(0.93, 0.25, 0.15, 0.35 if urgency == 1 else 0.55), 4.0, true)
		var fall := fmod(_t * 0.9, 1.0)
		if ArtLib.tex("hud_portrait_worried") != null:   # the worried picture already has its own sweat drop
			fall = -1.0
		var dp := Vector2(R * 0.72, -R * 0.45 + fall * R * 0.9)
		if fall >= 0.0:
			draw_circle(dp + Vector2(0, 3), 4.6, Color("8FD8F2", 0.95 * (1.0 - fall * 0.5)))
			draw_colored_polygon(PackedVector2Array([dp + Vector2(0, -8), dp + Vector2(-3.8, 1), dp + Vector2(3.8, 1)]), Color("8FD8F2", 0.95 * (1.0 - fall * 0.5)))
	for sp in _sparks:
		var k: float = sp[1] / 0.7
		var c := Vector2(cos(sp[0]), sin(sp[0])) * (R + 10.0 + 22.0 * k)
		draw_colored_polygon(VineBar.star_poly(c, 7.0 * (1.0 - k) + 2.0), Color("FFD35A", 1.0 - k))


func _draw_portrait() -> void:
	var art := portrait_texture(mood_name(urgency, _hop))
	if art != null:
		var k := 2.0 * (R + 14.0) / maxf(art.get_width(), art.get_height())
		var sz := Vector2(art.get_width(), art.get_height()) * k
		draw_texture_rect(art, Rect2(-sz * 0.5, sz), false)
		return
	draw_circle(Vector2.ZERO, R + 5, Color(0, 0, 0, 0.2))
	draw_circle(Vector2.ZERO, R + 3, Palette.PAPER)
	draw_circle(Vector2.ZERO, R, Color("BFE3A8"))
	# braids and hair
	draw_circle(Vector2(-30, 16), 11, Color("6B4430"))
	draw_circle(Vector2(30, 16), 11, Color("6B4430"))
		# shoulders / overalls
	draw_colored_polygon(_shoulders(), Color("4F86C6"))
	# face
	draw_circle(Vector2(0, 6), 27, Color("F8D3B0"))
	draw_circle(Vector2(-14, 14), 6, Color("F4A6A0", 0.75))
	draw_circle(Vector2(14, 14), 6, Color("F4A6A0", 0.75))
	draw_circle(Vector2(-10, 4), 3.4, Palette.INK)
	draw_circle(Vector2(10, 4), 3.4, Palette.INK)
	draw_arc(Vector2(0, 12), 9, 0.25, PI - 0.25, 10, Color("B5524A"), 3.0, true)
	# straw hat
	var brim := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		brim.append(Vector2(0, -14) + Vector2(cos(a) * 46, sin(a) * 13))
	draw_colored_polygon(brim, Color("E8C97A"))
	draw_colored_polygon(_dome(), Color("F0D88E"))
	draw_rect(Rect2(-24, -24, 48, 8), Color("B5524A"))
	draw_circle(Vector2(20, -22), 6, Palette.ACCENT)
	draw_circle(Vector2(20, -22), 2.5, Color("FFD35A"))


func _dome() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(Vector2(0, -14) + Vector2(cos(a) * 26, sin(a) * 26))
	return pts


## Lower segment of the portrait circle, so the clothes never leave the ring.
func _shoulders() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var a0 := asin(30.0 / R)
	for i in 13:
		var a := a0 + (PI - 2.0 * a0) * i / 12.0
		pts.append(Vector2(cos(a), sin(a)) * R)
	return pts
