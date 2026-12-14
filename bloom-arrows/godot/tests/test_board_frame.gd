extends TestCase
## The board frame is cut from the popup card: all pieces exist at 2x, bar strips are solid wood, and the frame
## rectangle hugs the panel by the bar thickness.


func test_pieces_exist_and_are_2x() -> void:
	for k in ["tl", "tr", "bl", "br", "top", "bottom", "left", "right"]:
		var t := ArtLib.tex("board_f_" + k)
		check(t != null, "board_f_%s exists" % k)
		if t == null:
			continue
		if k in FrameArt.SRC:
			var src: Rect2 = FrameArt.SRC[k]
			eq(t.get_size(), src.size * 2.0, "%s is stored at 2x" % k)


func test_bar_strips_are_solid() -> void:
	for k in ["top", "bottom", "left", "right"]:
		var img := ArtLib.tex("board_f_" + k).get_image()
		var c := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
		check(c.a > 0.95, "%s strip is opaque wood in the middle" % k)
		check(c.r > c.b + 0.1, "%s strip is brown" % k)


func test_corner_pieces_keep_the_flower_and_leave_the_middle_open() -> void:
	var tl := ArtLib.tex("board_f_tl").get_image()
	var pink := 0
	for y in tl.get_height():
		for x in tl.get_width():
			var c := tl.get_pixel(x, y)
			if c.a > 0.9 and c.r > 0.85 and c.g < 0.7 and c.b < 0.7:
				pink += 1
	check(pink > 300, "the pink flower is in the top-left piece")
	check(tl.get_pixel(tl.get_width() - 4, tl.get_height() - 4).a < 0.05, "the parchment area is transparent")


func test_frame_hugs_the_panel() -> void:
	var v := BoardView.new()
	v.setup(Board.new(6, 7), Vector2(32, 300), 656.0)
	var fr := v.frame_rect()
	var g := FrameArt.thickness()
	near(fr.position.x, 32.0 - g, 0.01, "left edge")
	near(fr.size.x, v.panel_size().x + 2.0 * g, 0.01, "width")
	check(fr.position.x > -2.0, "the frame stays on screen")
	v.free()


func test_skipped_corner_leaves_the_bars_running_to_the_outer_corner() -> void:
	var outer := Rect2(0, 0, 688, 203)
	var tl := FrameArt.piece_rect("tl", outer)
	check(tl.end.x > outer.position.x + 40.0, "the corner piece normally covers the bar start")
	check(FrameArt.NAMES.has("tl") and FrameArt.SRC.has("tl"))
