class_name ButterflyMarks
extends Node2D
## The butterflies resting on the board ("나비 길"). A layer of its own over the tiles, so their wings move without the
## whole board being drawn again. A cell to visit has a light frame; a met butterfly flies up to the goal bar.

const STEP := 1.0 / 30.0
const FLY := 0.95

var view: BoardView
var goal := Vector2(120, 170)      # where met butterflies fly to
var _t := 0.0
var _acc := 0.0
var _away: Array = []              # {from, t (negative = waiting), kind}


## These butterflies were met: they take off one after another.
func fly_away(cells: Array) -> void:
	if view.reduced:
		queue_redraw()
		return
	for i in cells.size():
		_away.append({"from": rest_pos(cells[i]), "t": -0.12 * i, "kind": kind_of(cells[i])})
	queue_redraw()


static func kind_of(c: Vector2i) -> int:
	return posmod(c.x * 2 + c.y * 5, ButterflyArt.WINGS.size())


## Upper right of the tile: the tile's own colour and shape stay readable.
func rest_pos(c: Vector2i) -> Vector2:
	return view.cell_center(c) + Vector2(view.cell * 0.2, -view.cell_h * 0.22)


## Cells with a butterfly. On a board with darkness the other marks are moonflowers (NightLayer draws them).
func resting() -> Array:
	return view.marks.keys().filter(func(c: Vector2i) -> bool: return view.night == null or not view.night.buds.has(c))


func _process(delta: float) -> void:
	_t += delta
	for a in _away:
		a["t"] += delta
	_away = _away.filter(func(a) -> bool: return a["t"] < FLY)
	_acc += delta
	if not _away.is_empty() or (_acc >= STEP and not view.reduced):
		_acc = 0.0
		queue_redraw()


func _draw() -> void:
	if view == null or view.board == null:
		return
	var ink := Ink.new(self)
	var half := Vector2(view.cell, view.cell_h) * 0.5 - Vector2(3, 3)
	for c: Vector2i in resting():
		var on: bool = view.path.has(c)
		var glow := 0.95 if view.reduced else 0.8 + 0.2 * sin(_t * 3.0 + float(c.x))
		var frame := UIKit.box(Color(0, 0, 0, 0), int(view.cell * 0.24), Color("FFF3B8", glow) if not on else Color("FFFFFF"), 5)
		ink.draw_style_box(frame, Rect2(view.cell_center(c) - half, half * 2.0))
		var up := Vector2(0, -8.0) if on else Vector2.ZERO   # it lifts as soon as the finger arrives
		var ph := float(c.x) * 1.7 + float(c.y) * 2.3
		ButterflyArt.draw(ink, rest_pos(c) + up, view.cell * 0.27, 1.0 if view.reduced else ButterflyArt.flap_at(_t, ph, on), 1.0, kind_of(c), 0.22 * sin(ph))
	for a in _away:
		var k := clampf(float(a["t"]) / FLY, 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		var from: Vector2 = a["from"]
		var mid := from.lerp(goal, 0.4) + Vector2(110.0 if from.x < 360.0 else -110.0, 30.0)
		var p := from.lerp(mid, e).lerp(mid.lerp(goal, e), e) + Vector2(sin(k * 14.0) * 10.0 * (1.0 - k), 0)
		ButterflyArt.draw(ink, p, view.cell * lerpf(0.34, 0.2, k), ButterflyArt.flap_at(_t, 0.0, true), 1.0 - maxf(0.0, k - 0.85) / 0.15, int(a["kind"]), (goal - from).angle() + PI * 0.5)
	ink.flush()
