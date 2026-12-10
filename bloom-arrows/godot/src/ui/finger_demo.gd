class_name FingerDemo
extends Node2D
## Looping "drag a finger along this path" hint for the very first puzzle. Points are in the parent's local space.

var points: Array[Vector2] = []
var animate := true      # false (reduced effects): static path with a dot on the first tile
var _t := 0.0

const STEP := 0.45       # seconds per tile
const HOLD := 0.9        # pause before the loop restarts


func setup(p_points: Array[Vector2], p_animate: bool) -> void:
	points = p_points
	animate = p_animate
	z_index = 4
	queue_redraw()


func _process(delta: float) -> void:
	if points.size() < 2 or not animate:
		return
	_t += delta
	var total := STEP * (points.size() - 1) + HOLD
	if _t > total:
		_t = 0.0
	queue_redraw()


func _finger_pos() -> Vector2:
	var f := minf(_t / STEP, float(points.size() - 1))
	var i := int(floorf(f))
	if i >= points.size() - 1:
		return points[-1]
	return points[i].lerp(points[i + 1], f - float(i))


func _draw() -> void:
	if points.size() < 2:
		return
	var tip := points[0]
	if animate:
		tip = _finger_pos()
		var trail: Array[Vector2] = [points[0]]
		var f := minf(_t / STEP, float(points.size() - 1))
		for k in range(1, int(floorf(f)) + 1):
			trail.append(points[k])
		trail.append(tip)
		if trail.size() >= 2:
			draw_polyline(PackedVector2Array(trail), Color(1, 0.97, 0.88, 0.85), 14.0, true)
	else:
		draw_polyline(PackedVector2Array(points), Color(1, 0.97, 0.88, 0.7), 12.0, true)
	var pulse := 1.0 + 0.08 * sin(Time.get_ticks_msec() / 160.0)
	draw_circle(tip + Vector2(3, 5), 30.0 * pulse, Color(0, 0, 0, 0.25))
	draw_circle(tip, 28.0 * pulse, Color(1, 1, 1, 0.92))
	draw_arc(tip, 28.0 * pulse, 0.0, TAU, 32, Color("2B1E16"), 4.0, true)
	draw_circle(tip, 9.0, Color("2B1E16"))
