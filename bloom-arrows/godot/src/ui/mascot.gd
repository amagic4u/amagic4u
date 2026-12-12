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
var _bubble_panel: _BubbleBox
var _bubble_left := 0.0
var bubble_above := false   # true: bubble sits above the head (home/garden), false: to the right
var _pending_text := ""
var bloom := 0.0    # 0..1 flower on the head
var bubble_side_offset := Vector2(100.0, -70.0)   # side bubble position relative to the mascot origin, per unit of scale
var bubble_min_y := -INF   # screen-space floor for the bubble top (keeps it below a title/subtitle)
var auto_hide := false   # true: invisible until react() is called, fades out again shortly after the line ends
var _hold := 0.0


func _ready() -> void:
	if auto_hide:
		modulate.a = 0.0
	_bubble_panel = _BubbleBox.new()
	_bubble_panel.above = bubble_above
	_bubble_panel.size = Vector2(300, 64)
	_bubble_panel.modulate.a = 0.0
	_bubble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bubble_panel)
	_bubble = UIKit.label("", 28, Color("4A2F18"))
	_bubble.size = _bubble_panel.size
	_bubble_panel.add_child(_bubble)
	if _pending_text != "":
		_bubble.text = _pending_text
		_bubble_panel.modulate.a = 1.0
		_place_bubble()


func react(new_mood: int, text: String = "", seconds: float = 1.6) -> void:
	mood = new_mood
	_mood_left = seconds
	_hold = maxf(seconds, 1.4) + 1.0   # stays visible a moment after the line ends (auto_hide only)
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
	_bubble_panel.above = bubble_above
	var w := clampf(UIKit.font().get_string_size(_bubble.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 56.0, 200.0, 640.0)
	_bubble_panel.size = Vector2(w, 64)
	_bubble.size = _bubble_panel.size
	_bubble_panel.scale = Vector2(1.0 / scale.x, 1.0 / scale.y)
	var screen := global_position + (Vector2(0, -172.0 * scale.y) if bubble_above else Vector2(bubble_side_offset.x * scale.x, bubble_side_offset.y * scale.y))
	if bubble_above:
		screen.x -= w * 0.5
		screen.y -= 40.0
	screen.x = clampf(screen.x, 12.0, 708.0 - w)
	screen.y = maxf(screen.y, bubble_min_y)
	_bubble_panel.position = (screen - global_position) / scale


## Idle up-and-down sway; none with reduced effects (no jump either, see _process).
func _bob() -> float:
	return 0.0 if EffectsPref.reduced else sin(_t * 2.4) * 3.0


func _process(delta: float) -> void:
	_t += delta
	if auto_hide:
		_hold = maxf(0.0, _hold - delta)
		modulate.a = move_toward(modulate.a, 1.0 if _hold > 0.0 else 0.0, delta * 4.0)
	_hop = 0.0 if EffectsPref.reduced else maxf(0.0, _hop - delta * 2.2)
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
	var bob := _bob()
	var hop := -absf(sin(_hop * PI)) * 46.0 * _hop
	# Ground shadow
	draw_set_transform(Vector2(0, 66), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 58.0 * (1.0 + hop * 0.003), Color(0, 0, 0, 0.18))
	draw_set_transform(Vector2(0, bob + hop), 0.0, Vector2.ONE)
	var pose := ArtLib.tex("gardener_" + ["idle", "happy", "cheer", "oops", "worried", "sad"][clampi(mood, 0, 5)])
	if pose != null:   # painted full-body gardener, feet on the ground shadow
		var k := 232.0 / 520.0     # all poses were prepared with the same 520 px height
		var sz := Vector2(pose.get_width(), pose.get_height()) * k
		draw_texture_rect(pose, Rect2(Vector2(-sz.x * 0.5, 74.0 - sz.y), sz), false)
		return
	var skin := Color("F8D3B0")
	var skin_edge := Color("E0AE85")
	var overall := Color("4F86C6")
	var overall_dark := Color("3A6AA6")
	var shirt := Color("FFF3D6")
	var hair := Color("6B4430")
	var arms_up := mood in [Mood.CHEER, Mood.HAPPY]
	# boots
	for sx in [-1.0, 1.0]:
		draw_circle(Vector2(26 * sx, 62), 15.0, Color("5E3B20"))
		draw_rect(Rect2(26 * sx - 15, 52, 30, 10), Color("5E3B20"))
	# trousers + bib
	draw_rect(Rect2(-36, 28, 72, 30), overall)
	draw_rect(Rect2(-2, 34, 4, 22), overall_dark)
	_rr(Rect2(-38, -4, 76, 40), 16.0, overall)
	_rr(Rect2(-24, -2, 48, 32), 10.0, overall_dark)
	_rr(Rect2(-16, 8, 32, 20), 6.0, overall)             # pocket
	draw_circle(Vector2(0, 14), 6.0, Color("F2A7C3"))     # flower in the pocket
	draw_circle(Vector2(0, 14), 2.5, Color("FFD35A"))
	for sx in [-1.0, 1.0]:                                # straps + buttons
		draw_line(Vector2(20 * sx, -2), Vector2(28 * sx, -22), overall, 9.0, true)
		draw_circle(Vector2(20 * sx, 2), 4.0, Color("FFD35A"))
	# sleeves + arms
	var a_l := Vector2(-58, -28 if arms_up else 18)
	var a_r := Vector2(58, -28 if arms_up else 18)
	draw_line(Vector2(-34, -6), a_l, shirt, 15.0, true)
	draw_line(Vector2(34, -6), a_r, shirt, 15.0, true)
	draw_circle(a_l, 9.5, skin)
	draw_circle(a_r, 9.5, skin)
	if not arms_up:
		_watering_can(a_r)
	else:
		_trowel(a_l)
	# head
	var hc := Vector2(0, -38)
	draw_circle(hc + Vector2(-46, 10), 13.0, hair)          # braids
	draw_circle(hc + Vector2(46, 10), 13.0, hair)
	draw_circle(hc + Vector2(-46, 10), 5.0, Color("F2A7C3"))
	draw_circle(hc + Vector2(46, 10), 5.0, Color("F2A7C3"))
	draw_circle(hc, 52.0, skin_edge)
	draw_circle(hc, 49.5, skin)
	draw_arc(hc + Vector2(0, -6), 50.0, PI * 1.05, PI * 1.95, 20, hair, 12.0, true)   # fringe
	# face (reuses the mood faces; scaled to fit the head)
	draw_set_transform(Vector2(0, bob + hop) + hc + Vector2(0, 6), 0.0, Vector2(0.8, 0.8))
	_face()
	draw_set_transform(Vector2(0, bob + hop), 0.0, Vector2.ONE)
	# straw hat
	var brim := PackedVector2Array()
	for i in 29:
		var a := TAU * i / 28.0
		brim.append(hc + Vector2(0, -34) + Vector2(cos(a) * 70, sin(a) * 17))
	draw_colored_polygon(brim, Color("C9A24E"))
	var brim_top := PackedVector2Array()
	for i in 29:
		var a := TAU * i / 28.0
		brim_top.append(hc + Vector2(0, -37) + Vector2(cos(a) * 66, sin(a) * 14))
	draw_colored_polygon(brim_top, Color("E8C97A"))
	var dome := PackedVector2Array()
	for i in 17:
		var a := PI + PI * i / 16.0
		dome.append(hc + Vector2(0, -38) + Vector2(cos(a) * 36, sin(a) * 34))
	draw_colored_polygon(dome, Color("F0D88E"))
	draw_rect(Rect2(hc.x - 36, hc.y - 50, 72, 11), Color("B5524A"))   # hat band
	for i in 5:   # straw texture
		draw_line(hc + Vector2(-60 + i * 30, -38), hc + Vector2(-56 + i * 30, -32), Color("C9A24E", 0.7), 2.0)
	_flower(hc + Vector2(30, -58), maxf(bloom, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _rr(r: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _watering_can(hand: Vector2) -> void:
	var tilt := 0.35 if mood == Mood.HAPPY else 0.0
	draw_set_transform(Vector2(0, _bob() - absf(sin(_hop * PI)) * 46.0 * _hop) + hand, tilt, Vector2.ONE)
	_rr(Rect2(-4, -14, 34, 26), 7.0, Color("6FA8DC"))
	_rr(Rect2(-4, -14, 34, 9), 6.0, Color("9CC8EE"))
	draw_line(Vector2(0, -12), Vector2(-14, -26), Color("4F86C6"), 4.0, true)      # handle
	draw_line(Vector2(-14, -26), Vector2(-2, -22), Color("4F86C6"), 4.0, true)
	draw_line(Vector2(28, 0), Vector2(46, -12), Color("4F86C6"), 6.0, true)        # spout
	draw_circle(Vector2(48, -13), 5.0, Color("9CC8EE"))
	if mood == Mood.HAPPY:
		for i in 3:
			var p := Vector2(52 + i * 3, -4 + fmod(_t * 70.0 + i * 17.0, 40.0))
			draw_circle(p, 2.6, Color("BFE3F8", 0.9))
	draw_set_transform(Vector2(0, _bob() - absf(sin(_hop * PI)) * 46.0 * _hop), 0.0, Vector2.ONE)


func _trowel(hand: Vector2) -> void:
	draw_line(hand, hand + Vector2(-6, -26), Color("8A5A34"), 7.0, true)
	draw_colored_polygon(PackedVector2Array([hand + Vector2(-14, -26), hand + Vector2(2, -26), hand + Vector2(-6, -48)]), Color("C9CED6"))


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


## Parchment speech bubble with a wooden outline and a small tail towards the gardener.
class _BubbleBox:
	extends Control
	var above := false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = Color(0.25, 0.15, 0.06, 0.25)
		shadow.set_corner_radius_all(26)
		shadow.anti_aliasing = true
		draw_style_box(shadow, Rect2(0, 5, w, h))
		var tail := PackedVector2Array()
		if above:   # tail points down at the head
			tail = PackedVector2Array([Vector2(w * 0.5 - 14, h - 4), Vector2(w * 0.5 + 14, h - 4), Vector2(w * 0.5, h + 18)])
		else:       # tail points left at the gardener
			tail = PackedVector2Array([Vector2(4, h * 0.5 - 14), Vector2(4, h * 0.5 + 14), Vector2(-18, h * 0.5 + 8)])
		var edge := StyleBoxFlat.new()
		edge.bg_color = Color("FFF8E6")
		edge.border_color = Color("8A5A32")
		edge.set_border_width_all(4)
		edge.set_corner_radius_all(26)
		edge.anti_aliasing = true
		var outline := PackedVector2Array(tail)
		outline.append(tail[0])
		draw_colored_polygon(tail, Color("8A5A32"))
		draw_style_box(edge, Rect2(0, 0, w, h))
		# paint over the part of the tail root that lies inside the box so the outline stays closed
		var inner := PackedVector2Array()
		if above:
			inner = PackedVector2Array([Vector2(w * 0.5 - 9, h - 6), Vector2(w * 0.5 + 9, h - 6), Vector2(w * 0.5, h + 9)])
		else:
			inner = PackedVector2Array([Vector2(6, h * 0.5 - 9), Vector2(6, h * 0.5 + 9), Vector2(-9, h * 0.5 + 5)])
		draw_colored_polygon(inner, Color("FFF8E6"))
