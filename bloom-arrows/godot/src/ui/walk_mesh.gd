class_name WalkMesh
extends RefCounted
## Draws one painted picture of the gardener on a grid that can bend: each boot can be pulled to an exact place on the ground, her upper body can
## breathe, dip and lean while the boots stay put, and her hat keeps its size when one picture replaces another. The picture stays whole (no parts
## are cut out, nothing is blended). Where the boots, hips and hat are on every picture: data/mascot/walk_keys.json (tools/measure_walk.py).
## All lengths here are picture pixels, measured from the ground point under her body (x to the right, y down).

const KEYS := "res://data/mascot/walk_keys.json"
const GROUND := 648.0        # picture row of the ground line on the walking canvases
const ANKLE := 42.0          # a boot is this tall: it moves as one piece, the leg above it bends
const NECK := 300.0          # rows above follow the hat ...
const SHOULDER := 385.0      # ... rows below do not
const COLS := 16
## Seen straight from behind the wide trouser cuffs stand side by side and next to the can: a finer grid there, and each leg moves nearly alone
## (the other views have legs and can in front of one another: there a soft change from one to the other looks better).
const APART := [8]
const COLS_APART := 22
const FRONT_LEG := 8.0       # the leg that is nearer to us hides a part of the other one: its cuff belongs to it, this much further out
const ROWS := [0.0, 100.0, 200.0, 300.0, 345.0, 385.0, 410.0, 435.0, 460.0, 485.0, 510.0, 535.0, 560.0, 585.0, 610.0, 635.0, 672.0]

static var _keys := {}
static var _mesh := {}


static func keys(id: Variant) -> Dictionary:
	if _keys.is_empty():
		_keys = JSON.parse_string(FileAccess.get_file_as_string(KEYS))
	return _keys.get(str(id), {})


static func has_view(view: int) -> bool:
	return keys(view).has("a")


## Screen units per picture pixel before the mascot's own scale.
static func unit() -> float:
	return GardenerRig.BODY_H / (GROUND - 8.0)   # the picture has 8 px of margin above the hat


## Boot `which` (0 = a, 1 = b) on frame `n` of a view.
static func boot(view: int, which: int, n: int) -> Vector2:
	var k := keys(view)
	var p: Array = k["b" if which == 1 else "a"][n]
	return Vector2(float(p[0]) - float(k["w"]) * 0.5, float(p[1]) - GROUND)


## The hat on a picture: left, right and top edge.
static func hat(id: Variant, n := 0) -> Vector3:
	var k := keys(id)
	if k.is_empty():
		return Vector3.ZERO
	if str(id) == "0":   # her head is painted a little small on the front walking sheet: it is shown at the size of the standing picture
		return hat("gs_0")
	return _hat_on(k, n)


static func _hat_on(k: Dictionary, n: int) -> Vector3:
	var h: Array = k["hat"][n]
	return Vector3(float(h[0]) - float(k["w"]) * 0.5, float(h[1]) - float(k["w"]) * 0.5, float(h[2]) - float(k.get("h", GROUND)))


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


## Triangles are drawn in this order: the ones that follow the leg nearer to us come last, so that it covers the other leg where they cross.
static func _near_leg_last(idx: PackedInt32Array, near: PackedFloat32Array, far: PackedFloat32Array) -> PackedInt32Array:
	var under := PackedInt32Array()
	var over := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var tri := idx.slice(t, t + 3)
		var lead := 0.0
		for i in tri:
			lead += near[i] - far[i]
		if lead > 0.0:
			over.append_array(tri)
		else:
			under.append_array(tri)
	under.append_array(over)
	return under


## Grid of a picture: points, texture coordinates, triangles and how much each point follows boot a, boot b and the hat.
static func _grid(id: Variant, n: int) -> Dictionary:
	var name := "%s_%d" % [id, n]
	if _mesh.has(name):
		return _mesh[name]
	var k := keys(id)
	var w := float(k["w"])
	var h := float(k.get("h", 672.0))
	var ground := float(k.get("h", GROUND))
	var legs := k.has("a")
	var g := {"pts": PackedVector2Array(), "uv": PackedVector2Array(), "idx": PackedInt32Array(), "a": PackedFloat32Array(), "b": PackedFloat32Array(), "head": PackedFloat32Array(), "hat": _hat_on(k, n)}
	var hip := Vector2.ZERO
	var ends := []
	var can := []
	var apart: bool = legs and int(id) in APART
	var cols := COLS_APART if apart else COLS
	var sharp := 5.0 if apart else 3.0
	if legs:
		hip = Vector2(float(k["hip"][0]) - w * 0.5, float(k["hip"][1]) - GROUND)
		ends = [boot(int(id), 0, n), boot(int(id), 1, n)]
		for c in k["can"]:
			can.append(Vector2(float(c[0]) - w * 0.5, float(c[1]) - GROUND))
	for r in ROWS.size():
		var y: float = minf(ROWS[r], h)
		for c in cols + 1:
			var p := Vector2(w * float(c) / cols - w * 0.5, y - ground)
			g["pts"].append(p)
			g["uv"].append(Vector2(float(c) / cols, y / h))
			g["head"].append(1.0 - smoothstep(NECK, SHOULDER, y))
			var wa := 0.0
			var wb := 0.0
			if legs:
				var share := []
				var sum := 0.0
				for j in 2:   # a leg = the line from the hip to the ankle, then the boot
					var e: Vector2 = ends[j]
					var ankle := e - Vector2(0.0, ANKLE)
					var wider := FRONT_LEG * clampf((e.y - (ends[1 - j] as Vector2).y) / 40.0, 0.0, 1.0) if apart else 0.0
					var along := ankle - hip
					var t := clampf((p - hip).dot(along) / along.length_squared(), 0.0, 1.0)
					var near := 1.0 / pow(maxf(minf(_seg_dist(p, hip, ankle), _seg_dist(p, ankle, e)) - wider, 0.0) + 6.0, sharp)
					share.append([near, t])
					sum += near
				sum += (0.3 if apart else 3.0) / pow(_seg_dist(p, can[0], can[1]) + 6.0, sharp)   # the can hangs still
				wa = float(share[0][0]) / sum * float(share[0][1])
				wb = float(share[1][0]) / sum * float(share[1][1])
			else:   # both boots stand: from the hips down the body moves less and less
				wa = smoothstep(405.0, 600.0, y + (GROUND - ground)) * 0.5
				wb = wa
			g["a"].append(wa)
			g["b"].append(wb)
			if r > 0 and c > 0:
				var i := r * (cols + 1) + c
				g["idx"].append_array([i - cols - 2, i - cols - 1, i, i - cols - 2, i, i - 1])
	if apart:
		var a_near: bool = (ends[0] as Vector2).y > (ends[1] as Vector2).y
		g["idx"] = _near_leg_last(g["idx"], g["a" if a_near else "b"], g["b" if a_near else "a"])
	_mesh[name] = g
	return g


## The bent grid. pull_a / pull_b move the boots, body moves everything the boots do not hold, lean pushes the head sideways (nothing at the hips),
## hat_to = where the hat should be (ZERO: as painted).
static func bend(id: Variant, n: int, pull_a: Vector2, pull_b: Vector2, body := Vector2.ZERO, lean := 0.0, hat_to := Vector3.ZERO) -> PackedVector2Array:
	var g := _grid(id, n)
	var pts: PackedVector2Array = g["pts"].duplicate()
	var ga: PackedFloat32Array = g["a"]
	var gb: PackedFloat32Array = g["b"]
	var gh: PackedFloat32Array = g["head"]
	var hat_is: Vector3 = g["hat"]
	var fit := hat_to != Vector3.ZERO
	var sx := (hat_to.y - hat_to.x) / maxf(hat_is.y - hat_is.x, 1.0) if fit else 1.0
	for i in pts.size():
		var p := pts[i]
		var a := ga[i]
		var b := gb[i]
		var q := p + pull_a * a + pull_b * b + body * (1.0 - a - b)
		var up := gh[i]
		if up > 0.0:
			q.x += lean * up
			if fit:
				q.x += up * (hat_to.x + (p.x - hat_is.x) * sx - p.x)
				q.y += up * (hat_to.z - hat_is.z)
		pts[i] = q
	return pts


static func draw(ci: CanvasItem, xf: Transform2D, tex: Texture2D, id: Variant, n: int, pull_a := Vector2.ZERO, pull_b := Vector2.ZERO, body := Vector2.ZERO, lean := 0.0, hat_to := Vector3.ZERO) -> void:
	if tex == null:
		return
	var g := _grid(id, n)
	var k := unit()
	ci.draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO))
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), g["idx"], bend(id, n, pull_a, pull_b, body, lean, hat_to), PackedColorArray([Color.WHITE]), g["uv"], PackedInt32Array(), PackedFloat32Array(), tex.get_rid())
