extends TestCase
## The code-drawn icons of the yard buttons.


func test_every_icon_kind_draws_and_crescent_is_a_polygon() -> void:
	for k in Glyph.Kind.values():
		var b := UIKit.button("", Vector2(76, 76), Palette.PAPER, Palette.INK, 28)
		var g := Glyph.attach(b, k)
		check(g != null and Glyph.of(b) == g, "glyph %d attaches" % k)
		g.queue_redraw()
		b.free()
	var cr := Glyph._crescent(Vector2.ZERO, 20.0, Vector2(9, -6), 17.0)
	check(cr.size() > 20, "the crescent has an outline")
	for p in cr:
		check(p.length() <= 20.5, "crescent points stay inside the outer disc")


func test_glyph_follows_a_resized_button() -> void:
	var b := UIKit.button("", Vector2(96, 58), Palette.PAPER, Palette.INK, 28)
	var g := Glyph.attach(b, Glyph.Kind.ROT_L)
	b.size = Vector2(120, 58)
	eq(g._area(), Vector2(120, 58), "symbol area tracks the button")
	b.free()
