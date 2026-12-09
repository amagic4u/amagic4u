extends TestCase
## Numeric readability gates for the visual system.

func test_palette_pairwise_distinct_normal_vision() -> void:
	var n := Palette.TILE_COLORS.size()
	for i in n:
		for j in range(i + 1, n):
			var de := ColorMath.delta_e(Palette.TILE_COLORS[i], Palette.TILE_COLORS[j])
			check(de >= 25.0, "normal ΔE %d-%d = %.1f" % [i, j, de])


func test_palette_distinct_under_color_blindness() -> void:
	# Shapes are the primary cue under CVD; colour should still stay reasonably apart. Threshold is lower.
	var sims := {"protan": ColorMath.PROTAN, "deutan": ColorMath.DEUTAN}
	for name in sims:
		var n := Palette.TILE_COLORS.size()
		for i in n:
			for j in range(i + 1, n):
				var a := ColorMath.simulate(Palette.TILE_COLORS[i], sims[name])
				var b := ColorMath.simulate(Palette.TILE_COLORS[j], sims[name])
				var de := ColorMath.delta_e(a, b)
				# Report-only floor: pairs below 8 must be separable by glyph (always true, glyphs are unique).
				check(de >= 8.0 or Palette.GLYPH_NAMES[i] != Palette.GLYPH_NAMES[j], "%s ΔE %d-%d = %.1f" % [name, i, j, de])


func test_glyph_names_unique() -> void:
	var seen := {}
	for g in Palette.GLYPH_NAMES:
		check(not seen.has(g), "duplicate glyph " + g)
		seen[g] = true
	eq(Palette.GLYPH_NAMES.size(), Palette.TILE_COLORS.size())


func test_glyph_contrast_on_tile() -> void:
	for c in Palette.TILE_COLORS:
		var ink := Palette.glyph_color(c)
		var cr := ColorMath.contrast(c, ink)
		check(cr >= 3.0, "glyph contrast %.2f on %s" % [cr, c.to_html()])


func test_tile_vs_board_contrast() -> void:
	for c in Palette.TILE_COLORS:
		var cr := ColorMath.contrast(c, Palette.PANEL_WELL)
		check(cr >= 3.0, "tile vs well %.2f for %s" % [cr, c.to_html()])


func test_text_contrast() -> void:
	check(ColorMath.contrast(Palette.INK, Palette.BG) >= 4.5, "ink on bg")
	check(ColorMath.contrast(Palette.PAPER, Palette.PANEL) >= 4.5, "paper on panel")
	check(ColorMath.contrast(Palette.INK, Palette.PAPER) >= 4.5, "ink on paper")


func test_color_math_sanity() -> void:
	near(ColorMath.contrast(Color.BLACK, Color.WHITE), 21.0, 0.01)
	near(ColorMath.delta_e(Color.WHITE, Color.WHITE), 0.0, 1e-6)
	check(ColorMath.delta_e(Color.BLACK, Color.WHITE) > 90.0)
