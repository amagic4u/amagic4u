class_name TileArt
extends RefCounted
## All tile drawing. Geometry is cached in UNIT space (1.0 = one cell) and placed with draw_set_transform,
## so per-frame GDScript work is tiny and polygon data is never rebuilt.

static var _cache: Dictionary = {}
## 3D look strength chosen in the settings: 0 soft, 1 normal (default), 2 strong.
static var depth: int = 1
static var y_stretch := 1.0   # board cells are slightly taller than wide; only the body stretches, icons stay round
const FRAME_HONEY := Color("EE9C45")
const FRAME_SIDE := Color("B9742F")
const FRAME_INNER := Color("8A5226")
const FRAME_EXTRA := 0.012                    # extra frame band width in tile units
## Block look chosen in the settings: 0 = classic (wooden frame + painted item), 1 = clay (one jelly tile image per colour)
static var style := 1
const ICON_HALF := 0.31                       # half icon size in tile units (padding inside the frame)
const ICON_HALF_SPECIAL := 0.33
const DEPTH_SIZE := [0.96, 1.0, 1.04]        # icon size factor
const DEPTH_SHADOW := [0.0, 0.6, 1.0]        # silhouette drop shadow strength
const DEPTH_BEVEL := [0.0, 0.55, 1.0]        # tile edge bevel strength
const DEPTH_BEVEL_W := [0.0, 0.03, 0.05]     # bevel line width (tile units)
const DEPTH_THICK := [0.0, 0.05, 0.09]       # dark thickness band along the bottom edge (tile units)
const DEPTH_GLOSS := [0.0, 0.12, 0.26]       # glossy highlight on the upper-left of the face (alpha)
const DEPTH_INNER := [0.0, 0.12, 0.26]       # dark inner line that separates the face from the wooden frame (alpha)


static func _poly(key: String) -> PackedVector2Array:
	if _cache.has(key):
		return _cache[key]
	var pts := PackedVector2Array()
	match key:
		"tile":
			pts = _rounded_rect(0.46, 0.46, 0.16)
		"tile_in":
			pts = _rounded_rect(0.41, 0.41, 0.12)
			pts.append(pts[0])
		"tile_top":
			pts = _rounded_rect(0.46, 0.2, 0.16, Vector2(0, -0.26))
		"leaf":
			pts = PackedVector2Array([Vector2(-0.09, 0.05), Vector2(-0.03, -0.04), Vector2(0.07, -0.09), Vector2(0.04, 0.0),
				Vector2(0.0, 0.06), Vector2(-0.05, 0.08)])
		"circle":
			pts = _circle(0.5, 28)
		"diamond":
			pts = PackedVector2Array([Vector2(0, -0.6), Vector2(0.52, 0), Vector2(0, 0.6), Vector2(-0.52, 0)])
		"triangle":
			pts = PackedVector2Array([Vector2(0, -0.58), Vector2(0.58, 0.44), Vector2(-0.58, 0.44)])
		"star":
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				var r := 0.62 if i % 2 == 0 else 0.27
				pts.append(Vector2(cos(a), sin(a)) * r)
		"arrow":
			pts = PackedVector2Array([Vector2(0, -0.52), Vector2(0.38, -0.08), Vector2(0.14, -0.08), Vector2(0.14, 0.46),
				Vector2(-0.14, 0.46), Vector2(-0.14, -0.08), Vector2(-0.38, -0.08)])
		"spark":
			for i in 8:
				var a := i * PI / 4.0
				var r := 0.5 if i % 2 == 0 else 0.2
				pts.append(Vector2(cos(a), sin(a)) * r)
	_cache[key] = pts
	return pts


static func _circle(r: float, n: int, center: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts


static var _rr_cache: Dictionary = {}
const RR_CACHE_MAX := 256


## Cached: a board redraws 40+ tiles per frame with the same few shapes (callers never mutate the result).
static func _rounded_rect(hx: float, hy: float, r: float, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var key := Vector4(hx, hy, r, offset.y * 7.0 + offset.x)
	if _rr_cache.has(key):
		return _rr_cache[key]
	var pts := _build_rounded_rect(hx, hy, r, offset)
	if _rr_cache.size() >= RR_CACHE_MAX:
		_rr_cache.clear()
	_rr_cache[key] = pts
	return pts


static func _build_rounded_rect(hx: float, hy: float, r: float, offset: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [Vector2(hx - r, -hy + r), Vector2(hx - r, hy - r), Vector2(-hx + r, hy - r), Vector2(-hx + r, -hy + r)]
	var starts := [-PI / 2.0, 0.0, PI / 2.0, PI]
	for k in 4:
		for i in 7:
			var a: float = starts[k] + (PI / 2.0) * i / 6.0
			pts.append(offset + corners[k] + Vector2(cos(a), sin(a)) * r)
	return pts


## opts: scale (1.0), alpha (1.0), selected (false), shadow (true)
static func draw_tile(ci: CanvasItem, center: Vector2, cell: float, t: Tile, opts: Dictionary = {}) -> void:
	if t.type == Tile.Type.EMPTY:
		return
	var sc: float = opts.get("scale", 1.0)
	var alpha: float = opts.get("alpha", 1.0)
	if alpha <= 0.0 or sc <= 0.0:
		return
	var base := _base_color(t)
	var s := cell * sc
	if style == 1:
		var clay := clay_tex_for(t)
		if clay != null:
			_draw_clay_tile(ci, center, cell, sc, t, clay, alpha, opts)
			return
	var art: Texture2D = null
	if t.type == Tile.Type.ARROW:
		art = ArtLib.tex("tile_blank")   # cream body for every garden item; the icon carries the kind
		if art == null:
			art = ArtLib.tex("tile_c%d" % posmod(t.color_id, 5))
	elif t.type == Tile.Type.PORTAL:
		art = ArtLib.tex("tile_portal")
	elif t.type == Tile.Type.BOMB:
		art = ArtLib.tex("tile_bomb")
	elif t.type == Tile.Type.RAINBOW:
		art = ArtLib.tex("tile_rainbow")
	if _special_icon(t) != null and ArtLib.has("tile_blank"):   # 3D special icon on the plain cream tile body
		art = ArtLib.tex("tile_blank")
	if art != null:
		_draw_art_tile(ci, center, cell, sc, t, art, alpha, opts)
		return

	if opts.get("shadow", true):
		ci.draw_set_transform(center + Vector2(0, cell * 0.05 * sc), 0.0, Vector2(s, s))
		ci.draw_colored_polygon(_poly("tile"), Color(0, 0, 0, 0.28 * alpha))
	ci.draw_set_transform(center, 0.0, Vector2(s, s))
	ci.draw_colored_polygon(_poly("tile"), _a(Palette.darken(base, 0.18), alpha))  # paper edge
	ci.draw_set_transform(center + Vector2(0, -cell * 0.025 * sc), 0.0, Vector2(s, s * 0.95))
	ci.draw_colored_polygon(_poly("tile"), _a(base, alpha))
	ci.draw_colored_polygon(_poly("tile_top"), _a(Palette.lighten(base, 0.22), alpha * 0.55))
	ci.draw_polyline(_poly("tile_in"), _a(Palette.lighten(base, 0.38), alpha * 0.7), 0.014, true)   # stitched rim
	_draw_bevel(ci, alpha)

	ci.draw_set_transform(center + Vector2(0, -cell * 0.02 * sc), 0.0, Vector2(s, s))
	if t.type == Tile.Type.ARROW:
		_draw_arrow_tile(ci, center + Vector2(0, -cell * 0.02 * sc), s, t, base, alpha)
	else:
		_draw_symbol(ci, t, base, alpha)
	ci.draw_set_transform(center + Vector2(0, -cell * 0.02 * sc), 0.0, Vector2(s, s))
	_draw_obstacle(ci, t, alpha)

	if opts.get("selected", false):
		ci.draw_set_transform(center, 0.0, Vector2(s * 1.04, s * 1.04))
		var ring := _poly("tile").duplicate()
		ring.append(ring[0])
		ci.draw_polyline(ring, _a(Color("FFD54A"), alpha), 0.085, false)   # bright gold rim + white edge: unmistakable selection
		ci.draw_polyline(ring, _a(Color.WHITE, alpha), 0.03, false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Clay picture of a tile: garden colours, or the cream special tiles (bomb, rainbow, jump, well, rake, colour change).
static func clay_tex_for(t: Tile) -> Texture2D:
	match t.type:
		Tile.Type.ARROW:
			return clay_tex(t.color_id)
		Tile.Type.BOMB:
			return ArtLib.tex("tile_clay_bomb")
		Tile.Type.RAINBOW:
			return ArtLib.tex("tile_clay_rainbow")
		Tile.Type.JUMP:
			return ArtLib.tex("tile_clay_jump")
		Tile.Type.PORTAL:
			return ArtLib.tex("tile_clay_well")
		Tile.Type.RAKE:
			return ArtLib.tex("tile_clay_rake")
		Tile.Type.COLOR_CHANGE:
			return ArtLib.tex("tile_clay_color_change")
	return null


## The clay jelly tile image of a garden colour, or null when the art is missing (then the classic look is used).
static func clay_tex(color_id: int) -> Texture2D:
	return ArtLib.tex("tile_clay_%d" % posmod(color_id, 5))


## Clay look: the whole tile (jelly body + its own sculpted item) is one picture; the code only adds a soft
## contact shadow (strength follows the depth setting), obstacles and the selection ring.
static func _draw_clay_tile(ci: CanvasItem, center: Vector2, cell: float, sc: float, t: Tile, art: Texture2D, alpha: float, opts: Dictionary) -> void:
	var s := cell * sc
	var d := clampi(depth, 0, 2)
	var sh: float = [0.10, 0.22, 0.34][d]
	if opts.get("shadow", true):
		ci.draw_set_transform(center + Vector2(0, cell * 0.04 * sc), 0.0, Vector2(s, s * y_stretch))
		ci.draw_colored_polygon(_rounded_rect(0.455, 0.455, 0.265), Color(0.25, 0.12, 0.03, sh * alpha))
	var c := center + Vector2(0, -cell * 0.015 * sc)
	ci.draw_set_transform(c, 0.0, Vector2(s, s))
	ci.draw_texture_rect(art, Rect2(-0.49, -0.49 * y_stretch, 0.98, 0.98 * y_stretch), false, Color(1, 1, 1, alpha))
	if t.type == Tile.Type.PORTAL:   # the pair is told apart by a small tinted dot, as in the classic look
		var tint := Palette.PORTAL_TINTS[posmod(t.portal_pair - 1, Palette.PORTAL_TINTS.size())]
		ci.draw_set_transform(c + Vector2(0.3, 0.3) * s, 0.0, Vector2(s, s))
		ci.draw_colored_polygon(_circle(0.15, 18), _a(Color.WHITE, alpha))
		ci.draw_colored_polygon(_circle(0.11, 18), _a(tint, alpha))
	ci.draw_set_transform(c, 0.0, Vector2(s, s * y_stretch))
	_draw_obstacle(ci, t, alpha)
	if opts.get("selected", false):
		ci.draw_set_transform(center, 0.0, Vector2(s * 1.04, s * 1.04 * y_stretch))
		var ring := _poly("tile").duplicate()
		ring.append(ring[0])
		ci.draw_polyline(ring, _a(Color("FFD54A"), alpha), 0.085, false)
		ci.draw_polyline(ring, _a(Color.WHITE, alpha), 0.03, false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Illustrated tile: the picture is only the body. The garden item stays code-drawn on top,
## so the colour-blind-safe shape cue is exactly the same as in the code-drawn version.
static func _draw_art_tile(ci: CanvasItem, center: Vector2, cell: float, sc: float, t: Tile, art: Texture2D, alpha: float, opts: Dictionary) -> void:
	var s := cell * sc
	if opts.get("shadow", true):
		ci.draw_set_transform(center + Vector2(0, cell * 0.05 * sc), 0.0, Vector2(s, s * y_stretch))
		ci.draw_colored_polygon(_rounded_rect(0.465, 0.465, 0.265), Color(0, 0, 0, 0.22 * alpha))
	var c := center + Vector2(0, -cell * 0.02 * sc)
	ci.draw_set_transform(c, 0.0, Vector2(s, s))
	# Block thickness: a darker honey slab peeking out under the tile (the side of the wooden block)
	var slab := _rounded_rect(0.47, 0.47 * y_stretch, 0.265, Vector2(0.0, 0.024))
	ci.draw_colored_polygon(slab, _a(FRAME_SIDE, alpha))
	ci.draw_polyline(_closed(slab), _a(FRAME_INNER, alpha * 0.9), 0.014, true)
	ci.draw_texture_rect(art, Rect2(-0.49, -0.49 * y_stretch, 0.98, 0.98 * y_stretch), false, Color(1, 1, 1, alpha))
	# Thicker tile frame: an extra honey band over the inner edge of the painted frame, with a thin dark inner line
	var ys := y_stretch
	ci.draw_polyline(_closed(_rounded_rect(0.392, 0.392 * ys, 0.17)), _a(FRAME_HONEY, alpha), FRAME_EXTRA, true)
	var hl := _rounded_rect(0.397, 0.397 * ys, 0.175)
	ci.draw_polyline(hl.slice(18, 29), _a(Color(1, 0.9, 0.62), alpha * 0.8), 0.016, true)   # lit upper-left rim
	# The painted body already has its own wooden frame and shading: no code bevel on top (it only muddied it).
	var sp := _special_icon(t)
	if sp != null:
		_draw_icon(ci, sp, ICON_HALF_SPECIAL, alpha)
	if t.type == Tile.Type.ARROW:
		_draw_item(ci, c, s, t.color_id, Palette.tile_color(t.color_id), alpha)
	elif t.type == Tile.Type.PORTAL:   # portal: the pair is told apart by a small tinted dot
		var tint := Palette.PORTAL_TINTS[posmod(t.portal_pair - 1, Palette.PORTAL_TINTS.size())]
		ci.draw_set_transform(c + Vector2(0.3, 0.3) * s, 0.0, Vector2(s, s))
		ci.draw_colored_polygon(_circle(0.15, 18), _a(Color.WHITE, alpha))
		ci.draw_colored_polygon(_circle(0.11, 18), _a(tint, alpha))
	ci.draw_set_transform(c, 0.0, Vector2(s, s * y_stretch))
	_draw_obstacle(ci, t, alpha)
	if opts.get("selected", false):
		ci.draw_set_transform(center, 0.0, Vector2(s * 1.04, s * 1.04 * y_stretch))
		var ring := _poly("tile").duplicate()
		ring.append(ring[0])
		ci.draw_polyline(ring, _a(Color("FFD54A"), alpha), 0.085, false)   # bright gold rim + white edge: unmistakable selection
		ci.draw_polyline(ring, _a(Color.WHITE, alpha), 0.03, false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 3D-render icon for a special tile, or null (then the older painted/code-drawn tile is used).
static func _special_icon(t: Tile) -> Texture2D:
	match t.type:
		Tile.Type.BOMB:
			return ArtLib.tex("tile_special_bomb")
		Tile.Type.RAINBOW:
			return ArtLib.tex("tile_special_rainbow")
		Tile.Type.JUMP:
			return ArtLib.tex("tile_special_jump")
		Tile.Type.PORTAL:
			return ArtLib.tex("tile_special_well")
		Tile.Type.RAKE:
			return ArtLib.tex("tile_special_rake")
		Tile.Type.COLOR_CHANGE:
			return ArtLib.tex("tile_special_color_change")
	return null


static func _a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)


static func _base_color(t: Tile) -> Color:
	match t.type:
		Tile.Type.ARROW:
			return Palette.tile_color(t.color_id)
		Tile.Type.PORTAL:
			return Color("5B3F8C")
		_:
			return Palette.CREAM_TILE


static func _draw_arrow_tile(ci: CanvasItem, center: Vector2, s: float, t: Tile, base: Color, alpha: float) -> void:
	_draw_item(ci, center, s, t.color_id, base, alpha)


const ITEM_FILL := Color("FFF4D6")      # bright cream body: reads on every tile colour and matches the painted wood
const ITEM_OUTLINE := Color("4A2E1C")   # warm dark brown outline instead of a black silhouette


## Draws the polygons as one merged shape: outline pass first (so overlapping parts share a single outline), then the fill.
static func _item_shape(ci: CanvasItem, polys: Array, fill: Color, outline: Color, alpha: float) -> void:
	var line := _a(outline, alpha)
	for p in polys:
		ci.draw_colored_polygon(p, line)
		ci.draw_polyline(_closed(p), line, 0.07, false)   # no AA: feathering would be scaled up with the transform
	var body := _a(fill, alpha)
	for p in polys:
		ci.draw_colored_polygon(p, body)


## 3D icon with depth cues: soft contact shadow, a dark silhouette drop shadow (offset down-right) and the icon itself.
## `half` is half the icon size in tile units (tile = 1.0). Needs the transform already set to the tile centre.
static func _draw_icon(ci: CanvasItem, icon: Texture2D, half: float, alpha: float) -> void:
	var d := clampi(depth, 0, 2)
	var sh: float = DEPTH_SHADOW[d]
	half *= DEPTH_SIZE[d]
	var r := Rect2(-half, -half - 0.035 * sh - 0.02 * (1.0 - sh), half * 2.0, half * 2.0)
	if sh <= 0.0:   # soft: only a faint contact shadow
		ci.draw_colored_polygon(_ellipse(half * 0.7, 0.07, 0.0, Vector2(0.0, 0.33)), Color(0.2, 0.1, 0.05, 0.12 * alpha))
	else:
		# recess under the icon: the item looks lifted off the tile surface
		ci.draw_colored_polygon(_ellipse(half * 0.86, 0.11, 0.0, Vector2(0.02, 0.33)), Color(0.12, 0.06, 0.02, 0.14 * sh * alpha))
		ci.draw_colored_polygon(_ellipse(half * 0.62, 0.06, 0.0, Vector2(0.02, 0.34)), Color(0.12, 0.06, 0.02, 0.16 * sh * alpha))
		# soft silhouette shadow: three offset copies fake a blur
		for i in 3:
			var o := Vector2(0.02, 0.04) * (1.0 + 0.7 * i)
			ci.draw_texture_rect(icon, Rect2(r.position + o, r.size), false, Color(0.14, 0.07, 0.02, (0.14 - 0.03 * i) * sh * alpha))
	ci.draw_texture_rect(icon, r, false, Color(1, 1, 1, alpha))


## Tile face depth: bevel (light upper-left, dark lower-right), dark inner line, thickness band, gloss.
## Everything scales with the chosen level; level 0 draws nothing. Transform must be the tile's.
static func _draw_bevel(ci: CanvasItem, alpha: float) -> void:
	var d := clampi(depth, 0, 2)
	var k: float = DEPTH_BEVEL[d]
	if k <= 0.0:
		return
	var ring := _poly("tile_in")
	var inner: float = DEPTH_INNER[d]
	if inner > 0.0:
		ci.draw_polyline(ring, Color(0.1, 0.05, 0.02, inner * alpha), 0.022, true)
	var thick: float = DEPTH_THICK[d]
	if thick > 0.0:
		var hy := maxf(thick, 0.045)
		ci.draw_colored_polygon(_rounded_rect(0.4, hy, minf(0.04, hy * 0.9), Vector2(0.0, 0.41 - hy)), Color(0.12, 0.06, 0.02, 0.3 * k * alpha))
	var gloss: float = DEPTH_GLOSS[d]
	if gloss > 0.0:
		ci.draw_colored_polygon(_ellipse(0.27, 0.1, deg_to_rad(-20.0), Vector2(-0.1, -0.3)), Color(1, 1, 1, gloss * alpha))
	var w: float = DEPTH_BEVEL_W[d]
	var ka := alpha * k
	for i in range(ring.size() - 1):
		var m := (ring[i] + ring[i + 1]) * 0.5
		var lit := m.x + m.y < 0.0
		var col := Color(1, 1, 1, 0.42 * ka) if lit else Color(0.15, 0.07, 0.02, 0.34 * ka)
		ci.draw_line(ring[i], ring[i + 1], col, w, true)


## Garden item in the middle of a plain tile. Five different silhouettes (seed, sprout, leaf, flower, berry)
## tell the colours apart without colour vision, so no corner badge is needed.
## Look: dark-brown outline, bright cream fill, small white highlight, brown detail lines.
static func _draw_item(ci: CanvasItem, center: Vector2, s: float, color_id: int, _base: Color, alpha: float) -> void:
	var line := _a(ITEM_OUTLINE, alpha)
	var shine := _a(Color.WHITE, alpha * 0.9)
	ci.draw_set_transform(center + Vector2(0.0, 0.02) * s, 0.0, Vector2(s, s) * 1.0)
	var icon := ArtLib.tex("tile_item_%d" % posmod(color_id, 5))
	if icon != null:   # 3D-render icon; the code-drawn shapes below are the fallback
		_draw_icon(ci, icon, ICON_HALF, alpha)
		return
	match posmod(color_id, 5):
		0:   # seed: plump round seed with a highlight (no point, so it never looks like the leaf)
			_item_shape(ci, [_ellipse(0.2, 0.26, deg_to_rad(30.0), Vector2.ZERO)], ITEM_FILL, ITEM_OUTLINE, alpha)
			ci.draw_polyline(PackedVector2Array([Vector2(0.02, -0.17), Vector2(0.0, 0.0), Vector2(0.03, 0.17)]), line, 0.03, false)   # seam
			ci.draw_colored_polygon(_ellipse(0.04, 0.085, deg_to_rad(30.0), Vector2(-0.09, -0.09)), shine)
		1:   # sprout: stem and two leaves
			_item_shape(ci, [
				PackedVector2Array([Vector2(-0.04, 0.32), Vector2(-0.04, -0.04), Vector2(0.04, -0.04), Vector2(0.04, 0.32)]),
				_blob(0.36, 0.2, deg_to_rad(-25.0), Vector2(-0.17, -0.1)),
				_blob(0.36, 0.2, deg_to_rad(25.0), Vector2(0.17, -0.22)),
			], ITEM_FILL, ITEM_OUTLINE, alpha)
			ci.draw_colored_polygon(_ellipse(0.045, 0.02, deg_to_rad(-25.0), Vector2(-0.22, -0.12)), shine)
		2:   # leaf: one tall pointed leaf with a vein and side veins
			_item_shape(ci, [_blob(0.74, 0.46, deg_to_rad(-90.0), Vector2.ZERO)], ITEM_FILL, ITEM_OUTLINE, alpha)
			ci.draw_line(Vector2(0.0, -0.28), Vector2(0.0, 0.3), line, 0.03, false)
			for k in [-1.0, 1.0]:
				ci.draw_line(Vector2(0.0, 0.04), Vector2(k * 0.14, -0.09), line, 0.025, false)
		3:   # flower: five petals around a golden centre
			var petals: Array = []
			for i in 5:
				var a := TAU * i / 5.0 - PI / 2.0
				petals.append(_circle(0.135, 14, Vector2(cos(a), sin(a)) * 0.2))
			_item_shape(ci, petals, ITEM_FILL, ITEM_OUTLINE, alpha)
			ci.draw_colored_polygon(_circle(0.095, 14), line)
			ci.draw_colored_polygon(_circle(0.07, 14), _a(Color("FFC83D"), alpha))
		_:   # berry: round fruit with stem and a small leaf
			_item_shape(ci, [
				_circle(0.25, 20, Vector2(0.0, 0.07)),
				PackedVector2Array([Vector2(-0.035, -0.12), Vector2(-0.01, -0.32), Vector2(0.045, -0.32), Vector2(0.035, -0.12)]),
				_blob(0.24, 0.12, deg_to_rad(-20.0), Vector2(0.14, -0.27)),
			], ITEM_FILL, ITEM_OUTLINE, alpha)
			ci.draw_colored_polygon(_circle(0.05, 8, Vector2(-0.09, 0.0)), shine)


static func _ellipse(rx: float, ry: float, rot: float, center: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * rx, sin(a) * ry).rotated(rot) + center)
	return pts


## Pointed leaf/almond shape: `length` tip to tip, `width` at the middle, rotated by `rot` radians.
static func _blob(length: float, width: float, rot: float, center: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 10
	for i in range(n + 1):
		var t := float(i) / n
		pts.append(Vector2((t - 0.5) * length, -sin(PI * t) * width * 0.5))
	for i in range(n - 1, 0, -1):
		var t := float(i) / n
		pts.append(Vector2((t - 0.5) * length, sin(PI * t) * width * 0.5))
	var out := PackedVector2Array()
	for v in pts:
		out.append(v.rotated(rot) + center)
	return out


static func _draw_symbol(ci: CanvasItem, t: Tile, base: Color, alpha: float) -> void:
	var ink := Palette.glyph_color(base)
	match t.type:
		Tile.Type.ARROW:
			pass   # plain tiles are drawn by _draw_item
		Tile.Type.BOMB:
			ci.draw_colored_polygon(_circle(0.3, 24, Vector2(0, 0.06)), _a(Palette.INK, alpha))
			ci.draw_colored_polygon(_circle(0.07, 10, Vector2(-0.1, -0.04)), _a(Color.WHITE, alpha * 0.6))
			ci.draw_polyline(PackedVector2Array([Vector2(0.14, -0.2), Vector2(0.24, -0.34), Vector2(0.34, -0.3)]), _a(Palette.INK, alpha), 0.05, true)
			ci.draw_colored_polygon(_translated(_scaled(_poly("spark"), 0.4), Vector2(0.36, -0.32)), _a(Color("FFB000"), alpha))
		Tile.Type.RAINBOW:
			for i in 5:
				var col := Palette.TILE_COLORS[i]
				ci.draw_arc(Vector2(0, 0.14), 0.4 - i * 0.07, PI, TAU, 20, _a(col, alpha), 0.075, true)
		Tile.Type.JUMP:
			# Stack of filled chevrons (a spring pointing up). Filled shapes stay crisp at small sizes.
			for i in 3:
				var y := -0.25 + i * 0.17
				ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.3, y + 0.14), Vector2(0, y - 0.12), Vector2(0.3, y + 0.14),
					Vector2(0.3, y + 0.28), Vector2(0, y + 0.02), Vector2(-0.3, y + 0.28)]), _a(Palette.INK, alpha))
		Tile.Type.PORTAL:
			var tint := Palette.PORTAL_TINTS[posmod(t.portal_pair - 1, Palette.PORTAL_TINTS.size())]
			for i in 3:
				ci.draw_arc(Vector2.ZERO, 0.34 - i * 0.1, i * 0.9, i * 0.9 + PI * 1.5, 20, _a(tint, alpha), 0.06, true)
			ci.draw_colored_polygon(_circle(0.06, 8), _a(tint, alpha))
		Tile.Type.RAKE:
			var rk := ArtLib.tex("mission_rake")
			if rk != null:
				var w := 0.84
				var h := w * float(rk.get_height()) / float(rk.get_width())
				ci.draw_texture_rect(rk, Rect2(-w * 0.5, -h * 0.5, w, h), false, Color(1, 1, 1, alpha))
			else:
				ci.draw_polyline(PackedVector2Array([Vector2(0.3, -0.32), Vector2(-0.02, 0.04)]), _a(Palette.INK, alpha), 0.07, true)
				ci.draw_polyline(PackedVector2Array([Vector2(-0.3, -0.02), Vector2(0.14, 0.2)]), _a(Palette.INK, alpha), 0.09, true)
				for i in 4:
					var o := Vector2(-0.28 + i * 0.14, 0.0 + i * 0.065)
					ci.draw_polyline(PackedVector2Array([o, o + Vector2(0.0, 0.2)]), _a(Palette.INK, alpha), 0.045, true)
		Tile.Type.ROTATE:
			ci.draw_arc(Vector2.ZERO, 0.28, -0.4, PI * 1.4, 22, _a(Palette.INK, alpha), 0.07, true)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0.34, -0.02), Vector2(0.14, -0.02), Vector2(0.27, 0.18)]), _a(Palette.INK, alpha))
		Tile.Type.COLOR_CHANGE:
			ci.draw_colored_polygon(_semi(0.3, true), _a(Palette.TILE_COLORS[1], alpha))
			ci.draw_colored_polygon(_semi(0.3, false), _a(Palette.TILE_COLORS[3], alpha))
			ci.draw_polyline(_closed(_circle(0.3, 24)), _a(Palette.INK, alpha), 0.04, true)


static func _scaled(p: PackedVector2Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		out.append(v * k)
	return out


static func _translated(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		out.append(v + d)
	return out


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var out := p.duplicate()
	out.append(p[0])
	return out


static func _semi(r: float, top: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var a := (PI if top else 0.0) + PI * i / 12.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


static func _draw_obstacle(ci: CanvasItem, t: Tile, alpha: float) -> void:
	if t.obstacle == Tile.Obstacle.ICE:
		# Clear glass cover: the icon stays readable underneath. Solid polygons only (a scaled polyline's anti-aliasing
		# feather smears into a wide blue halo); one thin crisp rim, a corner shine and one or two cracks.
		var layers := clampi(t.durability, 1, 2)
		var body := _rounded_rect(0.45, 0.45, 0.16)
		ci.draw_colored_polygon(body, Color(0.8, 0.94, 1.0, (0.26 if layers == 1 else 0.4) * alpha))
		ci.draw_colored_polygon(_rounded_rect(0.4, 0.14, 0.1, Vector2(-0.02, -0.28)), Color(1, 1, 1, 0.3 * alpha))   # top shine band
		ci.draw_colored_polygon(_ribbon(PackedVector2Array([Vector2(-0.3, 0.3), Vector2(-0.08, 0.06), Vector2(0.06, 0.12), Vector2(0.28, -0.24)]), 0.03), Color(1, 1, 1, 0.8 * alpha))
		if layers == 2:
			ci.draw_colored_polygon(_ribbon(PackedVector2Array([Vector2(-0.3, -0.12), Vector2(-0.12, -0.22), Vector2(0.02, -0.34)]), 0.026), Color(1, 1, 1, 0.7 * alpha))
		var rim := _rounded_rect(0.46, 0.46, 0.17)
		rim.append(rim[0])
		ci.draw_polyline(rim, Color(0.45, 0.78, 0.95, 0.95 * alpha), 0.034, false)   # a closed loop cannot be a ribbon polygon (it self-overlaps)
	elif t.obstacle == Tile.Obstacle.THORN:
		_draw_thorn_vine(ci, alpha)


const VINE_GREEN := Color("6FBF3F")    # the same flat, bright greens and thick warm-brown outlines as the item icons
const VINE_SHADE := Color("4E9A2E")
const THORN_FILL := Color("F6E7B8")


## Two parallel wavy vines across the tile, drawn like the item icons: a thick brown outline, a flat green fill, one
## highlight, cream thorns with the same outline. Parallel (never crossing) so it does not read as an X.
static func _vine_points(key: String) -> PackedVector2Array:
	if _cache.has(key):
		return _cache[key]
	var dy := -0.19 if key == "vine_a" else 0.19
	var pts := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		pts.append(Vector2(lerpf(-0.4, 0.4, t), dy + 0.11 * sin(t * TAU * 1.0 + 0.4)))
	_cache[key] = pts
	return pts


## A thick line as a solid polygon. (draw_polyline's anti-aliasing feather is measured in the scaled tile units, which
## blurs a tile-sized stroke into a smear.)
static func _ribbon(pts: PackedVector2Array, width: float, shift: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var h := width * 0.5
	for i in pts.size():
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, pts.size() - 1)]
		var n := Vector2(-(b - a).y, (b - a).x).normalized() * h
		left.append(pts[i] + n + shift)
		right.append(pts[i] - n + shift)
	right.reverse()
	left.append_array(right)
	return left


static func _draw_thorn_vine(ci: CanvasItem, alpha: float) -> void:
	var line := Color(ITEM_OUTLINE, alpha)
	for key in ["vine_a", "vine_b"]:
		var pts := _vine_points(key)
		var thorns: Array = []
		for i in [3, 8, 13]:
			var dir := (pts[i + 1] - pts[i - 1]).normalized()
			var nrm := Vector2(-dir.y, dir.x) * (1.0 if i != 8 else -1.0)
			thorns.append([pts[i] + nrm * 0.02, dir, nrm])
		# outlines first (thorns, leaf, stem) so the fills sit cleanly on top
		for th in thorns:
			var b: Vector2 = th[0]
			var d: Vector2 = th[1]
			var n: Vector2 = th[2]
			ci.draw_colored_polygon(PackedVector2Array([b + d * 0.062 - n * 0.01, b - d * 0.062 - n * 0.01, b + n * 0.17]), line)
		ci.draw_colored_polygon(_ribbon(pts, 0.125), line)
		ci.draw_colored_polygon(_ribbon(pts, 0.068), Color(VINE_GREEN, alpha))
		ci.draw_colored_polygon(_ribbon(pts.slice(1, 14), 0.02, Vector2(0.0, -0.016)), Color(1, 1, 1, 0.5 * alpha))
		for th in thorns:
			var b: Vector2 = th[0]
			var d: Vector2 = th[1]
			var n: Vector2 = th[2]
			ci.draw_colored_polygon(PackedVector2Array([b + d * 0.04, b - d * 0.04, b + n * 0.12]), Color(THORN_FILL, alpha))
