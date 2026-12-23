extends TestCase
## Picture memory: the many big pictures are stored compressed, and pictures that nobody shows are neither loaded nor shipped.


func test_the_big_picture_sets_are_compressed() -> void:
	for n in ["gw_0_0", "gw_9_7", "gs_0", "gm_wave", "gp_water", "y3d_carousel", "yflower_1_0", "showcase_bg_day"]:
		var t := ArtLib.tex(n)
		check(t != null, "%s ships" % n)
		if t != null:
			check(t.get_image().is_compressed(), "%s is compressed" % n)


func test_every_walking_yard_and_mood_picture_asks_for_the_fine_compression() -> void:
	for f in DirAccess.get_files_at(ArtLib.DIR):
		if not f.ends_with(".png.import"):
			continue
		for p in ["gw_", "gm_", "gp_", "y3d_", "yflower_", "showcase_bg"]:
			if f.begins_with(p):
				var c := ConfigFile.new()
				c.load(ArtLib.DIR + f)
				check(int(c.get_value("params", "compress/mode", 0)) == 2 and bool(c.get_value("params", "compress/high_quality", false)), "%s: import as VRAM compressed, high quality" % f)


func test_retired_pictures_are_not_loaded_at_the_start() -> void:
	var paths := Preloader.asset_paths()
	check(paths.has(ArtLib.DIR + "gs_0.png") and paths.has(ArtLib.DIR + "gw_0_0.png"), "what she shows is loaded")
	for p in paths:
		var n := p.get_file()
		check(not n.begins_with("turn_") and not n.begins_with("rig_back_") and not (n.begins_with("gs_") and n != "gs_0.png"), "%s stays on the disk" % n)


func test_a_whole_turn_asks_for_no_retired_picture() -> void:
	var before := ArtLib._cache.duplicate()
	ArtLib.clear_cache()
	for i in 16:
		Turntable.pick(22.5 * i)
	check(Turntable.available(), "the painted set is complete")
	for n in ArtLib._cache:
		check(not str(n).begins_with("turn_") and not str(n).begins_with("gs_"), "%s was loaded" % n)
	ArtLib._cache = before


func test_yard_pictures_are_let_go_when_the_yard_closes() -> void:
	Yard3D.warm(["tree", "bush"])   # the bush is asked for, but never shown
	check(Yard3D.atlas_frame("tree", 0, 0) != null and ArtLib._cache.has("y3d_tree"), "shown in the yard")
	var held: WeakRef = weakref(ArtLib.tex("y3d_tree"))
	Yard3D.release()
	check(not ArtLib._cache.has("y3d_tree") and Yard3D._atlas_frames.is_empty(), "nothing keeps it")
	check(held.get_ref() == null, "the picture itself is gone")
	check(not ResourceLoader.has_cached(ArtLib.DIR + "y3d_bush.png"), "nor the one that was only loaded ahead")
	check(ArtLib.has("gs_0"), "other pictures stay")
	check(Yard3D.atlas_frame("tree", 0, 0) != null, "and it comes back when needed")
	Yard3D.release()
