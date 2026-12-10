class_name Hint
extends RefCounted
## Finds one valid path to show as a hint. Pure function of the board: owns no state, never changes the board.
## Preference: a path that completes the bonus mission shape (when asked), otherwise the longest path found.

const MAX_DEPTH := 8       # longer paths are not worth showing and make the search explode
const NODE_BUDGET := 20000 # hard cap so a hint can never stall a low-end phone

var _board: Board
var _want_shape: int
var _best: Array[Vector2i] = []
var _shape_hit: Array[Vector2i] = []
var _nodes := 0


## Returns [] when no valid path (>= 3 cells) exists. mission_shape: Shapes.Kind.NONE to ignore the mission.
static func find(board: Board, mission_shape: int = Shapes.Kind.NONE) -> Array[Vector2i]:
	var h := Hint.new()
	h._board = board
	h._want_shape = mission_shape
	for y in board.height:
		for x in board.width:
			if not h._shape_hit.is_empty():
				break
			var start := Vector2i(x, y)
			if PathRules.validate_path(board, [start], false) == PathRules.Result.VALID:
				h._extend([start] as Array[Vector2i])
	return h._shape_hit if not h._shape_hit.is_empty() else h._best


func _extend(path: Array[Vector2i]) -> void:
	_nodes += 1
	if _nodes > NODE_BUDGET or not _shape_hit.is_empty():
		return
	if path.size() >= PathRules.MIN_PATH_LENGTH:
		if _want_shape != Shapes.Kind.NONE and Shapes.detect(path) == _want_shape:
			_shape_hit = path.duplicate()
			return
		if path.size() > _best.size():
			_best = path.duplicate()
	if path.size() >= MAX_DEPTH:
		return
	for n in PathRules.next_candidates(_board, path[path.size() - 1]):
		if path.has(n):
			continue
		var trial: Array[Vector2i] = path.duplicate()
		trial.append(n)
		if PathRules.validate_path(_board, trial, false) == PathRules.Result.VALID:
			_extend(trial)
