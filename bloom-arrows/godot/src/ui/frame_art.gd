class_name FrameArt
extends RefCounted
## The popup card's wooden frame (tools/make_board_frame.py) used around the board and the HUD plate: 4 corner pieces
## (copper caps, flowers, vines hang over the bars) and 4 plain bar strips. Pieces are stored at 2x and drawn at FK of
## their source size, so they are crisp on phones.
## Source geometry (px in the 655x420 popup picture): bars are 23 px thick with their outer corner at the ANCHORs.

const FK := 0.82
const BAR := 23.0
const ANCHOR := {"tl": Vector2(31, 39), "tr": Vector2(641, 39), "bl": Vector2(31, 411), "br": Vector2(641, 411)}
const SRC := {"tl": Rect2(0, 0, 152, 126), "tr": Rect2(503, 0, 152, 126), "bl": Rect2(0, 294, 186, 126), "br": Rect2(500, 294, 155, 126)}
const FLIP_TL := "tl_flip"   # `skip` value: draw the top-left corner as the flipped bottom-left piece
const NAMES := ["tl", "tr", "bl", "br", "top", "bottom", "left", "right"]


static func available() -> bool:
	for k in NAMES:
		if not ArtLib.has("board_f_" + k):
			return false
	return true


## Thickness of the bars on screen.
static func thickness() -> float:
	return BAR * FK


## Outer edge of the bars for a given inner (content) rectangle.
static func outer_for(inner: Rect2) -> Rect2:
	return inner.grow(thickness())


static func piece_rect(k: String, outer: Rect2) -> Rect2:
	var anchor: Vector2 = ANCHOR[k]
	var src: Rect2 = SRC[k]
	var at := Vector2(outer.position.x if k.ends_with("l") else outer.end.x, outer.position.y if k.begins_with("t") else outer.end.y)
	return Rect2(at + (src.position - anchor) * FK, src.size * FK)


## `skip` names a corner piece to leave out (its bars then run to the outer corner), e.g. "tl" behind the HUD portrait.
static func draw_bars(ci: CanvasItem, outer: Rect2, skip := "") -> void:
	var pc := {}
	for k in SRC:
		pc[k] = piece_rect(k, outer)
	var x0: float = pc["tl"].end.x if skip != "tl" else outer.position.x + 2.0
	var x1: float = pc["tr"].position.x
	if x1 > x0:
		ci.draw_texture_rect(ArtLib.tex("board_f_top"), Rect2(x0 - 1.0, outer.position.y - 3.0 * FK, x1 - x0 + 2.0, 28.0 * FK), false)
	x0 = pc["bl"].end.x
	x1 = pc["br"].position.x
	if x1 > x0:
		ci.draw_texture_rect(ArtLib.tex("board_f_bottom"), Rect2(x0 - 1.0, outer.end.y - 25.0 * FK, x1 - x0 + 2.0, 28.0 * FK), false)
	var y0: float = pc["tl"].end.y if skip != "tl" else outer.position.y + 20.0 * FK
	var y1: float = pc["bl"].position.y
	if y1 > y0:
		ci.draw_texture_rect(ArtLib.tex("board_f_left"), Rect2(outer.position.x - 3.0 * FK, y0 - 1.0, 29.0 * FK, y1 - y0 + 2.0), false)
	y0 = pc["tr"].end.y
	y1 = pc["br"].position.y
	if y1 > y0:
		ci.draw_texture_rect(ArtLib.tex("board_f_right"), Rect2(outer.end.x - 26.0 * FK, y0 - 1.0, 29.0 * FK, y1 - y0 + 2.0), false)
	draw_corners(ci, outer, skip)


static func draw_corners(ci: CanvasItem, outer: Rect2, skip := "") -> void:
	for k in SRC:
		if k == "tl" and skip == FLIP_TL:   # the bottom-left cap turned upside down: copper cap and vines, no big flower (HUD portrait sits here)
			var b := piece_rect("bl", Rect2(outer.position, Vector2(outer.size.x, 0.0)))   # same geometry as at the bottom edge, measured from the top
			ci.draw_set_transform(Vector2(0.0, outer.position.y), 0.0, Vector2(1.0, -1.0))   # mirror in y around the outer top edge
			ci.draw_texture_rect(ArtLib.tex("board_f_bl"), Rect2(b.position.x, b.position.y - outer.position.y, b.size.x, b.size.y), false)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif k != skip:
			ci.draw_texture_rect(ArtLib.tex("board_f_" + k), piece_rect(k, outer), false)
