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


## Where she stands to water the pot at the path's right edge (picture px). The pot is farther back in the garden
## than the path she stands on, so the walk goes right AND up the screen.
const RIGHT_SPOT := Vector2(585.0, 700.0)


## Offset (screen px) from her standing place (from_x, screen_y) to the pot: right and up. ZERO when it is too close
## (< 30 px) or would leave the screen; capped so the walk stays short.
static func water_offset_right(screen_y: float, w: float, h: float, from_x: float) -> Vector2:
	var f := fit(w, h)
	var k := float(f["k"])
	var to := Vector2(float(f["x"]) + RIGHT_SPOT.x * k - from_x, float(f["y"]) + RIGHT_SPOT.y * k - screen_y)
	to.x = minf(to.x, w - 60.0 - from_x)
	to.y = minf(to.y, 0.0)   # never down the screen
	if to.length() > WATER_MAX * 1.4:
		to = to.normalized() * WATER_MAX * 1.4
	return to if to.length() > 30.0 and to.x > 0.0 else Vector2.ZERO


## How many half-widths from the path's centre she may stand to water: the kerb and the beds right beside the stones.
const EDGE_REACH := 1.25      # the kerb: where the stones end and the beds begin (measured on the stones, not the beds: on the beds her soles hung in the air over the flowers)
const BED_REACH := 1.25       # she stays on the stones and the kerb: never into the beds beside the path
const CLIMB_STEP := 45.0       # waypoints along the path every this many px of climb

## Depth of the painting, measured on bg_full.png (756x1344): the stepping stones on the path, as stone width in picture
## px at a picture row: 1280: 190, 1000: 140, 950: 120, 835: 100, 780: 95, 740: 90, 710: 80, 650: 65. On flat ground an
## object's size grows in step with its distance below the horizon, so the widths fit w = 0.202 * (y - 340): the
## horizon sits at picture row 340 (the pots and the fence posts at rows 600-700 fit the same line).
const HORIZON_IMG := 340.0


## Size of things standing at picture row `img_y` as a share of their size at row `ref_y` (1 = same, 0.5 = half).
static func depth_ratio(img_y: float, ref_y: float) -> float:
	return clampf((img_y - HORIZON_IMG) / maxf(ref_y - HORIZON_IMG, 1.0), 0.05, 2.0)


## The same for two screen rows on a w x h screen (the picture is cover-fitted to it).
static func screen_depth_ratio(screen_y: float, ref_screen_y: float, w: float, h: float) -> float:
	var f := fit(w, h)
	var k := float(f["k"])
	return depth_ratio((screen_y - float(f["y"])) / k, (ref_screen_y - float(f["y"])) / k)


## Where she walks to water when the player taps `tap` (all in the home screen's own coordinates; `ox` = its left edge in
## viewport coordinates, `w` x `h` = the viewport). The tap is moved to the nearest place she can water from: on the
## path or the beds beside it (up to BED_REACH half-widths from the centre), never down the screen past where she stands
## and never above `top_y`. She follows the path's bends up to that row, then steps sideways; into a bed she steps over
## the kerb ("in_bed", and "cross" = the share of the route where the kerb is, 1 when the spot is on the path). Returns {"target": Vector2, "off": Vector2 (target - stand),
## "route": PackedVector2Array of offsets from `stand` (first ZERO, last off), "far_dy": the climb (px) that shrinks her to Mascot.FAR_SCALE: she scales linearly with the distance below the painting's horizon, see HORIZON_IMG}.
static func water_plan(stand: Vector2, tap: Vector2, w: float, h: float, ox: float, top_y: float, start_off := Vector2.ZERO) -> Dictionary:
	var f := fit(w, h)
	var k := float(f["k"])
	var ty := clampf(tap.y, minf(top_y, stand.y), stand.y)
	var img_y := (ty - float(f["y"])) / k
	var cx := float(f["x"]) + image_x(img_y) * k - ox
	var kerb := half_width(img_y) * EDGE_REACH * k
	var reach := half_width(img_y) * BED_REACH * k
	var tx := clampf(tap.x, maxf(cx - reach, 40.0), minf(cx + reach, w - ox * 2.0 - 40.0))
	var target := Vector2(tx, ty)
	var route := PackedVector2Array([Vector2.ZERO])
	var y := stand.y - CLIMB_STEP
	while y > ty + CLIMB_STEP * 0.5:
		var yi := (y - float(f["y"])) / k
		route.append(Vector2(float(f["x"]) + image_x(yi) * k - ox, y) - stand)
		y -= CLIMB_STEP
	var in_bed := absf(tx - cx) > kerb
	var kerb_at := -1
	if in_bed:   # she goes along the path first, then steps over the kerb into the bed
		route.append(Vector2(cx + signf(tx - cx) * kerb, ty) - stand)
		kerb_at = route.size() - 1
	route.append(target - stand)
	var cross := 1.0
	if in_bed:
		var total := 0.0
		var to_kerb := 0.0
		for i in range(1, route.size()):
			total += route[i].distance_to(route[i - 1])
			if i == kerb_at:
				to_kerb = total
		cross = to_kerb / maxf(total, 1.0)
	# the way from where she is now (start_off from the stand spot): back onto the path, along it (up OR down the screen) and to the spot
	var lead := route
	var lead_cross := cross
	if start_off != Vector2.ZERO:
		var p := stand + start_off
		lead = PackedVector2Array([start_off])
		var pi_y := (p.y - float(f["y"])) / k
		var pcx := float(f["x"]) + image_x(pi_y) * k - ox
		if absf(p.x - pcx) > 6.0:   # off the path (in a bed): she steps back onto it first
			lead.append(Vector2(pcx, p.y) - stand)
		var dirn := -1.0 if ty < p.y else 1.0
		var yy := p.y + dirn * CLIMB_STEP
		while (yy - ty) * dirn < -CLIMB_STEP * 0.5:
			var yi := (yy - float(f["y"])) / k
			lead.append(Vector2(float(f["x"]) + image_x(yi) * k - ox, yy) - stand)
			yy += dirn * CLIMB_STEP
		var kerb_i := -1
		if in_bed:
			lead.append(Vector2(cx + signf(tx - cx) * kerb, ty) - stand)
			kerb_i = lead.size() - 1
		lead.append(target - stand)
		lead_cross = 1.0
		if in_bed:
			var tot := 0.0
			var to_k := 0.0
			for i in range(1, lead.size()):
				tot += lead[i].distance_to(lead[i - 1])
				if i == kerb_i:
					to_k = tot
			lead_cross = to_k / maxf(tot, 1.0)
	return {"target": target, "off": target - stand, "route": route, "cross": cross, "in_bed": in_bed, "lead": lead, "lead_cross": lead_cross,
		"far_dy": maxf(stand.y - (float(f["y"]) + HORIZON_IMG * k), 1.0) * (1.0 - Mascot.FAR_SCALE)}
