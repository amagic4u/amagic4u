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
		var c := Vector2(x0 + step * (i + 0.5), size.y * 0.5)
		var half := step * 0.5 - 3.0   # one cream plate under every sample so wooden and flat tile art match
		draw_style_box(UIKit.box(Color("FFF3D6"), 18, Color("C9A66B"), 3), Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0))
		if str(specs[i].get("t", "")) == "clock":
			clock(self, c, step * 0.34)
		else:
			TileArt.draw_tile(self, c, step * 0.82, Tips.make_tile(specs[i]), {})
			if bool(specs[i].get("bf", false)):   # a butterfly rests on this one
				ButterflyArt.draw(self, c + Vector2(step * 0.2, -step * 0.22), step * 0.27)
			if bool(specs[i].get("seed", false)):   # a seed that has begun to grow
				var at := c + Vector2(step * 0.2, -step * 0.2)
				SeedArt.badge(self, at, step * 0.26, 1, 1, false)
				SeedArt.plant(self, at, step * 0.22, 1.0)
			if bool(specs[i].get("night", false)):   # still dark, with a sleeping flower
				MoonArt.night_cell(self, Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), i, 0.6)
				MoonArt.flower(self, c, step * 0.3, 0.0)


## Clock icon (cream face, orange rim, two hands): the timed-stage mark on the start button and in the how-to pages.
static func clock(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r, Palette.WARN)
	ci.draw_circle(c, r - maxf(2.5, r * 0.12), Color("FFF6DE"))
	var w := maxf(2.2, r * 0.1)
	ci.draw_line(c, c + Vector2(0, -r * 0.6), Palette.INK, w, true)
	ci.draw_line(c, c + Vector2(r * 0.45, r * 0.25), Palette.INK, w, true)
