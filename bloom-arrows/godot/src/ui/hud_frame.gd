class_name HudFrame
extends Control
## The paper plate of the game HUD inside the same wooden frame as the board (FrameArt): warm parchment with a soft
## inner shadow and a fine gold rule, wooden bars, copper corner caps, flowers and vines. Static: drawn once.

const PAPER := Color("F8F0DC")
const GOLD := Color("D9B46C")
const EDGE := Color("7A5230")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var outer := Rect2(Vector2.ZERO, size)
	if not FrameArt.available():
		var sb := StyleBoxFlat.new()
		sb.bg_color = PAPER
		sb.set_corner_radius_all(18)
		sb.set_border_width_all(6)
		sb.border_color = EDGE
		draw_style_box(sb, outer)
		return
	var inner := outer.grow(-FrameArt.thickness() + 2.0)
	var sh := StyleBoxFlat.new()
	sh.bg_color = Color(0, 0, 0, 0.22)
	sh.set_corner_radius_all(14)
	sh.anti_aliasing = true
	draw_style_box(sh, Rect2(outer.position + Vector2(-1, 5), outer.size + Vector2(2, 2)).grow(-4.0))
	var plate := StyleBoxFlat.new()
	plate.bg_color = PAPER
	plate.set_corner_radius_all(8)
	plate.anti_aliasing = true
	draw_style_box(plate, inner)
	for i in 6:   # soft shade along the inside of the bars, like the popup's paper
		var a := 0.07 * float(6 - i) / 6.0
		draw_rect(inner.grow(-float(i) * 2.0), Color(0.45, 0.28, 0.1, a), false, 2.0)
	var rule := StyleBoxFlat.new()
	rule.draw_center = false
	rule.set_border_width_all(2)
	rule.border_color = Color(GOLD, 0.75)
	rule.set_corner_radius_all(6)
	rule.anti_aliasing = true
	draw_style_box(rule, inner.grow(-7.0))
	FrameArt.draw_bars(self, outer, FrameArt.FLIP_TL)   # top-left is the bottom-left cap flipped, so all corners match
