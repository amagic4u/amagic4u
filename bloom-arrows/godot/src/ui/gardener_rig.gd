class_name GardenerRig
extends RefCounted
## The gardener as separate painted parts (head, torso, two arms, two legs, watering can) that turn about their joints:
## a smooth walk with no picture swapping. Parts and joints come from data/rig.json (tools/make_gardener_rig.py), the
## pictures are `rig_<part>.png`. Without them `available()` is false and the screens use the plain pictures.
## Everything is placed in "sheet" pixels of the part sheet, then scaled so the assembled body is BODY_H units tall
## (the same 232 units as the painted poses); the origin is the soles, centred on the torso.

const BODY_H := 232.0
const DRAW_ORDER := ["arm_far", "leg_far", "leg_near", "torso", "head", "can", "arm_near"]
const LEG_SWING := 0.5     # radians each leg turns forward and back
const ARM_SWING := 0.42    # the arm that is free
const HOLD_SWING := 0.2    # the arm that carries the can swings less
const BOB := 2.6           # body rises this much (units) when the legs pass each other
const LIFT := 5.0          # the swinging foot comes off the ground this much
const SWAY := 2.2          # hips drift sideways this much (units) as weight shifts
const KNEE := 0.08         # a lifted leg shortens by this fraction (reads as a bent knee)
const HEAD_LAG := 0.9      # the head follows the body a little late (radians of phase)
const REACH_LEAN := 0.13   # stepping over the kerb / reaching into a bed: the body leans forward this much (radians)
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
	var parts: Dictionary = _data["parts"]
	var top := 1.0e9
	var bottom := -1.0e9
	for n in ["head", "leg_near", "leg_far"]:
		var p: Dictionary = parts[n]
		top = minf(top, float(p["box"][1]) + float(p["offset"][1]))
		bottom = maxf(bottom, float(p["box"][3]) + float(p["offset"][1]))
	return {"scale": BODY_H / (bottom - top), "x0": float(parts["torso"]["pivot"][0]), "ground": bottom}


## Hip-to-sole length in units (what a leg swings about).
static func leg_units() -> float:
	_load()
	var geo := geometry()
	var hip: Array = _data["parts"]["leg_near"]["pivot"]
	return (float(geo["ground"]) - float(hip[1])) * float(geo["scale"])


## Joint angles (radians, positive = clockwise) and small offsets at walking phase `phase` (radians, one stride = TAU).
## Facing right: a negative angle swings a hanging limb forward. Pure, so the motion can be tested.
## `reach` (0..1) is the careful stepping-over pose: high feet, short strides, leaning forward.
static func angles(phase: float, reach := 0.0) -> Dictionary:
	var s := sin(phase)
	var c := cos(phase)
	return {
		"leg_near": -LEG_SWING * (1.0 - 0.3 * reach) * s, "leg_far": LEG_SWING * (1.0 - 0.3 * reach) * s,
		"arm_near": HOLD_SWING * s, "arm_far": -ARM_SWING * (1.0 - 0.4 * reach) * s,
		"lift_near": LIFT * (1.0 + REACH_LIFT * reach) * pow(maxf(c, 0.0), 1.5), "lift_far": LIFT * (1.0 + REACH_LIFT * reach) * pow(maxf(-c, 0.0), 1.5),
		"bob": -BOB * c * c, "lean": 0.03 * s + REACH_LEAN * reach, "nod": 0.03 * cos(phase - HEAD_LAG) - 0.04 * reach,
		"sway": SWAY * s, "twist": -0.04 * s,
	}


## Draws the body at walking phase `phase`; `base` places the soles' centre (position, turn, size, flip).
static func draw(ci: CanvasItem, base: Transform2D, phase: float, reach := 0.0) -> void:
	_load()
	var g := geometry()
	var u: float = g["scale"]
	var origin := Vector2(float(g["x0"]), float(g["ground"]))
	var store: float = _data["store"]
	var a := angles(phase, reach)
	for n in DRAW_ORDER:
		var p: Dictionary = _data["parts"][n]
		var tex := ArtLib.tex("rig_" + n)
		var box: Array = p["box"]
		var off := Vector2(float(p["offset"][0]), float(p["offset"][1]))
		var piv := Vector2(float(p["pivot"][0]), float(p["pivot"][1]))
		var tl := Vector2(float(box[0]), float(box[1])) + off
		var ang := 0.0
		var dy := 0.0
		var dx := 0.0
		var sq := 1.0
		match n:
			"leg_near":
				ang = a["leg_near"]
				dy = -float(a["lift_near"]) / u
				dx = float(a["sway"]) / u
				sq = 1.0 - KNEE * float(a["lift_near"]) / LIFT
			"leg_far":
				ang = a["leg_far"]
				dy = -float(a["lift_far"]) / u
				dx = float(a["sway"]) / u
				sq = 1.0 - KNEE * float(a["lift_far"]) / LIFT
			"arm_near", "can":
				ang = a["arm_near"]
				dy = float(a["bob"]) / u
				dx = float(a["sway"]) / u
			"arm_far":
				ang = a["arm_far"]
				dy = float(a["bob"]) / u
				dx = float(a["sway"]) / u
			"torso":
				ang = float(a["lean"]) + float(a["twist"])
				dy = float(a["bob"]) / u
				dx = float(a["sway"]) / u
			"head":
				ang = float(a["nod"]) + float(a["lean"]) - float(a["twist"])
				dy = float(a["bob"]) / u
				dx = float(a["sway"]) * 0.6 / u
		var local_piv := (piv - origin) * u + Vector2(dx * u, dy * u)
		var xf := base * Transform2D(ang, Vector2(1.0, sq), 0.0, local_piv)
		ci.draw_set_transform_matrix(xf)
		var size := Vector2(tex.get_width(), tex.get_height()) / store * u
		ci.draw_texture_rect(tex, Rect2((tl - piv) * u, size), false)
