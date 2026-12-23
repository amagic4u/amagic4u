class_name SeedLayer
extends Node2D
## The seeds of a "씨앗 지키기" board. A layer of its own over the tiles: the board is not drawn again while plants sway.
## A tile with a seed has a light frame and a badge in its upper right corner, so its colour and shape stay readable.
## While the finger draws, the badge shows what the path will do: light blue = grows, red = trampled.

const STEP := 1.0 / 20.0
const DROP_FLY := 0.34       # a drop on its way from the path to the seed
const GROW_RATE := 5.0       # steps of growth per second
const HOLD := 0.35           # the open flower stays for a moment
const FLY := 0.8
const CRUSH := 0.5
const FRAME := Color("FFF3B8")   # as on the butterfly boards: this cell is special

var view: BoardView
var growth: Dictionary = {}  # what the board says: Vector2i -> 0 .. GROWN - 1
var goal := Vector2(120, 170)
var _shown: Dictionary = {}  # what is drawn, follows `growth`
var _t := 0.0
var _acc := 0.0
var _wait: Dictionary = {}   # cell -> seconds until its first drop lands
var _drops: Array = []       # {from, to, t}
var _blooms: Array = []      # {cell, g, t (starts when g is full)}
var _crushed: Dictionary = {}# cell -> seconds


func setup(p_view: BoardView, seeds: Dictionary) -> void:
	view = p_view
	growth = seeds.duplicate()
	_shown.clear()
	for c in growth:
		_shown[c] = float(growth[c])


## `watered`: seed -> new growth, `bloomed` those that are done, `trampled` those that start again, by `path`.
func apply(watered: Dictionary, bloomed: Array, trampled: Array, path: Array) -> void:
	for c: Vector2i in trampled:
		growth[c] = 0
		_shown[c] = 0.0
		if not view.reduced:
			_crushed[c] = 0.0
	for c: Vector2i in watered:
		if not view.reduced:
			var n := 0
			for p: Vector2i in path:
				if absi(p.x - c.x) + absi(p.y - c.y) == 1:
					_drops.append({"from": view.cell_center(p), "to": c, "t": -0.09 * n})
					n += 1
			_wait[c] = DROP_FLY
		if bloomed.has(c):
			if not view.reduced:
				_blooms.append({"cell": c, "g": float(_shown.get(c, 0.0)), "t": 0.0})
			growth.erase(c)
			_shown.erase(c)
		else:
			growth[c] = int(watered[c])
			if view.reduced:
				_shown[c] = float(growth[c])
	queue_redraw()


## Upper right of the tile, like the butterflies.
func rest_pos(c: Vector2i) -> Vector2:
	return view.cell_center(c) + Vector2(view.cell * 0.19, -view.cell_h * 0.19)


func _process(delta: float) -> void:
	_t += delta
	var moving := not (_drops.is_empty() and _blooms.is_empty() and _crushed.is_empty() and _wait.is_empty())
	for d in _drops:
		d["t"] += delta
	_drops = _drops.filter(func(d) -> bool: return d["t"] < DROP_FLY)
	for c in _wait.keys():
		_wait[c] -= delta
		if _wait[c] <= 0.0:
			_wait.erase(c)
	for c in _crushed.keys():
		_crushed[c] += delta
		if _crushed[c] >= CRUSH:
			_crushed.erase(c)
	for c in _shown:
		if not _wait.has(c) and _shown[c] < float(growth[c]):
			_shown[c] = minf(float(growth[c]), _shown[c] + GROW_RATE * delta)
			moving = true
	for b in _blooms:
		if _wait.has(b["cell"]):
			continue
		if b["g"] < float(SeedCare.GROWN):
			b["g"] = minf(float(SeedCare.GROWN), b["g"] + GROW_RATE * delta)
		else:
			b["t"] += delta
	_blooms = _blooms.filter(func(b) -> bool: return b["t"] < HOLD + FLY)
	_acc += delta
	if moving or (_acc >= STEP and not view.reduced and not growth.is_empty()):
		_acc = 0.0
		queue_redraw()


func _draw() -> void:
	if view == null or view.board == null:
		return
	var ink := Ink.new(self)
	var will := SeedCare.drops(view.board, view.path)
	var r := view.cell * 0.27
	for c: Vector2i in growth:
		var have := int(growth[c])
		var danger := have > 0 and view.path.has(c)
		_frame(ink, c, SeedArt.DANGER if danger else (Color.WHITE if view.path.has(c) else FRAME))
		var at := rest_pos(c)
		if danger and not view.reduced:
			at.x += sin(_t * 40.0) * 2.5
		var pop := 1.0
		if _crushed.has(c):
			var q: float = _crushed[c] / CRUSH
			pop = 1.0 - 0.3 * sin(q * PI)
			for i in 7:   # crumbs of soil
				var a := TAU * float(i) / 7.0 + 0.4
				ink.draw_circle(at + Vector2(cos(a) * r * 2.2 * q, sin(a) * r * 1.6 * q + r * 1.6 * q * q), r * 0.17 * (1.0 - q), SeedArt.SOIL)
		elif _shown[c] < float(have) and not _wait.has(c):
			pop = 1.0 + 0.16 * sin(fposmod(float(_shown[c]), 1.0) * PI)
		SeedArt.badge(ink, at, r * pop, int(floorf(float(_shown[c]) + 0.01)), have + int(will.get(c, 0)), danger)
		var sway := 0.0 if view.reduced else 0.1 * sin(_t * 1.9 + float(c.x) * 1.7 + float(c.y))
		SeedArt.plant(ink, at, r * 0.86 * pop, float(_shown[c]), 1.0, sway)
	for b in _blooms:
		_draw_bloom(ink, b, r)
	for d in _drops:
		if d["t"] >= 0.0:
			var k: float = d["t"] / DROP_FLY
			var from: Vector2 = d["from"]
			SeedArt.drop(ink, from.lerp(rest_pos(d["to"]), k) - Vector2(0, sin(k * PI) * view.cell * 0.35), view.cell * 0.1)
	ink.flush()


func _draw_bloom(ink: Ink, b: Dictionary, r: float) -> void:
	var from := rest_pos(b["cell"])
	if b["g"] < float(SeedCare.GROWN):
		_frame(ink, b["cell"], FRAME)
		SeedArt.badge(ink, from, r, int(floorf(b["g"] + 0.01)), SeedCare.GROWN, false)
		SeedArt.plant(ink, from, r * 0.86, b["g"])
		return
	var t := float(b["t"])
	if t < HOLD:   # the flower leaves its pot and opens wide
		SeedArt.flower(ink, from, r * (0.55 + 0.75 * sin(t / HOLD * PI * 0.5)))
		return
	var k := clampf((t - HOLD) / FLY, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var mid := from.lerp(goal, 0.4) + Vector2(90.0 if from.x < 360.0 else -90.0, 20.0)
	SeedArt.flower(ink, from.lerp(mid, e).lerp(mid.lerp(goal, e), e), r * lerpf(1.3, 0.75, k), 1.0 - maxf(0.0, k - 0.85) / 0.15)


func _frame(ink: Ink, c: Vector2i, col: Color) -> void:
	var half := Vector2(view.cell, view.cell_h) * 0.5 - Vector2(3, 3)
	var box := Rect2(view.cell_center(c) - half, half * 2.0)
	ink.draw_style_box(UIKit.box(Color(0, 0, 0, 0), int(view.cell * 0.24), SeedArt.SOIL_DK, 8), box.grow(1.0))
	ink.draw_style_box(UIKit.box(Color(0, 0, 0, 0), int(view.cell * 0.22), col, 5), box.grow(-0.5))
