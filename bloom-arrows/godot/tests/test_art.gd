extends TestCase
## Illustrated art is optional: every drawing site must fall back to code when images are missing,
## and the images that exist must keep their meaning (flower colours, plot sizes).

func test_disabled_returns_null_and_flower_falls_back() -> void:
	ArtLib.disabled = true
	check(ArtLib.tex("flower_pink_full") == null, "disabled -> null")
	check(not ArtLib.has("plot_empty"), "disabled -> has() false")
	var holder := Node2D.new()
	check(not FlowerArt.draw_art(holder, Vector2.ZERO, 120.0, 3, 1.0, 0.0), "no art -> draw_art reports false")
	holder.free()
	ArtLib.disabled = false


func test_missing_file_is_null_not_error() -> void:
	check(ArtLib.tex("does_not_exist_xyz") == null, "missing image -> null")


func test_flower_images_have_expected_dominant_colour() -> void:
	var want := {"pink": "r", "yellow": "rg", "purple": "rb"}
	for c in want:
		var tex := ArtLib.tex("flower_%s_full" % c)
		if tex == null:
			continue   # art not shipped: nothing to verify
		var img := tex.get_image()
		var sr := 0.0
		var sg := 0.0
		var sb := 0.0
		var n := 0.0
		for y in range(0, img.get_height(), 4):
			for x in range(0, img.get_width(), 4):
				var px := img.get_pixel(x, y)
				if px.a < 0.9:
					continue
				var is_leaf := px.g > px.r * 1.15 and px.g > px.b * 1.15
				if is_leaf:
					continue
				sr += px.r
				sg += px.g
				sb += px.b
				n += 1.0
		check(n > 200.0, "%s: petals found" % c)
		var r := sr / n
		var g := sg / n
		var b := sb / n
		match c:
			"pink":
				check(r > g * 1.3 and r > b, "pink petals are red-dominant")
			"yellow":
				check(r > b * 1.5 and g > b * 1.3, "yellow petals have low blue")
			"purple":
				check(b > g * 1.1 and r > g, "purple petals have blue and red above green")


func test_tile_depth_levels_are_distinct_and_monotonic() -> void:
	for arr in [TileArt.DEPTH_SIZE, TileArt.DEPTH_SHADOW, TileArt.DEPTH_BEVEL, TileArt.DEPTH_BEVEL_W, TileArt.DEPTH_THICK, TileArt.DEPTH_GLOSS, TileArt.DEPTH_INNER]:
		check(arr.size() == 3, "three levels")
		check(arr[0] <= arr[1] and arr[1] < arr[2], "non-decreasing and strong > normal")
	# soft draws no extra face effects
	for arr in [TileArt.DEPTH_SHADOW, TileArt.DEPTH_BEVEL, TileArt.DEPTH_BEVEL_W, TileArt.DEPTH_THICK, TileArt.DEPTH_GLOSS, TileArt.DEPTH_INNER]:
		check(arr[0] == 0.0, "soft level is flat")
	# strong is clearly stronger than normal, not a nuance
	check(TileArt.DEPTH_THICK[2] >= TileArt.DEPTH_THICK[1] * 1.6, "thickness band clearly differs")
	check(TileArt.DEPTH_GLOSS[2] >= TileArt.DEPTH_GLOSS[1] * 1.8, "gloss clearly differs")


func _alpha_mask(img: Image, n: int) -> PackedByteArray:
	var im := img.duplicate() as Image
	im.resize(n, n, Image.INTERPOLATE_BILINEAR)
	var m := PackedByteArray()
	m.resize(n * n)
	for y in n:
		for x in n:
			m[y * n + x] = 1 if im.get_pixel(x, y).a > 0.5 else 0
	return m


func _mean_rgb(img: Image) -> Color:
	var r := 0.0
	var g := 0.0
	var b := 0.0
	var n := 0.0
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var px := img.get_pixel(x, y)
			if px.a > 0.9:
				r += px.r
				g += px.g
				b += px.b
				n += 1.0
	return Color(r / maxf(n, 1.0), g / maxf(n, 1.0), b / maxf(n, 1.0))


func test_item_icons_have_distinct_silhouettes() -> void:
	## The five block items must be told apart by outline (colour-blind safe). Pairs whose
	## outlines overlap a lot (round seed vs round fruit) must at least differ in fill colour.
	var masks: Array = []
	var means: Array = []
	for i in 5:
		var tex := ArtLib.tex("tile_item_%d" % i)
		if tex == null:
			return   # art not shipped
		masks.append(_alpha_mask(tex.get_image(), 32))
		means.append(_mean_rgb(tex.get_image()))
	for a in 5:
		for b in range(a + 1, 5):
			var inter := 0
			var uni := 0
			for k in (masks[a] as PackedByteArray).size():
				var pa: int = (masks[a] as PackedByteArray)[k]
				var pb: int = (masks[b] as PackedByteArray)[k]
				inter += pa & pb
				uni += pa | pb
			var iou := float(inter) / maxf(1.0, float(uni))
			check(iou < 0.96, "items %d/%d silhouettes nearly identical (IoU %.2f)" % [a, b, iou])
			if iou >= 0.8:
				var d := Vector3((means[a] as Color).r - (means[b] as Color).r, (means[a] as Color).g - (means[b] as Color).g, (means[a] as Color).b - (means[b] as Color).b).length()
				check(d > 0.12, "items %d/%d similar outline AND fill colour (IoU %.2f, dRGB %.2f)" % [a, b, iou, d])


func test_item_and_special_icons_have_no_magenta_fringe() -> void:
	var names: Array = []
	for i in 5:
		names.append("tile_item_%d" % i)
	for s in ["bomb", "rainbow", "jump", "well", "rake", "color_change"]:
		names.append("tile_special_" + s)
	for nm in names:
		var tex := ArtLib.tex(nm)
		if tex == null:
			continue
		var img := tex.get_image()
		var bad := 0
		for y in img.get_height():
			for x in img.get_width():
				var px := img.get_pixel(x, y)
				if px.a > 0.6 and px.r > 0.8 and px.b > 0.8 and px.g < 0.35:
					bad += 1
		check(bad < 6, "%s has %d magenta-ish opaque pixels" % [nm, bad])


func test_clay_tiles_exist_and_style_falls_back() -> void:
	for i in 5:
		var t := ArtLib.tex("tile_clay_%d" % i)
		check(t != null, "clay tile %d exists" % i)
		if t != null:
			check(t.get_width() == 256 and t.get_height() == 256, "clay tile is 256 px square")
			var img := t.get_image()
			check(img.get_pixel(2, 2).a < 0.05, "corner is transparent (magenta removed)")
			check(img.get_pixel(128, 128).a > 0.95, "centre is opaque")
	for n in ["bomb", "rainbow", "jump", "well", "rake", "color_change"]:
		check(ArtLib.tex("tile_clay_" + n) != null, "clay special %s exists" % n)
	for ty in [Tile.Type.BOMB, Tile.Type.RAINBOW, Tile.Type.JUMP, Tile.Type.PORTAL, Tile.Type.RAKE, Tile.Type.COLOR_CHANGE]:
		check(TileArt.clay_tex_for(Tile.of(ty)) != null, "clay special type %d has art" % ty)
	ArtLib.disabled = true
	check(TileArt.clay_tex(0) == null, "no art -> classic look is used")
	ArtLib.disabled = false
	# the draw call works in both styles
	var holder := Node2D.new()
	var tile := Tile.new()
	tile.type = Tile.Type.ARROW
	tile.color_id = 3
	for st in [0, 1]:
		TileArt.style = st
		TileArt.draw_tile(holder, Vector2(50, 50), 90.0, tile, {"selected": true})
	TileArt.style = 1
	holder.free()


func test_popup_panel_bottom_band_is_clean_paper() -> void:
	# Every popup shares panel_popup.png; its bottom paper band once held cut leaf tips and flat white blocks.
	var img: Image = load("res://assets/art/panel_popup.png").get_image()
	var n := 0
	var sum := 0.0
	var sum2 := 0.0
	for y in range(305, 385):
		for x in range(222, 452):
			var c := img.get_pixel(x, y)
			check(c.a > 0.99, "paper band is opaque")
			check(not (c.g > c.r + 0.02), "no green leaf pixels in the paper band (%d,%d)" % [x, y])
			var v := (c.r + c.g + c.b) / 3.0
			sum += v
			sum2 += v * v
			n += 1
	var mean := sum / n
	var sd := sqrt(maxf(0.0, sum2 / n - mean * mean))
	check(sd < 0.06, "paper band has no flat blocks or leaf shapes (sd %.3f)" % sd)
	# white slivers above the top wood bar are transparent now
	var white := 0
	for x in range(100, 200):
		var c := img.get_pixel(x, 30)
		if c.a > 0.5 and c.r > 0.92 and c.g > 0.92 and c.b > 0.92:
			white += 1
	eq(white, 0, "no white sliver above the frame")


func test_portrait_expression_pictures_are_clean() -> void:
	for mood in ["worried", "cheer"]:
		var t := ArtLib.tex("hud_portrait_" + mood)
		check(t != null and t.get_width() == 256 and t.get_height() == 256, "%s picture is 256 px" % mood)
		if t == null:
			continue
		var img := t.get_image()
		check(img.get_pixel(2, 2).a < 0.05, "%s: corner is transparent" % mood)
		check(img.get_pixel(128, 150).a > 0.95, "%s: face is opaque" % mood)
		var magenta := 0
		for y in 256:
			for x in 256:
				var c := img.get_pixel(x, y)
				if c.a > 0.2 and c.r > 0.8 and c.b > 0.8 and c.g < 0.45:
					magenta += 1
		check(magenta < 40, "%s: no magenta left (%d)" % [mood, magenta])


func test_gardener_poses_share_one_canvas_with_soles_on_the_bottom() -> void:
	var w := -1
	var h := -1
	for pose in ["idle", "happy", "cheer", "oops", "worried", "sad", "wave"]:
		var t := ArtLib.tex("gardener_" + pose)
		check(t != null, "%s pose exists" % pose)
		if t == null:
			continue
		if w < 0:
			w = t.get_width()
			h = t.get_height()
		eq(t.get_width(), w, "%s: same canvas width" % pose)
		eq(t.get_height(), h, "%s: same canvas height" % pose)
		check(absi(t.get_height() - 520) <= 3, "%s: about 520 px tall (%d)" % [pose, t.get_height()])
		var img := t.get_image()
		check(img.get_pixel(1, 1).a < 0.05, "%s: corner is transparent" % pose)
		var feet := 0
		for x in img.get_width():
			if img.get_pixel(x, img.get_height() - 2).a > 0.5:
				feet += 1
		check(feet > 10, "%s: boots touch the bottom row (%d)" % [pose, feet])
		var magenta := 0
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.2 and c.r > 0.8 and c.b > 0.8 and c.g < 0.45:
					magenta += 1
		check(magenta < 40, "%s: no magenta left (%d)" % [pose, magenta])


func test_wave_behaviour_uses_the_waving_picture() -> void:
	eq(Mascot.idle_motion(Mascot.Idle.WAVE, 1.0)["pose"], "wave", "waving idle -> wave picture")
	eq(Mascot.idle_motion(Mascot.Idle.WATER, 1.0)["pose"], "rig_walk" if GardenerRig.available() else "water", "watering idle -> the jointed body pours")
	check(ArtLib.tex("gardener_water") != null, "water picture ships")
	check(ArtLib.tex("gardener_wave") != null, "wave picture ships")


func test_changing_direction_shows_the_three_quarter_picture() -> void:
	var m := Mascot.new()
	TestCase.tree.root.add_child(m)
	m.mood = Mascot.Mood.IDLE
	m._idle = Mascot.Idle.WATER
	m._trip_to = Vector2(-200.0, 0.0)
	m._idle_t = 0.05   # the trip starts by turning towards the flowers on the left
	EffectsPref.reduced = false
	m._step_idle(0.016)
	check(m._turn_t > 0.0, "facing changed -> the turn picture shows")
	eq(m._turn_x, -1.0, "she now faces left, not squashed")
	for _i in 30:
		m._step_idle(0.016)
	eq(m._turn_t, 0.0, "the turn picture ends after a moment")
	m.free()


func test_walking_to_the_flowers_uses_the_jointed_parts() -> void:
	check(GardenerRig.available(), "the rig parts ship")
	var to := Vector2(-200.0, 0.0)
	var t := Mascot.TRIP_TURN + 0.1
	var steps := {}
	while t < Mascot.TRIP_TURN + Mascot.trip_leg(to) - 0.1:
		var im := Mascot.idle_motion(Mascot.Idle.WATER, t, to)
		eq(im["pose"], "rig_walk", "walking draws the jointed body")
		steps[snappedf(float(im["step"]), 0.5)] = true
		t += 0.05
	check(steps.size() > 3, "the stride phase keeps advancing")
	var pour_im := Mascot.idle_motion(Mascot.Idle.WATER, Mascot.TRIP_TURN + Mascot.trip_leg(to) + 1.4, to)
	eq(pour_im["pose"], "rig_walk", "pouring is drawn with the jointed body too")
	check(float(pour_im["pour"]) > 0.9, "and the can is tipped")


func test_rig_joint_angles_swing_opposite_and_lift_one_foot_at_a_time() -> void:
	for i in 16:
		var ph := TAU * float(i) / 16.0
		var a := GardenerRig.angles(ph)
		check(absf(float(a["leg_near"]) + float(a["leg_far"])) < 0.0001, "legs swing opposite at %.2f" % ph)
		check(float(a["lift_near"]) >= 0.0 and float(a["lift_far"]) >= 0.0, "feet only lift")
		check(float(a["lift_near"]) == 0.0 or float(a["lift_far"]) == 0.0, "never both feet up")
		check(float(a["arm_near"]) * float(a["leg_near"]) <= 0.0001, "the near arm swings against the near leg")
		check(float(a["bob"]) <= 0.0, "the body only rises")
	var g := GardenerRig.geometry()
	check(float(g["scale"]) > 0.0 and float(g["ground"]) > float(g["x0"]) * 0.5, "geometry is sane")


func test_rig_secondary_motion_is_smooth_and_small() -> void:
	var prev := GardenerRig.angles(0.0)
	for i in range(1, 201):
		var a := GardenerRig.angles(TAU * float(i) / 200.0)
		for k in ["lift_near", "lift_far", "bob", "sway", "nod", "twist"]:
			check(absf(float(a[k]) - float(prev[k])) < 0.9, "%s has no jump at step %d" % [k, i])
		check(absf(float(a["sway"])) <= GardenerRig.SWAY + 0.001, "hips sway stays small")
		check(absf(float(a["twist"])) <= 0.05, "the torso twist stays small")
		prev = a


func test_stride_phase_follows_the_distance_walked() -> void:
	var to := Vector2(-300.0, -200.0)
	var leg := Mascot.trip_leg(to)
	var prev := 0.0
	var t := Mascot.TRIP_TURN
	while t < Mascot.TRIP_TURN + leg:
		var w := Mascot.water_trip(t, to, true, 50.0)
		check(float(w["step"]) >= prev - 0.0001, "the stride never runs backwards going out")
		prev = float(w["step"])
		t += 0.02
	var out_end := float(Mascot.water_trip(Mascot.TRIP_TURN + leg - 0.001, to, true, 50.0)["step"])
	eq(snappedf(out_end, 0.1), snappedf(to.length() / 50.0, 0.1), "the stride covers exactly the distance to the flowers")
	var back_start := float(Mascot.water_trip(Mascot.TRIP_TURN + leg + Mascot.TRIP_POUR + 0.001, to, true, 50.0)["step"])
	check(absf(back_start - out_end) < 0.1, "the way back continues the stride, no jump")
	var back_end := float(Mascot.water_trip(Mascot.trip_len(to) - Mascot.TRIP_END - 0.001, to, true, 50.0)["step"])
	eq(snappedf(back_end, 0.1), snappedf(2.0 * to.length() / 50.0, 0.1), "and covers the same distance again")


func test_front_and_back_sets_are_installed_and_picked_by_direction() -> void:
	check(GardenerRig.available_view("front"), "front pictures installed")
	check(GardenerRig.available_view("back"), "back pictures installed")
	eq(GardenerRig.view_for(Vector2(0.0, 100.0)), "front", "coming down the screen = front")
	eq(GardenerRig.view_for(Vector2(10.0, -100.0)), "back", "going up = back")
	eq(GardenerRig.view_for(Vector2(100.0, -20.0)), "side", "along the path = side")
	eq(GardenerRig.view_for(Vector2(50.0, 70.0), "back"), "back", "a diagonal keeps what she shows (no flicker)")
	eq(GardenerRig.view_for(Vector2.ZERO, "front"), "front", "not walking keeps the set")
	var mid := Mascot.water_trip(Mascot.TRIP_TURN + 0.5, Vector2(0.0, -300.0), true, 50.0, PackedVector2Array([Vector2.ZERO, Vector2(0.0, -300.0)]), 400.0)
	eq(GardenerRig.view_for(Vector2(mid["dir"])), "back", "walking straight up the path shows her back")
	var home := Mascot.water_trip(Mascot.trip_len(Vector2(0.0, -300.0), PackedVector2Array([Vector2.ZERO, Vector2(0.0, -300.0)])) - Mascot.TRIP_END - 0.3, Vector2(0.0, -300.0), true, 50.0, PackedVector2Array([Vector2.ZERO, Vector2(0.0, -300.0)]), 400.0)
	eq(GardenerRig.view_for(Vector2(home["dir"])), "front", "coming home shows her front")


func test_turntable_has_sixteen_painted_pictures_and_mirrors_nothing() -> void:
	check(Turntable.available(), "the nine turntable pictures are installed")
	var seen := {}
	for step in Turntable.STEPS:
		var pk := Turntable.pick(Turntable.STEP_DEG * step)
		check(int(pk["index"]) >= 0 and int(pk["index"]) <= 15, "direction %d maps to an installed picture" % step)
		seen[int(pk["index"])] = true
		check(not bool(pk["mirror"]), "direction %d is not mirrored" % step)
	eq(seen.size(), 16, "all painted pictures (both 22.5 degree ones included) are used")
	eq(Turntable.pick(22.5)["index"], 1, "22.5 degrees right = its own painted picture")
	eq(Turntable.pick(337.5)["index"], Turntable.LEFT_22, "22.5 degrees left = its own painted picture")
	eq(Turntable.pick(0.0)["index"], 0, "0 degrees = front")
	eq(Turntable.pick(90.0)["index"], 4, "90 degrees = side")
	eq(Turntable.pick(180.0)["index"], 8, "180 degrees = back")
	eq(Turntable.pick(270.0)["index"], Turntable.LEFT_VIEW, "270 degrees = its own painted left view")
	eq(Turntable.pick(270.0)["mirror"], false, "...which is not a mirror")
	eq(Turntable.pick(315.0)["index"], 10, "315 degrees = painted 45 degrees to the left")
	eq(Turntable.pick(292.5)["index"], 11, "292.5 degrees = painted 67.5 degrees to the left (the can stays in the same hand)")
	eq(Turntable.pick(247.5)["index"], 12, "247.5 degrees = painted left, turned slightly away")
	eq(Turntable.pick(225.0)["index"], 13, "225 degrees = painted 135 degrees to the left")
	eq(Turntable.pick(202.5)["index"], 14, "202.5 degrees = painted 157.5 degrees to the left")
	eq(Turntable.pick(-90.0)["index"], Turntable.LEFT_VIEW, "negative angles wrap round (-90 = 270 = left)")
	eq(Turntable.pick(-270.0)["index"], 4, "...and -270 = 90 = right")
	eq(Turntable.pick(10.0)["index"], 0, "angles snap to the nearest step")
	eq(Turntable.pick(12.0)["index"], 1, "...and 12 degrees is closer to 22.5 than to 0")


func test_every_facing_step_has_an_installed_picture_set_and_the_far_side_mirrors() -> void:
	for v in GardenerRig.STEP_VIEWS:
		check(GardenerRig.available_view(v), "set %s is installed" % v)
	var seen := {}
	for step in 16:
		var pk := GardenerRig.set_for(22.5 * step)
		seen[String(pk["view"])] = true
		eq(bool(pk["mirror"]), step > 8, "step %d mirrors only past the back view" % step)
		if step > 8:
			eq(String(pk["view"]), String(GardenerRig.set_for(22.5 * (16 - step))["view"]), "step %d uses the set of step %d" % [step, 16 - step])
	eq(seen.size(), 9, "nine different sets cover the 16 directions")
	eq(String(GardenerRig.set_for(0.0)["view"]), "front", "0 = toward us")
	eq(String(GardenerRig.set_for(90.0)["view"]), "y90", "90 = side")
	eq(String(GardenerRig.set_for(180.0)["view"]), "back", "180 = away")
	eq(bool(GardenerRig.set_for(270.0)["mirror"]), true, "270 = the side set, mirrored")


func test_the_gardener_is_drawn_from_one_full_body_picture_per_direction() -> void:
	check(Mascot.USE_FULL_BODY, "walking, standing and pouring use the full-body pictures")
	check(Turntable.available(), "all nine full-body pictures ship")
	for i in Turntable.VIEWS:
		var im := ArtLib.tex("turn_%d" % i).get_image()
		var bottom := im.get_height() - 1
		var opaque_feet := 0
		for x in im.get_width():
			if im.get_pixel(x, bottom - 3).a > 0.5:
				opaque_feet += 1
		check(opaque_feet > 8, "view %d stands on the bottom edge (soles are the pivot)" % i)
		check(im.get_pixel(0, 0).a < 0.05 and im.get_pixel(im.get_width() - 1, 0).a < 0.05, "view %d has a transparent background" % i)


func test_mood_pictures_share_the_standing_scale_and_the_hat_rose() -> void:
	for m in Turntable.MOODS:
		check(Turntable.has_mood(m), "mood picture %s ships" % m)
		var im := ArtLib.tex("gm_" + m).get_image()
		check(im.get_pixel(0, 0).a < 0.05 and im.get_pixel(im.get_width() - 1, 0).a < 0.05, "%s has a transparent background" % m)
		var feet := 0
		for x in im.get_width():
			for y in range(im.get_height() - 4, im.get_height()):
				if im.get_pixel(x, y).a > 0.5:
					feet += 1
		check(feet > 0, "%s touches the bottom edge" % m)
		eq(im.get_width() % 2, 0, "%s has an even width (centred on the canvas)" % m)
	check(not Turntable.has_mood("nonsense"), "an unknown mood is not drawn")


func test_pouring_pictures_share_the_standing_scale_and_the_spout_is_on_the_right() -> void:
	check(Turntable.has_pour(), "gp_prepare and gp_water exist")
	var a := ArtLib.tex("gp_prepare")
	var b := ArtLib.tex("gp_water")
	check(a != null and b != null and absf(a.get_height() - b.get_height()) < 16, "both pouring pictures have about the same height")
	check(absf(a.get_height() - ArtLib.tex("gs_0").get_height()) < 40, "same scale as the standing picture")
	check(Turntable.SPOUT_WATER.x > 0.5 and Turntable.SPOUT_PREPARE.x > 0.5, "the spout is on the viewer's right")


func test_the_painted_left_view_has_the_same_canvas_height_and_eight_walking_frames() -> void:
	eq(Turntable.walk_count(Turntable.LEFT_VIEW), 8, "the left view has 8 walking frames")
	var h := ArtLib.tex("gs_0").get_height()
	check(Turntable.stand_tex(Turntable.LEFT_VIEW) == ArtLib.tex("gs_%d" % Turntable.LEFT_VIEW), "the left view stands on its own picture")
	check(absf(Turntable.stand_tex(Turntable.LEFT_VIEW).get_height() / float(h) - 1.0) < 0.12, "left standing picture is on about the standing canvas height (sizes are normalised)")
	for n in 8:
		check(absf(ArtLib.tex("gw_%d_%d" % [Turntable.LEFT_VIEW, n]).get_height() / float(h) - 1.0) < 0.12, "left walking frame %d is on about the standing canvas height" % n)


func test_the_five_painted_left_diagonals_have_the_standing_canvas_height_and_walking_frames() -> void:
	var h := ArtLib.tex("gs_0").get_height()
	for v in range(10, 15):
		eq(Turntable.walk_count(v), _frames(v), "view %d has its walking frames" % v)
		check(Turntable.stand_tex(v) == ArtLib.tex("gs_%d" % v), "view %d stands on its own picture" % v)
		check(absf(Turntable.stand_tex(v).get_height() / float(h) - 1.0) < 0.12, "view %d standing picture is on about the standing canvas height" % v)
		for n in _frames(v):
			check(absf(ArtLib.tex("gw_%d_%d" % [v, n]).get_height() / float(h) - 1.0) < 0.12, "view %d walking frame %d is on about the standing canvas height" % [v, n])


func test_walking_frames_are_optional_and_cycle_evenly() -> void:
	eq(Turntable.walk_count(4), Turntable.walk_count(4), "counting is stable")
	for v in Turntable.VIEWS:
		var n := Turntable.walk_count(v)
		check(n == 0 or n >= 2, "view %d has no frames or at least two" % v)
		if n > 0:
			check(ArtLib.has("gw_%d_%d" % [v, n - 1]), "view %d: every counted frame exists" % v)
	eq(Turntable.frame_at(4, 0.0), 0, "the cycle starts on frame 0")
	eq(Turntable.frame_at(4, 0.26), 1, "a quarter later: frame 1")
	eq(Turntable.frame_at(4, 0.99), 3, "just before the end: the last frame")
	eq(Turntable.frame_at(4, 1.0), 0, "and it wraps")
	eq(Turntable.frame_at(4, -0.1), 3, "negative phases wrap too")
	eq(Turntable.frame_at(0, 0.5), 0, "no frames: 0")


func test_every_direction_has_a_four_frame_walking_cycle_on_the_standing_canvas_height() -> void:
	for v in Turntable.VIEWS:
		eq(Turntable.walk_count(v), _frames(v), "view %d walking frames" % v)
		var stand := ArtLib.tex("turn_%d" % v)
		for f in _frames(v):
			var t := ArtLib.tex("gw_%d_%d" % [v, f])
			check(t != null and absf(t.get_height() / float(ArtLib.tex("gs_0").get_height()) - 1.0) < 0.15, "view %d frame %d is about as tall as the standing picture (one draw scale, sizes normalised)" % [v, f])


func test_standing_pictures_match_the_walking_style_and_canvas_height() -> void:
	for v in Turntable.VIEWS:
		check(ArtLib.has("gs_%d" % v), "view %d has a standing picture in the walking style" % v)
		var st := Turntable.stand_tex(v)
		check(absf(st.get_height() / float(ArtLib.tex("gs_0").get_height()) - 1.0) < 0.15, "view %d: standing picture is on about the same canvas height (one draw scale)" % v)
		check(Turntable.stand_tex(v) == ArtLib.tex("gs_%d" % v), "view %d draws the new standing picture" % v)


func test_every_picture_has_a_stride_length_for_its_walking_cycle() -> void:
	for v in 15:
		var c := Turntable.cycle_h(v)
		check(c >= 0.4 and c <= 0.85, "view %d: a cycle covers %.2f of her height" % [v, c])


func test_left_pouring_pictures_are_optional_and_the_spout_is_on_the_left() -> void:
	check(Turntable.SPOUT_WATER_L.x < 0.5 and Turntable.SPOUT_PREPARE_L.x < 0.5, "the left-facing spout is on the viewer's left")
	if Turntable.has_pour_left():
		check(absf(ArtLib.tex("gp_prepare_l").get_height() - ArtLib.tex("gp_prepare").get_height()) < 40, "left pour is on the same scale as the right pour")


func test_every_painted_view_including_both_22_degree_ones_walks_in_four_frames() -> void:
	for v in range(16):
		eq(Turntable.walk_count(v), _frames(v), "painted view %d walking frames" % v)
		check(ArtLib.has("gs_%d" % v), "painted view %d has a standing picture" % v)
		var c := Turntable.cycle_h(v)
		check(c >= 0.4 and c <= 0.85, "view %d stride per cycle is plausible" % v)


## The front, side and diagonal views walk in eight frames (two steps of four), every other view in four.
func _frames(view: int) -> int:
	return 8 if view in [0, 2, 4, 6, 9, 10, 13] else 4


func test_standing_picture_is_the_contact_frame_so_a_walk_starts_without_a_jump() -> void:
	for v in range(1, 16):
		var contact := 0 if _frames(v) == 8 else 2
		var a := ArtLib.tex("gs_%d" % v).get_image()
		var b := ArtLib.tex("gw_%d_%d" % [v, contact]).get_image()
		check(a.get_size() == b.get_size() and a.get_data() == b.get_data(), "view %d stands on its contact frame %d" % [v, contact])


func test_measured_frame_timing_of_the_side_views_covers_one_cycle() -> void:
	for v in [4, 9]:
		var total := 0.0
		for x in Turntable.FRAME_SPAN[v]:
			total += float(x)
		eq((Turntable.FRAME_SPAN[v] as Array).size(), _frames(v), "view %d: one share per frame" % v)
		check(absf(total - 1.0) < 0.001, "view %d: the shares make one cycle" % v)
		for n in 8:
			eq(Turntable.frame_for(v, 8, Turntable.frame_start(v, n) + 0.001), n, "view %d: frame %d starts where its share starts" % [v, n])


func test_turning_on_the_spot_uses_only_the_passing_frames_never_the_wide_contact_pose() -> void:
	for v in range(1, 16):
		for k in 8:
			var f := Turntable.frame_for(v, _frames(v), Turntable.pivot_phase(v, float(k) / Turntable.PIVOT_HZ + 0.01))
			var ok: bool = (f == 1 or f == 2) if _frames(v) == 8 else (f == 1 or f == 3)
			check(ok, "view %d step %d shows a passing frame" % [v, k])


## First row (from the top) of a picture that holds a solid pixel: where the hat starts.
func _hat_top(name: String) -> int:
	var img := ArtLib.tex(name).get_image()
	if img.is_compressed():
		img.decompress()
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				return y
	return -1


func test_the_head_does_not_jump_between_walking_frames_or_directions() -> void:
	var ref := _hat_top("gs_0")
	for v in 16:
		for n in _frames(v):
			var top := _hat_top("gw_%d_%d" % [v, n])
			check(absi(top - ref) <= 4, "view %d frame %d: hat top %d is near the standing hat top %d" % [v, n, top, ref])


func test_walking_faces_only_the_eight_main_directions_without_flicker() -> void:
	eq(Turntable.walk_heading(100.0, 0.0), 90.0, "a new heading goes to the nearest of the eight directions")
	eq(Turntable.walk_heading(115.0, 90.0), 90.0, "a little past the half way point keeps the old direction")
	eq(Turntable.walk_heading(125.0, 90.0), 135.0, "clearly past it turns")
	eq(Turntable.walk_heading(-50.0, 0.0), 315.0, "negative angles wrap")
	for i in 8:
		check(Turntable.walk_count(int(Turntable.pick(i * 45.0)["index"])) >= 4, "direction %d has walking frames" % i)


func test_each_boot_lands_once_per_cycle_and_kicks_up_a_little_soil() -> void:
	for count in [4, 8]:
		var boots: Array = []
		for f in count:
			var b := Turntable.landing_boot(count, f)
			if b >= 0:
				boots.append(b)
		eq(boots, [0, 1], "%d frames" % count)
	var was := EffectsPref.reduced
	EffectsPref.reduced = false
	var m := Mascot.new()
	m._footfall(8, 0, Vector2.ZERO, 1.0)
	eq(m._dust.size(), Mascot.DUST_PER_STEP)
	m._footfall(8, 0, Vector2.ZERO, 1.0)
	m._footfall(8, 1, Vector2.ZERO, 1.0)
	eq(m._dust.size(), Mascot.DUST_PER_STEP, "the same frame held, or a boot in the air, adds nothing")
	for i in 40:
		m._footfall(8, (i % 2) * 4, Vector2.ZERO, 1.0)
	check(m._dust.size() <= Mascot.DUST_MAX)
	EffectsPref.reduced = true
	m._dust.clear()
	m._footfall(8, 1, Vector2.ZERO, 1.0)
	m._footfall(8, 4, Vector2.ZERO, 1.0)
	eq(m._dust.size(), 0, "calm mode has no puffs")
	EffectsPref.reduced = was
	m.free()
