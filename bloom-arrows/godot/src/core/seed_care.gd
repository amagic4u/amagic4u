class_name SeedCare
extends RefCounted
## Rule of the "씨앗 지키기" boards: how a path waters or tramples the seeds (Board.seeds), and how useful it is (shared by
## the hint, the bot and the preview while the finger draws).

const GROWN := 3   # steps from a dry seed to a flower: seed, sprout, bud, flower [추정]


## Vector2i -> steps this path gives: one per cell of the path right beside the seed. A seed under the path gets nothing.
static func drops(board: Board, path: Array) -> Dictionary:
	var out := {}
	for p: Vector2i in path:
		for d in PathRules.DIRS4:
			if board.seeds.has(p + d) and not path.has(p + d):
				out[p + d] = int(out.get(p + d, 0)) + 1
	return out


## Seeds under the path that lose growth.
static func trampled(board: Board, path: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p: Vector2i in path:
		if int(board.seeds.get(p, 0)) > 0:
			out.append(p)
	return out


## Neighbours of `p` that touch a seed (and carry none): linking one of them waters.
static func beside_seeds(board: Board, p: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in PathRules.DIRS4:
		var q := p + d
		if board.in_bounds(q) and not board.seeds.has(q) and PathRules.DIRS4.any(func(e: Vector2i) -> bool: return board.seeds.has(q + e)):
			out.append(q)
	return out


## Growth that counts, a bonus for a bloom, a loss for a trampled seed, a little for changing the tiles around a seed.
static func value(board: Board, path: Array) -> float:
	var s := 0.0
	var got := drops(board, path)
	for c in got:
		var missing := GROWN - int(board.seeds[c])
		s += 10.0 * mini(missing, int(got[c])) + (6.0 if int(got[c]) >= missing else 0.0)
	for p: Vector2i in path:
		if board.seeds.has(p):
			s -= 2.0 + 12.0 * int(board.seeds[p])
		else:
			s += 0.8 * beside_seeds(board, p).size()
	return s
