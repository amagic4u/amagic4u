class_name Backdrop
extends Node2D
## Paper-cut garden scenery drawn in code, sized to the WHOLE viewport (any width/height).
## Sky and sun are anchored to the top, hills and meadow to the bottom, so tall and wide screens stay filled.
## Add it as a child of a column Control (see Layout.apply); it shifts itself back to viewport x = 0.

const COLUMN_W := 720.0
const FLOWER_COLORS := [Color("F2A7C3"), Color("FFD166"), Color("FFFFFF"), Color("B79CED"), Color("FF8FA3")]

var vw := 720.0
var vh := 1280.0
var ox := 0.0
var _petals: Array = []
var _clouds: Array = []
var _time := 0.0
var _flowers: Array = []
var _static_layer: Node2D
var _bugs: Array = []     # butterflies: {p, to, ph, col, wait}
var _bird: Dictionary = {}   # one bird now and then: {p, v, ph}
var _bird_wait := 14.0
const MAX_BUGS := 3


func _ready() -> void:
	var d := Layout.of(get_viewport())
	vw = d["w"]
	vh = d["h"]
	ox = d["ox"]
	position = Vector2(-ox, 0)   # parent column sits at x = ox; local x = 0 is the viewport's left edge
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 14 + int((vw - COLUMN_W) / 60.0):
		_petals.append(_new_petal(rng, true))
	for i in 4 + int((vw - COLUMN_W) / 200.0):
		_clouds.append({"x": rng.randf_range(-100, vw), "y": rng.randf_range(40, 230), "s": rng.randf_range(0.7, 1.3), "v": rng.randf_range(6, 14)})
	var meadow_top := vh - 280.0
	var count := int(46.0 * vw / COLUMN_W)
	for i in count:
		_flowers.append({"x": rng.randf_range(10, vw - 10), "y": rng.randf_range(meadow_top, vh - 10), "r": rng.randf_range(7, 13), "c": FLOWER_COLORS[rng.randi() % FLOWER_COLORS.size()]})
	_flowers.sort_custom(func(a, b): return a["y"] < b["y"])
	for i in MAX_BUGS:
		_bugs.append({"p": Vector2(rng.randf_range(60, vw - 60), rng.randf_range(vh * 0.30, vh * 0.62)), "to": Vector2.ZERO, "ph": rng.randf() * TAU,
			"col": [Color("FFB4D2"), Color("FFD36B"), Color("BFA7FF")][i % 3], "wait": 0.0})
		_bugs[i]["to"] = _bugs[i]["p"]
	_static_layer = _StaticLayer.new()
	_static_layer.owner_backdrop = self
	add_child(_static_layer)
	z_index = -10


func _new_petal(rng: RandomNumberGenerator, anywhere: bool) -> Dictionary:
	return {
		"p": Vector2(rng.randf_range(0, vw), rng.randf_range(-40, vh) if anywhere else -30.0),
		"v": Vector2(rng.randf_range(-14, 20), rng.randf_range(24, 52)),
		"rot": rng.randf() * TAU, "spin": rng.randf_range(-1.6, 1.6),
		"c": FLOWER_COLORS[rng.randi() % 2 if rng.randf() < 0.7 else rng.randi() % FLOWER_COLORS.size()],
		"s": rng.randf_range(0.7, 1.2),
	}


var _acc := 0.0


func _process(delta: float) -> void:
	if EffectsPref.reduced:
		return   # reduced effects: petals and clouds stand still (the last picture stays)
	_acc += delta
	if _acc < 1.0 / 30.0:
		return   # 30 fps is plenty for drifting petals and leaves the CPU to the audio thread
	delta = _acc
	_acc = 0.0
	_time += delta
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for pt in _petals:
		pt["p"] += pt["v"] * delta + Vector2(sin(_time * 1.3 + pt["rot"]) * 14.0 * delta, 0)
		pt["rot"] += pt["spin"] * delta
		if pt["p"].y > vh + 20:
			var n := _new_petal(rng, false)
			for k in n:
				pt[k] = n[k]
	for c in _clouds:
		c["x"] += c["v"] * delta
		if c["x"] > vw + 160:
			c["x"] = -200.0
	step_critters(delta, rng)
	queue_redraw()


## Butterflies wander between spots (and rest a moment); now and then a bird crosses the sky. Plain data, no nodes.
func step_critters(delta: float, rng: RandomNumberGenerator) -> void:
	for b in _bugs:
		b["ph"] += delta * 13.0
		if b["wait"] > 0.0:
			b["wait"] -= delta
			continue
		var d: Vector2 = b["to"] - b["p"]
		if d.length() < 8.0:
			b["wait"] = rng.randf_range(0.4, 1.8)
			b["to"] = Vector2(rng.randf_range(40.0, vw - 40.0), rng.randf_range(vh * 0.28, vh * 0.66))
		else:
			b["p"] += d.normalized() * 48.0 * delta + Vector2(0, sin(b["ph"] * 0.31) * 26.0 * delta)
	if _bird.is_empty():
		_bird_wait -= delta
		if _bird_wait <= 0.0:
			var dir := 1.0 if rng.randf() < 0.5 else -1.0
			_bird = {"p": Vector2(-40.0 if dir > 0 else vw + 40.0, rng.randf_range(vh * 0.07, vh * 0.2)), "v": Vector2(dir * 90.0, -6.0), "ph": 0.0}
			_bird_wait = rng.randf_range(25.0, 45.0)
	else:
		_bird["p"] += _bird["v"] * delta
		_bird["ph"] += delta * 9.0
		if _bird["p"].x < -80.0 or _bird["p"].x > vw + 80.0:
			_bird = {}


func _draw() -> void:
	var ink := Ink.new(self)
	for b in _bugs:   # butterflies: two wings that flap by squeezing sideways
		var flap := 0.25 + 0.75 * absf(sin(b["ph"]))
		ink.draw_set_transform(b["p"], 0.0, Vector2(flap, 1.0))
		ink.draw_circle(Vector2(-8, -3), 7.0, Color(b["col"], 0.92))
		ink.draw_circle(Vector2(8, -3), 7.0, Color(b["col"], 0.92))
		ink.draw_circle(Vector2(-6, 5), 5.0, Color(b["col"].darkened(0.12), 0.92))
		ink.draw_circle(Vector2(6, 5), 5.0, Color(b["col"].darkened(0.12), 0.92))
		ink.draw_set_transform(b["p"], 0.0, Vector2.ONE)
		ink.draw_line(Vector2(0, -7), Vector2(0, 8), Color("5A3A1E"), 2.2, true)
	if not _bird.is_empty():   # a small bird: two arcs that beat up and down
		var wy := sin(_bird["ph"]) * 7.0
		var bp: Vector2 = _bird["p"]
		ink.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		ink.draw_polyline(PackedVector2Array([bp + Vector2(-14, wy), bp + Vector2(-6, -wy * 0.4 - 3), bp, bp + Vector2(6, -wy * 0.4 - 3), bp + Vector2(14, wy)]), Color("4A3A2C", 0.75), 2.6, true)
	ink.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not ArtLib.has("bg_full"):
		for c in _clouds:
			_cloud(ink, Vector2(c["x"], c["y"]), c["s"])
	for pt in _petals:
		ink.draw_set_transform(pt["p"], pt["rot"], Vector2(pt["s"], pt["s"] * 0.6))
		ink.draw_circle(Vector2.ZERO, 9.0, Color(pt["c"], 0.85))
	ink.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ink.flush()


func _cloud(ink: Ink, p: Vector2, s: float) -> void:
	var col := Color(1, 1, 1, 0.92)
	for o in [Vector3(-34, 6, 26), Vector3(0, -6, 34), Vector3(36, 6, 26), Vector3(12, 14, 28), Vector3(-14, 14, 26)]:
		ink.draw_circle(p + Vector2(o.x, o.y) * s, o.z * s, col)


class _StaticLayer:
	extends Node2D
	var owner_backdrop: Backdrop

	func _ready() -> void:
		z_index = -1

	func _draw() -> void:
		var bd := owner_backdrop
		var w := bd.vw
		var h := bd.vh
		var bg := ArtLib.tex("bg_full")
		if bg != null:   # illustrated background: cover-fit, keep the centre of the picture
			var k := maxf(w / bg.get_width(), h / bg.get_height())
			var sz := Vector2(bg.get_width(), bg.get_height()) * k
			draw_texture_rect(bg, Rect2((w - sz.x) * 0.5, (h - sz.y) * 0.5, sz.x, sz.y), false)
			return
		var shift := h - 1280.0      # hills/meadow keep their distance from the bottom edge
		var horizon := 760.0 + shift
		_grad(Rect2(0, 0, w, horizon), Color("9FD8EE"), Color("FBEFD2"))
		_grad(Rect2(0, horizon, w, h - horizon), Color("FBEFD2"), Color("F3E3BF"))
		for i in 3:
			draw_circle(Vector2(bd.ox + 600, 130), 92 - i * 22, Color(1, 0.93, 0.6, 0.18 + i * 0.12))
		draw_circle(Vector2(bd.ox + 600, 130), 42, Color("FFD35A"))
		_hill(w, h, 760 + shift, 60.0, 0.006, 0.0, Color("A8D5A2"))
		_hill(w, h, 850 + shift, 48.0, 0.008, 1.7, Color("7DC08A"))
		_hill(w, h, 1010 + shift, 40.0, 0.007, 3.1, Color("4FA66E"))
		_fence(w, 1058.0 + shift)
		_hill(w, h, 1120 + shift, 34.0, 0.009, 4.6, Color("3E8F5E"))
		for tr in [Vector3(80, 800, 1.0), Vector3(180, 790, 0.7), Vector3(640, 800, 0.9)]:
			var x: float = tr.x + (bd.ox if tr.x > 360 else -0.0) * 1.0
			if tr.x <= 360:
				x = tr.x + bd.ox * 0.2
			else:
				x = tr.x + bd.ox * 1.8
			var y: float = tr.y + shift
			draw_rect(Rect2(x - 4 * tr.z, y - 8, 8 * tr.z, 40 * tr.z), Color("7A5C3E"))
			draw_circle(Vector2(x, y - 22 * tr.z), 30 * tr.z, Color("5FAE6B"))
			draw_circle(Vector2(x - 14 * tr.z, y - 10 * tr.z), 20 * tr.z, Color("6FBC78"))
		for f in bd._flowers:
			var p := Vector2(f["x"], f["y"])
			draw_line(p, p + Vector2(0, f["r"] * 2.2), Color("2F7A4B"), 3.0)
			for k in 5:
				var a := TAU * k / 5.0
				draw_circle(p + Vector2(cos(a), sin(a)) * f["r"] * 0.7, f["r"] * 0.55, f["c"])
			draw_circle(p, f["r"] * 0.45, Color("FFC94D"))

	func _fence(w: float, y: float) -> void:
		var cream := Color("F5EBD6")
		var edge := Color("BFA77A")
		draw_rect(Rect2(0, y + 18, w, 9), edge)
		draw_rect(Rect2(0, y + 20, w, 5), cream)
		draw_rect(Rect2(0, y + 46, w, 9), edge)
		draw_rect(Rect2(0, y + 48, w, 5), cream)
		var x := 6.0
		while x < w:
			var pts := PackedVector2Array([Vector2(x, y + 70), Vector2(x, y + 12), Vector2(x + 13, y - 2), Vector2(x + 26, y + 12), Vector2(x + 26, y + 70)])
			draw_colored_polygon(pts, edge)
			draw_colored_polygon(PackedVector2Array([Vector2(x + 2, y + 70), Vector2(x + 2, y + 13), Vector2(x + 13, y + 1), Vector2(x + 24, y + 13), Vector2(x + 24, y + 70)]), cream)
			x += 46.0

	func _grad(r: Rect2, top: Color, bottom: Color) -> void:
		draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]),
			PackedColorArray([top, top, bottom, bottom]))

	func _hill(w: float, h: float, base_y: float, amp: float, freq: float, phase: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for x in range(0, int(w) + 21, 20):
			pts.append(Vector2(x, base_y + sin(x * freq * TAU / 6.0 + phase) * amp * 0.5 + sin(x * freq * 2.3 + phase) * amp * 0.3))
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		draw_colored_polygon(pts, col)
