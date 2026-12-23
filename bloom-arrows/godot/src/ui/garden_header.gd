class_name GardenHeader
extends Control
## Shared top bar of the garden screens: round wooden back button, wooden title plank with two flowers, round wooden
## button on the right. Used by the garden and by the flower showcase so both look the same.

const BTN := 76.0
const RIGHT_W := 120.0
const PLANK_X := 112.0
const PLANK_W := 456.0

var right: Button
var _title: Label
var _plank_box: StyleBoxFlat


func setup(top: float, title: String, right_text: String, on_back: Callable, on_right: Callable, right_w: float = RIGHT_W) -> GardenHeader:
	position = Vector2.ZERO
	size = Vector2(720, 120 + top)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := UIKit.button("", Vector2(BTN, BTN), Palette.PAPER, Palette.INK, 44)
	back.position = Vector2(20, 24 + top)
	Glyph.attach(back, Glyph.Kind.CHEV_L)
	back.pressed.connect(on_back)
	add_child(back)
	right = UIKit.button(right_text, Vector2(right_w, BTN), Palette.PAPER, Palette.INK, 28)
	right.position = Vector2(720.0 - 20.0 - right_w, 24 + top)
	right.pressed.connect(on_right)
	add_child(right)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("9C6A3C")
	box.border_color = Color("5A3A1E")
	box.set_border_width_all(5)
	box.border_width_bottom = 9
	box.set_corner_radius_all(22)
	box.anti_aliasing = true
	box.shadow_color = Color(0, 0, 0, 0.22)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 3)
	var plank := Panel.new()
	_plank_box = box
	plank.add_theme_stylebox_override("panel", box)
	plank.position = Vector2(PLANK_X, 26 + top)
	plank.size = Vector2(PLANK_W, 74)
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plank)
	var deco := _Deco.new()
	deco.position = plank.position
	deco.size = plank.size
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(deco)
	_title = UIKit.label(title, 40, Color("FFF8E6"))
	_title.add_theme_color_override("font_outline_color", Color("5A3A1E"))
	_title.add_theme_constant_override("outline_size", 8)
	_title.position = Vector2(PLANK_X + 70.0, 26 + top)   # between the two flowers
	_title.size = Vector2(PLANK_W - 140.0, 70)
	add_child(_title)
	return self


## Recolours the plank (a cosmetic): fill and outline.
func set_plank(fill: Color, edge: Color) -> void:
	_plank_box.bg_color = fill
	_plank_box.border_color = edge
	_title.add_theme_color_override("font_outline_color", edge)


func set_title(text: String) -> void:
	_title.text = text


class _Deco extends Control:
	func _draw() -> void:
		var ink := Ink.new(self)
		FlowerArt.draw(ink, Vector2(40, 52), 44.0, 2, 1.0, 0.0)
		FlowerArt.draw(ink, Vector2(size.x - 40, 52), 44.0, 3, 1.0, 0.0)
		ink.flush()
