class_name Mascot
extends Node2D
## "새싹이" - the garden sprout mascot, drawn in code. Reacts to game events with moods and a speech bubble.

enum Mood { IDLE, HAPPY, CHEER, OOPS, WORRIED, SAD }

var mood: int = Mood.IDLE
var _mood_left := 0.0
var _t := 0.0
var _blink := 0.0
var _hop := 0.0
var _bubble: Label
var _bubble_panel: Panel
var _bubble_left := 0.0
var bubble_above := false   # true: bubble sits above the head (home/garden), false: to the right
var _pending_text := ""
var bloom := 0.0    # 0..1 flower on the head


func _ready() -> void:
	_bubble_panel = Panel.new()
	_bubble_panel.add_theme_stylebox_override("panel", UIKit.box(Palette.PAPER, 26, Palette.INK, 3))
	_bubble_panel.size = Vector2(300, 64)
	_bubble_panel.modulate.a = 0.0
	_bubble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bubble_panel)
	_bubble = UIKit.label("", 28, Palette.INK)
	_bubble.size = _bubble_panel.size
	_bubble_panel.add_child(_bubble)
	if _pending_text != "":
		_bubble.text = _pending_text
		_bubble_panel.modulate.a = 1.0
		_place_bubble()


func react(new_mood: int, text: String = "", seconds: float = 1.6) -> void:
	mood = new_mood
	_mood_left = seconds
	if new_mood in [Mood.HAPPY, Mood.CHEER]:
		_hop = 1.0
	if new_mood == Mood.CHEER:
		bloom = 1.0
	if text != "":
		_pending_text = text
		if _bubble != null:
			_bubble.text = text
			_bubble_panel.modulate.a = 1.0
			_place_bubble()
		_bubble_left = maxf(seconds, 1.4)


## Sizes the bubble to its text (constant on-screen size even when the mascot is scaled) and keeps it on screen.
func _place_bubble() -> void:
	var w := clampf(UIKit.font().get_string_size(_bubble.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 56.0, 200.0, 640.0)
	_bubble_panel.size = Vector2(w, 64)
	_bubble.size = _bubble_panel.size
	_bubble_panel.scale = Vector2(1.0 / scale.x, 1.0 / scale.y)
	var screen := global_position + (Vector2(0, -150.0 * scale.y) if bubble_above else Vector2(100.0 * scale.x, -70.0 * scale.y))
	if bubble_above:
		screen.x -= w * 0.5
		screen.y -= 40.0
	screen.x = clampf(screen.x, 12.0, 708.0 - w)
	_bubble_panel.position = (screen - global_position) / scale


func _process(delta: float) -> void:
	_t += delta
	_hop = maxf(0.0, _hop - delta * 2.2)
	bloom = maxf(0.0, bloom - delta * 0.12) if mood != Mood.CHEER else bloom
	if _mood_left > 0.0:
		_mood_left -= delta
		if _mood_left <= 0.0 and mood != Mood.SAD:
			mood = Mood.IDLE
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			_bubble_panel.modulate.a = 0.0
	_blink = fmod(_blink + delta, 3.4)
	queue_redraw()


func _draw() -> void:
	var bob := sin(_t * 2.4) * 3.0
	var hop := -absf(sin(_hop * PI)) * 46.0 * _hop
	var squash := 1.0 + sin(_t * 2.4) * 0.015
	# Ground shadow
	draw_set_transform(Vector2(0, 62), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 58.0 * (1.0 + hop * 0.003), Color(0, 0, 0, 0.18))
	draw_set_transform(Vector2(0, bob + hop), 0.0, Vector2(1.0 / squash, squash))
	var body := Color("F4F9D9")
	var edge := Color("9CCB74")
	# Leaves (sway)
	var sway := sin(_t * 2.0) * 0.12 + (0.25 if mood == Mood.SAD else 0.0)
	_leaf(Vector2(-6, -66), -0.95 + sway, 1.0, Color("57B86A"))
	_leaf(Vector2(6, -66), 0.95 + sway, 1.0, Color("3FA05A"))
	if bloom > 0.02:
		_flower(Vector2(0, -92), bloom)
	else:
		draw_line(Vector2(0, -60), Vector2(0, -88), Color("3FA05A"), 7.0, true)
		draw_circle(Vector2(0, -92), 9.0, Color("57B86A"))
	# Body
	draw_circle(Vector2(0, 0), 66.0, edge)
	draw_circle(Vector2(0, -2), 61.0, body)
	draw_circle(Vector2(-28, -34), 14.0, Color(1, 1, 1, 0.55))
	# Little feet and arms
	draw_circle(Vector2(-26, 60), 15.0, edge)
	draw_circle(Vector2(26, 60), 15.0, edge)
	var arm_up := mood in [Mood.CHEER, Mood.HAPPY]
	draw_line(Vector2(-60, 6), Vector2(-86, -26 if arm_up else 14), edge, 9.0, true)
	draw_line(Vector2(60, 6), Vector2(86, -26 if arm_up else 14), edge, 9.0, true)
	_face()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _face() -> void:
	var ink := Palette.INK
	var blink := _blink > 3.25
	var ey := 2.0
	for sx in [-1.0, 1.0]:
		var c := Vector2(24.0 * sx, ey)
		match mood:
			Mood.HAPPY, Mood.CHEER:
				draw_arc(c + Vector2(0, 4), 11.0, PI * 1.1, PI * 1.9, 10, ink, 5.0, true)
			Mood.SAD:
				draw_line(c + Vector2(-9, -4 * sx), c + Vector2(9, 4 * sx), ink, 5.0, true)
				draw_circle(c + Vector2(0, 2), 3.5, ink)
			_:
				if blink:
					draw_line(c + Vector2(-9, 0), c + Vector2(9, 0), ink, 5.0, true)
				else:
					draw_circle(c, 10.0, ink)
					draw_circle(c + Vector2(-3, -4), 3.4, Color.WHITE)
	draw_circle(Vector2(-46, 18), 9.0, Color("F2A7C3", 0.8))
	draw_circle(Vector2(46, 18), 9.0, Color("F2A7C3", 0.8))
	match mood:
		Mood.HAPPY, Mood.CHEER:
			draw_arc(Vector2(0, 22), 15.0, 0.1, PI - 0.1, 12, ink, 5.0, true)
			draw_colored_polygon(_semi(Vector2(0, 22), 14.0), Color("D9627F"))
		Mood.OOPS, Mood.WORRIED:
			draw_circle(Vector2(0, 32), 7.0, ink)
		Mood.SAD:
			draw_arc(Vector2(0, 42), 13.0, PI * 1.15, PI * 1.85, 10, ink, 5.0, true)
		_:
			draw_arc(Vector2(0, 24), 11.0, 0.2, PI - 0.2, 10, ink, 4.5, true)


func _semi(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 11:
		var a := 0.1 + (PI - 0.2) * i / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


func _leaf(base: Vector2, angle: float, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 11:
		var a := float(i) / 10.0
		pts.append(Vector2(sin(PI * a) * 17.0 * s, -a * 56.0 * s))
	for i in range(10, -1, -1):
		var a := float(i) / 10.0
		pts.append(Vector2(-sin(PI * a) * 17.0 * s, -a * 56.0 * s))
	var xf := Transform2D(angle, base)
	var out := PackedVector2Array()
	for p in pts:
		out.append(xf * p)
	draw_colored_polygon(out, col)
	draw_polyline(PackedVector2Array([xf * Vector2.ZERO, xf * Vector2(0, -50.0 * s)]), Color(1, 1, 1, 0.35), 3.0, true)


func _flower(c: Vector2, k: float) -> void:
	var r := 11.0 + 9.0 * k
	for i in 6:
		var a := TAU * i / 6.0 + _t * 0.4
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.8, r * 0.62, Color("F2A7C3"))
	draw_circle(c, r * 0.5, Color("FFD35A"))
