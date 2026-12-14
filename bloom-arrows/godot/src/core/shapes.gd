class_name Shapes
extends RefCounted
## Bonus-mission shapes, judged from the path's cell positions only (tile types and colours do not matter).
## LINE = 5 cells straight, L = 3 straight then a right-angle turn and 3 straight (corner shared, 5 cells), SQUARE = 4 cells around a 2x2 block.

enum Kind { NONE, LINE, L, SQUARE }

const NAMES := {"line": Kind.LINE, "l": Kind.L, "square": Kind.SQUARE}
const LINE_LENGTH := 5
const L_LENGTH := 5
const SQUARE_LENGTH := 4


static func detect(path: Array) -> int:
	var n := path.size()
	if n != LINE_LENGTH and n != SQUARE_LENGTH:
		return Kind.NONE
	var steps: Array[Vector2i] = []
	for i in range(1, n):
		var d: Vector2i = path[i] - path[i - 1]
		if absi(d.x) + absi(d.y) != 1:
			return Kind.NONE   # jumps and portals never count
		steps.append(d)
	if n == SQUARE_LENGTH:
		var a := steps[0]
		var b := steps[1]
		if _perpendicular(a, b) and steps[2] == -a:
			return Kind.SQUARE
		return Kind.NONE
	if steps[0] == steps[1] and steps[1] == steps[2] and steps[2] == steps[3]:
		return Kind.LINE
	if steps[0] == steps[1] and steps[2] == steps[3] and _perpendicular(steps[1], steps[2]):
		return Kind.L
	return Kind.NONE


## True when the path's cells include the whole shape; extra cells before, after or beside it are fine.
## Judged from cell positions only (order and unit steps do not matter), so a jump or portal inside the path
## cannot create a shape by itself: every cell of the shape must really be part of the path.
static func contains(path: Array, kind: int) -> bool:
	if kind == Kind.NONE or path.size() < SQUARE_LENGTH:
		return false
	var cells := {}
	for c in path:
		cells[c] = true
	for c: Vector2i in cells:
		match kind:
			Kind.SQUARE:
				if cells.has(c + Vector2i(1, 0)) and cells.has(c + Vector2i(0, 1)) and cells.has(c + Vector2i(1, 1)):
					return true
			Kind.LINE:
				if _run(cells, c, Vector2i(1, 0), LINE_LENGTH) or _run(cells, c, Vector2i(0, 1), LINE_LENGTH):
					return true
			Kind.L:
				for a: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0)]:
					for b: Vector2i in [Vector2i(0, 1), Vector2i(0, -1)]:
						if _run(cells, c, a, 3) and _run(cells, c, b, 3):
							return true
	return false


static func _run(cells: Dictionary, start: Vector2i, d: Vector2i, n: int) -> bool:
	for i in n:
		if not cells.has(start + d * i):
			return false
	return true


## Item that spawns on the path's last cell when the shape is completed.
static func reward_tile_type(kind: int) -> int:
	match kind:
		Kind.LINE:
			return Tile.Type.RAKE
		Kind.L:
			return Tile.Type.BOMB
		Kind.SQUARE:
			return Tile.Type.RAINBOW
	return Tile.Type.EMPTY


static func kind_from_name(name: String) -> int:
	return int(NAMES.get(name.to_lower(), Kind.NONE))


static func name_of(kind: int) -> String:
	for k in NAMES:
		if NAMES[k] == kind:
			return k
	return ""


static func _perpendicular(a: Vector2i, b: Vector2i) -> bool:
	return a.x * b.x + a.y * b.y == 0
