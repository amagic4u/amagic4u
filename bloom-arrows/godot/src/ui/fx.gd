class_name Fx
extends Node2D
## Lightweight code-drawn effects: petal bursts, rings, floating texts, confetti. One node, one _draw.
## Hard caps keep low-end phones at 60 fps: MAX_PARTICLES petals/confetti at once, MAX_TEXTS floating texts.

const MAX_PARTICLES := 120
const MAX_RINGS := 16
const MAX_TEXTS := 6

var _parts: Array = []   # {p, v, rot, spin, life, t, col, size, kind}
var _rings: Array = []   # {p, t, life, col, r0, r1}
var _texts: Array = []   # {p, t, life, text, col, size}
var _font: Font
var reduced := false     # accessibility: fewer particles

func _ready() -> void:
	z_index = 8
	_font = UIKit.font()
	set_process(false)


## 0..1 strength of a move's feedback from its path length and the combo it reached: longer paths and higher combos
## give more petals, harder shakes and stronger haptics. 0 at a minimal path without combo, 1 at 10+ tiles and combo 10+.
static func intensity(path_len: int, combo: int) -> float:
	var l := clampf(float(path_len - 3) / 7.0, 0.0, 1.0)
	var c := clampf(float(combo) / 10.0, 0.0, 1.0)
	return clampf(l * 0.6 + c * 0.4, 0.0, 1.0)


static var PETAL := PackedVector2Array([Vector2(-1, 0), Vector2(-0.45, -0.5), Vector2(0.4, -0.42), Vector2(1.0, 0),
	Vector2(0.4, 0.42), Vector2(-0.45, 0.5)])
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
	queue_redraw()


func is_busy() -> bool:
	return not (_parts.is_empty() and _rings.is_empty() and _texts.is_empty())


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
	queue_redraw()
	if not is_busy():
		set_process(false)


func _draw() -> void:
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
	for x in _texts:
		var k: float = x["t"] / x["life"]
		var s: float = 1.0 + 0.35 * sin(minf(k * 4.0, 1.0) * PI * 0.5) * (1.0 - k)
		var fs := int(x["size"] * s)
		var w := _font.get_string_size(x["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos: Vector2 = x["p"] - Vector2(w * 0.5, 0)
		var a := 1.0 - maxf(0.0, (k - 0.6) / 0.4)
		draw_string_outline(_font, pos, x["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(Palette.INK, a))
		draw_string(_font, pos, x["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(x["col"], a))
