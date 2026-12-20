class_name Turntable
extends RefCounted
## The gardener standing still, seen from 16 directions in 22.5 degree steps. Only 9 pictures exist (turn_0 ... turn_8:
## 0 = front, 4 = side facing the viewer's right, 8 = back); the other seven directions are their mirror images.
## Angle: 0 = facing the viewer, 90 = facing the viewer's right, 180 = facing away, 270 = facing the viewer's left.

const STEPS := 16
const VIEWS := 9
const STEP_DEG := 360.0 / STEPS


## Which picture and whether to mirror it, for an angle in degrees (any value; wraps around).
static func pick(angle_deg: float) -> Dictionary:
	var step := int(roundf(fposmod(angle_deg, 360.0) / STEP_DEG)) % STEPS
	if step > VIEWS - 1:
		return {"index": STEPS - step, "mirror": true}
	return {"index": step, "mirror": false}


static func available() -> bool:
	for i in VIEWS:
		if not ArtLib.has("turn_%d" % i):
			return false
	return true


## Draws the picture for `angle_deg` with the soles at the origin of `base` (the same place the jointed body stands),
## as tall as the jointed body (GardenerRig.BODY_H units).
static func draw(ci: CanvasItem, base: Transform2D, angle_deg: float, alpha := 1.0) -> void:
	var pk := pick(angle_deg)
	var tex := ArtLib.tex("turn_%d" % int(pk["index"]))
	if tex == null:
		return
	var k := GardenerRig.BODY_H / float(tex.get_height() - 8)   # the picture has 8 px of margin above the hat
	var sz := Vector2(tex.get_width(), tex.get_height()) * k
	var xf := base
	if bool(pk["mirror"]):
		xf = xf * Transform2D(0.0, Vector2(-1.0, 1.0), 0.0, Vector2.ZERO)
	ci.draw_set_transform_matrix(xf)
	ci.draw_texture_rect(tex, Rect2(Vector2(-sz.x * 0.5, -sz.y), sz), false, Color(1, 1, 1, alpha))
