class_name UIKit
extends RefCounted
## Small helpers to build readable, touch-friendly UI in code.

static var _font: SystemFont


static func font() -> SystemFont:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Noto Sans CJK KR", "Noto Sans KR", "Noto Sans CJK JP", "Roboto", "sans-serif"])
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _font


static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = font()
	th.default_font_size = 30
	return th


static func box(color: Color, radius: int = 24, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.anti_aliasing = true
	return sb


static func label(text: String, size: int, color: Color = Palette.INK, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Rounded button with >= 96px touch height by default.
static func button(text: String, size: Vector2, fill: Color = Palette.ACCENT, text_color: Color = Palette.INK, font_size: int = 34) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(c, text_color)
	b.add_theme_stylebox_override("normal", box(fill, 28, Palette.darken(fill, 0.25), 0))
	b.add_theme_stylebox_override("hover", box(fill, 28))
	b.add_theme_stylebox_override("pressed", box(Palette.darken(fill, 0.12), 28))
	b.add_theme_stylebox_override("disabled", box(Palette.darken(fill, 0.35).lerp(Palette.BG, 0.5), 28))
	return b
