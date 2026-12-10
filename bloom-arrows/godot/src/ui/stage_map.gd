class_name StageMap
extends Control
## Scrollable overview of all stages: cleared (green), the current one (pulsing ring), locked (grey), with
## a clock badge on timed stages and a star on every tenth (boss) stage. View only: stages are played in order.

const COLS := 5
const ROW_H := 108.0
const NODE_R := 36.0
const COUNT := 100

static var _timed: Dictionary = {}   # stage -> bool, read once from the level files

var cleared := 0
var _t := 0.0


static func is_timed(stage: int) -> bool:
	if not _timed.has(stage):
		var res := LevelLoader.load_stage(stage)
		_timed[stage] = bool(res["ok"]) and res["level"].time_limit > 0
	return _timed[stage]


static func is_boss(stage: int) -> bool:
	return stage % 10 == 0


func setup(p_cleared: int, width: float) -> void:
	cleared = clampi(p_cleared, 0, COUNT)
	size = Vector2(width, 16.0 + ceilf(float(COUNT) / COLS) * ROW_H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


## Y centre of a stage's node (to scroll the current one into view).
func node_y(stage: int) -> float:
	return 8.0 + (float((stage - 1) / COLS) + 0.5) * ROW_H


func node_center(stage: int) -> Vector2:
	return Vector2((float((stage - 1) % COLS) + 0.5) * size.x / COLS, node_y(stage))


func _process(delta: float) -> void:
	_t += delta
	if cleared < COUNT:
		queue_redraw()


func _draw() -> void:
	var f := UIKit.font()
	var cur := cleared + 1
	for s in range(1, COUNT + 1):
		var c := node_center(s)
		var done := s <= cleared
		var fill := Palette.BUTTON if done else (Palette.BTN_CREAM if s == cur else Color("D9CDB0"))
		var edge := Palette.BUTTON_EDGE if done else (Palette.BTN_CREAM_EDGE if s == cur else Color("B3A583"))
		draw_circle(c + Vector2(0, 3), NODE_R, Color(0, 0, 0, 0.16))
		draw_circle(c, NODE_R, edge)
		draw_circle(c, NODE_R - 5.0, fill)
		if s == cur:
			var pulse := 0.5 + 0.5 * sin(_t * 4.0)
			draw_arc(c, NODE_R + 6.0 + pulse * 3.0, 0.0, TAU, 40, Color(Palette.WARN, 0.9 - 0.4 * pulse), 4.0, true)
		var txt := str(s)
		var px := 28 if s < 100 else 24
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var base := c.y + (f.get_ascent(px) - f.get_descent(px)) * 0.5
		var col := Color("FFF8E6") if done else (Palette.INK if s == cur else Color(Palette.INK, 0.5))
		if done:
			draw_string_outline(f, Vector2(c.x - tw * 0.5, base), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Palette.BUTTON_EDGE)
		draw_string(f, Vector2(c.x - tw * 0.5, base), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		if is_boss(s):
			StarRow.star(self, c + Vector2(-NODE_R * 0.75, -NODE_R * 0.75), 13.0, Color("F2B01E"))
		if is_timed(s):
			clock(self, c + Vector2(NODE_R * 0.75, -NODE_R * 0.75), 13.0)


## Small clock badge (cream face, orange rim, two hands), also used on the home start button.
static func clock(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r, Palette.WARN)
	ci.draw_circle(c, r - 2.5, Color("FFF6DE"))
	ci.draw_line(c, c + Vector2(0, -r * 0.6), Palette.INK, 2.2, true)
	ci.draw_line(c, c + Vector2(r * 0.45, r * 0.25), Palette.INK, 2.2, true)
