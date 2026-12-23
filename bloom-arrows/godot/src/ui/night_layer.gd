class_name NightLayer
extends Node2D
## The dark part of a "달빛 정원" board. A layer of its own over the tiles: the board is not drawn again while stars
## twinkle. Lit cells fade out in a wave from the path; a flower that gets light opens and then flies to the goal bar.

const STEP := 1.0 / 20.0     # the stars are slow; only the light wave runs at full rate
const FADE := 0.38
const WAVE := 0.07           # delay per cell of distance from the path
const OPEN := 0.55
const FLY := 0.8

var view: BoardView
var dark: Dictionary = {}    # cells still covered
var buds: Dictionary = {}    # flowers still asleep
var goal := Vector2(120, 170)
var _t := 0.0
var _acc := 0.0
var _fading: Dictionary = {} # Vector2i -> seconds (negative = waiting)
var _awake: Array = []       # {cell, t}


## `cells` just got light from `path`; `opened` are the flowers among them.
func light(cells: Array, opened: Array, path: Array) -> void:
	for c: Vector2i in cells:
		dark.erase(c)
		var at := 0
		for i in path.size():
			if absi(path[i].x - c.x) + absi(path[i].y - c.y) == 1:
				at = i
				break
		if not view.reduced:
			_fading[c] = -WAVE * at
	for c: Vector2i in opened:
		buds.erase(c)
		if not view.reduced:
			_awake.append({"cell": c, "t": float(_fading.get(c, 0.0))})
	queue_redraw()


## The whole garden is lit: every cell that is still dark follows from the bottom up.
func light_all() -> void:
	if not view.reduced:
		for c: Vector2i in dark:
			_fading[c] = -0.06 * float(view.board.height - c.y) - 0.02 * float(c.x)
	dark.clear()
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	for c in _fading.keys():
		_fading[c] += delta
		if _fading[c] >= FADE:
			_fading.erase(c)
	for a in _awake:
		a["t"] += delta
	_awake = _awake.filter(func(a) -> bool: return a["t"] < OPEN + FLY)
	_acc += delta
	if not _fading.is_empty() or not _awake.is_empty() or (_acc >= STEP and not view.reduced and not dark.is_empty()):
		_acc = 0.0
		queue_redraw()


func _draw() -> void:
	if view == null or view.board == null:
		return
	var ink := Ink.new(self)
	var sz := Vector2(view.cell, view.cell_h)
	for c: Vector2i in dark:
		MoonArt.night_cell(ink, Rect2(view.cell_center(c) - sz * 0.5, sz), c.x * 7 + c.y * 31, _twinkle(c))
	for c: Vector2i in _fading:
		var k := clampf(float(_fading[c]) / FADE, 0.0, 1.0)
		MoonArt.night_cell(ink, Rect2(view.cell_center(c) - sz * 0.5, sz), c.x * 7 + c.y * 31, _twinkle(c), 1.0 - k)
		if k > 0.0:   # a breath of moonlight as the cell wakes
			ink.draw_circle(view.cell_center(c), view.cell * (0.2 + 0.4 * k), Color(1.0, 0.95, 0.7, 0.35 * sin(k * PI)))
	for c: Vector2i in buds:
		var at := view.cell_center(c)
		var glow := 0.5 if view.reduced else 0.5 + 0.5 * sin(_t * 1.8 + float(c.x + c.y))
		for i in 3:
			ink.draw_circle(at, view.cell * (0.46 - 0.09 * i), Color(1.0, 0.92, 0.55, 0.07 + 0.06 * glow))
		MoonArt.flower(ink, at, view.cell * 0.32, 0.0)
	for a in _awake:
		var t := float(a["t"])
		var from := view.cell_center(a["cell"])
		if t < OPEN:
			var o := clampf(t / OPEN, 0.0, 1.0)
			MoonArt.flower(ink, from, view.cell * (0.3 + 0.12 * sin(o * PI * 0.5)), o * o * (3.0 - 2.0 * o))
			continue
		var k2 := clampf((t - OPEN) / FLY, 0.0, 1.0)
		var e := k2 * k2 * (3.0 - 2.0 * k2)
		var mid := from.lerp(goal, 0.4) + Vector2(90.0 if from.x < 360.0 else -90.0, 20.0)
		MoonArt.flower(ink, from.lerp(mid, e).lerp(mid.lerp(goal, e), e), view.cell * lerpf(0.42, 0.2, k2), 1.0, 1.0 - maxf(0.0, k2 - 0.85) / 0.15)
	ink.flush()


func _twinkle(c: Vector2i) -> float:
	return 0.5 if view.reduced else 0.5 + 0.5 * sin(_t * 1.6 + float(c.x) * 2.1 + float(c.y) * 1.3)
