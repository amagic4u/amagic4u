class_name PathGuide
extends RefCounted
## Where the stone path runs in the home background (bg_full.png), so the gardener always stands on it,
## whatever the screen shape. Rows are [image y, image x of the path centre] measured on the 756x1344 picture.

const IMG := Vector2(756.0, 1344.0)
const ROWS := [[560, 430], [640, 440], [700, 480], [780, 510], [850, 480], [880, 440], [930, 320], [1000, 235],
		[1085, 225], [1155, 260], [1250, 315], [1320, 385]]


## Cover-fit of the picture on a w x h screen (same maths as the Backdrop): scale and top-left corner.
static func fit(w: float, h: float) -> Dictionary:
	var k := maxf(w / IMG.x, h / IMG.y)
	var sz := IMG * k
	return {"k": k, "x": (w - sz.x) * 0.5, "y": (h - sz.y) * 0.5}


## Path centre (image x) at an image row, interpolated between the measured rows.
static func image_x(img_y: float) -> float:
	if img_y <= ROWS[0][0]:
		return float(ROWS[0][1])
	for i in range(1, ROWS.size()):
		if img_y <= ROWS[i][0]:
			var a: Array = ROWS[i - 1]
			var b: Array = ROWS[i]
			return lerpf(float(a[1]), float(b[1]), (img_y - float(a[0])) / float(b[0] - a[0]))
	return float(ROWS[ROWS.size() - 1][1])


## Screen x (viewport coordinates) of the path centre at a screen row.
static func screen_x(screen_y: float, w: float, h: float) -> float:
	var f := fit(w, h)
	var img_y := (screen_y - float(f["y"])) / float(f["k"])
	return float(f["x"]) + image_x(img_y) * float(f["k"])
