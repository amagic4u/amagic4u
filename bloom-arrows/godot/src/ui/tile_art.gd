class_name TileArt
extends RefCounted
## All tile drawing. Geometry is cached in UNIT space (1.0 = one cell) and placed with draw_set_transform,
## so per-frame GDScript work is tiny and polygon data is never rebuilt.

static var _cache: Dictionary = {}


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


static func _rounded_rect(hx: float, hy: float, r: float, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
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
	var art: Texture2D = null
	if t.type == Tile.Type.ARROW:
		art = ArtLib.tex("tile_c%d" % posmod(t.color_id, 5))
	elif t.type == Tile.Type.PORTAL:
		art = ArtLib.tex("tile_portal")
	elif t.type == Tile.Type.BOMB:
		art = ArtLib.tex("tile_bomb")
	elif t.type == Tile.Type.RAINBOW:
		art = ArtLib.tex("tile_rainbow")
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
		ci.draw_polyline(ring, _a(Palette.PAPER, alpha), 0.035, false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Illustrated tile: the picture is only the body. Arrow and colour-shape badge stay code-drawn on top,
## so direction and the colour-blind-safe shape cue are exactly the same as in the code-drawn version.
static func _draw_art_tile(ci: CanvasItem, center: Vector2, cell: float, sc: float, t: Tile, art: Texture2D, alpha: float, opts: Dictionary) -> void:
	var s := cell * sc
	if opts.get("shadow", true):
		ci.draw_set_transform(center + Vector2(0, cell * 0.05 * sc), 0.0, Vector2(s, s))
		ci.draw_colored_polygon(_poly("tile"), Color(0, 0, 0, 0.28 * alpha))
	var c := center + Vector2(0, -cell * 0.02 * sc)
	ci.draw_set_transform(c, 0.0, Vector2(s, s))
	ci.draw_texture_rect(art, Rect2(-0.49, -0.49, 0.98, 0.98), false, Color(1, 1, 1, alpha))
	if t.type == Tile.Type.ARROW:
		var base := Palette.tile_color(t.color_id)
		_draw_arrow_glyphs(ci, c, s, t, base, alpha)
	elif t.type == Tile.Type.PORTAL:   # portal: the pair is told apart by a small tinted dot
		var tint := Palette.PORTAL_TINTS[posmod(t.portal_pair - 1, Palette.PORTAL_TINTS.size())]
		ci.draw_set_transform(c + Vector2(0.3, 0.3) * s, 0.0, Vector2(s, s))
		ci.draw_colored_polygon(_circle(0.15, 18), _a(Color.WHITE, alpha))
		ci.draw_colored_polygon(_circle(0.11, 18), _a(tint, alpha))
	ci.draw_set_transform(c, 0.0, Vector2(s, s))
	_draw_obstacle(ci, t, alpha)
	if opts.get("selected", false):
		ci.draw_set_transform(center, 0.0, Vector2(s * 1.04, s * 1.04))
		var ring := _poly("tile").duplicate()
		ring.append(ring[0])
		ci.draw_polyline(ring, _a(Palette.PAPER, alpha), 0.035, false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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


## Direction arrow in the middle + a small white badge with the colour-shape in the corner.
## The shape badge is what makes colours distinguishable without colour vision; the arrow is the visual theme.
static func _draw_arrow_tile(ci: CanvasItem, center: Vector2, s: float, t: Tile, base: Color, alpha: float) -> void:
	_draw_arrow_glyphs(ci, center, s, t, base, alpha)
	# little leaf sprig in the free bottom-right corner (garden touch, never overlaps arrow or badge)
	ci.draw_set_transform(center + Vector2(0.31, 0.32) * s, 0.0, Vector2(s, s))
	var leaf_col := Color(0.90, 0.97, 0.84, 0.92 * alpha)
	ci.draw_colored_polygon(_translated(_scaled(_poly("leaf"), 1.0), Vector2(-0.02, 0.0)), leaf_col)
	ci.draw_colored_polygon(_translated(_scaled(_poly("leaf"), 0.8), Vector2(0.05, -0.04)), Color(leaf_col, leaf_col.a * 0.75))


static func _draw_arrow_glyphs(ci: CanvasItem, center: Vector2, s: float, t: Tile, base: Color, alpha: float) -> void:
	var ink := Palette.glyph_color(base)
	if ArtLib.has("tile_c0") and ink == Palette.INK:
		ink = Color("2B1E16")   # warm dark brown instead of blue-black, matches the painted wood
	ci.draw_set_transform(center + Vector2(0.05, 0.06) * s, t.dir * PI / 2.0, Vector2(s, s) * 0.62)
	ci.draw_colored_polygon(_poly("arrow"), _a(ink, alpha * 0.93))
	ci.draw_set_transform(center + Vector2(-0.285, -0.285) * s, 0.0, Vector2(s, s) * 0.23)
	ci.draw_colored_polygon(_circle(0.74, 22), _a(Color(1, 1, 1, 0.92), alpha))
	_shape(ci, t.color_id, Palette.INK, alpha)


static func _shape(ci: CanvasItem, color_id: int, ink: Color, alpha: float) -> void:
	match posmod(color_id, 5):
		0:
			ci.draw_colored_polygon(_poly("circle"), _a(ink, alpha * 0.95))
		1:
			ci.draw_colored_polygon(_poly("diamond"), _a(ink, alpha * 0.95))
		2:
			ci.draw_colored_polygon(_poly("triangle"), _a(ink, alpha * 0.95))
		3:
			ci.draw_colored_polygon(_poly("star"), _a(ink, alpha * 0.95))
		4:
			for p in [Vector2(0, -0.2), Vector2(0.2, 0), Vector2(0, 0.2), Vector2(-0.2, 0)]:
				ci.draw_colored_polygon(_circle(0.17, 14, p), _a(ink, alpha * 0.95))
			ci.draw_colored_polygon(_circle(0.1, 10), _a(Color(1, 1, 1, 0.92), alpha))


static func _draw_symbol(ci: CanvasItem, t: Tile, base: Color, alpha: float) -> void:
	var ink := Palette.glyph_color(base)
	match t.type:
		Tile.Type.ARROW:
			_shape(ci, t.color_id, ink, alpha)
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
				var y := -0.16 + i * 0.2
				ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.3, y + 0.14), Vector2(0, y - 0.12), Vector2(0.3, y + 0.14),
					Vector2(0.3, y + 0.28), Vector2(0, y + 0.02), Vector2(-0.3, y + 0.28)]), _a(Palette.INK, alpha))
		Tile.Type.PORTAL:
			var tint := Palette.PORTAL_TINTS[posmod(t.portal_pair - 1, Palette.PORTAL_TINTS.size())]
			for i in 3:
				ci.draw_arc(Vector2.ZERO, 0.34 - i * 0.1, i * 0.9, i * 0.9 + PI * 1.5, 20, _a(tint, alpha), 0.06, true)
			ci.draw_colored_polygon(_circle(0.06, 8), _a(tint, alpha))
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
		var layers := clampi(t.durability, 1, 2)
		ci.draw_colored_polygon(_poly("tile"), Color(0.78, 0.93, 1.0, (0.42 if layers == 1 else 0.62) * alpha))
		ci.draw_line(Vector2(-0.3, 0.2), Vector2(0.1, -0.3), Color(1, 1, 1, 0.85 * alpha), 0.05, true)
		ci.draw_line(Vector2(-0.12, 0.3), Vector2(0.3, -0.12), Color(1, 1, 1, 0.6 * alpha), 0.035, true)
		if layers == 2:
			ci.draw_line(Vector2(-0.34, -0.05), Vector2(-0.05, -0.34), Color(1, 1, 1, 0.7 * alpha), 0.035, true)
		var ring := _poly("tile").duplicate()
		ring.append(ring[0])
		ci.draw_polyline(ring, Color(0.55, 0.82, 0.98, alpha), 0.04, true)
	elif t.obstacle == Tile.Obstacle.THORN:
		ci.draw_colored_polygon(_poly("tile"), Color(0.08, 0.14, 0.1, 0.38 * alpha))
		for i in 4:
			var a := i * PI / 2.0 + PI / 4.0
			var tip := Vector2(cos(a), sin(a)) * 0.5
			var l := Vector2(cos(a - 0.22), sin(a - 0.22)) * 0.26
			var r := Vector2(cos(a + 0.22), sin(a + 0.22)) * 0.26
			ci.draw_colored_polygon(PackedVector2Array([tip, l, r]), Color(0.1, 0.34, 0.18, alpha))
		ci.draw_line(Vector2(-0.28, -0.28), Vector2(0.28, 0.28), Color(0.1, 0.34, 0.18, alpha), 0.04, true)
		ci.draw_line(Vector2(0.28, -0.28), Vector2(-0.28, 0.28), Color(0.1, 0.34, 0.18, alpha), 0.04, true)
