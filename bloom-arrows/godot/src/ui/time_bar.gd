class_name TimeBar
extends Control
## Remaining-time bar for time-limited stages. Built exactly like the goal bar (VineBar): dark wood track with a gold edge,
## a groove with a glossy green fill that shrinks, and a round gold medallion on the left (here a clock).
## Turns red and pulses below TimeLimit.WARN_SECONDS (no pulse with reduced effects).

const MEDAL_R := VineBar.MEDAL_R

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
	var h := size.y
	var tr := Rect2(MEDAL_R, 0.0, size.x - MEDAL_R, h)
	_box(tr, Color("6E2A18") if warn else VineBar.WOOD_DK, h * 0.5, 3, Color(Color("FF9A6B") if warn else VineBar.GOLD, 0.85))
	var groove := tr.grow(-5.0)
	_box(groove, VineBar.GROOVE, groove.size.y * 0.5)
	var frac := left / limit
	if frac > 0.0:
		var fill := Rect2(groove.position, Vector2(maxf(groove.size.x * frac, groove.size.y), groove.size.y))
		_box(fill, Color(Color("E8503A") if warn else Color("5FAE4E"), pulse), fill.size.y * 0.5)
		_box(Rect2(fill.position + Vector2(4, 3), Vector2(fill.size.x - 8, fill.size.y * 0.42)), Color(Color("FF9A7A") if warn else Color("A5DB7C"), pulse), fill.size.y * 0.22)
	var font := UIKit.font()
	var txt := TimeLimit.format(left)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var pos := Vector2(groove.position.x + (groove.size.x + MEDAL_R - w) * 0.5, groove.get_center().y + 9.0)
	draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 7, Color(VineBar.WOOD_DK, 0.95))
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("FFF8E6"))
	var mc := Vector2(MEDAL_R, h * 0.5)   # clock medallion, same rings as the goal medallion
	draw_circle(mc + Vector2(0, 2.5), MEDAL_R + 3.0, Color(0, 0, 0, 0.22))
	draw_circle(mc, MEDAL_R + 3.0, VineBar.WOOD_DK)
	draw_circle(mc, MEDAL_R, VineBar.GOLD)
	draw_circle(mc, MEDAL_R - 3.5, VineBar.CREAM)
	var hand := Color("5A3A1E")
	var r := MEDAL_R - 8.0
	var ang := -PI * 0.5 + TAU * (1.0 - frac)   # the long hand sweeps as time runs out
	draw_line(mc, mc + Vector2(cos(ang), sin(ang)) * r, hand, 2.6, true)
	draw_line(mc, mc + Vector2(0.0, -r * 0.62), hand, 2.6, true)
	draw_circle(mc, 2.8, hand)
	for i in 4:   # hour ticks
		var a := TAU * i / 4.0
		draw_line(mc + Vector2(cos(a), sin(a)) * (MEDAL_R - 6.5), mc + Vector2(cos(a), sin(a)) * (MEDAL_R - 4.5), hand, 1.6, true)


func _box(r: Rect2, col: Color, rad: float, border := 0, border_col := Color.TRANSPARENT) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_col
	sb.anti_aliasing = true
	draw_style_box(sb, r)
