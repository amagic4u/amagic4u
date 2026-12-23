class_name YardStrip
extends Button
## A small window onto the player's yard for the clear screen: up to five of the pieces they placed (the cosiest first),
## standing on a strip of lawn, with the coziness score. Tapping it opens the yard. Draws once (no animation).

const MAX_PIECES := 5
const PIECE_SCALE := 0.34

var _pieces: Array = []   # [{id, rot, size}] left to right
var _cozy := 0


## `layout` = Yard.layout(...) of the plot being shown, `cozy` = its coziness.
func setup(layout: Array, cozy: int) -> YardStrip:
	_cozy = cozy
	var best: Array = layout.duplicate()
	best.sort_custom(func(a, b) -> bool: return Yard.cozy_of(str(a["id"])) > Yard.cozy_of(str(b["id"])))
	best = best.slice(0, MAX_PIECES)
	best.sort_custom(func(a, b) -> bool: return float(a["x"]) < float(b["x"]))   # keep their left / right order of the yard
	_pieces = best
	flat = true
	focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	custom_minimum_size = Vector2(480, 120)
	size = Vector2(480, 120)
	return self


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var lawn := Color("A9D36B")
	draw_style_box(UIKit.box(Color("EAF4D0"), 22, Color("A86F3E"), 4), r)
	draw_style_box(UIKit.box(lawn, 16, Color(0, 0, 0, 0), 0), Rect2(8, size.y * 0.58, size.x - 16, size.y * 0.42 - 8))
	if _pieces.is_empty():
		var t := Loc.t("내 뜰을 꾸며 보세요")
		draw_string(UIKit.font(), Vector2(0, size.y * 0.46), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, Palette.INK)
		return
	var n := _pieces.size()
	var ink := Ink.new(self)
	for i in n:
		var e: Dictionary = _pieces[i]
		var at := Vector2(size.x * (float(i) + 0.5) / float(n), size.y * 0.86)
		YardArt.draw(ink, str(e["id"]), at, 0.0, false, PIECE_SCALE * Yard.size_of_piece(e), float(Yard.rot_of(e)))
	ink.flush()
	draw_string(UIKit.font(), Vector2(18, 26), Loc.t("내 뜰  아늑함 %d") % _cozy, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 36, 22, Palette.INK)
