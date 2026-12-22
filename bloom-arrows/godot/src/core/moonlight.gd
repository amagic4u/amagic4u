class_name Moonlight
extends RefCounted
## Rule of the "달빛 정원" boards: which cells a path lights, and how useful a path is (shared by the hint and the bot).


## Dark cells this path lights: its own surroundings, one step up, down, left and right.
static func lit_by(board: Board, path: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p: Vector2i in path:
		for d in PathRules.DIRS4:
			var c := p + d
			if board.is_dark(c) and not out.has(c):
				out.append(c)
	return out


## Never negative. A flower lit counts most (always more than staying close to one, which is worth 30 at best), then getting close to the nearest flower that still sleeps, then new cells.
static func value(board: Board, buds: Dictionary, path: Array) -> float:
	var lit := lit_by(board, path)
	var opened := 0
	var near := 20
	for b: Vector2i in buds:
		if lit.has(b):
			opened += 1
			continue
		for p: Vector2i in path:
			near = mini(near, absi(p.x - b.x) + absi(p.y - b.y))
	return opened * 40.0 + (20 - near) * 1.5 + lit.size() * 0.8
