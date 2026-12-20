class_name GardenerRig
extends RefCounted
## The gardener as separate painted parts (head, torso, two arms, two legs, watering can) that turn about their joints:
## a smooth walk with no picture swapping. Parts and joints come from data/rig.json (tools/make_gardener_rig.py), the
## pictures are `rig_<part>.png`. Without them `available()` is false and the screens use the plain pictures.
## Everything is placed in "sheet" pixels of the part sheet, then scaled so the assembled body is BODY_H units tall
## (the same 232 units as the painted poses); the origin is the soles, centred on the torso.

const BODY_H := 232.0
const FRONT_SPLAY := 0.17   # radians the arms hang out from the sides in the front and back sets (the full-body picture has them about 10 degrees out)
const FRONT_ORDER := ["hair_back", "arm_far_up", "arm_near_up", "boot_far", "shin_far", "thigh_far", "boot_near", "shin_near", "thigh_near", "torso", "arm_far_fore", "can", "arm_near_fore", "head"]   # front set: the sleeves (part of the torso) cover the tops of the upper arms
const FRONTAL_ORDER := ["hair_back", "boot_far", "shin_far", "thigh_far", "boot_near", "shin_near", "thigh_near", "torso", "arm_far_fore", "arm_far_up", "can", "arm_near_fore", "arm_near_up", "head"]
const DRAW_ORDER := ["arm_far_fore", "arm_far_up", "shin_far", "boot_far", "thigh_far", "shin_near", "boot_near", "thigh_near", "torso", "hair_back", "head", "hat_ribbon", "can", "arm_near_fore", "arm_near_up"]
const LEG_SWING := 0.5     # radians each leg turns forward and back
const ARM_SWING := 0.42    # the arm that is free
const HOLD_SWING := 0.2    # the arm that carries the can swings less
const BOB := 2.6           # body rises this much (units) when the legs pass each other
const LIFT := 5.0          # the swinging foot comes off the ground this much
const SWAY := 2.2          # hips drift sideways this much (units) as weight shifts
const KNEE_BEND := 0.9     # radians the knee folds when the foot is lifted
const ANKLE_KEEP := 0.6    # the foot stays this much flatter than the leg it hangs from
const HEAD_LAG := 0.9      # the head follows the body a little late (radians of phase)
const REACH_LEAN := 0.13   # stepping over the kerb / reaching into a bed: the body leans forward this much (radians)
const POUR_TILT := 1.0     # radians the can tips (spout down) while she pours
const POUR_LEAN := 0.07    # she leans toward the flowers a little more
const REACH_LIFT := 1.6    # ... and the feet come up this much higher (share on top of LIFT)

static var _data: Dictionary = {}
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var f := FileAccess.open("res://data/rig.json", FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary and parsed.has("parts"):
		_data = parsed


static func available() -> bool:
	_load()
	if _data.is_empty():
		return false
	for n in DRAW_ORDER:
		if not _data["parts"].has(n) or not ArtLib.has("rig_" + n):
			return false
	return true


## Assembled-body geometry in sheet pixels: {"scale": units per sheet pixel, "x0": centre x, "ground": soles y}.
static func geometry() -> Dictionary:
	_load()
	return _geometry_of(_data["parts"])


static func _geometry_of(parts: Dictionary) -> Dictionary:
	var top := 1.0e9
	var bottom := -1.0e9
	for n in ["head", "boot_near", "boot_far"]:
		var p: Dictionary = parts[n]
		top = minf(top, float(p["box"][1]) + float(p["offset"][1]))
		bottom = maxf(bottom, float(p["box"][3]) + float(p["offset"][1]))
	return {"scale": BODY_H / (bottom - top), "x0": float(parts["torso"]["pivot"][0]), "ground": bottom}


## Whether the front or back picture set ("front" / "back") is installed; the side set is `available()`.
static func available_view(view: String) -> bool:
	_load()
	if view == "side":
		return available()
	if _data.is_empty() or not _data.has("views") or not _data["views"].has(view):
		return false
	var parts: Dictionary = _data["views"][view]["parts"]
	for n in FRONTAL_ORDER:
		if not parts.has(n) or not ArtLib.has("rig_%s_%s" % [view, n]):
			return false
	return true


## The picture set for each 22.5 degree step of a facing angle, from facing the viewer (0) to facing away (180).
const STEP_VIEWS := ["front", "y22", "y45", "y67", "y90", "y112", "y135", "y157", "back"]


## The picture set and whether to mirror it for a facing angle in degrees (0 = toward the viewer, 90 = the viewer's right,
## 180 = away, 270 = the viewer's left; any value wraps). A step whose set is not installed borrows the nearest one that is.
static func set_for(yaw_deg: float) -> Dictionary:
	var step := int(roundf(fposmod(yaw_deg, 360.0) / 22.5)) % 16
	var mirror := step > 8
	var idx := 16 - step if mirror else step
	for d in 9:
		for cand in [idx - d, idx + d]:
			if cand >= 0 and cand < STEP_VIEWS.size() and available_view(STEP_VIEWS[cand]):
				return {"view": STEP_VIEWS[cand], "mirror": mirror}
	return {"view": "side", "mirror": mirror}


## Which set to show for a walking direction (screen px per s; zero = not walking): toward the viewer = front, away =
## back, along the path = side. `current` gives hysteresis so a bend in the path does not flicker between sets.
static func view_for(dir: Vector2, current := "side") -> String:
	if dir.length() < 0.001:
		return current
	var ax := absf(dir.x)
	var ay := absf(dir.y)
	if ay > ax * 1.8:
		return "front" if dir.y > 0.0 else "back"
	if ax > ay * 0.9:
		return "side"
	return current


## Hip-to-sole length in units (what a leg swings about).
static func leg_units() -> float:
	_load()
	var geo := geometry()
	var hip: Array = _data["parts"]["thigh_near"]["pivot"]
	return (float(geo["ground"]) - float(hip[1])) * float(geo["scale"])


## Joint angles (radians, positive = clockwise) and small offsets at walking phase `phase` (radians, one stride = TAU).
## Facing right: a negative angle swings a hanging limb forward. Pure, so the motion can be tested.
## `reach` (0..1) is the careful stepping-over pose: high feet, short strides, leaning forward.
static func angles(phase: float, reach := 0.0, pour := 0.0) -> Dictionary:
	var s := sin(phase)
	var c := cos(phase)
	var st := 1.0 - pour   # both feet planted while she pours
	return {
		"knee_near": st * KNEE_BEND * pow(maxf(c, 0.0), 1.5), "knee_far": st * KNEE_BEND * pow(maxf(-c, 0.0), 1.5),
		"elbow_near": lerpf(-0.38 - 0.1 * s, -0.75, pour), "elbow_far": -0.12 - 0.5 * maxf(s, 0.0) * (1.0 - 0.4 * reach),
		"can_swing": lerpf(0.1 * sin(phase * 2.0 + 0.8), POUR_TILT, pour),
		"leg_near": -LEG_SWING * (1.0 - 0.3 * reach) * s * st, "leg_far": LEG_SWING * (1.0 - 0.3 * reach) * s * st,
		"arm_near": lerpf(HOLD_SWING * s, -0.8, pour), "arm_far": -ARM_SWING * (1.0 - 0.4 * reach) * s,
		"lift_near": st * LIFT * (1.0 + REACH_LIFT * reach) * pow(maxf(c, 0.0), 1.5), "lift_far": st * LIFT * (1.0 + REACH_LIFT * reach) * pow(maxf(-c, 0.0), 1.5),
		"bob": -BOB * c * c, "lean": 0.03 * s + REACH_LEAN * reach + POUR_LEAN * pour, "nod": 0.03 * cos(phase - HEAD_LAG) - 0.04 * reach,
		"sway": SWAY * s, "twist": -0.04 * s,
	}


## One part drawn in transform `xf` that turns about assembled point `piv`.
const FAR_TINT := Color(0.74, 0.76, 0.82)   # the limbs on the far side of the body sit in shade: depth without 3D
const OBLIQUE_FAR_TINT := Color(0.88, 0.88, 0.92)   # in-between views: the far limb is mostly behind the body, a light shade is enough
const LEG_TINT := Color(0.95, 0.95, 0.97)  # trousers a little darker than the top: light comes from above
static var _tint := Color.WHITE
static var _alpha := 1.0   # set by draw(): the whole body fades in/out when it replaces the painted standing picture


static func _put(ci: CanvasItem, xf: Transform2D, tex: Texture2D, p: Dictionary, piv: Vector2, u: float, store: float) -> void:
	var box: Array = p["box"]
	var tl := Vector2(float(box[0]) + float(p["offset"][0]), float(box[1]) + float(p["offset"][1]))
	ci.draw_set_transform_matrix(xf)
	ci.draw_texture_rect(tex, Rect2((tl - piv) * u, Vector2(tex.get_width(), tex.get_height()) / store * u), false, Color(_tint.r, _tint.g, _tint.b, _alpha))


static func _piv(p: Dictionary) -> Vector2:
	return Vector2(float(p["pivot"][0]), float(p["pivot"][1]))


## How far (sheet px) the lowest point of one foot is above the ground at these joint angles (0 = on the ground).
static func _foot_rise(parts: Dictionary, a: Dictionary, side: String, ground: float, u: float) -> float:
	var hip := _piv(parts["thigh_" + side])
	var knee := _piv(parts["shin_" + side])
	var ankle := _piv(parts["boot_" + side])
	var th := float(a["leg_" + side])
	var kn := float(a["knee_" + side])
	var an := -(th + kn) * ANKLE_KEEP
	var bp: Dictionary = parts["boot_" + side]
	var bx0 := float(bp["box"][0]) + float(bp["offset"][0])
	var bw := float(bp["box"][2]) - float(bp["box"][0])
	var knee_w := hip + (knee - hip).rotated(th)
	var ankle_w := knee_w + (ankle - knee).rotated(th + kn)
	var best := 1.0e9
	for fx in [0.15, 0.85]:   # heel and toe
		var sole := Vector2(bx0 + bw * fx, ground)
		var w := ankle_w + (sole - ankle).rotated(th + kn + an)
		best = minf(best, ground - w.y + float(a["lift_" + side]) / u)
	return best


## The front or back view: the legs do not swing sideways seen from the front, the stepping foot just comes up; the arms
## swing only a little, the body sways and bobs. `still` (see draw) = standing: "wave" raises the free arm.
static func _draw_frontal(ci: CanvasItem, base: Transform2D, phase: float, view: String, face: int, time: float, still: Dictionary) -> void:
	var parts: Dictionary = _data["views"][view]["parts"]
	var g := _geometry_of(parts)
	var u: float = g["scale"]
	var origin := Vector2(float(g["x0"]), float(g["ground"]))
	var store: float = _data["store"]
	var s := sin(phase)
	var c := cos(phase)
	var lift_near := LIFT * 2.4 * pow(maxf(c, 0.0), 1.5)
	var lift_far := LIFT * 2.4 * pow(maxf(-c, 0.0), 1.5)
	var sway := SWAY * 0.7 * s
	var bob := -BOB * 0.8 * c * c
	var roll := 0.025 * s
	var arm_far := 0.10 * s
	var arm_near := -0.05 * s
	var can_swing := 0.08 * sin(phase * 2.0 + 0.8)
	var nod := 0.02 * cos(phase - HEAD_LAG)
	var wave := 0.0
	if not still.is_empty():
		lift_near = 0.0
		lift_far = 0.0
		sway = 0.0
		roll = 0.0
		arm_far = 0.04
		arm_near = 0.0
		can_swing = 0.05 * sin(time * 1.6)
		bob = -0.5 * (0.5 + 0.5 * sin(time * 1.9))
		nod = 0.02 * sin(time * 1.3) + float(still.get("droop", 0.0)) * 0.0
		wave = float(still.get("wave", 0.0))
	var far_dir := 1.0 if view == "front" else -1.0   # the far arm hangs on the viewer's left in the front view, right in the back view
	var rigid := bool(_data["views"][view].get("rigid", false))   # the arms are part of the painted torso: they do not swing
	if view == "back" and not rigid:   # the front set's arms are cut from the picture and already hang out; the back set's hang straight
		arm_far += far_dir * FRONT_SPLAY
		arm_near -= far_dir * FRONT_SPLAY
	if rigid:
		arm_far = 0.0
		arm_near = 0.0
		wave = 0.0
	if wave > 0.0:
		arm_far = lerpf(arm_far, far_dir * 2.45, wave)
	_tint = Color.WHITE
	for n in (FRONT_ORDER if view == "front" else FRONTAL_ORDER):
		var p: Dictionary = parts[n]
		var pic: String = n
		if n == "head" and face == 1 and view == "front":
			pic = "head_blink"
		var tex := ArtLib.tex("rig_%s_%s" % [view, pic])
		var piv := _piv(p)
		var side: String = "far" if n.ends_with("_far") or n.begins_with("arm_far") else "near"
		var local := (piv - origin) * u + Vector2(sway, bob)
		var ang := 0.0
		match n:
			"thigh_near", "thigh_far":
				local = (piv - origin) * u + Vector2(sway * 0.5, 0.0)
			"shin_near", "shin_far", "boot_near", "boot_far":
				var lf := (lift_near if side == "near" else lift_far)
				var kind: String = n.get_slice("_", 0)
				local = (piv - origin) * u + Vector2(sway * 0.5, -lf * (0.55 if kind == "shin" else 1.0))
			"torso":
				ang = roll
			"head", "hair_back":
				ang = nod + roll
			"arm_near_up", "arm_far_up":
				ang = arm_near if side == "near" else arm_far
			"arm_near_fore", "arm_far_fore":
				ang = (arm_near if side == "near" else arm_far) + (0.0 if wave <= 0.0 or side == "near" else far_dir * 0.35 * sin(time * 10.0) * wave)
				var sh := _piv(parts["arm_%s_up" % side])
				var el := _piv(p)
				# the forearm hangs from the elbow: it rides on the upper arm's turn
				var rot_up := arm_near if side == "near" else arm_far
				var el_pos := (sh - origin) * u + Vector2(sway, bob) + (el - sh).rotated(rot_up) * u
				_put(ci, base * Transform2D(ang, Vector2.ONE, 0.0, el_pos), tex, p, piv, u, store)
				continue
			"can":
				var shn := _piv(parts["arm_near_up"])
				var hold := piv
				var rot_n := arm_near
				var hold_pos := (shn - origin) * u + Vector2(sway, bob) + (hold - shn).rotated(rot_n) * u
				_put(ci, base * Transform2D(rot_n + can_swing, Vector2.ONE, 0.0, hold_pos), tex, p, piv, u, store)
				continue
		_put(ci, base * Transform2D(ang, Vector2.ONE, 0.0, local), tex, p, piv, u, store)


## Draws the body at walking phase `phase`; `base` places the soles' centre (position, turn, size, flip).
static func draw(ci: CanvasItem, base: Transform2D, phase: float, reach := 0.0, face := 0, pour := 0.0, time := 0.0, alpha := 1.0, still := {}, view := "side") -> void:
	_alpha = alpha
	_load()
	if view in ["front", "back"] and available_view(view):
		_draw_frontal(ci, base, phase, view, face, time, still)
		return
	var oblique := view != "side" and available_view(view)   # a set seen from a direction in between: the same jointed body, swinging less
	var parts: Dictionary = _data["views"][view]["parts"] if oblique else _data["parts"]
	var prefix := "rig_%s_" % view if oblique else "rig_"
	var across := clampf(absf(sin(deg_to_rad(float(_data["views"][view]["yaw"])))), 0.25, 1.0) if oblique else 1.0
	var g := _geometry_of(parts)
	var u: float = g["scale"]
	var origin := Vector2(float(g["x0"]), float(g["ground"]))
	var store: float = _data["store"]
	var a := angles(phase, reach, pour)
	for k in ["leg_near", "leg_far", "knee_near", "knee_far", "arm_near", "arm_far"]:
		a[k] = float(a[k]) * across   # across the line of sight a swinging leg shows less
	if not still.is_empty():   # standing: both feet planted, arms hanging, a slow breath (still: "wave" 0..1 raises the free arm, "droop" bows the head)
		for k in ["leg_near", "leg_far", "knee_near", "knee_far", "lift_near", "lift_far", "arm_near", "sway", "lean", "twist"]:
			a[k] = 0.0
		a["arm_far"] = 0.04
		a["elbow_near"] = -0.3
		a["elbow_far"] = -0.15
		a["can_swing"] = 0.05 * sin(time * 1.6)
		a["bob"] = -0.5 * (0.5 + 0.5 * sin(time * 1.9))
		a["nod"] = 0.02 * sin(time * 1.3) + float(still.get("droop", 0.0))
		var wv := float(still.get("wave", 0.0))
		if wv > 0.0:
			a["arm_far"] = lerpf(0.04, -2.5, wv)
			a["elbow_far"] = lerpf(-0.15, -0.25 + 0.4 * sin(time * 10.0), wv)
	if oblique and bool(_data["views"][view].get("rigid", false)):   # arms are painted into the torso picture
		for k in ["arm_near", "arm_far", "elbow_near", "elbow_far"]:
			a[k] = 0.0
	# the lowest foot always stands on the ground: the body sinks by how far both feet are in the air
	var rise := minf(_foot_rise(parts, a, "near", float(g["ground"]), u), _foot_rise(parts, a, "far", float(g["ground"]), u))
	base = base * Transform2D(0.0, Vector2.ONE, 0.0, Vector2(0.0, clampf(rise, 0.0, 60.0) * u))
	var spout := Vector2.ZERO
	for n in DRAW_ORDER:
		if not parts.has(n):
			continue   # the in-between sets have no separate hat ribbon
		var p: Dictionary = parts[n]
		var pic: String = n
		if n == "head" and face > 0:   # 1 = eyes shut (a blink), 2 = mouth closed
			pic = "head_blink" if face == 1 else "head_smile"
			if not ArtLib.has(prefix + pic):
				pic = n
		var tex := ArtLib.tex(prefix + pic)
		_tint = (OBLIQUE_FAR_TINT if oblique else FAR_TINT) if n.ends_with("_far") or n.begins_with("arm_far") else (LEG_TINT if n.ends_with("_near") and not n.begins_with("arm") else Color.WHITE)
		var piv := _piv(p)
		var side: String = n.get_slice("_", 1)
		var dx := float(a["sway"]) / u
		var dy := float(a["bob"]) / u
		var ang := 0.0
		match n:
			"thigh_near", "thigh_far", "shin_near", "shin_far", "boot_near", "boot_far":
				var lift := float(a["lift_" + side]) * 0.6
				var hip := _piv(parts["thigh_" + side])
				var knee := _piv(parts["shin_" + side])
				var ankle := _piv(parts["boot_" + side])
				var th := float(a["leg_" + side])
				var kn := float(a["knee_" + side])
				var an := -(th + kn) * ANKLE_KEEP
				var xf := base * Transform2D(0.0, Vector2.ONE, 0.0, Vector2(dx * u, -lift * 1.0 + 0.0))
				xf = xf * Transform2D(th, Vector2.ONE, 0.0, (hip - origin) * u)
				if n.begins_with("thigh"):
					_put(ci, xf, tex, p, hip, u, store)
					continue
				xf = xf * Transform2D(kn, Vector2.ONE, 0.0, (knee - hip) * u)
				if n.begins_with("shin"):
					_put(ci, xf, tex, p, knee, u, store)
					continue
				xf = xf * Transform2D(an, Vector2.ONE, 0.0, (ankle - knee) * u)
				_put(ci, xf, tex, p, ankle, u, store)
				continue
			"arm_near_up", "arm_near_fore", "can", "arm_far_up", "arm_far_fore":
				var side_a := "far" if n.contains("far") else "near"
				var shoulder := _piv(parts["arm_%s_up" % side_a])
				var elbow := _piv(parts["arm_%s_fore" % side_a])
				var sh_ang := float(a["arm_" + side_a])
				var xf_a := base * Transform2D(sh_ang, Vector2.ONE, 0.0, (shoulder - origin) * u + Vector2(dx * u, dy * u))
				if n.ends_with("_up"):
					_put(ci, xf_a, tex, p, shoulder, u, store)
					continue
				xf_a = xf_a * Transform2D(float(a["elbow_" + side_a]), Vector2.ONE, 0.0, (elbow - shoulder) * u)
				if n == "can":   # swings on its handle inside the fist
					var hold := piv
					xf_a = xf_a * Transform2D(float(a["can_swing"]), Vector2.ONE, 0.0, (hold - elbow) * u)
					_put(ci, xf_a, tex, p, hold, u, store)
					var cb: Array = p["box"]
					var tip := Vector2(float(cb[2]) - 0.06 * (float(cb[2]) - float(cb[0])) + float(p["offset"][0]), float(cb[1]) + 0.14 * (float(cb[3]) - float(cb[1])) + float(p["offset"][1]))
					spout = xf_a * ((tip - hold) * u)
				else:
					_put(ci, xf_a, tex, p, elbow, u, store)
				continue
			"torso":
				ang = float(a["lean"]) + float(a["twist"])
			"head", "hair_back", "hat_ribbon":
				var head_ang := float(a["nod"]) + float(a["lean"]) - float(a["twist"])
				var head_piv := _piv(parts["head"])
				var hx := dx * 0.6
				var hxf := base * Transform2D(head_ang, Vector2.ONE, 0.0, (head_piv - origin) * u + Vector2(hx * u, dy * u))
				if n == "head":
					_put(ci, hxf, tex, p, piv, u, store)
				else:   # rides on the head, and swings a beat later of its own (back hair heavier, ribbon lighter)
					var swing := (0.07 * sin(phase - HEAD_LAG - 0.9) if n == "hair_back" else 0.16 * sin(phase * 2.0 - 1.4)) * (1.0 + 0.5 * reach)
					_put(ci, hxf * Transform2D(swing, Vector2.ONE, 0.0, (piv - head_piv) * u), tex, p, piv, u, store)
				continue
		var local_piv := (piv - origin) * u + Vector2(dx * u, dy * u)
		_put(ci, base * Transform2D(ang, Vector2.ONE, 0.0, local_piv), tex, p, piv, u, store)

	if pour > 0.05:   # water from the spout: round drops that fall away from the can (pure function of time)
		var fwd := signf(base.x.x) if absf(base.x.x) > 0.001 else 1.0
		var sc := base.x.length()
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		for k in 9:
			var t := fposmod(time * 1.5 + float(k) / 9.0, 1.0)
			var pos := spout + Vector2(fwd * (6.0 + 26.0 * t), -4.0 + 90.0 * t * t) * sc
			var al := clampf(pour, 0.0, 1.0) * (1.0 - t * t) * _alpha
			ci.draw_circle(pos, 2.2 * (1.0 - 0.4 * t), Color(0.56, 0.85, 0.95, al))
