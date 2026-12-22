class_name AdBadge
extends Control
## Small TV icon with a "광고" caption: marks a button as a rewarded ad without a long sentence.
## The icon is always paired with the caption so the ad disclosure stays explicit.

const INK := Color("2B1E16")
const SCREEN := Color("FFF8E6")
const PLAY := Color("2E8B57")


func _init() -> void:
	size = Vector2(64, 64)   # no minimum size: it would keep a smaller badge at 64 and push the caption onto the frame
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	var tv := Rect2(w * 0.08, h * 0.18, w * 0.84, h * 0.48)
	draw_line(Vector2(w * 0.38, tv.position.y), Vector2(w * 0.28, h * 0.04), INK, 2.5, true)
	draw_line(Vector2(w * 0.62, tv.position.y), Vector2(w * 0.72, h * 0.04), INK, 2.5, true)
	_rrect(tv, INK, 7.0)
	_rrect(tv.grow(-3.5), SCREEN, 5.0)
	var c := tv.get_center()
	var s := tv.size.y * 0.26
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.7, -s), c + Vector2(s * 1.1, 0), c + Vector2(-s * 0.7, s)]), PLAY)
	var f := ThemeDB.fallback_font
	draw_string(f, Vector2(0, h * 0.94), Loc.t("광고"), HORIZONTAL_ALIGNMENT_CENTER, w, 17, INK)


func _rrect(r: Rect2, col: Color, radius: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, r)
