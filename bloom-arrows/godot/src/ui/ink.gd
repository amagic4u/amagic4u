class_name Ink
extends RefCounted
## Many shapes, one draw call. Every circle, polygon and line of a CanvasItem is a draw call of its own, frame after frame; an Ink
## has the same drawing functions, collects the shapes as triangles and hands them over together. Use inside `_draw`:
##     var ink := Ink.new(self)
##     ink.draw_circle(...)            # as many as you like, in drawing order
##     ink.flush()                     # at the end, and before drawing text on the item itself
## Pictures flush what came before, so what lies over what never changes.

const MAX_STAMPS := 128
const SOFT := 1.25            # width of the fading edge of a smooth line, as the engine draws it

static var _fans: Dictionary = {}                  # corners -> a circle of radius 1 as triangles
static var _stamps: Dictionary = {}                # key -> [points, colors]
static var _count := PackedInt32Array()            # 0, 1, 2 ...

var item: CanvasItem
var points := PackedVector2Array()
var colors := PackedColorArray()
var _xf := Transform2D.IDENTITY


func _init(on: CanvasItem) -> void:
	item = on


func clear() -> void:
	points.clear()
	colors.clear()


func flush() -> void:
	if points.is_empty():
		return
	while _count.size() < points.size():
		_count.append(_count.size())
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), _count.slice(0, points.size()), points, colors)
	points = PackedVector2Array()
	colors = PackedColorArray()


func draw_set_transform(at: Vector2, rot: float = 0.0, sc: Vector2 = Vector2.ONE) -> void:
	_xf = Transform2D(rot, sc, 0.0, at)


func draw_set_transform_matrix(xf: Transform2D) -> void:
	_xf = xf


func draw_circle(c: Vector2, r: float, col: Color) -> void:
	if r > 0.0:
		_add(_xf * Transform2D(Vector2(r, 0), Vector2(0, r), c) * _fan(64 if r > 24.0 else (32 if r > 6.0 else 20)), col)


## A filled oval with `sides` corners, turned by `rot`.
func oval(c: Vector2, rad: Vector2, rot: float, col: Color, sides: int = 18) -> void:
	_add(_xf * Transform2D(rot, c) * Transform2D(Vector2(rad.x, 0), Vector2(0, rad.y), Vector2.ZERO) * _fan(sides), col)


func draw_colored_polygon(pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3:
		return
	var out := PackedVector2Array()
	for i in Geometry2D.triangulate_polygon(pts):
		out.append(pts[i])
	_add(_xf * out, col)


func draw_rect(r: Rect2, col: Color, filled: bool = true, width: float = 1.0) -> void:
	if filled:
		_quad(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), col, col)
		return
	var o := r.grow(width * 0.5)
	var i := r.grow(-width * 0.5)
	draw_rect(Rect2(o.position, Vector2(o.size.x, width)), col)
	draw_rect(Rect2(Vector2(o.position.x, i.end.y), Vector2(o.size.x, width)), col)
	draw_rect(Rect2(Vector2(o.position.x, i.position.y), Vector2(width, i.size.y)), col)
	draw_rect(Rect2(i.end.x, i.position.y, width, i.size.y), col)


func draw_line(a: Vector2, b: Vector2, col: Color, width: float = 1.0, smooth: bool = false) -> void:
	draw_polyline(PackedVector2Array([a, b]), col, width, smooth)


func draw_arc(c: Vector2, r: float, from: float, to: float, count: int, col: Color, width: float = 1.0, smooth: bool = false) -> void:
	var pts := PackedVector2Array()
	for i in count:
		pts.append(c + Vector2.from_angle(lerpf(from, to, float(i) / float(count - 1))) * r)
	draw_polyline(pts, col, width, smooth)


func draw_polyline(pts: PackedVector2Array, col: Color, width: float = 1.0, smooth: bool = false) -> void:
	var n := pts.size()
	if n < 2 or width <= 0.0:
		return
	var closed := n > 2 and pts[0].is_equal_approx(pts[n - 1])
	var side := PackedVector2Array()   # from the middle of the line to its edge, for a half width of 1
	for i in n:
		var before := (pts[i] - pts[i - 1]).normalized() if i > 0 else ((pts[0] - pts[n - 2]).normalized() if closed else Vector2.ZERO)
		var after := (pts[i + 1] - pts[i]).normalized() if i < n - 1 else ((pts[1] - pts[0]).normalized() if closed else Vector2.ZERO)
		if before == Vector2.ZERO:
			before = after
		elif after == Vector2.ZERO:
			after = before
		var s := (before + after).normalized().orthogonal()
		var turn := s.dot(after.orthogonal())
		side.append(s / turn if turn > 0.25 else after.orthogonal())
	var h := maxf(width * 0.5 - ((0.3 if width >= 4.0 else 0.5) if smooth else 0.0), 0.0)   # the engine starts the fading a little inside
	var none := Color(col, 0.0)
	for i in n - 1:
		var a := pts[i]
		var b := pts[i + 1]
		_quad(a + side[i] * h, b + side[i + 1] * h, b - side[i + 1] * h, a - side[i] * h, col, col)
		if smooth:
			for k: float in [h, -h]:
				var o := k + signf(k) * SOFT
				_quad(a + side[i] * k, b + side[i + 1] * k, b + side[i + 1] * o, a + side[i] * o, col, none)
	if smooth and not closed:
		for e: int in [0, n - 1]:
			var out := (pts[0] - pts[1]).normalized() * SOFT if e == 0 else (pts[n - 1] - pts[n - 2]).normalized() * SOFT
			_quad(pts[e] - side[e] * h, pts[e] + side[e] * h, pts[e] + side[e] * h + out, pts[e] - side[e] * h + out, col, none)


## Shapes that look the same in many places or frame after frame: `draw` gets an Ink and draws them around the origin, once per `key`.
func stamp(key: Array, at: Vector2, draw: Callable) -> void:
	if not _stamps.has(key):
		if _stamps.size() >= MAX_STAMPS:
			_stamps.clear()
		var own := Ink.new(item)
		draw.call(own)
		_stamps[key] = [own.points, own.colors]
	var s: Array = _stamps[key]
	points.append_array(_xf * Transform2D(0.0, at) * (s[0] as PackedVector2Array))
	colors.append_array(s[1])


## A box with round corners and a smooth edge, as a StyleBoxFlat draws it: `col` inside, a frame of `border` pixels around it.
func box(r: Rect2, radius: float, col: Color, border: float = 0.0, border_col: Color = Color.TRANSPARENT) -> void:
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return
	col.a = snappedf(col.a, 0.02)   # a glow comes in steps nobody sees, so its boxes can be reused
	border_col.a = snappedf(border_col.a, 0.02)
	stamp([r.size, radius, col, border, border_col], r.position, func(i: Ink) -> void: i._draw_box(Rect2(Vector2.ZERO, r.size), radius, col, border, border_col))


func _draw_box(r: Rect2, radius: float, col: Color, border: float, border_col: Color) -> void:
	radius = minf(radius, minf(r.size.x, r.size.y) * 0.5)
	var rim := border_col if border > 0.0 else col
	var outer := _round(r.grow(0.5), radius + 0.5)
	var edge := _round(r.grow(-0.5), maxf(radius - 0.5, 0.0))
	_band(outer, edge, Color(rim, 0.0), rim)
	if border > 0.0:
		var in_a := _round(r.grow(-border + 0.5), maxf(radius - border + 0.5, 0.0))
		var in_b := _round(r.grow(-border - 0.5), maxf(radius - border - 0.5, 0.0))
		_band(edge, in_a, rim, rim)
		_band(in_a, in_b, rim, col if col.a > 0.0 else Color(rim, 0.0))
		edge = in_b
	if col.a > 0.0:
		var out := PackedVector2Array()
		for i in range(1, edge.size() - 1):
			out.append_array(PackedVector2Array([edge[0], edge[i], edge[i + 1]]))
		_add(_xf * out, col)


## A plain StyleBoxFlat (one radius, one border width, no shadow).
func draw_style_box(sb: StyleBoxFlat, r: Rect2) -> void:
	box(r, sb.corner_radius_top_left, sb.bg_color, sb.border_width_left, sb.border_color)


func draw_texture_rect(tex: Texture2D, r: Rect2, tile: bool, mod: Color = Color.WHITE) -> void:
	flush()
	item.draw_set_transform_matrix(_xf)
	item.draw_texture_rect(tex, r, tile, mod)
	item.draw_set_transform_matrix(Transform2D.IDENTITY)


func draw_texture_rect_region(tex: Texture2D, r: Rect2, src: Rect2, mod: Color = Color.WHITE) -> void:
	flush()
	item.draw_set_transform_matrix(_xf)
	item.draw_texture_rect_region(tex, r, src, mod)
	item.draw_set_transform_matrix(Transform2D.IDENTITY)


func _add(tris: PackedVector2Array, col: Color) -> void:
	points.append_array(tris)
	var c := PackedColorArray()
	c.resize(tris.size())
	c.fill(col)
	colors.append_array(c)


## Corners in order; a and b in the first colour, c and d in the second (all in the first when both are the same).
func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color, far: Color) -> void:
	points.append_array(_xf * PackedVector2Array([a, b, c, a, c, d]))
	colors.append_array(PackedColorArray([col, col, far, col, far, far]))


## The strip between two outlines with the same number of corners.
func _band(a: PackedVector2Array, b: PackedVector2Array, ca: Color, cb: Color) -> void:
	var n := a.size()
	for i in n:
		var j := (i + 1) % n
		_quad(a[i], a[j], b[j], b[i], ca, cb)


static func _round(r: Rect2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var mids := [r.position + Vector2(radius, radius), Vector2(r.end.x - radius, r.position.y + radius), r.end - Vector2(radius, radius), Vector2(r.position.x + radius, r.end.y - radius)]
	for k in 4:
		for i in 9:
			pts.append(mids[k] + Vector2.from_angle(PI + PI * 0.5 * (float(k) + float(i) / 8.0)) * radius)
	return pts


static func _fan(sides: int) -> PackedVector2Array:
	if not _fans.has(sides):
		var out := PackedVector2Array()
		for i in range(1, sides - 1):
			out.append_array(PackedVector2Array([Vector2.RIGHT, Vector2.from_angle(TAU * float(i) / float(sides)), Vector2.from_angle(TAU * float(i + 1) / float(sides))]))
		_fans[sides] = out
	return _fans[sides]
