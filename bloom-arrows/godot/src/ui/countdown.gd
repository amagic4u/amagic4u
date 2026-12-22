class_name Countdown
extends Control
## The 3 - 2 - 1 - start! count over the board. The stage clock waits for it. A press on the board ends it at once (GameScreen.skip), and that
## same press already starts drawing a path, so nobody has to wait. Time is only added by the owner through advance(), so a pause freezes it.

signal beat(n: int)    # 3, 2, 1, then 0 = "start!"
signal finished

const STEP := 0.55       # seconds per number [추정]
const GO := 0.4          # seconds the word "start!" stays
const TOTAL := STEP * 3.0 + GO
const NUMBER_COLORS := [Color("FFF8E6"), Color("FF8A5C"), Color("FFC94D"), Color("8BD35F")]   # by n: start!, 1, 2, 3
const PETAL_COLORS := [Color("F2A93B"), Color("F0568F"), Color("F2A93B"), Color("35B878")]

var reduced := false     # calm version: the numbers only change, nothing grows or flies
var _t := 0.0
var _last := -1
var _done := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The number shown at `t` seconds: 3, 2, 1, 0 ("start!"), or -1 when it is over.
static func number_at(t: float) -> int:
	if t >= TOTAL:
		return -1
	return maxi(0, 3 - int(floorf(maxf(t, 0.0) / STEP)))


## 0..1 inside the part that shows now.
static func part_at(t: float) -> float:
	var n := number_at(t)
	if n < 0:
		return 1.0
	return clampf((t - STEP * 3.0) / GO, 0.0, 1.0) if n == 0 else fposmod(t, STEP) / STEP


func running() -> bool:
	return not _done


func advance(delta: float) -> void:
	if _done:
		return
	if _last == -1:
		_last = 3
		beat.emit(3)
	_t += delta
	var n := number_at(_t)
	if n < 0:
		skip()
		return
	while _last > n:   # a long frame never swallows a beat
		_last -= 1
		beat.emit(_last)
	queue_redraw()


## Ends the count now (once).
func skip() -> void:
	if _done:
		return
	_done = true
	visible = false
	finished.emit()


func _draw() -> void:
	if _done:
		return
	var n := maxi(number_at(_t), 0)
	var k := part_at(_t)
	var c := size * 0.5
	var col: Color = NUMBER_COLORS[n]
	var fade := 1.0 - smoothstep(0.72, 1.0, k)
	var grow := 1.0 if reduced else (lerpf(1.7, 1.0, 1.0 - pow(1.0 - minf(k / 0.3, 1.0), 3.0)) + (0.25 * smoothstep(0.72, 1.0, k)))
	if not reduced:   # a flower like the ones on the tiles opens behind the number and turns slowly
		var open := 1.0 - pow(1.0 - minf(k / 0.45, 1.0), 3.0)
		Fx.draw_flower(self, c, 168.0 * open, PETAL_COLORS[n], 0.92 * fade, _t * 0.35, false)
	draw_circle(c, 88.0, Color(0.30, 0.17, 0.07, 0.86 * fade))
	draw_arc(c, 88.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - k), 48, Color(col, fade), 9.0, true)
	var text := Loc.t("시작!") if n == 0 else str(n)
	var font := UIKit.bold_font()
	var fs := 62 if n == 0 else 128
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if n == 0 and w > 164.0:   # longer words in other languages stay inside the disc
		fs = int(fs * 164.0 / w)
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := Vector2(-w * 0.5, (font.get_ascent(fs) - font.get_descent(fs)) * 0.5)
	draw_set_transform(c, 0.0, Vector2.ONE * grow)
	draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, Color(Color("5A2E10"), fade))
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
