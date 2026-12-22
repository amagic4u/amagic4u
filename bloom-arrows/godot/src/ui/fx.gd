class_name Fx
extends Node2D
## Lightweight code-drawn effects: petal bursts, rings, floating texts, confetti. One node, one _draw.
## Hard caps keep low-end phones at 60 fps: MAX_PARTICLES petals/confetti at once, MAX_TEXTS floating texts.

const MAX_PARTICLES := 120
const MAX_RINGS := 16
const MAX_TEXTS := 6
const MAX_FLIES := 14
const MAX_BLOOMS := 4

var _parts: Array = []   # {p, v, rot, spin, life, t, col, size, kind}
var _rings: Array = []   # {p, t, life, col, r0, r1}
var _texts: Array = []   # {p, t, life, text, col, size}
var _flies: Array = []   # {a, b, c, t, life, col, size}: lights on a curve from a over b to c
var _blooms: Array = []  # {p, t, life, col, r}: one big flower that opens and fades
var _font: Font
var reduced := false     # accessibility: fewer particles

func _ready() -> void:
	z_index = 8
	_font = UIKit.font()
	set_process(false)


## The points a move earned decide how big its show is. Tier 0 below 60, 1 from 60, 2 from 120, 3 from 200 [추정].
const SCORE_TIERS := [60, 120, 200]
const TIER_PETALS := [3, 5, 7, 9]          # petals per removed tile ...
const TIER_BUDGET := [30, 45, 60, 72]      # ... within a total per move, so a long path never pushes its own first petals or the confetti out of MAX_PARTICLES
const TIER_ORBS := [0, 3, 6, 10]           # lights that carry the points up to the score plate
const TIER_SHAKE := [0.0, 4.0, 8.0, 14.0]
const TIER_ZOOM := [0.0, 0.0, 0.015, 0.03] # the board leans in for a moment
const TIER_HOLD := [0.0, 0.0, 0.0, 0.09]   # seconds everything holds its breath before the biggest one goes off
const TIER_HAPTIC := [18, 30, 48, 70]
const TIER_TEXT := [44, 54, 64, 80]


static func score_tier(points: int) -> int:
	var t := 0
	for limit in SCORE_TIERS:
		t += 1 if points >= int(limit) else 0
	return t


static func petals_per_tile(tiles: int, tier: int) -> int:
	return clampi(int(TIER_BUDGET[tier]) / maxi(tiles, 1), 1, int(TIER_PETALS[tier]))


static var PETAL := PackedVector2Array([Vector2(-1, 0), Vector2(-0.45, -0.5), Vector2(0.4, -0.42), Vector2(1.0, 0),
	Vector2(0.4, 0.42), Vector2(-0.45, 0.5)])
## A round flower petal like the ones on the tiles: base at (0, 0), tip at (1, 0).
static var ROUND_PETAL := _round_petal()


static func _round_petal() -> PackedVector2Array:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in 13:
		var x := 0.5 - 0.5 * cos(PI * float(i) / 12.0)
		var w := 0.40 * pow(sin(PI * pow(x, 1.35)), 0.62)
		top.append(Vector2(x, -w))
		if i > 0 and i < 12:
			bottom.append(Vector2(x, w))
	bottom.reverse()
	top.append_array(bottom)
	return top


## A five-petal flower in the tiles' style: darker rim, light petals, golden middle. `turn` rotates it, `alpha` fades it.
static func draw_flower(ci: CanvasItem, at: Vector2, r: float, col: Color, alpha: float, turn: float, middle := true) -> void:
	if r < 1.0 or alpha <= 0.0:
		return
	for i in 5:
		var ang := TAU * float(i) / 5.0 + turn - PI * 0.5
		ci.draw_set_transform(at, ang, Vector2(r, r))
		ci.draw_colored_polygon(ROUND_PETAL, Color(col.darkened(0.12), alpha))
		ci.draw_set_transform(at + Vector2.from_angle(ang) * r * 0.05, ang, Vector2(r * 0.88, r * 0.84))
		ci.draw_colored_polygon(ROUND_PETAL, Color(col.lerp(Color("FFF8E6"), 0.55), alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if middle:
		ci.draw_circle(at, r * 0.21, Color(Color("E08A1E"), alpha))
		ci.draw_circle(at, r * 0.17, Color(Color("FFD35C"), alpha))


static var SPARKLE := PackedVector2Array([Vector2(0, -1), Vector2(0.22, -0.22), Vector2(1, 0), Vector2(0.22, 0.22),
	Vector2(0, 1), Vector2(-0.22, 0.22), Vector2(-1, 0), Vector2(-0.22, -0.22)])


## Petal burst. kind: 0 petal (pointed leaf, flutters), 1 confetti (rects), 2 spark (small circles), 3 sparkle (4-point star)
func burst(pos: Vector2, col: Color, count: int, speed := 260.0, kind := 0) -> void:
	if reduced:
		count = maxi(1, count / 3)
	for i in count:
		if _parts.size() >= MAX_PARTICLES:
			_parts.pop_front()
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * randf_range(0.35, 1.0) * speed
		_parts.append({"p": pos, "v": v, "rot": randf() * TAU, "spin": randf_range(-9, 9),
			"life": randf_range(0.45, 0.85), "t": 0.0, "col": col.lerp(Color.WHITE, randf() * 0.35),
			"size": randf_range(11, 19) if kind < 2 else (randf_range(3, 6) if kind == 2 else randf_range(10, 16)), "kind": kind})
	set_process(true)


func ring(pos: Vector2, col: Color, r0 := 20.0, r1 := 90.0, life := 0.35) -> void:
	if _rings.size() >= MAX_RINGS:
		_rings.pop_front()
	_rings.append({"p": pos, "t": 0.0, "life": life, "col": col, "r0": r0, "r1": r1})
	set_process(true)


func float_text(pos: Vector2, text: String, col: Color, size := 40) -> void:
	if _texts.size() >= MAX_TEXTS:
		_texts.pop_front()
	_texts.append({"p": pos, "t": 0.0, "life": 0.95, "text": text, "col": col, "size": size})
	set_process(true)


## `count` lights leave `from` one after another, swing out and land on `to`; `landed` runs once when the first one arrives (never when none fly).
func fly(from: Vector2, to: Vector2, col: Color, count: int, landed := Callable()) -> void:
	if reduced:
		count = mini(count, 1)
	for i in count:
		if _flies.size() >= MAX_FLIES:
			break
		var side := Vector2(randf_range(-150.0, 150.0), randf_range(-30.0, 90.0))
		_flies.append({"a": from, "b": from.lerp(to, 0.35) + side, "c": to, "t": -0.045 * i, "life": randf_range(0.5, 0.62), "col": col.lerp(Color.WHITE, randf() * 0.4),
			"size": randf_range(12.0, 18.0), "landed": landed if i == 0 else Callable()})
	set_process(true)


static func fly_pos(a: Vector2, b: Vector2, c: Vector2, k: float) -> Vector2:
	var e := clampf(k, 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	return a.lerp(b, e).lerp(b.lerp(c, e), e)


## One big flower opens at `pos` (radius `r`), turns a little and fades.
func bloom(pos: Vector2, col: Color, r: float) -> void:
	if reduced:
		return
	if _blooms.size() >= MAX_BLOOMS:
		_blooms.pop_front()
	_blooms.append({"p": pos, "t": 0.0, "life": 0.7, "col": col, "r": r})
	set_process(true)


## Confetti rain from the top edge across `width`.
func confetti(width: float, count := 60) -> void:
	var cols := Palette.TILE_COLORS
	for i in (count / 3 if reduced else count):
		if _parts.size() >= MAX_PARTICLES:
			break
		_parts.append({"p": Vector2(randf() * width, -20.0 - randf() * 120.0),
			"v": Vector2(randf_range(-60, 60), randf_range(180, 420)), "rot": randf() * TAU, "spin": randf_range(-6, 6),
			"life": randf_range(1.2, 2.0), "t": 0.0, "col": cols[randi() % cols.size()], "size": randf_range(9, 15), "kind": 1})
	set_process(true)


func clear_all() -> void:
	_parts.clear()
	_rings.clear()
	_texts.clear()
	_flies.clear()
	_blooms.clear()
	queue_redraw()


func is_busy() -> bool:
	return not (_parts.is_empty() and _rings.is_empty() and _texts.is_empty() and _flies.is_empty() and _blooms.is_empty())


func _process(delta: float) -> void:
	for q in _parts:
		q["t"] += delta
		q["v"].y += 520.0 * delta if q["kind"] < 2 else 0.0
		if q["kind"] == 0:
			q["p"].x += sin(q["t"] * 9.0 + q["rot"]) * 38.0 * delta   # gentle sway
		q["v"] *= (1.0 - 1.6 * delta) if q["kind"] == 0 else 1.0
		q["p"] += q["v"] * delta
		q["rot"] += q["spin"] * delta
	_parts = _parts.filter(func(q): return q["t"] < q["life"])
	for r in _rings:
		r["t"] += delta
	_rings = _rings.filter(func(r): return r["t"] < r["life"])
	for x in _texts:
		x["t"] += delta
		x["p"].y -= 70.0 * delta
	_texts = _texts.filter(func(x): return x["t"] < x["life"])
	for b in _blooms:
		b["t"] += delta
	_blooms = _blooms.filter(func(b): return b["t"] < b["life"])
	var arrived: Array[Callable] = []
	for f in _flies:
		f["t"] += delta
		if f["t"] >= f["life"] and (f["landed"] as Callable).is_valid():
			arrived.append(f["landed"])
	_flies = _flies.filter(func(f): return f["t"] < f["life"])
	for call_ in arrived:
		call_.call()
	queue_redraw()
	if not is_busy():
		set_process(false)


func _draw() -> void:
	for b in _blooms:   # a second, paler flower opens behind the first one
		var k: float = b["t"] / b["life"]
		var a := 1.0 - smoothstep(0.45, 1.0, k)
		var back := 1.0 - pow(1.0 - clampf((k - 0.08) / 0.45, 0.0, 1.0), 3.0)
		var front := 1.0 - pow(1.0 - clampf(k / 0.4, 0.0, 1.0), 3.0)
		draw_flower(self, b["p"], b["r"] * back, (b["col"] as Color).lerp(Color.WHITE, 0.45), a * 0.6, PI / 5.0 - k * 0.35, false)
		draw_flower(self, b["p"], b["r"] * 0.72 * front, b["col"], a * 0.9, k * 0.5)
	for r in _rings:
		var k: float = r["t"] / r["life"]
		var e := 1.0 - pow(1.0 - k, 3.0)
		draw_arc(r["p"], lerpf(r["r0"], r["r1"], e), 0.0, TAU, 40, Color(r["col"], 1.0 - k), 8.0 * (1.0 - k) + 1.0)
	for q in _parts:
		var k: float = q["t"] / q["life"]
		var c: Color = Color(q["col"], 1.0 - k * k)
		draw_set_transform(q["p"], q["rot"], Vector2.ONE)
		match q["kind"]:
			0:   # petal: pointed leaf, width flutters like a turning petal
				var flut := 0.55 + 0.45 * absf(sin(q["t"] * 8.0 + q["rot"]))
				draw_set_transform(q["p"], q["rot"], Vector2(q["size"], q["size"] * 0.8 * flut))
				draw_colored_polygon(PETAL, c)
			3:   # sparkle star, pulses smaller as it fades
				var sc: float = q["size"] * (1.0 - k * 0.6)
				draw_set_transform(q["p"], q["rot"], Vector2(sc, sc))
				draw_colored_polygon(SPARKLE, c)
			1:
				draw_rect(Rect2(-q["size"] * 0.5, -q["size"] * 0.3, q["size"], q["size"] * 0.6), c)
			_:
				draw_circle(Vector2.ZERO, q["size"] * (1.0 - k * 0.5), c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for f in _flies:
		var k: float = f["t"] / f["life"]
		if k < 0.0:
			continue
		for tail in 3:   # the light and two smaller ones behind it
			var kk := k - 0.05 * tail
			if kk < 0.0:
				continue
			var sc: float = f["size"] * (1.0 - 0.28 * tail)
			draw_set_transform(fly_pos(f["a"], f["b"], f["c"], kk), kk * 7.0, Vector2(sc, sc))
			draw_colored_polygon(SPARKLE, Color(f["col"], 1.0 - 0.32 * tail))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for x in _texts:
		var k: float = x["t"] / x["life"]
		var s: float = 1.0 + 0.35 * sin(minf(k * 4.0, 1.0) * PI * 0.5) * (1.0 - k)
		var fs := int(x["size"] * s)
		var w := _font.get_string_size(x["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos: Vector2 = x["p"] - Vector2(w * 0.5, 0)
		var a := 1.0 - maxf(0.0, (k - 0.6) / 0.4)
		draw_string_outline(_font, pos, x["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(Palette.INK, a))
		draw_string(_font, pos, x["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(x["col"], a))
