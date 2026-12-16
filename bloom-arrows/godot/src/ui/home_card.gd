class_name HomeCard
extends Control
## The home screen's bottom card: one wooden-framed parchment plate (the HUD plate) that holds the stage line, the
## optional start-booster row and the start button. This class owns the frame and the geometry; the screen puts the
## controls on the rectangles `rects()` returns (card-local coordinates).

const PAD := 30.0        # frame bars (about 19 px) + breathing room
const STAGE_H := 52.0
const ROW_H := 58.0
const PLAY_H := 104.0
const GAP := 10.0

var stage_label: Label
var chapter_label: Label
var boost := false


## Card height for a layout with or without the booster row.
static func height_for(with_boost: bool) -> float:
	return PAD + STAGE_H + GAP + (ROW_H + GAP if with_boost else 0.0) + PLAY_H + PAD


## Card-local rectangles {stage, boost, play}; `boost` is an empty Rect2 when the row is off.
static func rects(width: float, with_boost: bool) -> Dictionary:
	var w := width - 2.0 * PAD
	var y := PAD
	var st := Rect2(PAD, y, w, STAGE_H)
	y += STAGE_H + GAP
	var bo := Rect2()
	if with_boost:
		bo = Rect2(PAD, y, w, ROW_H)
		y += ROW_H + GAP
	return {"stage": st, "boost": bo, "play": Rect2(PAD, y, w, PLAY_H)}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func build(width: float, with_boost: bool) -> void:
	boost = with_boost
	size = Vector2(width, height_for(with_boost))
	for c in get_children():
		c.queue_free()
	var frame := HudFrame.new()
	frame.size = size
	add_child(frame)
	var r: Dictionary = rects(width, with_boost)
	var st: Rect2 = r["stage"]
	# stage chip (brown pill) on the left, chapter name on the right
	var chip := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("FBF1D8")
	sb.border_color = Color("A86F3E")
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(26)
	sb.anti_aliasing = true
	chip.add_theme_stylebox_override("panel", sb)
	chip.position = st.position
	chip.size = Vector2(st.size.x * 0.46, st.size.y)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(chip)
	var pin := _Pin.new()
	pin.position = Vector2(14, 8)
	pin.size = Vector2(26, 34)
	chip.add_child(pin)
	stage_label = UIKit.label("", 28, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	stage_label.add_theme_font_override("font", UIKit.bold_font())
	stage_label.position = Vector2(48, 0)
	stage_label.size = Vector2(chip.size.x - 58.0, chip.size.y)
	stage_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(stage_label)
	chapter_label = UIKit.label("", 26, Color("5A3A1E"), HORIZONTAL_ALIGNMENT_LEFT)
	chapter_label.add_theme_font_override("font", UIKit.bold_font())
	chapter_label.position = Vector2(st.position.x + chip.size.x + 14.0, st.position.y)
	chapter_label.size = Vector2(st.size.x - chip.size.x - 14.0, st.size.y)
	chapter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(chapter_label)


class _Pin:
	extends Control
	## Map pin: a brown teardrop with a cream dot.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.38)
		var r := size.x * 0.42
		var tip := Vector2(size.x * 0.5, size.y)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.86, r * 0.5), tip, c + Vector2(r * 0.86, r * 0.5)]), Color("8A5530"))
		draw_circle(c, r, Color("8A5530"))
		draw_circle(c, r * 0.42, Color("FBF1D8"))
