class_name GreedyBot
extends RefCounted
## Cheap heuristic player used to estimate level difficulty. A human is expected to do better [추정].

const MAX_LEN := 6


static func choose_path(session: PuzzleSession, rng: RandomNumberGenerator, budget: int = 150) -> Array:
	var board := session.board
	var starts: Array[Vector2i] = []
	for y in board.height:
		for x in board.width:
			starts.append(Vector2i(x, y))
	for i in range(starts.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := starts[i]
		starts[i] = starts[j]
		starts[j] = tmp
	var st := {"best": [], "best_score": -INF, "nodes": 0, "budget": budget}
	for s in starts:
		if st["nodes"] >= budget:
			break
		var path: Array = [s]
		if PathRules.validate_path(board, path, false) != PathRules.Result.VALID:
			continue
		_dfs(session, path, st)
	return st["best"]


static func _dfs(session: PuzzleSession, path: Array, st: Dictionary) -> void:
	for n in PathRules.next_candidates(session.board, path[path.size() - 1]):
		if st["nodes"] >= st["budget"]:
			return
		st["nodes"] += 1
		path.append(n)
		if PathRules.validate_path(session.board, path, false) == PathRules.Result.VALID:
			if path.size() >= PathRules.MIN_PATH_LENGTH:
				var sc := _score(session, path)
				if sc > st["best_score"]:
					st["best_score"] = sc
					st["best"] = path.duplicate()
			if path.size() < MAX_LEN:
				_dfs(session, path, st)
		path.pop_back()


static func _score(session: PuzzleSession, path: Array) -> float:
	var s := path.size() * 0.5
	var hits := 0
	for p: Vector2i in path:
		var t := session.board.get_tile(p)
		if t.type == Tile.Type.BOMB:
			s += 3.0
		elif t.type == Tile.Type.RAINBOW:
			s += 2.0
		if t.type == Tile.Type.ARROW and t.color_id == session.objective.target_color:
			hits += 1
	if session.objective.type == PuzzleSession.ObjectiveType.COLLECT_COLOR:
		s += hits * 2.0
	elif session.objective.type == PuzzleSession.ObjectiveType.VISIT:
		for p: Vector2i in path:
			if session.marks.has(p):
				s += 12.0
			else:   # like a person: when a butterfly cannot be reached yet, change the tiles around it
				for d in PathRules.DIRS4:
					s += 1.5 if session.marks.has(p + d) else 0.0
	elif session.objective.type == PuzzleSession.ObjectiveType.LIGHT:
		s += Moonlight.value(session.board, session.marks, path)
	elif session.objective.type == PuzzleSession.ObjectiveType.GROW:
		s += SeedCare.value(session.board, path)
	return s


## Plays one full game. Returns true if the objective was reached.
static func play(session: PuzzleSession, rng: RandomNumberGenerator) -> bool:
	while session.state == PuzzleSession.State.IN_PROGRESS:
		var path := choose_path(session, rng, 600 if not session.marks.is_empty() or not session.board.seeds.is_empty() else 150)
		if path.is_empty():
			return false
		session.try_apply_path(path)
	return session.state == PuzzleSession.State.CLEARED


static func win_rate(level: LevelDef, seeds: int, base_seed: int) -> float:
	var wins := 0
	for i in seeds:
		var rng := RandomNumberGenerator.new()
		rng.seed = base_seed + i
		if play(level.new_session(rng), rng):
			wins += 1
	return float(wins) / float(seeds)
