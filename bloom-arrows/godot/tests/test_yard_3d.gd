extends TestCase


func test_snap_and_framing() -> void:
	check(Yard3D.snap(0.0) == 0 and Yard3D.snap(15.0) == 1 and Yard3D.snap(-15.0) == 23, "yaw snaps to 15 degree steps and wraps")
	check(Yard3D.snap(180.0) == 12 and Yard3D.snap(358.0) == 0, "half turn and near-full turn")
	for id in Yard3D.DIMS:
		check(Yard3D.has_model(id) and Yard.is_yaw(id), "%s is a facing piece with a 3D model" % id)
		check(Yard3D.side_px(id) > 100.0, "%s sprite has a size" % id)
		check(Yard3D.center_px(id).y < 0.0, "%s sprite centre sits above the base" % id)
	check(not Yard3D.has_model("tree"), "non-facing pieces stay 2D")


func test_headless_falls_back_to_2d() -> void:
	# the test runner has no renderer: textures are simply absent and YardArt keeps its 2D pictures
	if DisplayServer.get_name() == "headless":
		check(Yard3D.texture("mailbox", 0.0) == null, "no sprite without a renderer")
	check(Yard3D.build("windmill", 3).get_child_count() > 5, "the model builds from primitives")
	check(Yard3D.build("bench").get_child_count() > 4, "bench builds")
