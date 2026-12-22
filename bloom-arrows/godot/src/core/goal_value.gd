class_name GoalValue
extends RefCounted
## How useful a path is for what is still to do on a secret board: butterflies to visit, moonflowers in the dark, seeds to
## water. Shared by the hint and the bot; on a board of one kind only that part counts.

const VISIT := 30.0
const BESIDE := 1.5   # like a person: when a butterfly cannot be reached yet, change the tiles around it


static func value(board: Board, marks: Dictionary, path: Array) -> float:
	var s := 0.0
	var buds := {}
	for c: Vector2i in marks:
		if board.is_dark(c):
			buds[c] = true
	if not buds.is_empty():
		s += Moonlight.value(board, buds, path)
	if not board.seeds.is_empty():
		s += SeedCare.value(board, path)
	if buds.size() < marks.size():
		for p: Vector2i in path:
			if marks.has(p):
				s += VISIT
			else:
				for d in PathRules.DIRS4:
					s += BESIDE if marks.has(p + d) and not buds.has(p + d) else 0.0
	return s
