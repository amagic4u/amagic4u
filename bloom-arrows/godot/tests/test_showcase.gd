extends TestCase
## Flower showcase: backdrop per level band, lawn line aligned with the backdrop, perspective rows, flower budget, fallback.

const SAVE := "user://_test_showcase.json"
const SCREENS := [
	{"ox": 0.0, "w": 720.0, "h": 1280.0, "top": 0.0, "bottom": 0.0},
	{"ox": 0.0, "w": 720.0, "h": 1557.0, "top": 30.0, "bottom": 20.0},
	{"ox": 120.0, "w": 960.0, "h": 1280.0, "top": 0.0, "bottom": 0.0},
]


func after_each() -> void:
	ArtLib.disabled = false
	Layout.debug_insets = null


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.garden.best_level = 10
	return m


func _make(lay: Dictionary, level: int) -> GardenShowcase:
	var sc := GardenShowcase.new()
	sc.setup(_meta(), lay, level)
	return sc


func test_backdrop_follows_the_level_band() -> void:
	for lv in range(1, GardenShowcase.GOLD_FROM):
		eq(GardenShowcase.backdrop_name(lv), "showcase_bg_day")
	for lv in range(GardenShowcase.GOLD_FROM, GardenState.MAX_LEVEL + 1):
		eq(GardenShowcase.backdrop_name(lv), "showcase_bg_gold")
	check(ArtLib.has("showcase_bg_day") and ArtLib.has("showcase_bg_gold"), "both backdrops ship with the game")


func test_lawn_line_and_plants_on_every_screen() -> void:
	for lay in SCREENS:
		for lv in [1, 6, 10]:
			var sc := _make(lay, lv)
			var tag := "%dx%d Lv%d" % [int(lay["w"]), int(lay["h"]), lv]
			check(sc.horizon_y > 100.0 and sc.horizon_y < sc.field_rect.end.y - 200.0, "%s: lawn line %.0f sits above the meadow bottom %.0f" % [tag, sc.horizon_y, sc.field_rect.end.y])
			var list := sc.plants()
			check(list.size() >= 40 and list.size() <= 150, "%s: %d flowers (40-150)" % [tag, list.size()])
			var rare := 0
			for p in list:
				check(float(p["base_y"]) > sc.horizon_y and float(p["base_y"]) <= sc.field_rect.end.y, "%s: plant inside the lawn" % tag)
				check(float(p["x"]) >= 0.0 and float(p["x"]) <= 720.0, "%s: plant inside the screen width" % tag)
				if p["rare"]:
					rare += 1
				else:
					check(absf(float(p["x"]) - sc.lane_x(float(p["s"]))) >= sc.lane_half(float(p["s"])), "%s: ordinary flowers stay off the grass lane" % tag)
					var ratio := float(p["size"]) / (GardenShowcase.FRONT_SIZE * float(p["s"]))
					check(ratio > 0.8 and ratio < 1.2, "%s: size follows depth (%.2f)" % [tag, ratio])
			check(rare >= 3, "%s: %d rare blooms" % [tag, rare])
			sc.free()


func test_layout_is_organic_and_deep() -> void:
	var sc := _make(SCREENS[0], 4)
	var list := sc.plants()
	var ys := {}
	for p in list:
		ys[int(float(p["base_y"]))] = true
	check(ys.size() >= list.size() / 2, "depths are scattered, not a few straight rows (%d distinct of %d)" % [ys.size(), list.size()])
	for i in range(1, list.size()):
		check(float(list[i]["base_y"]) >= float(list[i - 1]["base_y"]), "drawn far to near")
	var near_sum := 0.0
	var far_sum := 0.0
	var nn := 0
	var nf := 0
	for p in list:
		if float(p["s"]) > 0.5:
			near_sum += float(p["size"])
			nn += 1
		else:
			far_sum += float(p["size"])
			nf += 1
	check(nn > 0 and nf > 0 and near_sum / nn > far_sum / nf * 1.5, "nearer flowers are bigger")
	var again := sc.plants()
	eq(again.size(), list.size())
	check(float(again[0]["x"]) == float(list[0]["x"]), "same level, same meadow")
	sc.free()


func test_fallback_without_backdrops_still_builds() -> void:
	ArtLib.disabled = true
	var sc := _make(SCREENS[0], 8)
	var expect := sc.field_rect.position.y + sc.field_rect.size.y * GardenShowcase.HORIZON
	near(sc.horizon_y, expect, 0.01, "falls back to the old horizon share")
	check(sc.plants().size() >= 40, "plants still build")
	sc.free()


func test_changing_level_switches_backdrop_with_a_fade() -> void:
	var sc := _make(SCREENS[0], 5)
	var day: Texture2D = sc._bg.cur
	sc.level = 6
	sc._refresh()
	check(sc._bg.cur != day and sc._bg.prev == day, "6 uses the golden backdrop and keeps the day one for the fade")
	check(sc._bg.fade < 1.0, "fade starts")
	check(sc._bg.step(0.2) and sc._bg.fade < 1.0, "still fading after 0.2 s")
	sc._bg.step(0.2)
	near(sc._bg.fade, 1.0, 0.001, "fade finished after 0.4 s")
	check(not sc._bg.step(0.1), "no redraw once the fade is done")
	sc.free()


func test_backdrops_read_as_day_and_gold() -> void:
	var day := ArtLib.tex("showcase_bg_day").get_image()
	var gold := ArtLib.tex("showcase_bg_gold").get_image()
	var d := day.get_region(Rect2i(0, 0, day.get_width(), int(day.get_height() * 0.15)))
	var g := gold.get_region(Rect2i(0, 0, gold.get_width(), int(gold.get_height() * 0.15)))
	var dc := d.get_region(Rect2i(0, 0, d.get_width(), d.get_height()))
	dc.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	g.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	var dsky := dc.get_pixel(0, 0)
	var gsky := g.get_pixel(0, 0)
	check(gsky.r > gsky.b + 0.2, "golden sky is warm (r %.2f > b %.2f)" % [gsky.r, gsky.b])
	check(dsky.b >= dsky.r - 0.05, "day sky is not warm")
