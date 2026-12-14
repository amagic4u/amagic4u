extends TestCase


func test_snap_and_framing() -> void:
	check(Yard3D.snap(0.0) == 0 and Yard3D.snap(15.0) == 1 and Yard3D.snap(-15.0) == 23, "yaw snaps to 15 degree steps and wraps")
	check(Yard3D.snap(180.0) == 12 and Yard3D.snap(358.0) == 0, "half turn and near-full turn")
	for id in Yard3D.DIMS:
		check(Yard3D.has_model(id) and Yard.is_yaw(id), "%s is a facing piece with a 3D model" % id)
		check(Yard3D.side_px(id) > 100.0, "%s sprite has a size" % id)
		check(Yard3D.center_px(id).y < 0.0, "%s sprite centre sits above the base" % id)
	for lv in range(1, 11):
		var fid := Yard.flower_id(lv)
		check(Yard3D.has_model(fid) and Yard.is_yaw(fid), "flower level %d is a 3D piece" % lv)
		check(Yard3D.side_px(fid) > 100.0 and Yard3D.center_px(fid).y < 0.0, "flower %d has a sprite frame" % lv)
	check(not Yard3D.has_model("flower_x") and not Yard3D.has_model("nothing"), "unknown ids have no model")
	check(Yard3D.flower_h(10) > Yard3D.flower_h(1) and Yard3D.flower_r(10) > Yard3D.flower_r(1), "higher levels grow bigger")
	check(Yard3D.FLOWER_SPEC.size() == 10, "one spec per flower level")
	for it in Yard.ITEMS:
		check(Yard3D.DIMS.has(str(it["id"])) and YardArt.SIZES.has(str(it["id"])), "%s has a 3D model and a hit box" % it["id"])
		check(absf(Yard3D.DIMS[str(it["id"])].x * 100.0 - YardArt.SIZES[str(it["id"])].x) < 30.0, "%s model width matches its hit box" % it["id"])
	check(Yard3D.bake_px("tree") > Yard3D.bake_px("stones") and Yard3D.bake_px("stones") >= 192, "bigger pieces bake bigger")


func test_headless_falls_back_to_2d() -> void:
	# the test runner has no renderer: textures are simply absent and YardArt keeps its 2D pictures
	if DisplayServer.get_name() == "headless":
		check(Yard3D.texture("mailbox", 0.0) == null, "no sprite without a renderer")
	check(Yard3D.build("windmill", 3).get_child_count() > 5, "the model builds from primitives")
	check(Yard3D.build("bench").get_child_count() > 4, "bench builds")


func test_every_model_builds() -> void:
	for id in Yard3D.DIMS:
		var n := Yard3D.build(id, 0)
		check(n.get_child_count() >= 3, "%s builds from primitives" % id)
		n.free()


func test_overlay_points_follow_the_turn() -> void:
	var p := Vector3(0.5, 1.0, 0.0)
	var a := Yard3D.local_point(0.0, p)
	var b := Yard3D.local_point(90.0, p)
	var c := Yard3D.local_point(180.0, p)
	check(absf(a.x - 50.0) < 0.01 and absf(c.x + 50.0) < 0.01, "a point on the right side goes to the left after a half turn")
	check(absf(b.x) < 0.01 and b.y != a.y, "a quarter turn brings it in front of / behind the piece")
	check(absf(Yard3D.local_point(0.0, Vector3(0, 1.0, 0)).y + 100.0 * cos(deg_to_rad(Yard3D.PITCH))) < 0.01, "height maps through the camera pitch")
	check(Yard3D.bulbs("xmas_tree").size() == 18 and Yard3D.bulbs("string_lights").size() == 7 and Yard3D.bulbs("tree").is_empty(), "bulbs of the lit pieces")
	for bl in Yard3D.bulbs("xmas_tree"):
		check((bl[0] as Vector3).y > 0.2 and (bl[0] as Vector3).y < 2.0, "tree bulbs hang on the branches")


func test_every_flower_builds() -> void:
	var prev := 0
	for lv in range(1, 11):
		var n := Yard3D.build(Yard.flower_id(lv), 0)
		var c := n.get_child_count()
		check(c >= 4, "flower %d builds from primitives" % lv)
		check(c >= prev or lv == 1, "flower %d is not simpler than the one before" % lv)
		prev = c
		n.free()
	check(Yard3D.local_point(0.0, Vector3(0, 1, 0)).y < 0.0, "a point above the base lands above it in the picture")


func test_painted_flower_views() -> void:
	check(YardArt.flower_view(4, 0.0) == ["yflower_4_0", false], "front")
	check(YardArt.flower_view(4, 45.0) == ["yflower_4_1", false] and YardArt.flower_view(4, 180.0) == ["yflower_4_4", false], "turned views")
	check(YardArt.flower_view(4, -45.0) == ["yflower_4_1", true] and YardArt.flower_view(4, -90.0) == ["yflower_4_2", true], "the other side is mirrored")
	check(YardArt.flower_view(4, 150.0)[0] == "yflower_4_3" and YardArt.flower_view(4, -165.0)[0] == "yflower_4_4", "nearest view wins")
	check(YardArt.flower_art_h(10) > YardArt.flower_art_h(1), "higher levels are taller")
