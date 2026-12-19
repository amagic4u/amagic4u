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


func test_double_tap_plan_follows_the_path_and_snaps_to_where_she_can_water() -> void:
	var w := 720.0
	var h := 1280.0
	var stand := Vector2(PathGuide.stand_x(678.0, w, h, 360.0), 678.0)
	var top_y := 540.0
	var plan := PathGuide.water_plan(stand, Vector2(stand.x, 600.0), w, h, 0.0, top_y)
	var route: PackedVector2Array = plan["route"]
	eq(route[0], Vector2.ZERO, "the route starts where she stands")
	eq(route[route.size() - 1], plan["off"], "and ends at the spot")
	check(route.size() >= 3, "a climb has waypoints along the path")
	for i in range(1, route.size()):
		check(route[i].y <= route[i - 1].y + 0.01, "the route never goes down the screen")
	var far := PathGuide.water_plan(stand, Vector2(10.0, 5.0), w, h, 0.0, top_y)
	check(float(far["target"].y) >= top_y - 0.01, "a tap high in the sky goes to the highest row she may reach")
	var cx := PathGuide.screen_x(far["target"].y, w, h)
	var reach := PathGuide.half_width((far["target"].y - float(PathGuide.fit(w, h)["y"])) / float(PathGuide.fit(w, h)["k"])) * PathGuide.BED_REACH * float(PathGuide.fit(w, h)["k"])
	check(absf(float(far["target"].x) - cx) <= reach + 0.01, "a tap in the trees is moved to the beds beside the path")
	var down := PathGuide.water_plan(stand, Vector2(stand.x, 1200.0), w, h, 0.0, top_y)
	check(float(down["target"].y) <= stand.y + 0.01, "never down onto the buttons")
	check(float(plan["far_dy"]) > 0.0, "perspective reference is set")
	# the painting's depth: things are smaller the nearer the horizon, in proportion to the distance below it
	eq(snappedf(PathGuide.depth_ratio(PathGuide.HORIZON_IMG + 100.0, PathGuide.HORIZON_IMG + 200.0), 0.01), 0.5, "half as far below the horizon = half the size")
	var d_near := PathGuide.screen_depth_ratio(678.0, 678.0, w, h)
	eq(snappedf(d_near, 0.01), 1.0, "same row = same size")
	check(PathGuide.screen_depth_ratio(540.0, 678.0, w, h) < 0.8, "farther up the garden she is clearly smaller")
	# her scale on the route matches the depth ratio of the row she stands on
	var tgt: Vector2 = plan["target"]
	var s_expect := PathGuide.screen_depth_ratio(tgt.y, stand.y, w, h)
	var s_walk := lerpf(1.0, Mascot.FAR_SCALE, clampf((stand.y - tgt.y) / float(plan["far_dy"]), 0.0, 2.2))
	check(absf(s_walk - s_expect) < 0.02, "walk scale (%.3f) follows the depth table (%.3f)" % [s_walk, s_expect])


func test_route_walk_follows_the_bends_and_shrinks_with_height() -> void:
	var to := Vector2(-100.0, -200.0)
	var route := PackedVector2Array([Vector2.ZERO, Vector2(60.0, -100.0), to])
	var rl := Mascot.route_length(to, route)
	check(rl > to.length(), "a bent route is longer than the straight line")
	var t_mid := Mascot.TRIP_TURN + Mascot.trip_leg(to, route) * 0.5
	var mid := Mascot.water_trip(t_mid, to, true, 50.0, route, 300.0)
	check(float(mid["pos"].y) < 0.0 and float(mid["far"]) > 0.0, "perspective follows her height")
	var peak := Mascot.water_trip(Mascot.TRIP_TURN + Mascot.trip_leg(to, route) + 0.1, to, true, 50.0, route, 300.0)
	eq(snappedf(float(peak["far"]), 0.01), snappedf(200.0 / 300.0, 0.01), "far = climb / far_dy")
	eq(peak["pos"], to, "she ends at the spot")
	var first := Mascot.water_trip(Mascot.TRIP_TURN + 0.05, to, true, 50.0, route, 300.0)
	check(not bool(first["flip"]), "she faces right while the route first bends right")
	var m := Mascot.new()
	check(m.water_at(to, route, 300.0), "she goes")
	check(m._trip_route.size() == 3 and m.pour_left, "route stored, faces the left spot")
	m.walk = to
	check(not m.water_at(to), "the same spot again is not worth a new trip")
	var m2 := Mascot.new()
	check(not m2.water_at(Vector2(10.0, 0.0)), "too close is not worth a walk")
	m.free()
	m2.free()


func test_stepping_into_a_bed_changes_the_pose() -> void:
	var w := 720.0
	var h := 1280.0
	var stand := Vector2(PathGuide.stand_x(678.0, w, h, 360.0), 678.0)
	var on_path := PathGuide.water_plan(stand, Vector2(stand.x, 640.0), w, h, 0.0, 540.0)
	check(not bool(on_path["in_bed"]) and float(on_path["cross"]) == 1.0, "a spot on the path has no kerb to cross")
	var bed := PathGuide.water_plan(stand, Vector2(60.0, 640.0), w, h, 0.0, 540.0)
	check(bool(bed["in_bed"]), "a spot well beside the path is inside a bed")
	check(float(bed["cross"]) > 0.0 and float(bed["cross"]) < 1.0, "the kerb lies part-way along the route (%.2f)" % float(bed["cross"]))
	var route: PackedVector2Array = bed["route"]
	eq(route[route.size() - 1], bed["off"], "the route still ends at the spot")
	eq(Mascot.reach_at(0.2, 1.0), 0.0, "no bed, no reach")
	eq(Mascot.reach_at(0.3, 0.6), 0.0, "well before the kerb she walks normally")
	check(Mascot.reach_at(0.6, 0.6) > 0.0 and Mascot.reach_at(0.6, 0.6) < 1.0, "easing in at the kerb")
	eq(Mascot.reach_at(0.9, 0.6), 1.0, "in the bed she is fully in the stepping pose")
	var to: Vector2 = bed["off"]
	var cross: float = bed["cross"]
	var leg := Mascot.trip_leg(to, route)
	var pour := Mascot.water_trip(Mascot.TRIP_TURN + leg + 0.5, to, true, 50.0, route, float(bed["far_dy"]), cross)
	eq(float(pour["reach"]), 1.0, "she pours leaning in over the bed")
	var im := Mascot.idle_motion(Mascot.Idle.WATER, Mascot.TRIP_TURN + leg + 0.5, to, true, 50.0, route, float(bed["far_dy"]), cross)
	check(float(im["rot"]) < -0.05, "facing left she leans left (forward) to pour into the bed")
	var flat := GardenerRig.angles(0.5, 0.0)
	var step := GardenerRig.angles(0.5, 1.0)
	check(float(step["lean"]) > float(flat["lean"]) + 0.1, "the stepping pose leans forward")
	check(float(GardenerRig.angles(0.0, 1.0)["lift_near"]) > float(GardenerRig.angles(0.0, 0.0)["lift_near"]) * 2.0, "and lifts the feet higher")


func test_calling_her_elsewhere_redirects_the_trip() -> void:
	var m := Mascot.new()
	var to := Vector2(-100.0, -200.0)
	var route := PackedVector2Array([Vector2.ZERO, Vector2(0.0, -200.0), to])
	m.water_at(to, route, 300.0)
	m._idle_t = Mascot.TRIP_TURN + Mascot.trip_leg(to, route) * 0.6
	m.walk = Vector2(Mascot.water_trip(m._idle_t, to, true, 50.0, route, 300.0)["pos"])
	var here := m.walk
	var to2 := Vector2(120.0, -100.0)   # closer than where she is now
	var route2 := PackedVector2Array([Vector2.ZERO, Vector2(0.0, -100.0), to2])
	var lead2 := PackedVector2Array([here, Vector2(0.0, -60.0), Vector2(0.0, -100.0), to2])   # from here, down the path, then aside
	check(m.water_at(to2, route2, 300.0, 1.0, lead2, 1.0), "a new call while walking is accepted")
	eq(m._trip_to, to2, "new target stored")
	eq(m._trip_route, lead2, "she walks out from where she stands")
	eq(m._trip_back, route2, "and goes home the old way")
	eq(m._idle_t, 0.0, "the new walk starts at once")
	var w := Mascot.water_trip(Mascot.TRIP_TURN + 0.001, to2, false, 50.0, lead2, 300.0, 1.0, route2, 1.0)
	check(Vector2(w["pos"]).distance_to(here) < 1.0, "no jump at the moment of the new call")
	var home := Mascot.water_trip(Mascot.trip_len(to2, lead2, route2) - Mascot.TRIP_END + 0.001, to2, false, 50.0, lead2, 300.0, 1.0, route2, 1.0)
	check(Vector2(home["pos"]).length() < 1.0, "she still ends at home")
	m.free()


func test_a_call_to_a_nearer_spot_follows_the_path_not_a_straight_line() -> void:
	var w := 720.0
	var h := 1557.0
	var f := PathGuide.fit(w, h)
	var stand := Vector2(360.0, 960.0)
	var top_y := float(f["y"]) + 540.0 * float(f["k"])
	var far_plan := PathGuide.water_plan(stand, Vector2(stand.x, top_y + 20.0), w, h, 0.0, top_y)
	var here: Vector2 = Vector2(far_plan["off"])
	var near_plan := PathGuide.water_plan(stand, Vector2(stand.x, 800.0), w, h, 0.0, top_y, here)
	var lead: PackedVector2Array = near_plan["lead"]
	check(lead.size() >= 3, "a walk with bends in it")
	eq(lead[0], here, "it starts where she is")
	eq(lead[lead.size() - 1], Vector2(near_plan["off"]), "and ends at the spot")
	for i in range(1, lead.size()):
		check(lead[i].y >= lead[i - 1].y - 0.01, "it only comes down the screen (point %d)" % i)


func test_pouring_plants_both_feet_and_tips_the_can() -> void:
	var walk := GardenerRig.angles(0.3, 0.0, 0.0)
	var pour := GardenerRig.angles(0.3, 0.0, 1.0)
	eq(float(pour["lift_near"]), 0.0, "no foot is lifted while pouring")
	eq(float(pour["leg_near"]), 0.0, "the legs stand still")
	check(float(pour["can_swing"]) > 0.5, "the can tips spout down")
	check(float(pour["arm_near"]) < float(walk["arm_near"]) - 0.5, "the arm comes forward")
	var mid := Mascot.water_trip(Mascot.TRIP_TURN + Mascot.trip_leg(Vector2(-100.0, -50.0)) + Mascot.TRIP_POUR * 0.5, Vector2(-100.0, -50.0))
	check(float(mid["pour"]) > 0.9, "mid-pour is a full pour")
	var start := Mascot.water_trip(Mascot.TRIP_TURN + Mascot.trip_leg(Vector2(-100.0, -50.0)) + 0.01, Vector2(-100.0, -50.0))
	check(float(start["pour"]) < 0.05, "the can starts level")


func test_contact_shadow_walks_up_the_path_with_her_and_shrinks() -> void:
	var m := MetaService.new("user://_test_shadow.json", func() -> float: return 1000.0)
	m.load_or_new()
	var hs := HomeScreen.new()
	TestCase.tree.root.add_child(hs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	hs.start(m, audio)
	var sh: Control = hs.mascot.follow
	var y0 := sh.position.y
	hs.mascot.walk = Vector2(30.0, -200.0)
	hs.mascot.walk_scale = 0.5
	hs.mascot._sync_follow()
	eq(sh.position.y, y0 - 200.0, "the shadow moved up with her")
	eq(sh.scale.x, 0.5, "and shrank with her")
	hs.queue_free()
	audio.queue_free()
