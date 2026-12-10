class_name TimeBar
extends Control
## Remaining-time bar for time-limited stages: a rounded track, a fill that shrinks, and "m:ss" in the middle.
## Turns red and pulses below TimeLimit.WARN_SECONDS (no pulse with reduced effects).

var limit := 1.0
var left := 1.0
var reduced := false
var _clock := 0.0


func setup(p_limit: float, p_reduced: bool) -> void:
	limit = maxf(1.0, p_limit)
	left = limit
	reduced = p_reduced
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_time(p_left: float) -> void:
	left = clampf(p_left, 0.0, limit)
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	if TimeLimit.is_warning(left) and not reduced:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var warn := TimeLimit.is_warning(left)
	var pulse := 1.0 if (not warn or reduced) else 0.8 + 0.2 * sin(_clock * 9.0)
	_round(r, size.y * 0.5, Color(TileArt.ITEM_OUTLINE, 0.85))
	var inner := r.grow(-4.0)
	_round(inner, inner.size.y * 0.5, Color(1, 1, 1, 0.9))
	var frac := left / limit
	if frac > 0.0:
		var fill := Rect2(inner.position, Vector2(maxf(inner.size.y, inner.size.x * frac), inner.size.y))
		var col := Color("E8503A") if warn else Color("7CC66B")
		_round(fill, inner.size.y * 0.5, Color(col, pulse))
	var font := UIKit.font()
	var txt := Loc.t("시간 ") + TimeLimit.format(left)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var pos := Vector2((size.x - w) * 0.5, size.y * 0.5 + 10.0)
	draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 7, Color(1, 1, 1, 0.95))
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Palette.INK)


func _round(rc: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, rc)
