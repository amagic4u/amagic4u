class_name LoadingView
extends Control
## Full-screen loading indicator. Determinate (set_progress) at app start, indeterminate (sweeping bar) for short screen changes.
## Built from plain nodes only (no theme, no art) so it can appear on the very first frame.

const BG := Color("F6EBD0")
const TRACK := Color("D9C8A0")
const FILL := Color("6AA84F")
const INK := Color("3B2A14")

var indeterminate := false
var _bar: _Bar
var _caption: Label
var _title: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	box.add_theme_constant_override("separation", 28)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(box)
	_title = _label("Bloom Arrows", 64)
	box.add_child(_title)
	_bar = _Bar.new()
	_bar.custom_minimum_size = Vector2(520, 30)
	box.add_child(_bar)
	_caption = _label("", 30)
	box.add_child(_caption)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func set_progress(value: float, text: String = "") -> void:
	_bar.indeterminate = false
	_bar.value = clampf(value, 0.0, 1.0)
	_bar.queue_redraw()
	_caption.text = ("%s  %d%%" % [text, int(round(_bar.value * 100.0))]) if text != "" else ""


func set_indeterminate(text: String = "") -> void:
	_bar.indeterminate = true
	_caption.text = text


func progress() -> float:
	return _bar.value


## Fades out then frees itself.
func dismiss() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)


class _Bar extends Control:
	var value := 0.0
	var indeterminate := false
	var _t := 0.0

	func _process(delta: float) -> void:
		if indeterminate:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(_box(LoadingView.TRACK), r)
		if indeterminate:
			var w := size.x * 0.32
			var x := fposmod(_t * 0.9, 1.0) * (size.x + w) - w
			var seg := Rect2(maxf(x, 0.0), 0.0, minf(x + w, size.x) - maxf(x, 0.0), size.y)
			if seg.size.x > 4.0:
				draw_style_box(_box(LoadingView.FILL), seg)
		elif value > 0.01:
			draw_style_box(_box(LoadingView.FILL), Rect2(0, 0, maxf(size.x * value, size.y), size.y))

	func _box(c: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(15)
		return sb
