class_name PerfOverlay
extends Label
## Hidden diagnostics: tap the top-left corner 5 times quickly to toggle FPS / worst frame / draw calls / memory.

const TAPS := 5
const WINDOW_MS := 1500
const CORNER := 140.0

var _taps: Array[int] = []
var _acc := 0.0
var _frames := 0
var _worst := 0.0
var _slow := 0   # frames above 50 ms since the overlay was opened


static func is_corner(p: Vector2) -> bool:
	return p.x >= 0.0 and p.y >= 0.0 and p.x <= CORNER and p.y <= CORNER


## Records a tap time; returns true when the 5th tap lands inside the window.
func register_tap(now_ms: int) -> bool:
	_taps.append(now_ms)
	while _taps.size() > 0 and now_ms - _taps[0] > WINDOW_MS:
		_taps.pop_front()
	if _taps.size() >= TAPS:
		_taps.clear()
		return true
	return false


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 4000
	position = Vector2(10, 40)
	add_theme_font_size_override("font_size", 24)
	add_theme_color_override("font_color", Color.WHITE)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 8)


func _process(delta: float) -> void:
	if not visible:
		return
	_acc += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if delta > 0.05:
		_slow += 1
	if _acc >= 1.0:
		var calls := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		text = "FPS %d  worst %dms  >50ms x%d\\ndraw %d  mem %dMB" % [roundi(_frames / _acc), roundi(_worst * 1000.0), _slow, calls, roundi(OS.get_static_memory_usage() / 1048576.0)]
		text = text.replace("\\n", "\n")
		_acc = 0.0
		_frames = 0
		_worst = 0.0


func toggle() -> void:
	visible = not visible
