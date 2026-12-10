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
