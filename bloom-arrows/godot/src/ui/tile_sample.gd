class_name TileSample
extends Control
## A centred row of sample tiles for tutorial cards (drawn with the real tile renderer, colour + shape badge).

var specs: Array = []
var cell := 120.0


func setup(p_specs: Array, p_cell: float = 120.0) -> void:
	specs = p_specs
	cell = p_cell
	queue_redraw()


func _draw() -> void:
	var n := specs.size()
	if n == 0:
		return
	var step := minf(cell, (size.x - 20.0) / n)
	var total := step * n
	var x0 := (size.x - total) * 0.5
	for i in n:
		TileArt.draw_tile(self, Vector2(x0 + step * (i + 0.5), size.y * 0.5), step * 0.9, Tips.make_tile(specs[i]), {})
