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
		check(not Yard3D.has_model(fid), "flower level %d is painted, not baked" % lv)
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
		ArtLib.disabled = true   # the shipped atlases would answer without a renderer
		check(Yard3D.texture("mailbox", 0.0) == null, "no sprite without a renderer or atlas")
		ArtLib.disabled = false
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


func test_all_ten_flower_levels_turn_and_grow() -> void:
	for lv in range(1, 11):
		check(YardArt.flower_turns(lv), "level %d has all five painted views" % lv)
		for k in 5:
			var t := ArtLib.tex("yflower_%d_%d" % [lv, k])
			check(t != null and t.get_width() == 256 and t.get_height() == 320, "level %d view %d is 256x320" % [lv, k])
			if t != null:
				var img := t.get_image()
				var holes := 0
				var magenta := 0
				for y in range(0, 320, 2):
					for x in range(0, 256, 2):
						var c := img.get_pixel(x, y)
						if c.a > 0.9 and c.r > 0.8 and c.b > 0.8 and c.g < 0.25:
							magenta += 1
				check(magenta < 40, "level %d view %d keeps no magenta background" % [lv, k])
		if lv > 1:
			check(YardArt.flower_scale(lv) > YardArt.flower_scale(lv - 1), "level %d is drawn larger than level %d" % [lv, lv - 1])
			check(YardArt.flower_art_h(lv) > YardArt.flower_art_h(lv - 1), "level %d is taller" % lv)
			check(YardArt.size_of("flower_%d" % lv).y > YardArt.size_of("flower_%d" % (lv - 1)).y, "the selection frame grows with the level")
	for lv in [6, 7, 8, 9, 10]:
		check(YardArt.FLOWER_HALO.has(lv), "level %d has a halo" % lv)
	check(not YardArt.FLOWER_HALO.has(5) and YardArt.FLOWER_HALO[9][0] != YardArt.FLOWER_HALO[10][0], "halos start at 6 and 9 differs from 10")


func test_bake_queue_serves_the_asked_facing_first() -> void:
	var b := Yard3D.new()
	b.enqueue("tree", 3, 0)
	b.enqueue("tree", 4, 0)
	b.enqueue("tree", 5, 0, true)
	check(b._queue[0][1] == 5, "an urgent facing jumps the queue")
	b.enqueue("tree", 4, 0, true)
	check(b._queue[0][1] == 4 and b._queue.size() == 3, "an already queued facing moves to the front without duplicating")
	b.free()


func test_shipped_turntable_atlases() -> void:
	for id in Yard3D.DIMS.keys():
		var sheet := ArtLib.tex("y3d_" + id)
		check(sheet != null, "%s has a shipped atlas" % id)
		if sheet == null:
			continue
		var want := Yard3D.atlas_size(id)
		check(sheet.get_width() == want.x and sheet.get_height() == want.y, "%s atlas is %dx%d" % [id, want.x, want.y])
		check(sheet.get_width() <= 4096 and sheet.get_height() <= 4096, "%s atlas fits old GPUs (4096)" % id)
		var seen := {}
		for yaw in Yard3D.FRAMES_PER_PHASE:
			var f := Yard3D.texture(id, float(yaw) * Yard3D.YAW_STEP, 0.0)
			check(f is AtlasTexture, "%s facing %d comes from the atlas without baking" % [id, yaw])
			if f is AtlasTexture:
				seen[(f as AtlasTexture).region.position] = true
		check(seen.size() == Yard3D.FRAMES_PER_PHASE, "%s has 24 different frames" % id)
	# frames are not empty and turning shows a different picture
	var img := ArtLib.tex("y3d_mailbox").get_image()
	var fp := Yard3D.frame_px("mailbox")
	var solid := 0
	for y in range(0, fp, 4):
		for x in range(0, fp, 4):
			if img.get_pixel(x, y).a > 0.5:
				solid += 1
	check(solid > 20, "the mailbox front frame is drawn")
	var back_i := 12   # 180 degrees
	var diff := 0
	for y in range(0, fp, 4):
		for x in range(0, fp, 4):
			var a := img.get_pixel(x, y)
			var b := img.get_pixel((back_i % Yard3D.atlas_cols("mailbox")) * fp + x, (back_i / Yard3D.atlas_cols("mailbox")) * fp + y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a) > 0.4:
				diff += 1
	check(diff > 30, "the back of the mailbox looks different from its front")
	# the windmill sails turn: phases give different frames
	var w0 := Yard3D.texture("windmill", 0.0, 0.0) as AtlasTexture
	var w1 := Yard3D.texture("windmill", 0.0, 0.7) as AtlasTexture
	check(w0 != null and w1 != null and w0.region != w1.region, "windmill sails move between phases")
	check(Yard3D.SAILS_PHASES == 4 and Yard3D.phases_of("windmill") == 4 and Yard3D.phases_of("tree") == 1, "phase counts")


func test_atlas_missing_falls_back_and_stays_out_of_preload() -> void:
	ArtLib.disabled = true
	check(Yard3D.texture("tree", 0.0, 0.0) == null, "without the atlas the headless fallback is the flat picture")
	ArtLib.disabled = false
	for p in Preloader.asset_paths():
		check(not p.get_file().begins_with("y3d_"), "atlases load on demand, not at boot")
