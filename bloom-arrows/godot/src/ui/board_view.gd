class_name BoardView
extends Node2D
## Renders a Board and the in-progress path. Pure view: owns no rules.

const MIN_CELL := 96.0
const CELL_H_RATIO := 1.06
const GAP_K := 0.06   # gap between neighbouring tiles = this x cell width, the same up/down/left/right

var board: Board
var path: Array[Vector2i] = []
var origin := Vector2.ZERO   # top-left of the board panel
var cell := 104.0
var cell_h := 104.0   # cell height: slightly taller than the width (CELL_H_RATIO)
var pad := 14.0
var hint_cells: Array[Vector2i] = []
var hint_path: Array[Vector2i] = []   # path shown by the hint item
var marks: Dictionary = {}   # cells still to visit ("나비 길"); the session owns the dictionary
var mark_layer: ButterflyMarks
var night: NightLayer        # "달빛 정원": covers the cells that have no light yet
var seed_layer: SeedLayer    # "씨앗 지키기": the seeds and how far they have grown
var reduced := false         # reduced effects: no pulsing candidates
var _next: Dictionary = {}   # Vector2i -> true: cells the current drag may step to next
var _clock := 0.0
var _ghosts: Array = []    # {pos: Vector2, tile: Tile, t: float}
var _pop_in: Dictionary = {}  # Vector2i -> elapsed seconds
const GHOST_TIME := 0.28
const POP_TIME := 0.22


## Call BEFORE applying the move: remembers the tiles that are about to disappear.
func snapshot_removed(cells: Array) -> Array:
	var out := []
	for c in cells:
		out.append({"cell": c, "tile": board.get_tile(c).clone()})
	return out


## delays: optional per-tile start delay in seconds (same order as snap). Before its turn a tile stays visible.
func play_removal(snap: Array, delays: Array = []) -> void:
	for i in snap.size():
		var g: Dictionary = snap[i]
		var d: float = delays[i] if i < delays.size() else 0.0
		_ghosts.append({"pos": cell_center(g["cell"]), "tile": g["tile"], "t": -d})
		_pop_in[g["cell"]] = -d
	set_process(true)


## A tile that was just put on the board (bomb tool) grows in like a refilled one.
func pop_cell(c: Vector2i) -> void:
	_pop_in[c] = 0.0
	set_process(true)


func _process(delta: float) -> void:
	var alive := false
	for g in _ghosts:
		g["t"] += delta
	_ghosts = _ghosts.filter(func(g): return g["t"] < GHOST_TIME)
	for k in _pop_in.keys():
		_pop_in[k] += delta
		if _pop_in[k] >= POP_TIME + GHOST_TIME * 0.5:
			_pop_in.erase(k)
	if not _wiggle.is_empty():
		_wiggle["t"] += delta
		if _wiggle["t"] >= WIGGLE_LEN:
			_wiggle = {}
	_clock += delta
	var busy := not _wiggle.is_empty() or not _ghosts.is_empty() or not _pop_in.is_empty()
	alive = busy or (not path.is_empty() and not reduced) or not hint_path.is_empty()
	_lite_acc += delta
	if needs_full_rate(busy, _lite_acc):
		_lite_acc = 0.0
		queue_redraw()
	if not alive:
		set_process(false)



const LITE_STEP := 0.033
var _lite_acc := 0.0


## Full-rate redraw only while tiles animate; the candidate pulse alone is redrawn at about 30 fps (a whole-board redraw is the costly part).
static func needs_full_rate(busy: bool, since_last: float) -> bool:
	return busy or since_last >= LITE_STEP


var _wiggle := {}            # {"cell": Vector2i, "t": float}: one tile now and then jiggles like jelly
var _wiggle_timer: Timer
const WIGGLE_LEN := 0.7


func _ready() -> void:
	set_process(false)
	_wiggle_timer = Timer.new()
	_wiggle_timer.one_shot = true
	_wiggle_timer.timeout.connect(_start_wiggle)
	add_child(_wiggle_timer)
	_wiggle_timer.start(randf_range(3.0, 5.0))


func _start_wiggle() -> void:
	_wiggle_timer.start(randf_range(3.5, 6.0))
	if reduced or EffectsPref.reduced or board == null or not path.is_empty() or not _ghosts.is_empty() or not _pop_in.is_empty():
		return
	var cells: Array[Vector2i] = []
	for y in board.height:
		for x in board.width:
			if board.get_tile(Vector2i(x, y)).type != Tile.Type.EMPTY:
				cells.append(Vector2i(x, y))
	if cells.is_empty():
		return
	_wiggle = {"cell": cells[randi() % cells.size()], "t": 0.0}
	set_process(true)


## Jelly squash of a wiggling tile: (width factor, height factor) at `t` seconds.
static func wiggle_factors(t: float) -> Vector2:
	var k := clampf(t / WIGGLE_LEN, 0.0, 1.0)
	var a := sin(k * TAU * 2.0) * (1.0 - k) * 0.11
	return Vector2(1.0 + a, 1.0 - a * 0.8)


func setup(p_board: Board, p_origin: Vector2, available_width: float) -> void:
	board = p_board
	origin = p_origin
	pad = 14.0
	cell = clampf(floorf((available_width - pad * 2.0) / board.width), MIN_CELL, 124.0)
	cell_h = floorf(cell * CELL_H_RATIO)
	if _back == null:
		_back = _Back.new()
		_back.view = self
		_back.show_behind_parent = true
		add_child(_back)
	_back.queue_redraw()
	_bake.clear()
	queue_redraw()


## Shows butterflies on the cells of `p_marks` (kept in step with the session: it is the same dictionary).
func show_marks(p_marks: Dictionary) -> void:
	marks = p_marks
	if mark_layer == null and not marks.is_empty():
		mark_layer = ButterflyMarks.new()
		mark_layer.view = self
		add_child(mark_layer)


## Covers the cells of `dark` with night; flowers sleep on the cells of `buds`.
func show_night(dark: Dictionary, buds: Dictionary) -> void:
	night = NightLayer.new()
	night.view = self
	night.dark = dark.duplicate()
	night.buds = buds.duplicate()
	add_child(night)


func show_seeds(seeds: Dictionary) -> void:
	seed_layer = SeedLayer.new()
	seed_layer.setup(self, seeds)
	add_child(seed_layer)


func panel_size() -> Vector2:
	return Vector2(board.width * cell + pad * 2.0, board.height * cell_h + pad * 2.0)


func cell_center(p: Vector2i) -> Vector2:
	return origin + Vector2(pad + (p.x + 0.5) * cell, pad + (p.y + 0.5) * cell_h)


## Screen point to cell, or (-1,-1). Uses a slightly shrunken hit area so diagonal drags do not skip cells.
func point_to_cell(pt: Vector2) -> Vector2i:
	var local := pt - origin - Vector2(pad, pad)
	var cx := int(floorf(local.x / cell))
	var cy := int(floorf(local.y / cell_h))
	var p := Vector2i(cx, cy)
	if board == null or not board.in_bounds(p):
		return Vector2i(-1, -1)
	var off := local - Vector2((cx + 0.5) * cell, (cy + 0.5) * cell_h)
	if absf(off.x) > cell * 0.42 or absf(off.y) > cell_h * 0.42:
		return Vector2i(-1, -1)
	return p


func set_hint_path(p: Array[Vector2i]) -> void:
	hint_path = p
	if not p.is_empty():
		set_process(true)
	queue_redraw()


func set_path(p: Array[Vector2i]) -> void:
	path = p
	if seed_layer != null:   # its badges show what this path will do
		seed_layer.queue_redraw()
	_next.clear()
	if not path.is_empty() and board != null:
		var last: Vector2i = path[path.size() - 1]
		for n in PathRules.next_candidates(board, last):
			if path.has(n) or board.get_tile(n).type == Tile.Type.EMPTY:
				continue
			var trial: Array = path.duplicate()
			trial.append(n)
			if PathRules.validate_path(board, trial, false) == PathRules.Result.VALID:
				_next[n] = true
		if not reduced:
			set_process(true)
	queue_redraw()


## The board frame, panel and wells never change while a stage is played: they live in their own canvas item that is
## recorded once (setup), so the per-frame tile redraw does not re-record ~100 static shapes.
class _Back extends Node2D:
	var view: BoardView

	func _draw() -> void:
		if view != null and view.board != null:
			view._draw_back()


var _back: _Back
var _drawing_back := false


## Canvas item the static frame helpers draw on: the back layer while it is being recorded, otherwise the view itself.
func _ci() -> CanvasItem:
	return _back if _drawing_back and _back != null else self


func _draw_back() -> void:
	_drawing_back = true
	var ps := panel_size()
	var art := _has_corner_art()
	if art:
		var fr := frame_rect()
		_rounded(Rect2(fr.position + Vector2(-2, 5), fr.size + Vector2(4, 4)), 16.0, Color(0, 0, 0, 0.22))
		_rounded(fr.grow(-6.0), 14.0, Color("9A7448"))   # the wood shows through the transparent middle of the picture
		_draw_frame_art()
	else:
		_rounded(Rect2(origin + Vector2(-8, 6), ps + Vector2(16, 16)), 32.0, Color(0, 0, 0, 0.25))
		_draw_wood_frame(ps)
	_rounded(Rect2(origin, ps), 22.0, Color("9A7448") if ArtLib.has("tile_c0") else Palette.SOIL)
	if not art:
		_draw_frame(ps)
	_draw_inner_shadow(ps)
	for y in board.height:
		for x in board.width:
			var c := cell_center(Vector2i(x, y))
			var g := cell * GAP_K
			_rounded(Rect2(c - Vector2(cell - g, cell_h - g) * 0.5 + Vector2(3, 3), Vector2(cell - g, cell_h - g) - Vector2(6, 6)), cell * 0.26, Palette.PANEL_WELL)
	_drawing_back = false


func _draw() -> void:
	if board == null:
		return
	var on_path := {}
	for p in path:
		on_path[p] = true
	for y in board.height:
		for x in board.width:
			var p := Vector2i(x, y)
			var t := board.get_tile(p)
			var scale := 1.0
			var alpha := 1.0
			if _pop_in.has(p):
				var k := clampf((_pop_in[p] - GHOST_TIME * 0.5) / POP_TIME, 0.0, 1.0)
				scale = 0.2 + 0.8 * (1.0 - pow(1.0 - k, 3.0)) if _pop_in[p] > GHOST_TIME * 0.5 else 0.0
			elif on_path.has(p):
				scale = 1.1
			elif not path.is_empty():
				if _next.has(p):   # the tiles the finger may go to next stay bright and breathe a little
					scale = 1.0 if reduced else 1.0 + 0.035 * sin(_clock * 7.0)
				else:
					scale = 0.92
					alpha = 0.86
			TileArt.y_stretch = _y_stretch()
			var tex: Texture2D = null if on_path.has(p) else _baked(t)
			if tex != null:   # one textured quad instead of ~15 primitives
				var side := _bake_side() * scale
				var dims := Vector2(side, side)
				if not _wiggle.is_empty() and _wiggle["cell"] == p:
					dims *= wiggle_factors(_wiggle["t"])
				draw_texture_rect(tex, Rect2(cell_center(p) - dims * 0.5, dims), false, Color(1, 1, 1, alpha))
			else:
				TileArt.draw_tile(self, cell_center(p), cell * (1.0 - GAP_K), t, {"scale": scale, "alpha": alpha, "selected": on_path.has(p)})
	_draw_corner_art()
	for g in _ghosts:
		var k: float = maxf(0.0, g["t"]) / GHOST_TIME
		TileArt.draw_tile(self, g["pos"], cell * (1.0 - GAP_K), g["tile"], {"scale": 1.0 + 0.25 * k, "alpha": 1.0 - k, "shadow": false})
	TileArt.y_stretch = 1.0
	_draw_hint_path()
	_draw_path()
	for h in hint_cells:
		draw_arc(cell_center(h), cell * 0.5, 0.0, TAU, 28, Color(1, 1, 1, 0.9), 4.0, true)


## Hint: a pulsing gold trail with numbered steps, drawn under the player's own path.
func _draw_hint_path() -> void:
	if hint_path.size() < 2:
		return
	var pulse := 0.75 + 0.25 * sin(_clock * 6.0)
	var pts := PackedVector2Array()
	for p in hint_path:
		pts.append(cell_center(p))
	var gold := Color("FFD54A", pulse)
	_stroke(pts, cell * 0.2 + 10.0, Color(TileArt.ITEM_OUTLINE, 0.85 * pulse))
	_stroke(pts, cell * 0.2, gold)
	var font := UIKit.font()
	for i in pts.size():
		draw_circle(pts[i], cell * 0.15, Color(TileArt.ITEM_OUTLINE, pulse))
		draw_circle(pts[i], cell * 0.125, Color.WHITE)
		var txt := str(i + 1)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		draw_string(font, pts[i] + Vector2(-w * 0.5, 9.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, TileArt.ITEM_OUTLINE)


func _path_color() -> Color:
	var id := PathRules.resolve_path_color(board, path) if board != null else -1
	return Palette.tile_color(id) if id >= 0 else Palette.PAPER


## Thick ribbon: dark-brown outline, white halo, tile-coloured core. Readable on every tile colour and the wood frame.
func _draw_path() -> void:
	if path.size() < 1:
		return
	var w := cell * 0.17
	var core := _path_color()
	if path.size() >= 2:
		var run := PackedVector2Array([cell_center(path[0])])
		for i in range(1, path.size()):
			var q := cell_center(path[i])
			if is_jump_segment(path[i - 1], path[i]):   # jump: dotted arc over the skipped tile, not a line through it
				_stroke_run(run, w, core)
				_draw_jump_arc(cell_center(path[i - 1]), q, core)
				run = PackedVector2Array([q])
			else:
				run.append(q)
		_stroke_run(run, w, core)
	var s0 := cell_center(path[0])   # start: ring
	draw_circle(s0, cell * 0.17, TileArt.ITEM_OUTLINE)
	draw_circle(s0, cell * 0.14, Color.WHITE)
	draw_circle(s0, cell * 0.075, core)
	var last := cell_center(path[path.size() - 1])   # end: bigger solid dot, the finger tip
	draw_circle(last, cell * 0.2, TileArt.ITEM_OUTLINE)
	draw_circle(last, cell * 0.17, Color.WHITE)
	draw_circle(last, cell * 0.11, core)


## True when two consecutive path cells are two apart in one direction (a jump tile skipping the cell between).
static func is_jump_segment(a: Vector2i, b: Vector2i) -> bool:
	return (absi(a.x - b.x) == 2 and a.y == b.y) or (absi(a.y - b.y) == 2 and a.x == b.x)


func _stroke_run(pts: PackedVector2Array, w: float, core: Color) -> void:
	if pts.size() < 2:
		return
	_stroke(pts, w + 12.0, Color(TileArt.ITEM_OUTLINE, 0.9))
	_stroke(pts, w + 3.0, Color.WHITE)
	_stroke(pts, w * 0.5, core)


func _draw_jump_arc(a: Vector2, b: Vector2, core: Color) -> void:
	var d := b - a
	var n := Vector2(-d.y, d.x).normalized()
	var lift := minf(d.length() * 0.28, cell * 0.5)
	var dots := 9
	for i in range(dots + 1):
		var t := float(i) / dots
		var pt := a.lerp(b, t) + n * sin(t * PI) * -lift
		var r := cell * 0.065
		draw_circle(pt, r + 4.0, Color(TileArt.ITEM_OUTLINE, 0.9))
		draw_circle(pt, r + 1.5, Color.WHITE)
		draw_circle(pt, r * 0.6, core)


func _stroke(pts: PackedVector2Array, width: float, col: Color) -> void:
	draw_polyline(pts, col, width, true)
	for q in pts:
		draw_circle(q, width * 0.5, col)


func _rounded(r: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	_ci().draw_style_box(sb, r)


func _leaf_at(pos: Vector2, angle: float, len: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var a := float(i) / 8.0
		pts.append(Vector2(sin(PI * a) * len * 0.3, -a * len))
	for i in range(8, -1, -1):
		var a := float(i) / 8.0
		pts.append(Vector2(-sin(PI * a) * len * 0.3, -a * len))
	var xf := Transform2D(angle, pos)
	var out := PackedVector2Array()
	for p in pts:
		out.append(xf * p)
	_ci().draw_colored_polygon(out, col)


## Vines, leaves and little blossoms around the board, so it reads as a garden bed.
func _draw_frame(ps: Vector2) -> void:
	var greens := [Color("3FA05A"), Color("57B86A"), Color("2F7A4B")]
	var corners := [[origin, 1.0, 1.0], [origin + Vector2(ps.x, 0), -1.0, 1.0], [origin + Vector2(0, ps.y), 1.0, -1.0], [origin + ps, -1.0, -1.0]]
	var k := 0
	for c in corners:
		var pos: Vector2 = c[0]
		var sx: float = c[1]
		var sy: float = c[2]
		for j in 3:
			var ang := (-0.4 + j * 0.9) * sx * sy + (PI if sy > 0 else 0.0) * 0.0
			var dir := Vector2(sx * (0.3 + j * 0.45), sy * (1.0 - j * 0.3)).normalized()
			_leaf_at(pos + dir * 6.0, dir.angle() + PI / 2.0, 46.0 - j * 6.0, greens[(j + k) % 3])
		k += 1
	# Blossoms on the two top corners
	for p in [origin + Vector2(22, 4), origin + Vector2(ps.x - 22, 4), origin + Vector2(ps.x * 0.5, -2)]:
		for i in 5:
			var a := TAU * i / 5.0
			_ci().draw_circle(p + Vector2(cos(a), sin(a)) * 9.0, 7.0, Palette.ACCENT)
		_ci().draw_circle(p, 5.0, Color("FFD35A"))


## Dry-stone border like the concept art: alternating light/dark blocks with seams.
func _draw_stone_ring(ps: Vector2) -> void:
	var t := 16.0   # ring thickness
	var outer := Rect2(origin - Vector2(t, t), ps + Vector2(t, t) * 2.0)
	_rounded(outer, 34.0, Palette.STONE_DARK)
	var n_h := maxi(2, int(round(outer.size.x / 74.0)))
	var n_v := maxi(2, int(round(outer.size.y / 74.0)))
	for i in n_h:
		var w := outer.size.x / n_h
		var col := Palette.STONE if i % 2 == 0 else Palette.STONE_LIGHT
		_rounded(Rect2(outer.position + Vector2(i * w + 2, 1), Vector2(w - 4, t - 2)), 7.0, col)
		_rounded(Rect2(outer.position + Vector2(i * w + 2, outer.size.y - t + 1), Vector2(w - 4, t - 2)), 7.0, Palette.STONE_LIGHT if i % 2 == 0 else Palette.STONE)
	for j in n_v:
		var h := outer.size.y / n_v
		var col := Palette.STONE_LIGHT if j % 2 == 0 else Palette.STONE
		_rounded(Rect2(outer.position + Vector2(1, j * h + 2), Vector2(t - 2, h - 4)), 7.0, col)
		_rounded(Rect2(outer.position + Vector2(outer.size.x - t + 1, j * h + 2), Vector2(t - 2, h - 4)), 7.0, Palette.STONE if j % 2 == 0 else Palette.STONE_LIGHT)


## Bright honey-wood board frame: dark outline, warm honey body, light top bevel, shaded bottom, wood grain and corner rosettes.
const FRAME_T := 26.0     # frame thickness left/right
const FRAME_T_V := 52.0   # top/bottom: twice the sides
const HONEY_OUTLINE := Color("5E3B1C")   # same warm brown wood as the popup panels
const HONEY := Color("A86F3C")
const HONEY_LIGHT := Color("CC9660")
const HONEY_DARK := Color("85532B")

## The board wears the popup card's frame (see FrameArt).
func _has_corner_art() -> bool:
	return FrameArt.available()


## Outer edge of the wooden bars.
func frame_rect() -> Rect2:
	return FrameArt.outer_for(Rect2(origin, panel_size()))


func _draw_frame_art() -> void:
	FrameArt.draw_bars(_ci(), frame_rect())


## Corners are drawn again above the tiles, so the flowers and leaves that hang over the board are not hidden by them.
func _draw_corner_art() -> void:
	if _has_corner_art():
		FrameArt.draw_corners(_ci(), frame_rect())


## Soft shade along the inside edges so the board looks sunk into the frame.
func _draw_inner_shadow(ps: Vector2) -> void:
	for i in 7:
		var a := 0.085 * float(7 - i) / 7.0
		var r := Rect2(origin + Vector2(i * 2.0, i * 2.0), ps - Vector2(i * 4.0, i * 4.0))
		_ci().draw_rect(r, Color(0.20, 0.10, 0.02, a), false, 2.0)


func _draw_wood_frame(ps: Vector2) -> void:
	var tx := FRAME_T
	var ty := FRAME_T_V
	var outer := Rect2(origin - Vector2(tx, ty), ps + Vector2(tx, ty) * 2.0)
	_rounded(outer, 30.0, HONEY_OUTLINE)
	_rounded(outer.grow(-2.0), 28.0, HONEY_DARK)                                 # shaded lower body
	_rounded(Rect2(outer.position + Vector2(2, 2), outer.size - Vector2(4, 7)), 28.0, HONEY)   # main body
	_rounded(Rect2(outer.position + Vector2(5, 4), Vector2(outer.size.x - 10, ty * 0.3)), 8.0, Color(HONEY_LIGHT, 0.85))   # top bevel light
	_rounded(Rect2(outer.position + Vector2(4, 5), Vector2(tx * 0.3, outer.size.y - 18)), 8.0, Color(HONEY_LIGHT, 0.45))    # left bevel light
	# wood grain: short soft lines along the four sides
	var gc := Color(HONEY_OUTLINE, 0.22)
	var n_h := maxi(2, int(round(outer.size.x / 110.0)))
	for i in n_h:
		var x := outer.position.x + 40.0 + (outer.size.x - 80.0) * (i + 0.5) / n_h
		_ci().draw_line(Vector2(x - 22, outer.position.y + ty * 0.62), Vector2(x + 22, outer.position.y + ty * 0.62), gc, 2.0, true)
		_ci().draw_line(Vector2(x - 14, outer.end.y - ty * 0.45), Vector2(x + 14, outer.end.y - ty * 0.45), gc, 2.0, true)
	var n_v := maxi(2, int(round(outer.size.y / 110.0)))
	for j in n_v:
		var y := outer.position.y + 40.0 + (outer.size.y - 80.0) * (j + 0.5) / n_v
		_ci().draw_line(Vector2(outer.position.x + tx * 0.62, y - 16), Vector2(outer.position.x + tx * 0.62, y + 16), gc, 2.0, true)
		_ci().draw_line(Vector2(outer.end.x - tx * 0.5, y - 16), Vector2(outer.end.x - tx * 0.5, y + 16), gc, 2.0, true)
	# inner lip so the frame reads as raised above the board
	_rounded(Rect2(origin - Vector2(3, 3), ps + Vector2(6, 6)), 24.0, Color(HONEY_OUTLINE, 0.9))
	# corner rosettes (the vine corner art carries its own brackets)
	for p in ([outer.position + Vector2(20, ty * 0.55), outer.position + Vector2(outer.size.x - 20, ty * 0.55), outer.position + Vector2(20, outer.size.y - ty * 0.55), outer.end - Vector2(20, ty * 0.55)]):
		_ci().draw_circle(p, 17.0, HONEY_OUTLINE)
		_ci().draw_circle(p, 14.5, HONEY_LIGHT)
		_ci().draw_circle(p + Vector2(1, 1.5), 8.0, HONEY_DARK)
		_ci().draw_circle(p + Vector2(-1, -1), 3.0, Color("FFF3D6"))


# --- Baked tiles -------------------------------------------------------------------------------------------------
# Each distinct tile look (type, colour, obstacle, depth setting) is drawn once into a small SubViewport and then reused
# as a single textured quad. The tile art code stays the only source of the look; this only caches its result.

const BAKE_SS := 2.0        # supersampling: sharp up to a 2x denser screen
const BAKE_PAD := 1.3       # texture side = tile width x this (room for the shadow and the lift)
var _bake: Dictionary = {}  # key -> {"vp": SubViewport, "ready_ms": int}


func _y_stretch() -> float:
	return (cell_h - cell * GAP_K) / (cell * (1.0 - GAP_K))


func _bake_side() -> float:
	return cell * (1.0 - GAP_K) * BAKE_PAD


class _BakeNode extends Node2D:
	var tile: Tile
	var cell_px := 100.0
	var stretch := 1.0
	var side := 100.0

	func _draw() -> void:
		var old := TileArt.y_stretch
		TileArt.y_stretch = stretch
		TileArt.draw_tile(self, Vector2(side, side) * 0.5, cell_px, tile, {})
		TileArt.y_stretch = old


## The baked texture for this tile look, or null while it is still being rendered (or when it cannot be baked).
func _baked(t: Tile) -> Texture2D:
	if not is_inside_tree() or t.type == Tile.Type.EMPTY:
		return null
	var key := "%d_%d_%d_%d_%d_%d_%d_%d" % [t.type, t.color_id, t.obstacle, t.durability, t.portal_pair, TileArt.depth, TileArt.style, int(cell_h)]
	if _bake.has(key):
		var e: Dictionary = _bake[key]
		return e["vp"].get_texture() if Time.get_ticks_msec() >= int(e["ready_ms"]) else null
	var px := int(ceil(_bake_side() * BAKE_SS))
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var n := _BakeNode.new()
	n.tile = t.clone()
	n.cell_px = cell * (1.0 - GAP_K) * BAKE_SS
	n.stretch = _y_stretch()
	n.side = float(px)
	vp.add_child(n)
	add_child(vp)
	_bake[key] = {"vp": vp, "ready_ms": Time.get_ticks_msec() + 120}
	get_tree().create_timer(0.16).timeout.connect(queue_redraw)
	return null
