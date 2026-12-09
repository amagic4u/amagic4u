class_name Backdrop
extends Node2D
## Paper-cut garden scenery drawn in code: sky gradient, sun, clouds, layered hills, flower meadow and
## drifting petals. A static layer is drawn once; only clouds/petals animate (cheap, ~30 primitives per frame).

const W := 720.0
const H := 1280.0
const FLOWER_COLORS := [Color("F2A7C3"), Color("FFD166"), Color("FFFFFF"), Color("B79CED"), Color("FF8FA3")]

var _petals: Array = []   # {p: Vector2, v: Vector2, rot: float, spin: float, c: Color, s: float}
var _clouds: Array = []   # {x, y, s, v}
var _time := 0.0
var _flowers: Array = []  # static meadow flowers
var _static_layer: Node2D


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 14:
		_petals.append(_new_petal(rng, true))
	for i in 4:
		_clouds.append({"x": rng.randf_range(-100, W), "y": rng.randf_range(40, 230), "s": rng.randf_range(0.7, 1.3), "v": rng.randf_range(6, 14)})
	for i in 46:
		_flowers.append({"x": rng.randf_range(10, W - 10), "y": rng.randf_range(1000, 1270), "r": rng.randf_range(7, 13), "c": FLOWER_COLORS[rng.randi() % FLOWER_COLORS.size()]})
	_flowers.sort_custom(func(a, b): return a["y"] < b["y"])
	_static_layer = _StaticLayer.new()
	_static_layer.owner_backdrop = self
	add_child(_static_layer)
	z_index = -10


func _new_petal(rng: RandomNumberGenerator, anywhere: bool) -> Dictionary:
	return {
		"p": Vector2(rng.randf_range(0, W), rng.randf_range(-40, H) if anywhere else -30.0),
		"v": Vector2(rng.randf_range(-14, 20), rng.randf_range(24, 52)),
		"rot": rng.randf() * TAU, "spin": rng.randf_range(-1.6, 1.6),
		"c": FLOWER_COLORS[rng.randi() % 2 if rng.randf() < 0.7 else rng.randi() % FLOWER_COLORS.size()],
		"s": rng.randf_range(0.7, 1.2),
	}


func _process(delta: float) -> void:
	_time += delta
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for pt in _petals:
		pt["p"] += pt["v"] * delta + Vector2(sin(_time * 1.3 + pt["rot"]) * 14.0 * delta, 0)
		pt["rot"] += pt["spin"] * delta
		if pt["p"].y > H + 20:
			var n := _new_petal(rng, false)
			for k in n:
				pt[k] = n[k]
	for c in _clouds:
		c["x"] += c["v"] * delta
		if c["x"] > W + 160:
			c["x"] = -200.0
	queue_redraw()


func _draw() -> void:
	# Animated layer only: clouds (behind hills are in the static layer, so clouds draw over sky first).
	for c in _clouds:
		_cloud(Vector2(c["x"], c["y"]), c["s"])
	for pt in _petals:
		draw_set_transform(pt["p"], pt["rot"], Vector2(pt["s"], pt["s"] * 0.6))
		draw_circle(Vector2.ZERO, 9.0, Color(pt["c"], 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _cloud(p: Vector2, s: float) -> void:
	var col := Color(1, 1, 1, 0.92)
	for o in [Vector3(-34, 6, 26), Vector3(0, -6, 34), Vector3(36, 6, 26), Vector3(12, 14, 28), Vector3(-14, 14, 26)]:
		draw_circle(p + Vector2(o.x, o.y) * s, o.z * s, col)


class _StaticLayer:
	extends Node2D
	var owner_backdrop: Backdrop

	func _ready() -> void:
		z_index = -1

	func _draw() -> void:
		var bd := owner_backdrop
		# Sky
		_grad(Rect2(0, 0, W, 760), Color("9FD8EE"), Color("FBEFD2"))
		_grad(Rect2(0, 760, W, 520), Color("FBEFD2"), Color("F3E3BF"))
		# Sun with soft rings
		for i in 3:
			draw_circle(Vector2(600, 130), 92 - i * 22, Color(1, 0.93, 0.6, 0.18 + i * 0.12))
		draw_circle(Vector2(600, 130), 42, Color("FFD35A"))
		# Far hills, near hills
		_hill(760, 60.0, 0.006, 0.0, Color("A8D5A2"))
		_hill(850, 48.0, 0.008, 1.7, Color("7DC08A"))
		_hill(1010, 40.0, 0.007, 3.1, Color("4FA66E"))
		_hill(1120, 34.0, 0.009, 4.6, Color("3E8F5E"))
		# Trees on far hills (paper-cut lollipops)
		for tr in [Vector3(80, 800, 1.0), Vector3(180, 790, 0.7), Vector3(640, 800, 0.9)]:
			draw_rect(Rect2(tr.x - 4 * tr.z, tr.y - 8, 8 * tr.z, 40 * tr.z), Color("7A5C3E"))
			draw_circle(Vector2(tr.x, tr.y - 22 * tr.z), 30 * tr.z, Color("5FAE6B"))
			draw_circle(Vector2(tr.x - 14 * tr.z, tr.y - 10 * tr.z), 20 * tr.z, Color("6FBC78"))
		# Meadow flowers
		for f in bd._flowers:
			var p := Vector2(f["x"], f["y"])
			draw_line(p, p + Vector2(0, f["r"] * 2.2), Color("2F7A4B"), 3.0)
			for k in 5:
				var a := TAU * k / 5.0
				draw_circle(p + Vector2(cos(a), sin(a)) * f["r"] * 0.7, f["r"] * 0.55, f["c"])
			draw_circle(p, f["r"] * 0.45, Color("FFC94D"))

	func _grad(r: Rect2, top: Color, bottom: Color) -> void:
		draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]),
			PackedColorArray([top, top, bottom, bottom]))

	func _hill(base_y: float, amp: float, freq: float, phase: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for x in range(0, int(W) + 21, 20):
			pts.append(Vector2(x, base_y + sin(x * freq * TAU / 6.0 + phase) * amp * 0.5 + sin(x * freq * 2.3 + phase) * amp * 0.3))
		pts.append(Vector2(W, H))
		pts.append(Vector2(0, H))
		draw_colored_polygon(pts, col)
