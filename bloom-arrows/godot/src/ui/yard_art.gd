class_name YardArt
extends RefCounted
## Code-drawn decoration pieces for the yard ("내 뜰"). Every piece is drawn with its origin at the bottom centre
## (where it touches the ground) and fits inside `size_of(id)`; no art files, so nothing to license.

const SIZES := {
	"stones": Vector2(96, 40), "fence": Vector2(150, 84), "bush": Vector2(120, 84), "bench": Vector2(150, 84),
	"lantern": Vector2(64, 140), "mailbox": Vector2(70, 120), "scarecrow": Vector2(130, 190), "pond": Vector2(200, 100),
	"tree": Vector2(190, 250), "fountain": Vector2(170, 170), "windmill": Vector2(190, 260),
	"string_lights": Vector2(170, 90), "snowman": Vector2(90, 160), "campfire": Vector2(100, 110), "maple": Vector2(190, 250), "xmas_tree": Vector2(140, 230),
	"butterfly_house": Vector2(80, 150), "butterfly_lamp": Vector2(80, 145), "flower_arch": Vector2(165, 165),
	"moon_rabbit": Vector2(92, 104), "primrose_bed": Vector2(125, 80), "moon_swing": Vector2(165, 160),
	"sprout_cart": Vector2(140, 90), "sunflower_pot": Vector2(105, 155), "glass_house": Vector2(155, 145),
	"pinwheels": Vector2(115, 140), "rainbow_bridge": Vector2(180, 110), "carousel": Vector2(170, 185),
}
const FLOWER_SIZE := Vector2(100, 120)
## Painted turntable of a flower: views at 0, 45, 90, 135, 180 degrees (art name "yflower_<level>_<view>"); the other
## three directions are the same pictures mirrored. Positive turns show the front toward the screen's left.
const FLOWER_VIEWS := 5
const FLOWER_VIEW_ASPECT := 0.8   # picture width / height (256 x 320)

const WOOD := Color("A8743F")
const WOOD_DARK := Color("5A3A1E")
const WOOD_LIGHT := Color("C99A5B")
const LEAF := Color("5E9B45")
const LEAF_DARK := Color("356B2B")
const STONE := Color("B9B2A4")
const STONE_DARK := Color("7C7466")
const WATER := Color("7FC4E8")


## True when all five painted views of this flower level exist (then it turns freely in the yard).
static func flower_turns(level: int) -> bool:
	for k in FLOWER_VIEWS:
		if not ArtLib.has("yflower_%d_%d" % [level, k]):
			return false
	return true


## Which painted view shows flower `level` turned by `rot_deg`: [art name, mirrored].
static func flower_view(level: int, rot_deg: float) -> Array:
	var idx := posmod(int(round(rot_deg / 45.0)), 8)
	var k := idx if idx <= FLOWER_VIEWS - 1 else 8 - idx
	return ["yflower_%d_%d" % [level, k], idx > FLOWER_VIEWS - 1]


## How big each painted level is drawn, so a higher level reads as a grander bloom even when the paintings look alike.
const FLOWER_SCALE := [0.78, 0.84, 0.90, 0.95, 1.0, 1.06, 1.12, 1.18, 1.25, 1.34]
const FLOWER_BASE_H := 140.0
static func flower_scale(level: int) -> float:
	return float(FLOWER_SCALE[clampi(level, 1, 10) - 1])


## Painted flower height in local pixels (bigger levels are taller).
static func flower_art_h(level: int) -> float:
	return FLOWER_BASE_H * flower_scale(level)


static func size_of(id: String) -> Vector2:
	if Yard.is_flower(id):
		var lv := Yard.level_of(id)
		return FLOWER_SIZE * flower_scale(lv) if flower_turns(lv) else FLOWER_SIZE
	return SIZES.get(id, Vector2(80, 80))


## Corners of the piece's tilted bounding box in field coordinates (selection frame).
static func box_corners(id: String, at: Vector2, rot_deg: float = 0.0, pad: float = 8.0, sc: float = 1.0) -> PackedVector2Array:
	var r := local_rect(id, rot_deg).grow(pad)
	var tf := xform(id, at, sc, frame_rot(id, rot_deg))
	return PackedVector2Array([tf * r.position, tf * Vector2(r.end.x, r.position.y), tf * r.end, tf * Vector2(r.position.x, r.end.y)])


## Depth squeeze of a line running into the picture (a fence turned 90 degrees is this much shorter on screen).
const FENCE_DEPTH := 0.6
const FENCE_POSTS := [-60.0, -20.0, 20.0, 60.0]


## A fence is built along the turned ground line, so the picture itself never tilts: tilt is only the ground direction.
static func frame_rot(id: String, rot_deg: float) -> float:
	return 0.0 if Yard.is_yaw(id) else rot_deg


## Base positions (local, origin = base centre) of the fence posts for ground direction `rot_deg`.
static func fence_posts(rot_deg: float) -> PackedVector2Array:
	var a := deg_to_rad(rot_deg)
	var out := PackedVector2Array()
	for s in FENCE_POSTS:
		out.append(Vector2(cos(a) * s, sin(a) * s * FENCE_DEPTH))
	return out


## Unpadded local box of a piece (origin = base centre): the picture box, or for a fence the reach of its posts.
static func local_rect(id: String, rot_deg: float = 0.0) -> Rect2:
	if id == "bench":
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		for b in BENCH_BOXES:
			for u in [b[0], b[1]]:
				for v in [b[2], b[3]]:
					for h in [b[4], b[5]]:
						var q := project(rot_deg, u, v, h)
						lo = lo.min(q)
						hi = hi.max(q)
		return Rect2(lo, hi - lo)
	if id == "fence":
		var ps := fence_posts(rot_deg)
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		for p in ps:
			lo = lo.min(p)
			hi = hi.max(p)
		return Rect2(Vector2(lo.x - 10.0, lo.y - 80.0), Vector2(hi.x - lo.x + 20.0, hi.y - lo.y + 80.0))
	if YAW_HULL.has(id):
		var hl: Array = YAW_HULL[id]
		var lo2 := Vector2(1e9, 1e9)
		var hi2 := Vector2(-1e9, -1e9)
		for u in [hl[0], hl[3]]:
			for v in [hl[1], hl[4]]:
				for h in [hl[2], hl[5]]:
					var q2 := project(rot_deg, u, v, h)
					lo2 = lo2.min(q2)
					hi2 = hi2.max(q2)
		return Rect2(lo2, hi2 - lo2)
	var sz := size_of(id)
	return Rect2(Vector2(-sz.x * 0.5, -sz.y), sz)


## Ground point (u along the piece, v across it, h up) of a piece turned `rot_deg` on the ground -> picture offset from
## its base centre. Depth is squeezed by FENCE_DEPTH, which gives the oblique 2.5D look.
static func project(rot_deg: float, u: float, v: float, h: float) -> Vector2:
	var a := deg_to_rad(rot_deg)
	return Vector2(u * cos(a) - v * sin(a), (u * sin(a) + v * cos(a)) * FENCE_DEPTH - h)


## Bench as boxes: u0, u1, v0, v1, h0, h1 and a colour index (0 = light seat, 1 = wood). The back rest is at the far side (-v).
const BENCH_BOXES := [
	[-62.0, -50.0, -10.0, -2.0, 0.0, 26.0, 1], [50.0, 62.0, -10.0, -2.0, 0.0, 26.0, 1],
	[-62.0, -50.0, 6.0, 14.0, 0.0, 26.0, 1], [50.0, 62.0, 6.0, 14.0, 0.0, 26.0, 1],
	[-66.0, 66.0, -12.0, 16.0, 26.0, 36.0, 0], [-66.0, 66.0, -16.0, -10.0, 36.0, 74.0, 1],
]


## Colour pair (top, side) of a box colour index: 0 light wood, 1 wood, 2 red, 3 yellow, 4 blue, 5 straw, 6 cream.
static func _box_cols(i: int) -> Array:
	match i:
		0: return [WOOD_LIGHT, WOOD]
		2: return [Color("E0625E"), Color("D9534F")]
		3: return [Color("F8D55C"), Color("F5C542")]
		4: return [Color("86B0E0"), Color("6E9BD1")]
		5: return [Color("D9B574"), Color("C99A5B")]
		6: return [Color("F7EBCB"), Color("EFE2C2")]
	return [WOOD, WOOD.darkened(0.12)]


static func _draw_box(ci: CanvasItem, rot_deg: float, b: Array) -> void:
	var base := [Vector2(b[0], b[2]), Vector2(b[1], b[2]), Vector2(b[1], b[3]), Vector2(b[0], b[3])]
	var normals := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	var a := deg_to_rad(rot_deg)
	var cols := _box_cols(int(b[6]))
	var top: Color = cols[0]
	var side: Color = cols[1]
	for i in 4:
		var n: Vector2 = normals[i]
		if n.x * sin(a) + n.y * cos(a) <= 0.001:
			continue
		var p: Vector2 = base[i]
		var q: Vector2 = base[(i + 1) % 4]
		var face := PackedVector2Array([project(rot_deg, p.x, p.y, b[4]), project(rot_deg, q.x, q.y, b[4]),
			project(rot_deg, q.x, q.y, b[5]), project(rot_deg, p.x, p.y, b[5])])
		ci.draw_colored_polygon(face, side)
		ci.draw_polyline(PackedVector2Array([face[0], face[1], face[2], face[3], face[0]]), WOOD_DARK, 2.0)
	var t := PackedVector2Array()
	for p in base:
		t.append(project(rot_deg, p.x, p.y, b[5]))
	ci.draw_colored_polygon(t, top)
	t.append(t[0])
	ci.draw_polyline(t, WOOD_DARK, 2.0)


static func _draw_bench(ci: CanvasItem, rot_deg: float) -> void:
	var a := deg_to_rad(rot_deg)
	var boxes := BENCH_BOXES.duplicate()
	# far boxes first
	boxes.sort_custom(func(x: Array, y: Array) -> bool:
		var dx: float = (x[0] + x[1]) * 0.5 * sin(a) + (x[2] + x[3]) * 0.5 * cos(a)
		var dy: float = (y[0] + y[1]) * 0.5 * sin(a) + (y[2] + y[3]) * 0.5 * cos(a)
		return dx < dy)
	for b in boxes:
		_draw_box(ci, rot_deg, b)


## Hull (min u, v, h, max u, v, h) of the front-facing pieces, for their selection box and picking at any turn.
const YAW_HULL := {
	"mailbox": [-30.0, -24.0, 0.0, 38.0, 24.0, 118.0],
	"scarecrow": [-64.0, -32.0, 0.0, 64.0, 32.0, 178.0],
	"windmill": [-84.0, -42.0, 0.0, 84.0, 42.0, 216.0],
}

const MAILBOX_BOXES := [
	[-5.0, 5.0, -5.0, 5.0, 0.0, 56.0, 1], [-28.0, 28.0, -22.0, 22.0, 56.0, 100.0, 2], [28.0, 34.0, -3.0, 3.0, 70.0, 112.0, 3],
]
const SCARECROW_BOXES := [
	[-5.0, 5.0, -5.0, 5.0, 0.0, 150.0, 1], [-62.0, 62.0, -4.0, 4.0, 102.0, 112.0, 1], [-26.0, 26.0, -8.0, 8.0, 52.0, 112.0, 4],
	[-30.0, 30.0, -15.0, 15.0, 146.0, 151.0, 5], [-15.0, 15.0, -9.0, 9.0, 151.0, 176.0, 5],
]


## Draws boxes far to near for a piece turned `rot_deg` (ties keep list order).
static func _draw_boxes(ci: CanvasItem, rot_deg: float, boxes: Array) -> void:
	var a := deg_to_rad(rot_deg)
	var order := range(boxes.size())
	order.sort_custom(func(i: int, j: int) -> bool:
		var bi: Array = boxes[i]
		var bj: Array = boxes[j]
		var di: float = (bi[0] + bi[1]) * 0.5 * sin(a) + (bi[2] + bi[3]) * 0.5 * cos(a) + float(i) * 0.001
		var dj: float = (bj[0] + bj[1]) * 0.5 * sin(a) + (bj[2] + bj[3]) * 0.5 * cos(a) + float(j) * 0.001
		return di < dj)
	for i in order:
		_draw_box(ci, rot_deg, boxes[i])


static func _quad(ci: CanvasItem, rot_deg: float, pts: Array, fill: Color, edge: Color = WOOD_DARK) -> void:
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(project(rot_deg, p.x, p.y, p.z))
	ci.draw_colored_polygon(poly, fill)
	poly.append(poly[0])
	ci.draw_polyline(poly, edge, 2.0)


static func _draw_mailbox(ci: CanvasItem, rot_deg: float) -> void:
	_draw_boxes(ci, rot_deg, MAILBOX_BOXES)
	if cos(deg_to_rad(rot_deg)) > 0.05:   # the door is on the front face
		_quad(ci, rot_deg, [Vector3(-18, 22, 62), Vector3(18, 22, 62), Vector3(18, 22, 94), Vector3(-18, 22, 94)], Color("B8403D"))
		ci.draw_circle(project(rot_deg, 12.0, 22.0, 78.0), 2.5, WOOD_DARK)


static func _draw_scarecrow(ci: CanvasItem, rot_deg: float, _t: float) -> void:
	var c := project(rot_deg, 0.0, 0.0, 136.0)
	var a := deg_to_rad(rot_deg)
	var boxes := SCARECROW_BOXES.duplicate()
	# head sits between the coat and the hat: draw the lower boxes, then the head, then the hat
	_draw_boxes(ci, rot_deg, boxes.slice(0, 3))
	ci.draw_circle(c, 22.0, Color("F2D29B"))
	ci.draw_arc(c, 22.0, 0.0, TAU, 24, WOOD_DARK, 2.0)
	if cos(a) > 0.15:
		for s in [-8.0, 8.0]:
			ci.draw_circle(project(rot_deg, s, 20.0, 139.0), 3.0, WOOD_DARK)
	_draw_boxes(ci, rot_deg, boxes.slice(3))


## Square frustum (half width hw0 at h0 -> hw1 at h1); only the faces turned towards the viewer are drawn.
static func _draw_frustum(ci: CanvasItem, rot_deg: float, hw0: float, hw1: float, h0: float, h1: float, fill: Color) -> void:
	var a := deg_to_rad(rot_deg)
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var normals := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	for i in 4:
		var n: Vector2 = normals[i]
		if n.x * sin(a) + n.y * cos(a) <= 0.001:
			continue
		var p: Vector2 = corners[i]
		var q: Vector2 = corners[(i + 1) % 4]
		var face := PackedVector2Array([project(rot_deg, p.x * hw0, p.y * hw0, h0), project(rot_deg, q.x * hw0, q.y * hw0, h0),
			project(rot_deg, q.x * hw1, q.y * hw1, h1), project(rot_deg, p.x * hw1, p.y * hw1, h1)])
		ci.draw_colored_polygon(face, fill.darkened(0.1 if n.x != 0.0 else 0.0))
		ci.draw_polyline(PackedVector2Array([face[0], face[1], face[2], face[3], face[0]]), WOOD_DARK, 2.0)


static func _draw_roof(ci: CanvasItem, rot_deg: float, hw: float, h0: float, apex: float, fill: Color) -> void:
	var a := deg_to_rad(rot_deg)
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var normals := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	var tip := project(rot_deg, 0.0, 0.0, apex)
	for i in 4:
		var n: Vector2 = normals[i]
		if n.x * sin(a) + n.y * cos(a) <= 0.001:
			continue
		var p: Vector2 = corners[i]
		var q: Vector2 = corners[(i + 1) % 4]
		var tri := PackedVector2Array([project(rot_deg, p.x * hw, p.y * hw, h0), project(rot_deg, q.x * hw, q.y * hw, h0), tip])
		ci.draw_colored_polygon(tri, fill.darkened(0.12 if n.x != 0.0 else 0.0))
		ci.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), WOOD_DARK, 2.0)


static func _draw_sails(ci: CanvasItem, rot_deg: float, t: float) -> void:
	var hub := Vector2(0.0, 132.0)   # (u, h) of the hub; the sails turn in the plane v = 34
	var spin := t * 1.2
	for i in 4:
		var ang := spin + float(i) * PI * 0.5
		var d := Vector2(cos(ang), sin(ang))
		var n := Vector2(-d.y, d.x)
		var pts: Array = [hub, hub + d * 84.0 + n * 3.0, hub + d * 84.0 + n * 20.0, hub + d * 22.0 + n * 14.0]
		var poly := PackedVector2Array()
		for q in pts:
			poly.append(project(rot_deg, q.x, 34.0, q.y))
		ci.draw_colored_polygon(poly, Color("F8F1DC"))
		ci.draw_line(poly[0], poly[1], WOOD_DARK, 3.0)
	ci.draw_circle(project(rot_deg, hub.x, 34.0, hub.y), 7.0, WOOD_DARK)


static func _draw_windmill(ci: CanvasItem, rot_deg: float, t: float) -> void:
	var front := cos(deg_to_rad(rot_deg)) >= 0.0
	if not front:
		_draw_sails(ci, rot_deg, t)
	_draw_frustum(ci, rot_deg, 42.0, 26.0, 0.0, 128.0, Color("EFE2C2"))
	_draw_roof(ci, rot_deg, 34.0, 128.0, 170.0, Color("C0584A"))
	if cos(deg_to_rad(rot_deg)) > 0.05:
		_quad(ci, rot_deg, [Vector3(-10, 38, 0), Vector3(10, 38, 0), Vector3(10, 34, 40), Vector3(-10, 34, 40)], WOOD)
	if front:
		_draw_sails(ci, rot_deg, t)


static func _draw_fence(ci: CanvasItem, rot_deg: float) -> void:
	var ps := fence_posts(rot_deg)
	var order := range(ps.size())
	order.sort_custom(func(a: int, b: int) -> bool: return ps[a].y < ps[b].y)
	var front := absf(cos(deg_to_rad(rot_deg))) >= 0.5
	if not front:
		_fence_rails(ci, ps)
	for i in order:
		var x := ps[i].x
		var y := ps[i].y
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 9, y), Vector2(x + 9, y), Vector2(x + 9, y - 66), Vector2(x, y - 80), Vector2(x - 9, y - 66)]), WOOD)
		ci.draw_polyline(PackedVector2Array([Vector2(x - 9, y), Vector2(x - 9, y - 66), Vector2(x, y - 80), Vector2(x + 9, y - 66), Vector2(x + 9, y)]), WOOD_DARK, 2.0)
	if front:
		_fence_rails(ci, ps)


static func _fence_rails(ci: CanvasItem, ps: PackedVector2Array) -> void:
	var a := ps[0]
	var b := ps[ps.size() - 1]
	for h in [50.0, 20.0]:
		var p0 := a + Vector2(0, -h)
		var p1 := b + Vector2(0, -h)
		ci.draw_line(p0, p1, WOOD_DARK, 13.0)
		ci.draw_line(p0, p1, WOOD_LIGHT, 9.0)


## Soft light: stacked translucent discs, brightest in the middle.
static func _glow(ci: CanvasItem, c: Vector2, r: float, col: Color, rows: int = 6) -> void:
	for i in rows:
		var k := float(i) / float(rows)
		ci.draw_circle(c, r * (1.0 - k * 0.8), Color(col, col.a * 0.32))


static func _ring(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 29:
		var an := TAU * float(i) / 28.0
		pts.append(c + Vector2(cos(an) * rx, sin(an) * ry))
	ci.draw_polyline(pts, col, w, true)


## A rounded lump lit from the upper left: dark rim, body, soft highlight.
static func _lump(ci: CanvasItem, c: Vector2, r: float, base: Color, dark: Color) -> void:
	_ellipse(ci, c + Vector2(r * 0.05, r * 0.1), r * 1.04, r * 0.88, dark)
	_ellipse(ci, c, r, r * 0.84, base)
	_ellipse(ci, c + Vector2(-r * 0.32, -r * 0.34), r * 0.5, r * 0.3, base.lightened(0.22))


static func _draw_tree(ci: CanvasItem, t: float, dark: Color, light: Color) -> void:
	var bark := Color("7A5230")
	var bark_dark := Color("553819")
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-24, 0), Vector2(24, 0), Vector2(13, -32), Vector2(11, -118), Vector2(-11, -118), Vector2(-13, -32)]), bark)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(3, 0), Vector2(24, 0), Vector2(13, -32), Vector2(11, -118), Vector2(3, -118)]), bark_dark)
	for y in [-18.0, -46.0, -74.0, -98.0]:
		ci.draw_line(Vector2(-7, y), Vector2(-2, y - 11), bark_dark, 2.0)
	ci.draw_line(Vector2(-10, -104), Vector2(-34, -132), bark, 7.0)
	ci.draw_line(Vector2(10, -104), Vector2(34, -134), bark_dark, 7.0)
	var sw := sin(t * 1.4) * 2.0 * FlowerArt.wind
	var lumps := [Vector3(-48, -136, 46), Vector3(48, -138, 44), Vector3(0, -128, 54), Vector3(-26, -178, 48), Vector3(28, -174, 46), Vector3(0, -208, 40)]
	var mid := dark.lerp(light, 0.55)
	for l: Vector3 in lumps:
		var k := 0.4 + 0.6 * clampf((-l.y - 120.0) / 100.0, 0.0, 1.0)
		_lump(ci, Vector2(l.x + sw * k, l.y), l.z, mid, dark)
	for l: Vector3 in lumps:   # leaf specks catch the light
		var k2 := 0.4 + 0.6 * clampf((-l.y - 120.0) / 100.0, 0.0, 1.0)
		for j in 3:
			var an := float(j) * 2.1 + l.x * 0.07
			ci.draw_circle(Vector2(l.x + sw * k2 + cos(an) * l.z * 0.5, l.y + sin(an) * l.z * 0.38), 3.2, light.lightened(0.3))


static func _draw_xmas_tree(ci: CanvasItem, t: float, lit: bool) -> void:
	var green := Color("2F7A3E")
	var edge := Color("1F4E2A")
	ci.draw_rect(Rect2(-10, -26, 20, 26), WOOD_DARK)
	for tier in [[-26.0, 64.0, -100.0], [-80.0, 50.0, -152.0], [-132.0, 36.0, -206.0]]:
		var pts := PackedVector2Array([Vector2(-tier[1], tier[0]), Vector2(tier[1], tier[0]), Vector2(0, tier[2])])
		ci.draw_colored_polygon(pts, green)
		ci.draw_polyline(PackedVector2Array([pts[0], pts[2], pts[1]]), edge, 2.5)
		ci.draw_polyline(PackedVector2Array([Vector2(-tier[1] * 0.55, tier[0] - 8.0), Vector2(-tier[1] * 0.2, tier[0] - 3.0), Vector2(tier[1] * 0.2, tier[0] - 12.0), Vector2(tier[1] * 0.55, tier[0] - 6.0)]), Color(1, 1, 1, 0.8), 3.0)   # snow on the branches
	var cols := [Color("E5483B"), Color("FFD35A"), Color("56B4E9"), Color("F4A6B7")]
	var spots := [Vector2(-34, -44), Vector2(30, -52), Vector2(-4, -64), Vector2(-24, -98), Vector2(22, -108), Vector2(0, -132), Vector2(-14, -160), Vector2(14, -170), Vector2(0, -190)]
	for i in spots.size():
		var a := 0.55 + 0.45 * sin(t * 3.0 + float(i) * 1.7) if lit else 0.7
		ci.draw_circle(spots[i], 6.5, Color(cols[i % 4], 0.35 + 0.65 * a))
		if lit:
			ci.draw_circle(spots[i], 11.0, Color(cols[i % 4], 0.16 * a))
	var star := PackedVector2Array()
	for k in 10:
		var r := 15.0 if k % 2 == 0 else 6.5
		var an := -PI * 0.5 + float(k) * PI / 5.0
		star.append(Vector2(cos(an) * r, -216.0 + sin(an) * r))
	ci.draw_colored_polygon(star, Color("FFD35A"))
	ci.draw_polyline(star + PackedVector2Array([star[0]]), Color("B8860B"), 2.0)


static func _draw_snowman(ci: CanvasItem, t: float) -> void:
	var white := Color("F6FAFF")
	var shade := Color("C9D9EA")
	var edge := Color("8FA9C4")
	for b in [Vector3(0, -30, 30), Vector3(0, -82, 23), Vector3(0, -122, 17)]:
		ci.draw_circle(Vector2(b.x, b.y), b.z, edge)
		ci.draw_circle(Vector2(b.x + b.z * 0.08, b.y + b.z * 0.08), b.z - 2.5, shade)
		ci.draw_circle(Vector2(b.x - b.z * 0.1, b.y - b.z * 0.1), b.z - 5.0, white)
		ci.draw_circle(Vector2(b.x - b.z * 0.38, b.y - b.z * 0.4), b.z * 0.22, Color(1, 1, 1, 0.95))
	ci.draw_line(Vector2(-20, -88), Vector2(-50, -106), WOOD_DARK, 4.0)
	ci.draw_line(Vector2(-40, -99), Vector2(-46, -112), WOOD_DARK, 2.5)
	ci.draw_line(Vector2(20, -88), Vector2(50, -104), WOOD_DARK, 4.0)
	ci.draw_line(Vector2(40, -97), Vector2(47, -110), WOOD_DARK, 2.5)
	ci.draw_rect(Rect2(-20, -108, 40, 9), Color("C93A2B"))
	ci.draw_rect(Rect2(-20, -108, 40, 3), Color("E5584A"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(8, -100), Vector2(20, -100), Vector2(18, -72), Vector2(9, -74)]), Color("C93A2B"))
	for fx in [10.0, 14.0, 18.0]:
		ci.draw_line(Vector2(fx, -73), Vector2(fx, -66), Color("C93A2B"), 2.0)
	ci.draw_circle(Vector2(-6, -127), 2.8, Color("2B2B2B"))
	ci.draw_circle(Vector2(6, -127), 2.8, Color("2B2B2B"))
	ci.draw_circle(Vector2(-10, -119), 3.4, Color(1.0, 0.6, 0.62, 0.55))
	ci.draw_circle(Vector2(10, -119), 3.4, Color(1.0, 0.6, 0.62, 0.55))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -123), Vector2(18, -119), Vector2(0, -115)]), Color("F08A24"))
	for y in [-90.0, -76.0]:
		ci.draw_circle(Vector2(0, y), 2.8, Color("2B2B2B"))
		ci.draw_circle(Vector2(-0.8, y - 0.9), 0.9, Color(1, 1, 1, 0.8))
	ci.draw_rect(Rect2(-14, -152, 28, 20), Color("2B2B2B"))
	ci.draw_rect(Rect2(-14, -140, 28, 4), Color("C93A2B"))
	ci.draw_rect(Rect2(-22, -134, 44, 5), Color("1E1E1E"))
	for i in 5:   # snow glitter
		var a := 0.5 + 0.5 * sin(t * 2.4 + float(i) * 1.9)
		ci.draw_circle(Vector2(-44.0 + float(i) * 22.0, -20.0 - float(i % 3) * 44.0), 2.0, Color(1, 1, 1, 0.25 + 0.6 * a))


static func _draw_campfire(ci: CanvasItem, t: float, lit: bool) -> void:
	for k in 10:   # ring of stones
		var an := float(k) / 10.0 * TAU
		var c := Vector2(cos(an) * 40.0, -10.0 + sin(an) * 12.0)
		_ellipse(ci, c, 10.0, 7.0, STONE_DARK)
		_ellipse(ci, c + Vector2(-1, -1.5), 8.0, 5.0, STONE)
	ci.draw_line(Vector2(-32, -9), Vector2(26, -27), WOOD_DARK, 10.0)
	ci.draw_line(Vector2(-32, -9), Vector2(26, -27), Color("7A5230"), 6.0)
	ci.draw_line(Vector2(32, -9), Vector2(-26, -27), WOOD_DARK, 10.0)
	ci.draw_line(Vector2(32, -9), Vector2(-26, -27), Color("8A6038"), 6.0)
	ci.draw_circle(Vector2(-32, -9), 4.5, Color("C99A5B"))
	ci.draw_circle(Vector2(32, -9), 4.5, Color("C99A5B"))
	_campfire_flames(ci, t, lit)


## Flames, glow and sparks of the campfire (also drawn over its 3D stones and logs).
static func _campfire_flames(ci: CanvasItem, t: float, lit: bool) -> void:
	if lit:
		_glow(ci, Vector2(0, -20), 84.0 + sin(t * 7.0) * 4.0, Color(1.0, 0.6, 0.2, 0.28))
		_ellipse(ci, Vector2(0, -6), 70.0, 16.0, Color(1.0, 0.65, 0.25, 0.14))
	for f in [[0.0, 50.0, Color("D9381E")], [-12.0, 36.0, Color("F07A22")], [11.0, 32.0, Color("F07A22")], [0.0, 30.0, Color("FFB43A")], [0.0, 16.0, Color("FFF0A8")]]:
		var h: float = f[1] * (1.0 + 0.16 * sin(t * 9.0 + f[0] * 0.3))
		var w := 14.0 if f[1] > 40.0 else 9.0
		var tip := Vector2(f[0] + sin(t * 6.0 + f[0]) * 4.0, -22.0 - h)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(f[0] - w, -22), Vector2(f[0] - w * 0.5, -22.0 - h * 0.5), tip, Vector2(f[0] + w * 0.5, -22.0 - h * 0.5), Vector2(f[0] + w, -22)]), f[2])
	if lit:
		for i in 6:   # rising sparks
			var ph := fmod(t * 0.7 + float(i) * 0.17, 1.0)
			ci.draw_circle(Vector2(sin(float(i) * 2.3 + ph * 4.0) * 18.0, -40.0 - ph * 70.0), 2.2 * (1.0 - ph), Color(1.0, 0.8, 0.35, 1.0 - ph))


static func _draw_string_lights(ci: CanvasItem, t: float, lit: bool) -> void:
	for sx in [-72.0, 72.0]:
		ci.draw_rect(Rect2(sx - 3.0, -70, 6, 70), WOOD_DARK)
	var prev := Vector2(-72, -68)
	var cols := [Color("E5483B"), Color("FFD35A"), Color("56B4E9"), Color("7BD88F"), Color("F4A6B7")]
	for i in range(1, 9):
		var x := -72.0 + float(i) * 18.0
		var y := -68.0 + 24.0 * (1.0 - pow(x / 72.0, 2.0))
		var cur := Vector2(x, y)
		ci.draw_line(prev, cur, Color("3A2A1A"), 2.0)
		prev = cur
		if i < 8:
			var a := 0.55 + 0.45 * sin(t * 3.0 + float(i) * 1.3) if lit else 0.75
			if lit:
				ci.draw_circle(cur + Vector2(0, 7), 12.0, Color(cols[i % 5], 0.2 * a))
			ci.draw_circle(cur + Vector2(0, 7), 5.5, Color(cols[i % 5], 0.4 + 0.6 * a))


## Horizontal shear of a swaying plant's picture (negative y is up, so a negative factor leans the top to the right).
static func _wind_shear(id: String, t: float, phase_x: float = 0.0) -> float:
	if Yard.is_flower(id):
		return -sin(t * 1.6 + phase_x * 0.01) * 0.045 * FlowerArt.wind
	match id:
		"tree", "maple":
			return -sin(t * 1.4) * 2.0 * FlowerArt.wind / 190.0
		"bush":
			return -sin(t * 1.8) * 2.0 * (FlowerArt.wind - 1.0) / 84.0
	return 0.0


## Moving light and water drawn over a baked 3D piece: flames, glows, twinkling bulbs, fountain spray, ripples. They are
## placed with Yard3D.local_point so they stay on the piece whichever side it shows.
static func _overlay(ci: CanvasItem, id: String, t: float, lit: bool, rot_deg: float) -> void:
	match id:
		"campfire":
			_campfire_flames(ci, t, lit)
		"lantern":
			var p := Yard3D.local_point(rot_deg, Vector3(0, 0.9, 0))
			if lit:
				var fl := sin(t * 3.0) * 2.0 + sin(t * 7.3) * 1.2
				_glow(ci, p, 62.0 + fl, Color(1.0, 0.82, 0.4, 0.34))
				_ellipse(ci, Vector2(0, -2), 46.0, 12.0, Color(1.0, 0.85, 0.4, 0.2))
		"butterfly_house":
			_visitors(ci, Vector2(0, -92), Vector2(46, 26), t, 2)
		"flower_arch":
			_visitors(ci, Vector2(0, -112), Vector2(66, 26), t, 2)
		"primrose_bed":
			if lit:
				var heads: Array = Yard3D.primroses()
				for i in heads.size():
					_glow(ci, Yard3D.local_point(rot_deg, heads[i]), 15.0 + 2.0 * sin(t * 1.8 + float(i) * 1.3), Color(1.0, 0.88, 0.4, 0.1))
				_ellipse(ci, Vector2(0, -4), 66.0, 18.0, Color(1.0, 0.9, 0.5, 0.16))
		"glass_house":
			if lit:
				_glow(ci, Yard3D.local_point(rot_deg, Vector3(0, 0.6, 0)), 74.0 + sin(t * 1.4) * 3.0, Color(1.0, 0.88, 0.55, 0.2))
				_ellipse(ci, Vector2(0, -2), 76.0, 18.0, Color(1.0, 0.9, 0.55, 0.18))
		"carousel":
			if lit:
				_glow(ci, Yard3D.local_point(rot_deg, Vector3(0, 0.62, 0)), 84.0 + sin(t * 1.5) * 4.0, Color(1.0, 0.88, 0.6, 0.18))
				_ellipse(ci, Vector2(0, -2), 84.0, 20.0, Color(1.0, 0.9, 0.55, 0.18))
				for i in 12:   # bulbs under the roof, every other one brighter
					var a := TAU * float(i) / 12.0
					_glow(ci, Yard3D.local_point(rot_deg, Vector3(cos(a) * 0.76, 1.12, sin(a) * 0.76)), 9.0, Color(1.0, 0.95, 0.7, 0.25 + 0.2 * sin(t * 2.4 + PI * float(i))))
		"rainbow_bridge":
			_visitors(ci, Vector2(0, -74), Vector2(70, 18), t, 1)
		"sunflower_pot":
			_visitors(ci, Vector2(0, -112), Vector2(48, 24), t, 1)
		"moon_swing":
			if lit:
				_glow(ci, Yard3D.local_point(rot_deg, Vector3(0, 0.45, 0)), 66.0 + sin(t * 1.6) * 4.0, Color(1.0, 0.9, 0.55, 0.16))
				_ellipse(ci, Vector2(0, -2), 58.0, 14.0, Color(1.0, 0.9, 0.55, 0.2))
			for i in 3:   # slow star dust under the moon
				var ph := fmod(t * 0.28 + float(i) * 0.33, 1.0)
				ci.draw_circle(Vector2(-26.0 + 26.0 * float(i) + sin(t + float(i) * 2.0) * 5.0, -34.0 + ph * 28.0), 2.2 * (1.0 - ph * 0.5), Color(1.0, 0.93, 0.6, 0.85 * sin(ph * PI)))
		"butterfly_lamp":
			if lit:
				var lp := Yard3D.local_point(rot_deg, Vector3(0.14, 1.0, 0))
				_glow(ci, lp, 58.0 + sin(t * 2.2) * 3.0, Color(0.85, 0.68, 1.0, 0.36))
				_ellipse(ci, Vector2(0, -2), 44.0, 11.0, Color(0.85, 0.7, 1.0, 0.2))
			_visitors(ci, Vector2(6, -104), Vector2(38, 20), t, 1)
		"xmas_tree", "string_lights":
			var bulbs: Array = Yard3D.bulbs(id)
			for i in bulbs.size():
				var q := Yard3D.local_point(rot_deg, bulbs[i][0] as Vector3)
				var col: Color = bulbs[i][1]
				var a := 0.55 + 0.45 * sin(t * 3.0 + float(i) * 1.7) if lit else 0.7
				if lit:
					ci.draw_circle(q, 11.0, Color(col, 0.16 * a))
				ci.draw_circle(q, 4.0, Color(col, 0.25 + 0.6 * a))
		"snowman":
			for i in 5:   # snow glitter
				var a2 := 0.5 + 0.5 * sin(t * 2.4 + float(i) * 1.9)
				ci.draw_circle(Vector2(-44.0 + float(i) * 22.0, -20.0 - float(i % 3) * 44.0), 2.0, Color(1, 1, 1, 0.25 + 0.6 * a2))
		"pond":
			for i in 2:
				var ph := fmod(t * 0.45 + float(i) * 0.5, 1.0)
				_ring(ci, Yard3D.local_point(rot_deg, Vector3(0.14, 0.1, 0.0)), 10.0 + ph * 44.0, 3.0 + ph * 22.0, Color(1, 1, 1, 0.5 * (1.0 - ph)), 2.0)
		"fountain":
			var top := Yard3D.local_point(rot_deg, Vector3(0, 1.28, 0))
			var pool := Yard3D.local_point(rot_deg, Vector3(0, 0.23, 0))
			for i in 2:
				var ph2 := fmod(t * 0.6 + float(i) * 0.5, 1.0)
				_ring(ci, pool, 12.0 + ph2 * 50.0, 6.0 + ph2 * 25.0, Color(1, 1, 1, 0.55 * (1.0 - ph2)), 2.0)
			for j in 7:
				var a3 := -0.9 + 0.3 * float(j)
				for d in 4:
					var ph3 := fmod(t * 0.85 + float(d) * 0.25 + float(j) * 0.11, 1.0)
					var pos := top + Vector2(sin(a3) * ph3 * 54.0, -40.0 * sin(ph3 * PI) * (1.0 - absf(a3) * 0.3) + ph3 * 40.0)
					ci.draw_circle(pos, 3.2 - ph3, Color(0.85, 0.95, 1.0, 0.9 - ph3 * 0.4))


## Live butterflies that circle a secret garden piece on slow, uneven loops.
static func _visitors(ci: CanvasItem, c: Vector2, reach: Vector2, t: float, n: int) -> void:
	for i in n:
		var a := t * (0.55 + 0.13 * float(i)) + float(i) * 2.6
		var p := c + Vector2(cos(a) * reach.x, sin(a * 1.7 + float(i)) * reach.y)
		var way := -sin(a) * reach.x
		ButterflyArt.draw(ci, p, 11.0, ButterflyArt.flap_at(t, float(i) * 2.0, true), 1.0, i, clampf(way / reach.x, -1.0, 1.0) * 0.7)


static func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)


static func _rect(ci: CanvasItem, r: Rect2, fill: Color, edge: Color = WOOD_DARK) -> void:
	ci.draw_rect(r, fill)
	ci.draw_rect(r, edge, false, 2.0)


## Local -> field transform of a piece: scaled and tilted about its own centre (not its base), so tilting keeps it where
## the player put it. Only flowers tilt; every other piece is turned inside its 3D model instead.
static func xform(id: String, at: Vector2, sc: float = 1.0, rot_deg: float = 0.0) -> Transform2D:
	var c := Vector2(0, -size_of(id).y * 0.5)
	var lin := Transform2D(deg_to_rad(rot_deg), Vector2.ZERO).scaled_local(Vector2(sc, sc))
	return Transform2D(lin.x, lin.y, at + Vector2(0, c.y * sc) - lin.basis_xform(c))


## Draws piece `id` standing at `at` (bottom centre). `t` drives the sway; `lit` makes lanterns glow.
static func draw(ci: CanvasItem, id: String, at: Vector2, t: float, lit: bool = true, sc: float = 1.0, rot_deg: float = 0.0) -> void:
	_draw_body(ci, id, at, t, lit, sc, rot_deg)
	# Every path (including early returns) must leave the canvas transform clean, or whatever the caller draws next
	# (selection ellipse, lift shadow, frame) inherits this piece's matrix and lands far from it.
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_body(ci: CanvasItem, id: String, at: Vector2, t: float, lit: bool, sc: float, rot_deg: float) -> void:
	var sz := size_of(id)
	# The ground shadow stays flat on the ground; only the piece itself tilts and turns.
	ci.draw_set_transform_matrix(xform(id, at, sc, 0.0))
	_ellipse(ci, Vector2(0, -2), sz.x * 0.4, maxf(5.0, sz.y * 0.07), Color(0, 0, 0, 0.18))
	if Yard.is_flower(id) and Yard.is_yaw(id):
		var fv := flower_view(Yard.level_of(id), rot_deg)
		var ftex := ArtLib.tex(str(fv[0]))
		if ftex != null:
			var fh := flower_art_h(Yard.level_of(id))
			var fw := fh * FLOWER_VIEW_ASPECT
			var sway := -sin(t * 1.6 + at.x * 0.01) * 0.045 * FlowerArt.wind
			var flip: float = -1.0 if bool(fv[1]) else 1.0
			# the base of the stem stays put; the top leans in the wind
			ci.draw_set_transform_matrix(xform(id, at, sc, 0.0) * Transform2D(Vector2(flip, 0), Vector2(sway, 1), Vector2.ZERO))
			# the same glow and sparkles the garden gives this level (FlowerArt), sized to this picture
			var lvl := Yard.level_of(id)
			var bloom_at := Vector2(sway * fh * 0.8, -fh * 0.76)
			var gsize := fh * 0.85
			FlowerArt.aura_back(ci, bloom_at, gsize, lvl)
			ci.draw_texture_rect(ftex, Rect2(-fw * 0.5, -fh, fw, fh), false)
			FlowerArt.aura_front(ci, bloom_at, gsize, lvl, t, lvl >= 6)
			return
	if Yard.is_flower(id):
		# The flat painting leans about the middle of the piece like every other flat piece.
		var fsize := 96.0 * sc
		var c := at + Vector2(0, -sz.y * 0.5 * sc)
		var tilt := deg_to_rad(rot_deg)
		var d := Vector2(0, fsize * 0.52)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		FlowerArt.draw(ci, c - d - (-d).rotated(tilt), fsize, Yard.level_of(id), 1.0, t, 0, tilt)
		return
	var body_tf := xform(id, at, sc, frame_rot(id, rot_deg))
	ci.draw_set_transform_matrix(body_tf)
	if Yard3D.has_model(id):
		var tex := Yard3D.texture(id, rot_deg, t)
		if tex != null:
			var side := Yard3D.side_px(id)
			# plants lean in the wind: the picture is sheared about its base, so the top moves most
			var shear := _wind_shear(id, t, at.x)
			if shear != 0.0:
				ci.draw_set_transform_matrix(body_tf * Transform2D(Vector2(1, 0), Vector2(shear, 1), Vector2.ZERO))
			ci.draw_texture_rect(tex, Rect2(Yard3D.center_px(id) - Vector2(side, side) * 0.5, Vector2(side, side)), false)
			ci.draw_set_transform_matrix(body_tf)
			_overlay(ci, id, t, lit, rot_deg)
			return
	if id == "fence":
		_draw_fence(ci, rot_deg)
		return
	if id == "bench":
		_draw_bench(ci, rot_deg)
		return
	if id == "mailbox":
		_draw_mailbox(ci, rot_deg)
		return
	if id == "scarecrow":
		_draw_scarecrow(ci, rot_deg, t)
		return
	if id == "windmill":
		_draw_windmill(ci, rot_deg, t)
		return
	match id:
		"stones":
			for p in [Vector3(-27, -10, 20), Vector3(3, -15, 25), Vector3(32, -9, 17)]:
				_ellipse(ci, Vector2(p.x + 2, p.y + 3), p.z, p.z * 0.46, Color(0, 0, 0, 0.18))
				_ellipse(ci, Vector2(p.x, p.y), p.z, p.z * 0.5, STONE_DARK)
				_ellipse(ci, Vector2(p.x - 1, p.y - 3), p.z - 2, p.z * 0.42, STONE)
				_ellipse(ci, Vector2(p.x - p.z * 0.3, p.y - p.z * 0.28), p.z * 0.4, p.z * 0.14, Color(1, 1, 1, 0.3))
				_ellipse(ci, Vector2(p.x + p.z * 0.35, p.y - p.z * 0.06), p.z * 0.3, p.z * 0.1, Color(LEAF, 0.7))
			for gx in [-46.0, -8.0, 22.0, 46.0]:
				ci.draw_line(Vector2(gx, -2), Vector2(gx - 3, -12), LEAF, 2.0)
				ci.draw_line(Vector2(gx, -2), Vector2(gx + 4, -11), LEAF_DARK, 2.0)
		"fence":
			for i in 4:
				var x := -60.0 + float(i) * 40.0
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 9, 0), Vector2(x + 9, 0), Vector2(x + 9, -66), Vector2(x, -80), Vector2(x - 9, -66)]), WOOD)
				ci.draw_polyline(PackedVector2Array([Vector2(x - 9, 0), Vector2(x - 9, -66), Vector2(x, -80), Vector2(x + 9, -66), Vector2(x + 9, 0)]), WOOD_DARK, 2.0)
			_rect(ci, Rect2(-66, -56, 132, 11), WOOD_LIGHT)
			_rect(ci, Rect2(-66, -26, 132, 11), WOOD_LIGHT)
		"bush":
			var bs := sin(t * 1.8) * 2.0 * (FlowerArt.wind - 1.0)   # still in the normal view, rustles in the full view
			var blumps := [Vector3(-32, -28, 30), Vector3(32, -28, 30), Vector3(0, -44, 36), Vector3(-12, -22, 30), Vector3(14, -20, 28)]
			for l: Vector3 in blumps:
				_lump(ci, Vector2(l.x + bs, l.y), l.z, LEAF, LEAF_DARK)
			for p in [Vector2(-22, -52), Vector2(18, -62), Vector2(36, -34), Vector2(-40, -30), Vector2(4, -40)]:
				var q: Vector2 = p + Vector2(bs, 0)
				for k in 5:
					var an := float(k) / 5.0 * TAU + 0.4
					ci.draw_circle(q + Vector2(cos(an), sin(an)) * 4.2, 3.0, Color("F7B6C6"))
				ci.draw_circle(q, 2.4, Color("FFE28A"))
		"lantern":
			_ellipse(ci, Vector2(0, -2), 46.0, 12.0, Color(1.0, 0.85, 0.4, 0.2 if lit else 0.0))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(7, -14), Vector2(-7, -14)]), Color("3A2A1A"))
			ci.draw_rect(Rect2(-4, -100, 8, 88), Color("4A3524"))
			ci.draw_rect(Rect2(-4, -100, 3, 88), Color("6B4E34"))
			ci.draw_rect(Rect2(-18, -108, 36, 6), Color("3A2A1A"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-22, -108), Vector2(22, -108), Vector2(10, -124), Vector2(-10, -124)]), Color("3A2A1A"))
			ci.draw_circle(Vector2(0, -128), 4.0, Color("3A2A1A"))
			if lit:
				var fl := sin(t * 3.0) * 2.0 + sin(t * 7.3) * 1.2
				_glow(ci, Vector2(0, -88), 62.0 + fl, Color(1.0, 0.82, 0.4, 0.34))
			ci.draw_rect(Rect2(-14, -106, 28, 34), Color("FFD76A") if lit else Color("CFC7A6"))
			if lit:
				_ellipse(ci, Vector2(0, -89), 8.0, 13.0 + sin(t * 8.0) * 1.2, Color("FFF6C8"))
			ci.draw_rect(Rect2(-14, -106, 28, 34), Color("3A2A1A"), false, 2.5)
			ci.draw_line(Vector2(0, -106), Vector2(0, -72), Color("3A2A1A"), 2.0)
			ci.draw_rect(Rect2(-16, -74, 32, 5), Color("3A2A1A"))
		"pond":
			_ellipse(ci, Vector2(0, -32), 104.0, 40.0, Color(0, 0, 0, 0.16))
			for k in 16:   # stone rim
				var an := float(k) / 16.0 * TAU
				var c := Vector2(cos(an) * 94.0, -34.0 + sin(an) * 33.0)
				_ellipse(ci, c, 14.0, 9.0, STONE_DARK)
				_ellipse(ci, c + Vector2(-1, -2), 11.5, 6.5, STONE)
			_ellipse(ci, Vector2(0, -36), 86.0, 28.0, Color("4E9CC8"))
			_ellipse(ci, Vector2(0, -38), 76.0, 23.0, WATER)
			_ellipse(ci, Vector2(0, -42), 56.0, 13.0, Color("A9DBF3"))
			for i in 2:
				var ph := fmod(t * 0.45 + float(i) * 0.5, 1.0)
				_ring(ci, Vector2(14, -34), 10.0 + ph * 44.0, 3.0 + ph * 12.0, Color(1, 1, 1, 0.5 * (1.0 - ph)), 2.0)
			_ellipse(ci, Vector2(-30, -45), 26.0, 5.0, Color(1, 1, 1, 0.38))
			_ellipse(ci, Vector2(20, -49), 14.0, 3.0, Color(1, 1, 1, 0.3))
			_ellipse(ci, Vector2(40, -30), 17.0, 7.0, LEAF_DARK)
			_ellipse(ci, Vector2(39, -32), 15.0, 6.0, LEAF)
			for k in 6:
				var an := float(k) / 6.0 * TAU
				_ellipse(ci, Vector2(39, -35) + Vector2(cos(an) * 5.0, sin(an) * 2.2), 4.0, 2.4, Color("F7B6C6"))
			ci.draw_circle(Vector2(39, -35), 2.2, Color("FFE28A"))
			for rx in [-80.0, -74.0, -68.0]:   # reeds
				var tip := Vector2(rx + sin(t * 1.3 + rx) * 2.0 * FlowerArt.wind, -92.0 - (rx + 80.0) * 1.5)
				ci.draw_line(Vector2(rx, -50), tip, LEAF_DARK, 2.5)
			ci.draw_line(Vector2(-74, -50), Vector2(-73, -84), WOOD_DARK, 4.0)
		"tree":
			_draw_tree(ci, t, LEAF_DARK, LEAF)
		"maple":
			_draw_tree(ci, t, Color("B5381C"), Color("E8782A"))
		"xmas_tree":
			_draw_xmas_tree(ci, t, lit)
		"snowman":
			_draw_snowman(ci, t)
		"campfire":
			_draw_campfire(ci, t, lit)
		"string_lights":
			_draw_string_lights(ci, t, lit)
		"fountain":
			_ellipse(ci, Vector2(0, -20), 92.0, 30.0, Color(0, 0, 0, 0.14))
			_ellipse(ci, Vector2(0, -22), 86.0, 27.0, STONE_DARK)
			_ellipse(ci, Vector2(0, -26), 82.0, 23.0, STONE)
			_ellipse(ci, Vector2(0, -28), 72.0, 18.0, Color("4E9CC8"))
			_ellipse(ci, Vector2(0, -30), 66.0, 14.0, WATER)
			for i in 2:
				var ph := fmod(t * 0.6 + float(i) * 0.5, 1.0)
				_ring(ci, Vector2(0, -30), 12.0 + ph * 50.0, 4.0 + ph * 11.0, Color(1, 1, 1, 0.55 * (1.0 - ph)), 2.0)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-12, -28), Vector2(12, -28), Vector2(8, -78), Vector2(-8, -78)]), STONE)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(2, -28), Vector2(12, -28), Vector2(8, -78), Vector2(2, -78)]), STONE_DARK)
			_ellipse(ci, Vector2(0, -80), 40.0, 13.0, STONE_DARK)
			_ellipse(ci, Vector2(0, -83), 37.0, 11.0, STONE)
			_ellipse(ci, Vector2(0, -84), 31.0, 8.0, WATER)
			ci.draw_rect(Rect2(-5, -108, 10, 26), STONE)
			ci.draw_circle(Vector2(0, -110), 8.0, STONE_DARK)
			for j in 7:
				var a2 := -0.9 + 0.3 * float(j)
				for d in 4:
					var ph2 := fmod(t * 0.85 + float(d) * 0.25 + float(j) * 0.11, 1.0)
					var pos := Vector2(sin(a2) * ph2 * 54.0, -112.0 - 40.0 * sin(ph2 * PI) * (1.0 - absf(a2) * 0.3) + ph2 * 32.0)
					ci.draw_circle(pos, 3.2 - ph2, Color(0.85, 0.95, 1.0, 0.9 - ph2 * 0.4))
		_:
			ci.draw_circle(Vector2(0, -sz.y * 0.5), minf(sz.x, sz.y) * 0.4, STONE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

