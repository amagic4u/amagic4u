extends TestCase
## Resolution handling: logical size, content column offset and safe-area insets.

func test_reference_phone_has_no_offset() -> void:
	var d := Layout.compute(Vector2(720, 1280), Vector2i(1080, 1920), Rect2i(0, 0, 1080, 1920), Vector2i(1080, 1920), true)
	near(d["ox"], 0.0)
	near(d["h"], 1280.0)
	near(d["top"], 0.0)


func test_tall_phone_gets_extra_height() -> void:
	var d := Layout.compute(Vector2(720, 1680), Vector2i(1080, 2520), Rect2i(0, 0, 1080, 2520), Vector2i(1080, 2520), true)
	near(d["h"], 1680.0)
	near(d["ox"], 0.0)


func test_wide_tablet_gets_side_space_not_bars() -> void:
	var d := Layout.compute(Vector2(960, 1280), Vector2i(1536, 2048), Rect2i(0, 0, 1536, 2048), Vector2i(1536, 2048), true)
	near(d["w"], 960.0)
	near(d["ox"], 120.0, 1e-6, "column centred")


func test_never_smaller_than_reference() -> void:
	var d := Layout.compute(Vector2(500, 900), Vector2i(500, 900), Rect2i(), Vector2i(500, 900), false)
	near(d["w"], 720.0)
	near(d["h"], 1280.0)


func test_notch_and_gesture_bar_insets() -> void:
	# 1080x2400 phone: 90 px status bar / cutout at the top, 60 px gesture bar at the bottom; scale 1.5
	var d := Layout.compute(Vector2(720, 1600), Vector2i(1080, 2400), Rect2i(0, 90, 1080, 2250), Vector2i(1080, 2400), true)
	near(d["top"], 60.0, 0.01)
	near(d["bottom"], 40.0, 0.01)


func test_insets_ignored_on_desktop_and_clamped() -> void:
	var desk := Layout.compute(Vector2(720, 1280), Vector2i(720, 1280), Rect2i(0, 200, 720, 900), Vector2i(720, 1280), false)
	near(desk["top"], 0.0)
	var huge := Layout.compute(Vector2(720, 1280), Vector2i(720, 1280), Rect2i(0, 900, 720, 300), Vector2i(720, 1280), true)
	near(huge["top"], Layout.MAX_INSET_TOP)
	var zero := Layout.compute(Vector2(720, 1280), Vector2i(0, 0), Rect2i(), Vector2i(0, 0), true)
	near(zero["top"], 0.0)
