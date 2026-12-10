extends TestCase
## Stage map (home): timed/boss markers match the level files, nodes stay inside the scroll width, the current stage
## is scrolled into view; the how-to pages fit their area in both languages.


func after_each() -> void:
	Loc.set_pref("ko")


func test_markers_follow_the_level_data() -> void:
	for s in range(1, StageMap.COUNT + 1):
		var res := LevelLoader.load_stage(s)
		check(res["ok"], "stage %d loads" % s)
		eq(StageMap.is_timed(s), res["level"].time_limit > 0, "timed marker of stage %d" % s)
	check(StageMap.is_timed(15), "stage 15 is the first timed stage")
	check(not StageMap.is_timed(14))
	check(StageMap.is_boss(10) and StageMap.is_boss(100) and not StageMap.is_boss(15))


func test_nodes_fit_the_width_and_rows() -> void:
	var m := StageMap.new()
	m.setup(22, 512.0)
	for s in range(1, StageMap.COUNT + 1):
		var c := m.node_center(s)
		check(c.x - StageMap.NODE_R >= 0.0 and c.x + StageMap.NODE_R <= 512.0, "stage %d inside the width" % s)
		check(c.y + StageMap.NODE_R <= m.size.y, "stage %d inside the height" % s)
	check(m.node_center(1).y < m.node_center(6).y and m.node_center(5).y == m.node_center(1).y)
	eq(m.cleared, 22)
	m.setup(500, 512.0)
	eq(m.cleared, StageMap.COUNT, "clamped")
	m.free()


func test_how_to_text_fits_in_both_languages() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		for i in HowToPanel.page_count():
			var holder := Control.new()
			HowToPanel.build(holder, Rect2(0, 0, 512, 580), i)
			var body: Label = null
			for ch in holder.get_child(0).get_children():
				if ch is Label and ch.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART:
					body = ch
			check(body != null)
			if body != null:
				var px := body.get_theme_font_size("font_size")
				var h := float(body.get_line_count()) * (UIKit.font().get_height(px) + 6.0)
				check(h <= body.size.y + 1.0, "%s page %d: text %.0f px fits %.0f px" % [lang, i, h, body.size.y])
			holder.free()
