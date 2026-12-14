class_name SignPanel
extends Control
## Wooden garden signboard: wood frame with plank grain and nails, cream paper inside,
## optional green ribbon title banner and hanging ropes. Used for HUD bands and every popup.

const WOOD := Color("A86F3E")
const WOOD_DARK := Color("6B4426")
const WOOD_LIGHT := Color("C98F55")
const PAPER_IN := Color("FBF3DF")
const RIBBON := Color("2F7A4B")
const RIBBON_DARK := Color("1F5535")

var frame := 12.0
var radius := 30.0
var ropes := false
var ribbon_y := -1.0       # < 0: no ribbon. Otherwise card-local y of the ribbon top
var ribbon_h := 96.0
var leaves := false        # optional leaf sprigs on the top corners


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if ropes else Control.MOUSE_FILTER_IGNORE


func _box(r: Rect2, col: Color, rad: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


## Illustrated frame: popups (ropes) use the parchment panel, other bands use the wooden sign.
func _draw_art() -> bool:
	var sb: StyleBoxTexture
	if ropes:
		sb = ArtLib.nine("panel_popup", 70, 128, 70, 108)
	else:
		if size.y < 160.0:   # slim bands: keep the vine corners, stretch only the plain middle
			sb = ArtLib.nine("hud_sign", 110, 45, 110, 45)
		else:
			sb = ArtLib.nine("hud_sign", 120, 90, 120, 90)
	if sb == null:
		return false
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	if not ropes:   # cream plate so dark HUD text stays readable on the wood
		var plate := StyleBoxFlat.new()   # warm paper plate with a fine golden edge (the HUD text sits on it)
		plate.bg_color = Color(PAPER_IN, 0.95)
		plate.set_corner_radius_all(24)
		plate.set_border_width_all(2)
		plate.border_color = Color("C9A25F", 0.85)
		plate.anti_aliasing = true
		draw_style_box(plate, Rect2(48, 40, size.x - 96, size.y - 66))
	return true


## Title on the plaque of the illustrated popup (dark brown, no outline); code fallback keeps the ribbon look.
static func style_title(t: Label, y_centre: float) -> void:
	if ArtLib.has("panel_popup"):
		t.add_theme_font_size_override("font_size", 40)
		t.add_theme_color_override("font_color", Color("FFF8E6"))
		t.add_theme_color_override("font_outline_color", Color("5A3A1E"))
		t.add_theme_constant_override("outline_size", 7)
		t.position.y = y_centre - t.size.y * 0.5


func _draw() -> void:
	var w := size.x
	var h := size.y
	if _draw_art():
		return
	if ropes:
		for x in [w * 0.22, w * 0.78]:
			draw_line(Vector2(x, 8), Vector2(x, -46), Color("D9B77A"), 7.0, true)
			draw_line(Vector2(x, 8), Vector2(x, -46), WOOD_DARK, 2.0, true)
			draw_circle(Vector2(x, -48), 8.0, WOOD_DARK)
	_box(Rect2(0, 8, w, h), Color(0, 0, 0, 0.28), radius)               # soft drop shadow
	_box(Rect2(0, 0, w, h), WOOD_DARK, radius)                          # outline
	_box(Rect2(2, 2, w - 4, h - 7), WOOD, radius - 2.0)                 # wood body
	_box(Rect2(2, 2, w - 4, (h - 7) * 0.45), Color(WOOD_LIGHT, 0.55), radius - 2.0)   # top sheen
	# plank grain (frame band only is visible; paper covers the rest)
	var gy := 14.0
	while gy < h - 10.0:
		draw_line(Vector2(14, gy), Vector2(w - 14, gy), Color(WOOD_DARK, 0.28), 2.0)
		gy += 17.0
	var inner := Rect2(frame, frame, w - frame * 2.0, h - frame * 2.0 - 4.0)
	_box(inner.grow(3.0), WOOD_DARK, radius - 8.0)
	_box(inner, PAPER_IN, radius - 10.0)
	# nails
	for p in [Vector2(frame * 0.5 + 2, frame * 0.5 + 2), Vector2(w - frame * 0.5 - 2, frame * 0.5 + 2),
			Vector2(frame * 0.5 + 2, h - frame * 0.5 - 6), Vector2(w - frame * 0.5 - 2, h - frame * 0.5 - 6)]:
		draw_circle(p, 3.2, WOOD_DARK)
		draw_circle(p + Vector2(-0.8, -0.8), 1.4, Color("E7C79B"))
	if leaves:
		_sprig(Vector2(10, 14), 1.0)
		_sprig(Vector2(w - 10, 14), -1.0)
	if ribbon_y >= 0.0:
		_ribbon(w)


func _sprig(p: Vector2, sx: float) -> void:
	for i in 3:
		var a := -0.5 + i * 0.7
		var tip := p + Vector2(sx * (24 + i * 4), -14 + i * 14).rotated(0.0)
		var mid := (p + tip) * 0.5 + Vector2(0, -8)
		draw_colored_polygon(PackedVector2Array([p, mid + Vector2(0, -9), tip, mid + Vector2(0, 9)]), Color("3FA05A") if i != 1 else Color("57B86A"))


func _ribbon(w: float) -> void:
	var y := ribbon_y
	var h := ribbon_h
	var over := 22.0
	# tails (behind)
	for sx in [-1.0, 1.0]:
		var x0: float = -over if sx < 0 else w + over
		var xi: float = 20.0 if sx < 0 else w - 20.0
		draw_colored_polygon(PackedVector2Array([Vector2(x0, y + 14), Vector2(xi, y + 14), Vector2(xi, y + h + 14),
			Vector2(x0, y + h + 14), Vector2(x0 - sx * 16.0, y + h * 0.5 + 14)]), RIBBON_DARK)
	# main band
	var band := PackedVector2Array([Vector2(-over + 6, y), Vector2(w + over - 6, y), Vector2(w + over - 6, y + h), Vector2(-over + 6, y + h)])
	draw_colored_polygon(PackedVector2Array([band[0] + Vector2(0, 5), band[1] + Vector2(0, 5), band[2] + Vector2(0, 5), band[3] + Vector2(0, 5)]), Color(0, 0, 0, 0.25))
	draw_colored_polygon(band, RIBBON)
	draw_rect(Rect2(-over + 6, y, w + over * 2 - 12, h * 0.42), Color(1, 1, 1, 0.12))
	draw_line(Vector2(-over + 6, y + 6), Vector2(w + over - 6, y + 6), Color(1, 1, 1, 0.35), 2.0)
	draw_line(Vector2(-over + 6, y + h - 6), Vector2(w + over - 6, y + h - 6), Color(RIBBON_DARK, 0.9), 2.0)
