extends TestCase
## Drag feedback: only cells the finger may really step to count as "next" (the rest are dimmed).


func _board() -> Board:
	var b := Board.new(4, 3)
	for y in 3:
		for x in 4:
			b.set_tile(v(x, y), Tile.arrow(0))
	b.set_tile(v(2, 0), Tile.arrow(1))   # other colour
	return b


func test_next_candidates_follow_colour_and_adjacency() -> void:
	var bv := BoardView.new()
	bv.board = _board()
	bv.set_path([v(0, 0), v(1, 0)] as Array[Vector2i])
	check(bv._next.has(v(1, 1)), "same colour neighbour is a candidate")
	check(not bv._next.has(v(2, 0)), "other colour is not")
	check(not bv._next.has(v(0, 0)), "cells already on the path are not")
	check(not bv._next.has(v(3, 2)), "far cells are not")
	bv.set_path([] as Array[Vector2i])
	check(bv._next.is_empty(), "no path, no candidates")
	bv.free()


func test_jump_segment_detection() -> void:
	check(BoardView.is_jump_segment(v(0, 0), v(2, 0)), "two apart in a row is a jump")
	check(BoardView.is_jump_segment(v(3, 4), v(3, 2)), "two apart in a column is a jump")
	check(not BoardView.is_jump_segment(v(0, 0), v(1, 0)), "neighbours are no jump")
	check(not BoardView.is_jump_segment(v(0, 0), v(2, 1)), "diagonal-ish is no jump")
