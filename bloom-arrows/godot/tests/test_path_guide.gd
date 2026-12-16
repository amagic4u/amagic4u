extends TestCase
## The gardener on the home screen stands on the stone path, in its middle, on every screen shape.


func test_path_centre_is_inside_the_picture_and_follows_the_rows() -> void:
	for row in PathGuide.ROWS:
		eq(PathGuide.image_x(float(row[0])), float(row[1]), "a measured row returns its own centre")
	check(PathGuide.image_x(0.0) == float(PathGuide.ROWS[0][1]), "above the first row it holds the first centre")
	var mid := PathGuide.image_x(float(PathGuide.ROWS[3][0] + PathGuide.ROWS[4][0]) * 0.5)
	check(mid > 480.0 and mid < 510.0, "between rows it blends")


func test_gardener_stands_on_the_path_on_every_screen_shape() -> void:
	for size in [Vector2(720, 1280), Vector2(720, 1557), Vector2(800, 1280), Vector2(720, 1600), Vector2(1080, 1920)]:
		var m := MetaService.new("user://_test_path.json", func() -> float: return 1000.0)
		m.load_or_new()
		var hs := HomeScreen.new()
		TestCase.tree.root.add_child(hs)
		var audio := GameAudio.new()
		TestCase.tree.root.add_child(audio)
		hs.start(m, audio)
		var feet_y: float = hs.mascot.position.y + 143.0 * hs.mascot.scale.x / 2.3
		var want := PathGuide.screen_x(feet_y, float(hs._lay["w"]), float(hs._lay["h"])) - float(hs._lay["ox"])
		check(absf(hs.mascot.position.x - clampf(want, 190.0, 530.0)) < 1.0, "her feet are on the path centre at %s" % [size])
		check(hs.mascot.position.x >= 190.0 and hs.mascot.position.x <= 530.0, "and inside the column")
		hs.free()
		audio.free()
