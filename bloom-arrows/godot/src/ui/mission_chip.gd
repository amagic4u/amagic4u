class_name MissionChip
extends Control
## Bottom-area chip for the optional bonus mission: shape badge + progress ("0/1"). Never required to clear the stage.

const BADGES := {Shapes.Kind.LINE: "mission_badge_line", Shapes.Kind.L: "mission_badge_l", Shapes.Kind.SQUARE: "mission_badge_square"}
const CELLS := {
	Shapes.Kind.LINE: [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)],
	Shapes.Kind.L: [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
	Shapes.Kind.SQUARE: [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
}
const REWARD_ICONS := {Shapes.Kind.LINE: "tile_special_rake", Shapes.Kind.L: "tile_special_bomb", Shapes.Kind.SQUARE: "tile_special_rainbow"}
const BADGE_PX := 88.0

var kind: int = Shapes.Kind.NONE
var target := 1
var done := 0
var _label: Label


func setup(p_kind: int, p_target: int) -> void:
	kind = p_kind
	target = maxi(1, p_target)
	size = Vector2(160, BADGE_PX)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = Vector2(BADGE_PX * 0.5, BADGE_PX * 0.5)
	_label = UIKit.label("", 40, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_label.position = Vector2(BADGE_PX + 16.0, 22)
	_label.size = Vector2(60, 50)
	_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	_label.add_theme_constant_override("outline_size", 8)
	add_child(_label)
	set_progress(0)


func set_progress(n: int) -> void:
	var gained := n > done
	done = clampi(n, 0, target)
	_label.text = "%d/%d" % [done, target]
	modulate = Color(1, 1, 1, 0.62) if done >= target else Color.WHITE
	if gained:
		pivot_offset = Vector2(BADGE_PX * 0.5, BADGE_PX * 0.5)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.25, 1.25), 0.12)
		tw.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _draw() -> void:
	var tex: Texture2D = ArtLib.tex(BADGES.get(kind, ""))
	if tex != null:
		draw_texture_rect(tex, Rect2(0, 0, BADGE_PX, BADGE_PX), false)
		_draw_reward()
		return
	# Code fallback: wooden disc with the cells of the shape.
	var c := Vector2(BADGE_PX, BADGE_PX) * 0.5
	draw_circle(c, BADGE_PX * 0.5, Color("8A4B1F"))
	draw_circle(c, BADGE_PX * 0.5 - 6.0, Color("E49A4C"))
	var cells: Array = CELLS.get(kind, [])
	if cells.is_empty():
		return
	var mx := 0
	var my := 0
	for q: Vector2i in cells:
		mx = maxi(mx, q.x)
		my = maxi(my, q.y)
	var u := minf(BADGE_PX * 0.56 / float(mx + 1), BADGE_PX * 0.56 / float(my + 1))
	var o := c - Vector2(u * (mx + 1), u * (my + 1)) * 0.5
	for q: Vector2i in cells:
		draw_rect(Rect2(o + Vector2(q) * u + Vector2(2, 2), Vector2(u - 4.0, u - 4.0)), Color("FFE7B3"))


## Small icon of the item the mission rewards, on the badge's lower-right corner (same art as the board tile).
func _draw_reward() -> void:
	var icon: Texture2D = ArtLib.tex(REWARD_ICONS.get(kind, ""))
	if icon == null:
		return
	var c := Vector2(BADGE_PX - 8.0, BADGE_PX - 12.0)
	draw_circle(c, 27.0, Color("6B4423"))
	draw_circle(c, 24.0, Color("FFF4D6"))
	draw_texture_rect(icon, Rect2(c - Vector2(24, 24), Vector2(48, 48)), false)
