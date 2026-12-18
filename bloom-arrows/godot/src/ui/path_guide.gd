class_name PathGuide
extends RefCounted
## Where the stone path runs in the home background (bg_full.png), so the gardener always stands on it,
## whatever the screen shape. Rows are [image y, image x of the path centre] measured on the 756x1344 picture.

const IMG := Vector2(756.0, 1344.0)
const ROWS := [[560, 430, 70], [640, 440, 60], [700, 480, 55], [780, 510, 70], [850, 480, 60], [880, 440, 60],
		[930, 320, 100], [1000, 235, 105], [1085, 225, 100], [1155, 260, 70], [1250, 315, 90], [1320, 385, 90]]
## Third value = half of the width the stones span on that row. Only the inner part of it is used for standing
## (the kerb and grass at the edges are not path), so both soles always stay on stone.
const STAND_SHARE := 0.4
const WATER_MAX := 220.0   # farthest she walks to water the flowers (screen px)
const RIGHT_REACH := 2.1   # the pot stands farther out from the path centre than the bed does (x half widths)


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


## Half width of the path (image px) at an image row.
static func half_width(img_y: float) -> float:
	if img_y <= ROWS[0][0]:
		return float(ROWS[0][2])
	for i in range(1, ROWS.size()):
		if img_y <= ROWS[i][0]:
			var a: Array = ROWS[i - 1]
			var b: Array = ROWS[i]
			return lerpf(float(a[2]), float(b[2]), (img_y - float(a[0])) / float(b[0] - a[0]))
	return float(ROWS[ROWS.size() - 1][2])


## The stretch of the path she may stand on at a screen row: [left, right] in viewport x.
static func screen_span(screen_y: float, w: float, h: float) -> Vector2:
	var f := fit(w, h)
	var img_y := (screen_y - float(f["y"])) / float(f["k"])
	var c := float(f["x"]) + image_x(img_y) * float(f["k"])
	var hw := half_width(img_y) * STAND_SHARE * float(f["k"])
	return Vector2(c - hw, c + hw)


## As close to want_x (the screen middle) as the path allows.
static func stand_x(screen_y: float, w: float, h: float, want_x: float) -> float:
	var sp := screen_span(screen_y, w, h)
	return clampf(want_x, sp.x, sp.y)


## Screen x (viewport coordinates) of the path centre at a screen row.
static func screen_x(screen_y: float, w: float, h: float) -> float:
	var f := fit(w, h)
	var img_y := (screen_y - float(f["y"])) / float(f["k"])
	return float(f["x"]) + image_x(img_y) * float(f["k"])


## How far left (negative, screen px) she walks from `from_x` to reach the flower bed at the path's left edge to water it.
## 0 when the edge is too close to bother (< 30 px) or the picture has no room; capped so she stays near the path.
static func water_dx(screen_y: float, w: float, h: float, from_x: float) -> float:
	var f := fit(w, h)
	var img_y := (screen_y - float(f["y"])) / float(f["k"])
	var edge := float(f["x"]) + (image_x(img_y) - half_width(img_y) * 1.7) * float(f["k"])   # onto the kerb, right in front of the bed
	var dx := maxf(edge - from_x, -WATER_MAX)
	return dx if dx < -30.0 else 0.0


## The same for the pot and watering can at the path's right edge: how far right (positive, screen px) she walks.
## 0 when it is too close (< 30 px); capped, and kept on screen.
static func water_dx_right(screen_y: float, w: float, h: float, from_x: float) -> float:
	var f := fit(w, h)
	var img_y := (screen_y - float(f["y"])) / float(f["k"])
	var edge := float(f["x"]) + (image_x(img_y) + half_width(img_y) * RIGHT_REACH) * float(f["k"])
	var dx := minf(edge - from_x, WATER_MAX)
	dx = minf(dx, w - 60.0 - from_x)
	return dx if dx > 30.0 else 0.0
