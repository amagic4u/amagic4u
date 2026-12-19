extends TestCase
## The gardener on the home screen stands on the stone path, in its middle, on every screen shape.


func test_path_centre_is_inside_the_picture_and_follows_the_rows() -> void:
	for row in PathGuide.ROWS:
		eq(PathGuide.image_x(float(row[0])), float(row[1]), "a measured row returns its own centre")
	check(PathGuide.image_x(0.0) == float(PathGuide.ROWS[0][1]), "above the first row it holds the first centre")
	var mid := PathGuide.image_x(float(PathGuide.ROWS[3][0] + PathGuide.ROWS[4][0]) * 0.5)
	check(mid > 480.0 and mid < 510.0, "between rows it blends")


func test_gardener_stands_on_the_path_on_every_screen_shape() -> void:
	for size in [Vector2(720, 1280), Vector2(720, 1557), Vector2(800, 1280), Vector2(720, 1600), Vector2(1080, 1920), Vector2(923, 1996)]:
		var m := MetaService.new("user://_test_path.json", func() -> float: return 1000.0)
		m.load_or_new()
		var hs := HomeScreen.new()
		TestCase.tree.root.add_child(hs)
		var audio := GameAudio.new()
		TestCase.tree.root.add_child(audio)
		hs.start(m, audio)
		var feet_y: float = hs.mascot.position.y + 113.0 * hs.mascot.scale.x / 2.3
		var w := float(hs._lay["w"])
		var h := float(hs._lay["h"])
		var ox := float(hs._lay["ox"])
		var sp := PathGuide.screen_span(feet_y, w, h)
		var x := hs.mascot.position.x + ox
		check(x >= sp.x - 1.0 and x <= sp.y + 1.0, "her feet are on the path at %s" % [size])
		var centre := PathGuide.screen_x(feet_y, w, h)
		check(absf(x - w * 0.5) <= absf(centre - w * 0.5) + 1.0, "and no further from the middle than the path centre at %s" % [size])
		check(hs.mascot.position.x >= 190.0 and hs.mascot.position.x <= 530.0, "and inside the column")
		hs.free()
		audio.free()


func test_stand_x_takes_the_nearest_point_of_the_path() -> void:
	for row in PathGuide.ROWS:
		check(float(row[2]) > 0.0, "every row has a width")
	var sp := PathGuide.screen_span(800.0, 720.0, 1557.0)
	check(sp.x < sp.y, "the span has a width")
	check(PathGuide.STAND_SHARE <= 0.5, "only the stones near the middle of the path count as standing room")
	eq(PathGuide.stand_x(800.0, 720.0, 1557.0, (sp.x + sp.y) * 0.5), (sp.x + sp.y) * 0.5, "inside the span it stays put")
	eq(PathGuide.stand_x(800.0, 720.0, 1557.0, -500.0), sp.x, "left of it -> left end")
	eq(PathGuide.stand_x(800.0, 720.0, 1557.0, 5000.0), sp.y, "right of it -> right end")


func test_water_target_is_left_of_the_stand_spot_and_near() -> void:
	for sz in [Vector2(720, 1557), Vector2(720, 1280), Vector2(923, 1996), Vector2(800, 1280), Vector2(720, 1600)]:
		var y: float = sz.y * 0.55
		var x: float = PathGuide.stand_x(y, sz.x, sz.y, sz.x * 0.5)
		var dx: float = PathGuide.water_dx(y, sz.x, sz.y, x)
		check(dx <= 0.0 and dx >= -PathGuide.WATER_MAX, "water walk is a short step left %s" % [sz])
		check(x + dx >= 0.0, "stays on screen")


func test_water_target_right_is_right_and_further_back() -> void:
	for sz in [Vector2(720, 1557), Vector2(720, 1280), Vector2(923, 1996), Vector2(800, 1280), Vector2(720, 1600)]:
		var y: float = sz.y * 0.55
		var x: float = PathGuide.stand_x(y, sz.x, sz.y, sz.x * 0.5)
		var to: Vector2 = PathGuide.water_offset_right(y, sz.x, sz.y, x)
		check(to.x >= 0.0 and to.y <= 0.0, "right water walk goes right and up the screen %s" % [sz])
		check(to.length() <= PathGuide.WATER_MAX * 1.4 + 0.5, "short walk %s" % [sz])
		check(to == Vector2.ZERO or x + to.x <= sz.x - 60.0, "stays on screen %s" % [sz])


func test_water_spots_take_turns() -> void:
	var spots := [Vector2(-150, 0), Vector2(130, 0)]
	eq(Mascot.water_spot(spots, 0), Vector2(-150, 0), "first trip: left bed")
	eq(Mascot.water_spot(spots, 1), Vector2(130, 0), "second trip: right pot")
	eq(Mascot.water_spot(spots, 2), Vector2(-150, 0), "then the left again")
	eq(Mascot.water_spot([Vector2(-150, 0), Vector2.ZERO], 1), Vector2(-150, 0), "a spot too close is skipped")
	eq(Mascot.water_spot(Vector2(-90, 0), 3), Vector2(-90, 0), "a single Vector2 still works")
	eq(Mascot.water_spot([], 0), Vector2.ZERO, "none: nowhere to go")


func test_double_tap_sends_her_to_water_where_tapped() -> void:
	var stand := Vector2(360.0, 900.0)
	var off := HomeScreen.water_offset_for(stand, 500.0, Vector2(200.0, 700.0))
	eq(off, Vector2(-160.0, -200.0), "walks to the tapped spot")
	check(HomeScreen.water_offset_for(stand, 500.0, Vector2(360.0, 100.0)).y >= -400.0, "never above the allowed top")
	check(HomeScreen.water_offset_for(stand, 500.0, Vector2(360.0, 1400.0)).y <= 0.0, "never onto the buttons below her")
	check(HomeScreen.water_offset_for(stand, 0.0, Vector2(700.0, 0.0)).length() <= HomeScreen.WATER_REACH + 0.01, "a walk has a limit")
	var m := Mascot.new()
	check(m.water_at(Vector2(-160.0, -200.0)), "she goes")
	check(m._idle == Mascot.Idle.WATER and m._trip_to == Vector2(-160.0, -200.0), "on a watering trip to the spot")
	check(m.pour_left, "faces the left spot")
	check(not m.water_at(Vector2(100.0, 0.0)), "not while already watering")
	var m2 := Mascot.new()
	check(not m2.water_at(Vector2(10.0, 0.0)), "too close is not worth a walk")
	m.free()
	m2.free()
