class_name Availability
extends RefCounted

enum Outcome { HAD_MOVE, REFRESHED_WITH_MOVE, REFRESHED_NO_MOVE }


## Early-exit DFS bounded to MIN_PATH_LENGTH; every candidate is judged by PathRules.validate_path.
static func has_any_valid_path(board: Board) -> bool:
	for y in board.height:
		for x in board.width:
			var path: Array = [Vector2i(x, y)]
			if PathRules.validate_path(board, path, false) != PathRules.Result.VALID:
				continue
			if _extend(board, path):
				return true
	return false


static func _extend(board: Board, path: Array) -> bool:
	if path.size() == PathRules.MIN_PATH_LENGTH:
		return true
	for n in PathRules.next_candidates(board, path[path.size() - 1]):
		path.append(n)
		var ok := PathRules.validate_path(board, path, false) == PathRules.Result.VALID and _extend(board, path)
		path.pop_back()
		if ok:
			return true
	return false


## If no move exists, shuffle plain arrows ONCE (obstacle-free ARROW tiles only).
static func check_and_soft_refresh(board: Board, rng: RandomNumberGenerator) -> int:
	if has_any_valid_path(board):
		return Outcome.HAD_MOVE
	var cells: Array[Vector2i] = []
	var tiles: Array = []
	for y in board.height:
		for x in board.width:
			var p := Vector2i(x, y)
			var t := board.get_tile(p)
			if t.type == Tile.Type.ARROW and t.obstacle == Tile.Obstacle.NONE and not board.is_dark(p):
				cells.append(p)
				tiles.append(t)
	for i in range(tiles.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = tiles[i]
		tiles[i] = tiles[j]
		tiles[j] = tmp
	for i in cells.size():
		board.set_tile(cells[i], tiles[i])
	if not board.dark.is_empty() and not has_any_valid_path(board):   # a small lit patch can lack three of a kind however it is mixed
		_grant_move(board, cells)
	return Outcome.REFRESHED_WITH_MOVE if has_any_valid_path(board) else Outcome.REFRESHED_NO_MOVE


## Gives three connected lit cells the same colour, so the light can always grow.
static func _grant_move(board: Board, cells: Array[Vector2i]) -> void:
	for a in cells:
		for d in PathRules.DIRS4:
			for e in PathRules.DIRS4:
				var b := a + d
				var c := b + e
				if c != a and cells.has(b) and cells.has(c):
					var col := board.get_tile(a).color_id
					board.set_tile(b, Tile.arrow(col))
					board.set_tile(c, Tile.arrow(col))
					return
