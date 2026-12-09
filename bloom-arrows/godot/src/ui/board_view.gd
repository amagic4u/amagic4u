class_name BoardView
extends Node2D
## Renders a Board and the in-progress path. Pure view: owns no rules.

const MIN_CELL := 96.0

var board: Board
var path: Array[Vector2i] = []
var origin := Vector2.ZERO   # top-left of the board panel
var cell := 104.0
var pad := 14.0
var hint_cells: Array[Vector2i] = []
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


func play_removal(snap: Array) -> void:
	for g in snap:
		_ghosts.append({"pos": cell_center(g["cell"]), "tile": g["tile"], "t": 0.0})
		_pop_in[g["cell"]] = 0.0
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
	alive = not _ghosts.is_empty() or not _pop_in.is_empty()
	queue_redraw()
	if not alive:
		set_process(false)



func _ready() -> void:
	set_process(false)


func setup(p_board: Board, p_origin: Vector2, available_width: float) -> void:
	board = p_board
	origin = p_origin
	pad = 14.0
	cell = clampf(floorf((available_width - pad * 2.0) / board.width), MIN_CELL, 124.0)
	queue_redraw()


func panel_size() -> Vector2:
	return Vector2(board.width * cell + pad * 2.0, board.height * cell + pad * 2.0)


func cell_center(p: Vector2i) -> Vector2:
	return origin + Vector2(pad + (p.x + 0.5) * cell, pad + (p.y + 0.5) * cell)


## Screen point to cell, or (-1,-1). Uses a slightly shrunken hit area so diagonal drags do not skip cells.
func point_to_cell(pt: Vector2) -> Vector2i:
	var local := pt - origin - Vector2(pad, pad)
	var cx := int(floorf(local.x / cell))
	var cy := int(floorf(local.y / cell))
	var p := Vector2i(cx, cy)
	if board == null or not board.in_bounds(p):
		return Vector2i(-1, -1)
	var off := local - Vector2((cx + 0.5) * cell, (cy + 0.5) * cell)
	if absf(off.x) > cell * 0.42 or absf(off.y) > cell * 0.42:
		return Vector2i(-1, -1)
	return p


func set_path(p: Array[Vector2i]) -> void:
	path = p
	queue_redraw()


func _draw() -> void:
	if board == null:
		return
	var ps := panel_size()
	_rounded(Rect2(origin + Vector2(0, 8), ps), 28.0, Color(0, 0, 0, 0.22))
	_rounded(Rect2(origin, ps), 28.0, Palette.PANEL)
	for y in board.height:
		for x in board.width:
			var c := cell_center(Vector2i(x, y))
			_rounded(Rect2(c - Vector2(cell, cell) * 0.46, Vector2(cell, cell) * 0.92), cell * 0.18, Palette.PANEL_WELL)
	var on_path := {}
	for p in path:
		on_path[p] = true
	for y in board.height:
		for x in board.width:
			var p := Vector2i(x, y)
			var t := board.get_tile(p)
			var scale := 1.0
			if _pop_in.has(p):
				var k := clampf((_pop_in[p] - GHOST_TIME * 0.5) / POP_TIME, 0.0, 1.0)
				scale = 0.2 + 0.8 * (1.0 - pow(1.0 - k, 3.0)) if _pop_in[p] > GHOST_TIME * 0.5 else 0.0
			elif on_path.has(p):
				scale = 1.08
			elif not path.is_empty():
				scale = 0.94
			TileArt.draw_tile(self, cell_center(p), cell * 0.94, t, {"scale": scale, "selected": on_path.has(p)})
	for g in _ghosts:
		var k: float = g["t"] / GHOST_TIME
		TileArt.draw_tile(self, g["pos"], cell * 0.94, g["tile"], {"scale": 1.0 + 0.25 * k, "alpha": 1.0 - k, "shadow": false})
	_draw_path()
	for h in hint_cells:
		draw_arc(cell_center(h), cell * 0.5, 0.0, TAU, 28, Color(1, 1, 1, 0.9), 4.0, true)


func _draw_path() -> void:
	if path.size() < 1:
		return
	var w := cell * 0.11
	if path.size() >= 2:
		var pts := PackedVector2Array()
		for p in path:
			pts.append(cell_center(p))
		draw_polyline(pts, Color(Palette.INK, 0.85), w + 7.0, true)
		for q in pts:
			draw_circle(q, (w + 7.0) * 0.5, Color(Palette.INK, 0.85))
		draw_polyline(pts, Palette.PAPER, w, true)
		for q in pts:
			draw_circle(q, w * 0.5, Palette.PAPER)
	var s0 := cell_center(path[0])
	draw_circle(s0, cell * 0.11, Palette.INK)
	draw_circle(s0, cell * 0.075, Palette.PAPER)
	var last := cell_center(path[path.size() - 1])
	draw_circle(last, cell * 0.13, Palette.INK)
	draw_circle(last, cell * 0.095, Palette.PAPER)


func _rounded(r: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	draw_style_box(sb, r)
