class_name PopupStyle
extends RefCounted
## One place for popup card metrics. The parchment card art has vine/frame borders; content must stay inside
## the safe column or it is covered by the vines.

const CARD_W := 640.0
const CARD_X := 40.0
const CENTER_X := 360.0   # one vertical axis: plaque title, body text and buttons all centre on it
const INNER_X := 100.0   # safe content column (screen x, card at CARD_X)
const INNER_W := 520.0
const TITLE_CENTER := 45.0   # plaque centre below the card top
const TITLE_SIZE := 40
const BODY_MIN := 26
const SMALL_MIN := 24
const BOTTOM_PAD := 96.0   # empty paper kept below the last control (the bottom vines need it, more looks hollow)


## Card height that fits content ending `content_bottom` below the card top.
static func height_for(content_bottom: float) -> float:
	return content_bottom + BOTTOM_PAD


## Cream outlined title centred on the wooden plaque of the card at (card_x, card_y).
static func add_title(parent: Control, text: String, card_x: float, card_y: float, card_w: float) -> Label:
	var t := UIKit.label(text, TITLE_SIZE, Color("FFF8E6"))
	t.add_theme_color_override("font_outline_color", Color("5A3A1E"))
	t.add_theme_constant_override("outline_size", 7)
	t.size = Vector2(card_w, 80)
	t.position = Vector2(card_x, card_y + TITLE_CENTER - 40.0)
	parent.add_child(t)
	return t


## A centred text row inside the safe column (so it sits on the centre axis and cannot run past the card).
## The font shrinks to fit the column but never below `min_px`.
static func line(parent: Control, text: String, y: float, px: int, color: Color, min_px: int = SMALL_MIN) -> Label:
	var l := UIKit.label(text, px, color)
	l.position = Vector2(INNER_X, y)
	l.size = Vector2(INNER_W, 56.0)
	UIKit.fit(l, min_px)
	parent.add_child(l)
	return l


## Wrapped body text inside the safe column. The font shrinks (never below `min_px`) until the wrapped text fits `max_h`,
## so long translations stay inside the card instead of running past the vines.
static func body(parent: Control, text: String, y: float, max_h: float, px: int, color: Color, min_px: int = 22) -> Label:
	var l := UIKit.label(text, px, color)
	l.position = Vector2(INNER_X, y)
	l.size = Vector2(INNER_W, max_h)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var f := UIKit.font()
	var size := px
	while size > min_px and f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, INNER_W, size).y > max_h:
		size -= 1
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l


## A tap on the dimmed area outside the card dismisses the popup (popups have no close button).
## `card_rect` is in the coordinates of the dim's parent; taps inside it are swallowed, never reaching what is below.
static func dismiss_on_outside(dim: Control, card_rect: Rect2, on_dismiss: Callable) -> void:
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not card_rect.has_point(ev.position + dim.position):
				on_dismiss.call())


## Left edge that centres a control of width `w` on the popup axis.
static func center_x(w: float) -> float:
	return CENTER_X - w * 0.5
