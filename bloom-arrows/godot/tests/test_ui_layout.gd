extends TestCase
## Layout regression guards: HUD rects stay inside the 720 column and the band, text rows never overlap,
## and fit helpers shrink long text instead of letting it spill.

const COLUMN_W := 720.0
const TEXT_KEYS := ["stage", "score"]


func test_hud_rects_inside_band_and_column() -> void:
	for top in [0.0, 48.0, 96.0]:
		var r := HudLayout.rects(top)
		var band: Rect2 = r["band"]
		for k in r:
			if k == "band":
				continue
			if k == "time" or k == "chapter":   # the clock bar hangs over the bottom bar of the frame
				check(r[k].position.y >= band.end.y - 40.0 and r[k].end.x <= COLUMN_W, "time bar sits on the frame's bottom bar (top %d)" % top)
				continue
			var rc: Rect2 = r[k]
			check(rc.position.x >= 0.0 and rc.end.x <= COLUMN_W, "%s inside column (top %d)" % [k, top])
			check(rc.position.y >= band.position.y + FrameArt.thickness() and rc.end.y <= band.end.y - FrameArt.thickness(), "%s inside the paper (top %d)" % [k, top])


func test_hud_text_rows_do_not_overlap() -> void:
	var r := HudLayout.rects(0.0)
	var keys := ["stage", "score", "combo", "moves_title", "moves", "vine"]
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			var a: Rect2 = r[keys[i]]
			var b: Rect2 = r[keys[j]]
			check(not a.intersects(b), "%s and %s do not overlap" % [keys[i], keys[j]])


func test_moves_plate_holds_title_and_number_apart() -> void:
	for top in [0.0, 59.0]:
		var r := HudLayout.rects(top)
		var plate: Rect2 = r["moves_plate"]
		check(plate.encloses(r["moves_title"].intersection(plate)) and plate.position.y <= r["moves_title"].position.y, "title starts inside the plate (top %d)" % top)
		check(r["moves"].end.y <= plate.end.y, "number box ends inside the plate (top %d)" % top)
		check(r["moves"].position.y - r["moves_title"].end.y >= 2.0, "gap between title and number boxes (top %d)" % top)
		check(r["vine"].position.y - plate.end.y >= 12.0, "plate clears the vine row by 12px (top %d)" % top)
		check(plate.end.y <= r["band"].end.y - FrameArt.thickness(), "plate inside the paper (top %d)" % top)


func test_portrait_is_a_left_column_inside_the_paper() -> void:
	for top in [0.0, 59.0]:
		var r := HudLayout.rects(top)
		var c := HudLayout.PORTRAIT_CENTER + Vector2(0.0, top)
		var rad := 60.0 * HudLayout.PORTRAIT_SCALE
		var paper: Rect2 = r["band"].grow(-FrameArt.thickness())
		check(paper.encloses(Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0)), "portrait inside the paper (top %d)" % top)
		check(c.x + rad <= r["vine"].position.x, "portrait ends left of the goal row (top %d)" % top)
		near(c.y, paper.get_center().y, 2.0, "portrait vertically centred on the paper (top %d)" % top)


func test_hud_columns_share_edges() -> void:
	var r := HudLayout.rects(0.0)
	near(r["stage"].position.x, r["score"].position.x, 0.5, "plaque and score share the left edge")
	near(r["stage"].position.x, r["vine"].position.x, 0.5, "plaque and goal row share the left edge")
	near(r["moves_plate"].end.x, r["vine"].end.x, 0.5, "moves plate and goal row share the right edge")
	near(r["stage"].position.y, r["moves_plate"].position.y, 0.5, "plaque and moves plate share the top edge")
	check(r["moves_plate"].end.y + 8.0 <= r["vine"].position.y, "moves plate clears the goal row")
	check(r["score"].end.y + 8.0 <= r["vine"].position.y - VineBar.MEDAL_R * 0.0, "score clears the goal row")


func test_time_plate_matches_the_goal_bar_width() -> void:
	var r := HudLayout.rects(0.0)
	near(r["time"].position.x, r["vine"].position.x, 0.5, "time plate and goal bar share the left edge")
	near(r["time"].end.x, r["vine"].end.x, 0.5, "time plate and goal bar share the right edge")


func test_left_text_column_clears_portrait_and_moves_block() -> void:
	var r := HudLayout.rects(0.0)
	var portrait_right := HudLayout.PORTRAIT_CENTER.x + 60.0 * HudLayout.PORTRAIT_SCALE
	for k in TEXT_KEYS:
		var rc: Rect2 = r[k]
		check(rc.position.x >= portrait_right, "%s starts right of the portrait" % k)
		check(rc.end.x <= r["moves"].position.x, "%s ends left of the moves block" % k)


func test_fit_font_shrinks_to_width() -> void:
	var long_text := "아주 긴 번역 문장이 들어와도 한 줄에 들어가야 합니다 정말로"
	var big := UIKit.fit_font(long_text, 40, 2000.0)
	var small := UIKit.fit_font(long_text, 40, 300.0)
	eq(big, 40, "fits at full size when wide enough")
	check(small < 40 and small >= Metrics.FONT_MIN_FIT, "shrinks but respects the floor")


func test_fit_font_uses_widest_line_only() -> void:
	var two := "짧음\n이 줄은 훨씬 더 길어서 폭을 결정합니다 길게 길게"
	check(UIKit.fit_font(two, 36, 260.0) < 36, "widest line drives the size")
	eq(UIKit.fit_font("짧음\n짧음", 36, 260.0), 36, "short lines keep full size")


func test_metrics_scale_is_ordered() -> void:
	var s := [Metrics.GAP_XS, Metrics.GAP_S, Metrics.GAP_M, Metrics.GAP_L, Metrics.GAP_XL]
	for i in range(1, s.size()):
		check(s[i] > s[i - 1], "spacing scale increases")
	check(Metrics.TOUCH_MIN >= 72.0, "touch target large enough")


func test_chapter_chip_sits_between_the_hud_and_the_board() -> void:
	for top in [0.0, 60.0]:
		var r := HudLayout.rects(top)
		var chip: Rect2 = r["chapter"]
		var band: Rect2 = r["band"]
		var tm: Rect2 = r["time"]
		check(chip.position.y >= band.end.y, "below the HUD frame (top %f)" % top)
		check(chip.position.y >= tm.end.y, "clear of the time plate (top %f)" % top)
		check(chip.end.y <= 360.0 + top, "above the board frame (top %f)" % top)
		check(absf(chip.get_center().x - 360.0) < 1.0, "centred on the column")
