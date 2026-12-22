class_name Turntable
extends RefCounted
## The gardener standing still, seen from 16 directions in 22.5 degree steps. Only 9 pictures exist (turn_0 ... turn_8:
## 0 = front, 4 = side facing the viewer's right, 8 = back); the other seven directions are their mirror images.
## Angle: 0 = facing the viewer, 90 = facing the viewer's right, 180 = facing away, 270 = facing the viewer's left.

const STEPS := 16
const VIEWS := 9
const STEP_DEG := 360.0 / STEPS
const LEFT_22 := 15   # gs_15 / gw_15_*: 22.5 degrees to the viewer's left (view 1 is the painted 22.5 to the right)
const LEFT_VIEW := 9   # gs_9 / gw_9_*: the girl facing the viewer's left, painted (tools/import_sprite_set.py)
## Painted left diagonals (tools/make_walk_frames.py views 10-14): step of 22.5 degrees -> picture. 315 = 45 to the left of front, 292.5 = 67.5,
## then 247.5, 225 and 202.5 turn from the left side toward the back. Each keeps the can in her left hand, so nothing is mirrored.
const LEFT_DIAGONALS := {14: 10, 13: 11, 11: 12, 10: 13, 9: 14}


## Which picture and whether to mirror it, for an angle in degrees (any value; wraps around).
static func pick(angle_deg: float) -> Dictionary:
	var step := int(roundf(fposmod(angle_deg, 360.0) / STEP_DEG)) % STEPS
	# leftward directions show painted left pictures: a mirrored right-hand picture would put the watering can in the other hand
	# and flip the hat decoration whenever she turns while walking
	if LEFT_DIAGONALS.has(step) and ArtLib.has("gs_%d" % int(LEFT_DIAGONALS[step])):
		return {"index": int(LEFT_DIAGONALS[step]), "mirror": false}
	if step >= STEPS * 5 / 8 and step <= STEPS * 7 / 8 and ArtLib.has("gs_%d" % LEFT_VIEW):
		return {"index": LEFT_VIEW, "mirror": false}
	if step == STEPS * 9 / 16:   # 202.5 degrees: the plain back view (a mirrored 157.5 picture would carry the can in the other hand)
		return {"index": 8, "mirror": false}
	if step == STEPS - 1:   # 337.5 degrees: its own painted 22.5-degrees-to-the-left picture (gs_15); the plain front view without it
		return {"index": LEFT_22 if ArtLib.has("gs_%d" % LEFT_22) else 0, "mirror": false}
	if step > VIEWS - 1:
		return {"index": STEPS - step, "mirror": true}
	return {"index": step, "mirror": false}


## The way she faces while walking: one of the 8 directions 45 degrees apart (the views painted with eight walking frames; mixing in the 22.5 degree
## ones mid-walk made the motion jerk). `prev` is kept until the path turns clearly past the half way point, so it never flickers.
const WALK_HEADING_KEEP := 30.0


static func walk_heading(raw_deg: float, prev_deg: float) -> float:
	if absf(wrapf(raw_deg - prev_deg, -180.0, 180.0)) <= WALK_HEADING_KEEP:
		return fposmod(prev_deg, 360.0)
	return fposmod(snappedf(raw_deg, 45.0), 360.0)


## How far she moves per walking cycle (two steps), as a fraction of her height, per picture: how far the painted boots really travel along her walking direction on the
## screen between the contact frames, measured from the pictures (side views 0.65, diagonals 0.4 - 0.5). Toward and away from the viewer the boots move only a little on
## the picture (foreshortening); those views are floored at 0.40 so the feet do not flap, which leaves a little slide there [추정]. The stride phase is scaled with it.
const CYCLE_H := {0: 0.40, 1: 0.40, 2: 0.50, 3: 0.52, 4: 0.56, 5: 0.40, 6: 0.50, 7: 0.40, 8: 0.40, 9: 0.58, 10: 0.50, 11: 0.45, 12: 0.40, 13: 0.50, 14: 0.40, 15: 0.40}


static func cycle_h(view: int) -> float:
	return float(CYCLE_H.get(view, 0.6))


## Walking frames: gw_<view>_<n>.png (n = 0 ... count-1, one full stride cycle: contact, passing, contact, passing), same canvas as turn_<view>.
const WALK_FRAMES_MAX := 8


static func walk_count(view: int) -> int:
	var n := 0
	while n < WALK_FRAMES_MAX and ArtLib.has("gw_%d_%d" % [view, n]):
		n += 1
	return n if n >= 2 else 0


## Which of `count` frames shows at `phase` (0..1 around one cycle; wraps).
static func frame_at(count: int, phase: float) -> int:
	if count <= 0:
		return 0
	return int(floorf(fposmod(phase, 1.0) * float(count))) % count


## Every painted walking sheet except the back view lifts the SAME boot in both passing frames (the other leg never steps). Playing only the two
## contact frames instead (tried 2026-12-22) left the feet completely still, so the sliding was worse: all views play the full cycle again.
## Views listed here would walk on the two contact frames only (none now).
const TWO_POSE_VIEWS := []


static func two_pose(view: int) -> bool:
	return TWO_POSE_VIEWS.has(view)


## How long each walking frame is held, as a share of the cycle: half equal shares, half proportional to how far the planted boot travels to the
## next frame as measured on the 8-frame sheet (image px 60 70 19 29 75 50 33 18). Views not listed use equal shares.
const FRAME_SPAN := {4: [0.147, 0.161, 0.089, 0.103, 0.169, 0.133, 0.110, 0.088],
	9: [0.142, 0.143, 0.120, 0.094, 0.132, 0.187, 0.111, 0.071]}   # left side: image px 58 59 42 23 51 91 35 6


## The phase at which frame `n` of a picture begins (a walk starts on frame 2, the standing picture).
static func frame_start(view: int, n: int) -> float:
	if not FRAME_SPAN.has(view):
		return float(n) / float(maxi(walk_count(view), 1))
	var t := 0.0
	for i in n:
		t += float(FRAME_SPAN[view][i])
	return t


## Which boot comes down on this frame: 0 or 1 (the two contact frames of a cycle), -1 when none does.
static func landing_boot(count: int, frame: int) -> int:
	if count < 4 or frame % (count / 2) != 0:
		return -1
	return 0 if frame == 0 else 1


const PIVOT_HZ := 5.0   # little steps per second while she turns on the spot


## Phase shown while she is not walking in a turned view (turning, or about to set off): the two passing frames in turn, feet under
## the body. The standing pictures of the turned views are the wide contact pose, so she slid round with her legs apart.
static func pivot_phase(view: int, t: float) -> float:
	var second := 2 if walk_count(view) >= 8 else 3   # both are poses with a boot off the ground under the body
	var n := 1 if int(floorf(t * PIVOT_HZ)) % 2 == 0 else second
	return frame_start(view, n) + 0.001


## The walking frame to show for a picture at `phase` (0..1 around one cycle): the two contact frames, or the whole cycle.
static func frame_for(view: int, count: int, phase: float) -> int:
	if two_pose(view) and count >= 3:
		return 0 if fposmod(phase, 1.0) < 0.5 else 2
	if FRAME_SPAN.has(view) and count == (FRAME_SPAN[view] as Array).size():
		var ph := fposmod(phase, 1.0)
		for i in range(count - 1, 0, -1):
			if ph >= frame_start(view, i):
				return i
		return 0
	return frame_at(count, phase)


static func available() -> bool:
	for i in VIEWS:
		if not ArtLib.has("turn_%d" % i):
			return false
	return true


## Draws the picture for `angle_deg` with the soles at the origin of `base` (the same place the jointed body stands),
## as tall as the jointed body (GardenerRig.BODY_H units).
## The standing picture of a view: gs_<view> (same style as the walking frames) when it ships, the older turn_<view> otherwise.
static func stand_tex(view: int) -> Texture2D:
	var t := ArtLib.tex("gs_%d" % view) if ArtLib.has("gs_%d" % view) else null
	return t if t != null else ArtLib.tex("turn_%d" % view)


## `phase` >= 0 picks a walking frame when that direction has them; otherwise the standing picture.
static func draw(ci: CanvasItem, base: Transform2D, angle_deg: float, alpha := 1.0, phase := -1.0, prev := {}, prev_alpha := 0.0) -> void:
	var pk := pick(angle_deg)
	draw_pk(ci, base, pk, alpha, phase)
	if not prev.is_empty() and prev_alpha > 0.01 and int(prev["index"]) != int(pk["index"]):
		draw_pk(ci, base, prev, alpha * prev_alpha, phase)   # the picture that has just been replaced fades out over the new one (no hard flip)


static func draw_pk(ci: CanvasItem, base: Transform2D, pk: Dictionary, alpha := 1.0, phase := -1.0) -> void:
	var tex := stand_tex(int(pk["index"]))
	if phase >= 0.0:
		var cnt := walk_count(int(pk["index"]))
		if cnt > 0:
			var ft := ArtLib.tex("gw_%d_%d" % [int(pk["index"]), frame_for(int(pk["index"]), cnt, phase)])
			if ft != null:
				tex = ft
	if tex == null:
		return
	# ONE scale for every picture (the front standing canvas): tools/normalise_sizes.py sized each view so she looks equally big from every side
	var ref_tex := ArtLib.tex("gs_0")
	var k := GardenerRig.BODY_H / float((ref_tex.get_height() if ref_tex != null else tex.get_height()) - 8)   # the picture has 8 px of margin above the hat
	var sz := Vector2(tex.get_width(), tex.get_height()) * k
	var xf := base
	if bool(pk["mirror"]):
		xf = xf * Transform2D(0.0, Vector2(-1.0, 1.0), 0.0, Vector2.ZERO)
	ci.draw_set_transform_matrix(xf)
	# walking pictures carry see-through rows under the ground line (tools/steady_heads.py): the ground stays at the front picture's bottom edge
	var ground: float = float(ref_tex.get_height()) * k if ref_tex != null else sz.y
	ci.draw_texture_rect(tex, Rect2(Vector2(-sz.x * 0.5, -ground), sz), false, Color(1, 1, 1, alpha))


## Mood pictures (gm_<name>: wave, cheer, oops, worried, sad, blink): front-facing, same draw scale as the standing front picture
## and aligned on the hat's rose, so the hat flower does not move when the picture changes.
const MOODS := ["wave", "cheer", "oops", "worried", "sad", "blink"]


static func has_mood(name: String) -> bool:
	return name in MOODS and ArtLib.has("gm_" + name) and ArtLib.has("gs_0")


static func draw_mood(ci: CanvasItem, base: Transform2D, name: String, alpha := 1.0) -> void:
	var tex := ArtLib.tex("gm_" + name)
	var ref := ArtLib.tex("gs_0")
	if tex == null or ref == null:
		return
	var k := GardenerRig.BODY_H / float(ref.get_height() - 8)
	var sz := Vector2(tex.get_width(), tex.get_height()) * k
	ci.draw_set_transform_matrix(base)
	ci.draw_texture_rect(tex, Rect2(Vector2(-sz.x * 0.5, -sz.y), sz), false, Color(1, 1, 1, alpha))


## Pouring pictures (gp_prepare: can raised, gp_water: spout tipped), painted facing the viewer's right, feet on the picture's centre line,
## same draw scale as the standing front picture. Mirrored for the left (the hat decoration flips there).
## Spout tip as a fraction of each picture (measured by tools/import_sprite_set.py).
const SPOUT_PREPARE := Vector2(0.856, 0.573)
const SPOUT_WATER := Vector2(0.817, 0.602)


static func has_pour() -> bool:
	return ArtLib.has("gp_prepare") and ArtLib.has("gp_water") and ArtLib.has("gs_0")


## Optional pictures painted facing the viewer's LEFT (gp_prepare_l, gp_water_l; tools/import_pour_left.py): the hat flower stays on her right side
## and the can in her left hand. Without them the right-facing pictures are mirrored (which moves the flower to the wrong side of the hat).
const SPOUT_PREPARE_L := Vector2(0.129, 0.526)
const SPOUT_WATER_L := Vector2(0.158, 0.597)


static func has_pour_left() -> bool:
	return ArtLib.has("gp_prepare_l") and ArtLib.has("gp_water_l") and ArtLib.has("gs_0")


## Draws the pouring picture for pour 0 ... 1 and returns the spout position in the caller's coordinates (base applied).
static func draw_pour(ci: CanvasItem, base: Transform2D, pour: float, left: bool) -> Vector2:
	var ref := ArtLib.tex("gs_0")
	var painted_left := left and has_pour_left()
	var tp := ArtLib.tex("gp_prepare_l" if painted_left else "gp_prepare")
	var tw := ArtLib.tex("gp_water_l" if painted_left else "gp_water")
	if ref == null or tp == null or tw == null:
		return Vector2.ZERO
	var k := GardenerRig.BODY_H / float(ref.get_height() - 8)
	var flip := Transform2D(Vector2(-1.0 if (left and not painted_left) else 1.0, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
	var m := base * flip
	ci.draw_set_transform_matrix(m)
	var mix := smoothstep(0.35, 0.65, pour)
	var szp := Vector2(tp.get_width(), tp.get_height()) * k
	var szw := Vector2(tw.get_width(), tw.get_height()) * k
	ci.draw_texture_rect(tp, Rect2(Vector2(-szp.x * 0.5, -szp.y), szp), false, Color(1, 1, 1, 1.0 - mix))
	ci.draw_texture_rect(tw, Rect2(Vector2(-szw.x * 0.5, -szw.y), szw), false, Color(1, 1, 1, mix))
	var fp := SPOUT_PREPARE_L if painted_left else SPOUT_PREPARE
	var fw := SPOUT_WATER_L if painted_left else SPOUT_WATER
	var sp := Vector2((fp.x - 0.5) * szp.x, (fp.y - 1.0) * szp.y).lerp(Vector2((fw.x - 0.5) * szw.x, (fw.y - 1.0) * szw.y), mix)
	return m * sp
