class_name TimeBar
extends Control
## Remaining-time plate for time-limited stages, in the same dark wood + gold as the moves plate: a clock medallion
## on the left, a groove whose green fill shrinks, and "m:ss" in the middle.
## Turns red and pulses below TimeLimit.WARN_SECONDS (no pulse with reduced effects).

const WOOD := Color("5A3A1E")
const GROOVE := Color("2E1B0C")
const GOLD := Color("D9B46C")
const CREAM := Color("FFF3D6")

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
	var warn := TimeLimit.is_warning(left)
	var pulse := 1.0 if (not warn or reduced) else 0.8 + 0.2 * sin(_clock * 9.0)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("6E2A18") if warn else WOOD
	plate.set_corner_radius_all(int(size.y * 0.5))
	plate.set_border_width_all(3)
	plate.border_color = Color("FF9A6B") if warn else GOLD
	plate.shadow_color = Color(0, 0, 0, 0.28)
	plate.shadow_size = 4
	plate.shadow_offset = Vector2(0, 2)
	plate.anti_aliasing = true
	draw_style_box(plate, Rect2(Vector2.ZERO, size))
	var medal_r := size.y * 0.5 - 4.0   # clock medallion on the left end
	var mc := Vector2(size.y * 0.5, size.y * 0.5)
	draw_circle(mc, medal_r, CREAM)
	draw_arc(mc, medal_r, 0.0, TAU, 32, GOLD, 2.5, true)
	var hand := Color("5A3A1E")
	var ang := -PI * 0.5 + TAU * (1.0 - left / limit)   # the long hand sweeps as time runs out
	draw_line(mc, mc + Vector2(cos(ang), sin(ang)) * medal_r * 0.66, hand, 2.5, true)
	draw_line(mc, mc + Vector2(0.0, -medal_r * 0.42), hand, 2.5, true)
	draw_circle(mc, 2.6, hand)
	var gx := size.y + 2.0   # groove
	var groove := Rect2(Vector2(gx, 6.0), Vector2(size.x - gx - 8.0, size.y - 12.0))
	_round(groove, groove.size.y * 0.5, GROOVE)
	var frac := left / limit
	if frac > 0.0:
		var inner := groove.grow(-3.0)
		var fill := Rect2(inner.position, Vector2(maxf(inner.size.y, inner.size.x * frac), inner.size.y))
		_round(fill, inner.size.y * 0.5, Color(Color("E8503A") if warn else Color("7CC66B"), pulse))
		_round(Rect2(fill.position + Vector2(6.0, 2.0), Vector2(maxf(0.0, fill.size.x - 12.0), 3.0)), 1.5, Color(1, 1, 1, 0.28))   # shine
	var font := UIKit.font()
	var txt := TimeLimit.format(left)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var pos := Vector2(groove.position.x + (groove.size.x - w) * 0.5, size.y * 0.5 + 9.0)
	draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 7, Color(GROOVE, 0.95))
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("FFF8E6"))


func _round(rc: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	draw_style_box(sb, rc)
