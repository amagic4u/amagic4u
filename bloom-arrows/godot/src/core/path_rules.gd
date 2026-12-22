class_name PathRules
extends RefCounted
## Pure rules: path validation and effect resolution. No scene/engine state.

enum Result { VALID, EMPTY, TOO_SHORT, OUT_OF_BOUNDS, EMPTY_TILE, REVISIT, NOT_CONNECTED, COLOR_MISMATCH, THORN_BLOCKED, DARK }

const MIN_PATH_LENGTH := 3
const DIRS4: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## Arrow tiles constrain colour, Rainbow is a wildcard, other specials are colourless connectors.
static func resolve_path_color(board: Board, path: Array) -> int:
	for p: Vector2i in path:
		if not board.in_bounds(p):
			continue
		var t := board.get_tile(p)
		if t.type == Tile.Type.ARROW:
			return t.color_id
	return -1


## Cells reachable in ONE step from cur (shared by the validator and the availability checker).
static func next_candidates(board: Board, cur: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var t := board.get_tile(cur)
	for d in DIRS4:
		var n := cur + d
		if board.in_bounds(n):
			out.append(n)
		if t.type == Tile.Type.JUMP:
			var j := cur + d * 2
			if board.in_bounds(j):
				out.append(j)
	# The stone-ring tile ("well") never teleports: a long-distance link was too easy to trigger by swiping across the board.
	return out


## A finger sliding from a jump tile J toward the cell two away passes the cell between first, so that middle cell A is already
## on the path. When the path through A cannot take B (two cells from J, same line) but jumping over A can, return the path with
## A replaced by B. Returns [] when no such swap applies (the ordinary move through A stays preferred when it is valid).
static func resolve_jump_overshoot(board: Board, path: Array, b: Vector2i) -> Array:
	if path.size() < 2:
		return []
	var a: Vector2i = path[-1]
	var j: Vector2i = path[-2]
	if board.get_tile(j).type != Tile.Type.JUMP:
		return []
	var d := a - j
	if absi(d.x) + absi(d.y) != 1 or b != j + d * 2 or not board.in_bounds(b):
		return []
	if path.has(b):
		return []
	if validate_path(board, path + [b], false) == Result.VALID:
		return []
	var swapped := path.slice(0, path.size() - 1)
	swapped.append(b)
	if validate_path(board, swapped, false) == Result.VALID:
		return swapped
	return []


static func is_step_allowed(board: Board, from: Vector2i, to: Vector2i) -> bool:
	return to in next_candidates(board, from)


static func validate_path(board: Board, path: Array, require_min_length: bool = true) -> int:
	if path == null or path.is_empty():
		return Result.EMPTY
	var seen := {}
	var color := -1
	for i in path.size():
		var p: Vector2i = path[i]
		if not board.in_bounds(p):
			return Result.OUT_OF_BOUNDS
		if board.is_dark(p):
			return Result.DARK
		var t := board.get_tile(p)
		if t.type == Tile.Type.EMPTY:
			return Result.EMPTY_TILE
		if t.obstacle == Tile.Obstacle.THORN:
			return Result.THORN_BLOCKED
		if seen.has(p):
			return Result.REVISIT
		seen[p] = true
		if i > 0 and not is_step_allowed(board, path[i - 1], p):
			return Result.NOT_CONNECTED
		if t.type == Tile.Type.ARROW:
			if color == -1:
				color = t.color_id
			elif color != t.color_id:
				return Result.COLOR_MISMATCH
	if require_min_length and path.size() < MIN_PATH_LENGTH:
		return Result.TOO_SHORT
	return Result.VALID


static func _removable(t: Tile) -> bool:
	return t.type != Tile.Type.EMPTY and t.type != Tile.Type.PORTAL


static func _mark(board: Board, p: Vector2i, res: EffectResult, ice_seen: Dictionary) -> void:
	var t := board.get_tile(p)
	if not _removable(t) or board.is_dark(p):
		return
	if t.obstacle == Tile.Obstacle.ICE and t.durability > 0:
		if not ice_seen.has(p):
			ice_seen[p] = true
			res.ice_cracked.append(p)
		return
	res.removed[p] = true


## Queue BFS with hard cap W*H*4 iterations. Does NOT mutate the board.
static func resolve_effects(board: Board, path: Array) -> EffectResult:
	var res := EffectResult.new()
	var path_color := resolve_path_color(board, path)
	var queue: Array[Vector2i] = []
	var head := 0
	var processed := {}
	var ice_seen := {}
	var cap := board.width * board.height * 4
	var iter := 0
	for p: Vector2i in path:
		queue.append(p)

	while head < queue.size():
		iter += 1
		if iter > cap:
			res.truncated = true
			break
		var c: Vector2i = queue[head]
		head += 1
		if processed.has(c):
			continue
		processed[c] = true
		var t := board.get_tile(c)
		_mark(board, c, res, ice_seen)
		match t.type:
			Tile.Type.BOMB:
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						var q := Vector2i(c.x + dx, c.y + dy)
						if not board.in_bounds(q) or q == c:
							continue
						_mark(board, q, res, ice_seen)
						if not processed.has(q):
							queue.append(q)
			Tile.Type.RAKE:
				# Sweeps its own row and column. Marks only: other specials in the line are removed, not chained.
				for x in board.width:
					_mark(board, Vector2i(x, c.y), res, ice_seen)
				for y in board.height:
					_mark(board, Vector2i(c.x, y), res, ice_seen)
			Tile.Type.RAINBOW:
				if path_color >= 0:
					for y in board.height:
						for x in board.width:
							var q := Vector2i(x, y)
							var o := board.get_tile(q)
							if o.type == Tile.Type.ARROW and o.color_id == path_color:
								_mark(board, q, res, ice_seen)
								if not processed.has(q):
									queue.append(q)
			Tile.Type.PORTAL:
				# The stone-ring tile is a well: passing through waters the four neighbours, melting one layer of ice.
				for d in DIRS4:
					var q := c + d
					if not board.in_bounds(q) or ice_seen.has(q):
						continue
					var o := board.get_tile(q)
					if o.obstacle == Tile.Obstacle.ICE and o.durability > 0:
						ice_seen[q] = true
						res.ice_cracked.append(q)
			Tile.Type.ROTATE, Tile.Type.COLOR_CHANGE:
				for d in DIRS4:
					var q := c + d
					if not board.in_bounds(q) or board.get_tile(q).type != Tile.Type.ARROW:
						continue
					if t.type == Tile.Type.ROTATE:
						res.rotate_targets.append(q)
					else:
						res.color_change_targets.append(q)

	# Targets destroyed by this very move are no longer targets.
	res.rotate_targets = res.rotate_targets.filter(func(q: Vector2i) -> bool: return not res.removed.has(q))
	res.color_change_targets = res.color_change_targets.filter(func(q: Vector2i) -> bool: return not res.removed.has(q))
	return res
