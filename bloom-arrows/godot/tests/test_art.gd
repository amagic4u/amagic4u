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
