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


## Cream outlined title centred on the wooden plaque of the card at (card_x, card_y).
static func add_title(parent: Control, text: String, card_x: float, card_y: float, card_w: float) -> Label:
	var t := UIKit.label(text, TITLE_SIZE, Color("FFF8E6"))
	t.add_theme_color_override("font_outline_color", Color("5A3A1E"))
	t.add_theme_constant_override("outline_size", 7)
	t.size = Vector2(card_w, 80)
	t.position = Vector2(card_x, card_y + TITLE_CENTER - 40.0)
	parent.add_child(t)
	return t
