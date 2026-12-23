class_name Mascot
extends Node2D
## "새싹이" - the garden sprout mascot, drawn in code. Reacts to game events with moods and a speech bubble.

enum Mood { IDLE, HAPPY, CHEER, OOPS, WORRIED, SAD }

var mood: int = Mood.IDLE
var _mood_left := 0.0
var _t := 0.0
var _blink := 0.0
var _hop := 0.0
var _bubble: Label
var _bubble_panel: _BubbleBox
var _bubble_left := 0.0
var bubble_above := false   # true: bubble sits above the head (home/garden), false: to the right
var _pending_text := ""
var bloom := 0.0    # 0..1 flower on the head
var bubble_side_offset := Vector2(100.0, -70.0)   # side bubble position relative to the mascot origin, per unit of scale
var bubble_min_y := -INF   # screen-space floor for the bubble top (keeps it below a title/subtitle)
var auto_hide := false   # true: invisible until react() is called, fades out again shortly after the line ends
var _hold := 0.0
## Idle behaviours of the painted gardener (only while she is calm): every 6-12 s she does something small.
enum Idle { NONE, LOOK, WAVE, STRETCH, WATER, SKIP }
var _idle := Idle.NONE
var _idle_t := 0.0          # seconds into the current behaviour
var _idle_wait := 5.0       # seconds until the next one
var _idle_last := Idle.NONE
var _squash := 0.0          # landing squash after a jump
var _was_hop := 0.0
var _dir_s := Vector2(0, 1)  # her walking direction, smoothed: a path of many small bends makes her sway, not whip
var gait := Gait.new()      # which walking picture shows, where her boots are and how her body moves over them
var _speed := 0.0           # how fast she walks now (screen px per second)
var _hat := Vector3.ZERO    # her hat as shown (picture px): it eases to the hat of the next picture, so her head never changes size at once
var _yaw_w := 0.0           # current turning speed, degrees per second (eased)
var _turn_hold := false     # she comes round on the spot with small steps before she sets off
var _walk_dir := 0.0        # the 8-direction heading she walks in (Turntable.walk_heading)
var _leaving := false       # the pour is over and she is turning toward the way home
var _drops: Array = []      # [Vector2 pos, Vector2 vel, float life] water drops of the WATER behaviour
var _dust: Array = []       # [Vector2 pos, Vector2 vel, float t, float radius]: soil puffs where a boot comes down
var _tread := 0.0           # 1 at the moment a boot lands, then fading: her shadow spreads a little under her weight
const DUST_LIFE := 0.5
const DUST_MAX := 24
const DUST_PER_STEP := 5
const IDLE_LEN := {Idle.LOOK: 2.6, Idle.WAVE: 2.0, Idle.STRETCH: 1.8, Idle.WATER: 5.5, Idle.SKIP: 1.1}
## Watering trip: turn, walk to the flowers, pour, walk back. Seconds of each leg (sum = IDLE_LEN[WATER]).
## Screen pixels she travels per radian of stride. The feet follow the ground: the stance foot moves back at the body's speed
## (leg swing x leg length), times STRIDE_SLIP so the cadence is lively without the legs flapping far faster than she moves.
const DEFAULT_STRIDE_PX := 70.0
const STRIDE_SLIP := 0.6
const TRIP_TURN := 0.3
const LEAVE_LOOKAHEAD := 0.45  # seconds before she walks home that she starts turning toward the way home
const YAW_ACCEL := 900.0   # degrees per second squared: the turn eases in and eases out (no jerk at either end)
const YAW_SPEED := 240.0   # she turns at ONE steady speed, degrees per second (no whip at the start, no slowing at the end)
const TRIP_POUR := 2.8
const TRIP_END := 0.15
const WALK_SPEED := 260.0        # px per second of the trip clock (Gait decides how fast that clock runs while she walks)
const START_TIME := 0.45         # seconds from standing to full speed, and from full speed to standing
const POUR_YAW_LEFT := 315.0     # the way the pouring pictures face
const POUR_YAW_RIGHT := 0.0
const LEAN_PX := 420.0           # a tilt of one radian moves her head this many picture px while her boots stay
const USE_FULL_BODY := true       # one painted full-body picture per direction (Turntable) instead of recombined parts
const FAR_SCALE := 0.6          # how small she gets when the flowers are far up the screen (perspective)
const FAR_PX := 500.0            # distance at which she reaches FAR_SCALE
var water_provider: Callable    # () -> Vector2 or Array of Vector2: where the flowers are, relative to where she stands (screen px); ZERO / empty = nothing to water. With several spots she visits them in turn.
var _water_i := 0               # which spot the next trip goes to
var pour_left := true            # she faces left while pouring (the flowers are left of where she stands)
var _trip_to := Vector2.ZERO    # the offset of the current trip (fixed when it starts)
var _trip_route := PackedVector2Array()   # waypoints of the current trip (offsets from home); empty = straight line
var _trip_far_dy := -1.0        # climb (px) at which she reaches FAR_SCALE on this trip; < 0 = by trip length
var _trip_back := PackedVector2Array()   # the way home when the trip was redirected (the out route starts where she stood); empty = the out route reversed
var _trip_back_cross := -1.0
var _trip_cross := 1.0          # share of the route where she steps off the path over the kerb into a bed (1 = never)
var walk := Vector2.ZERO        # current walking offset from the standing place (screen px)
var walk_scale := 1.0           # perspective shrink while she is up in the garden
var follow: CanvasItem          # optional contact shadow (a sibling) that walks with her (position and perspective size)
var _follow_x := 0.0
var _follow_y := 0.0
var _flip := false      # facing left (the painted pose faces right)
var _turn_x := 1.0        # smoothed facing: 1 right, -1 left; passes through 0 so a turn reads as a body turn, not a pop
const TURN_SPEED := 6.0
const TURN_SHOW := 0.22   # seconds the three-quarter picture shows while she changes direction
var _facing_left := false
var _was_side := false
var _turn_t := 0.0
var _yaw := 0.0   # the way she faces, in degrees: 0 toward us, 90 to our right, 180 away, 270 to our left. It turns step by step (22.5 degree pictures), never flips
var _turn_vis := 1.0   # facing as drawn: eases through a narrow body when she turns round (a flip would look like paper)


func _ready() -> void:
	if auto_hide:
		modulate.a = 0.0
	_bubble_panel = _BubbleBox.new()
	_bubble_panel.above = bubble_above
	_bubble_panel.size = Vector2(300, 64)
	_bubble_panel.modulate.a = 0.0
	_bubble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bubble_panel)
	_bubble = UIKit.label("", 28, Color("4A2F18"))
	_bubble.size = _bubble_panel.size
	_bubble_panel.add_child(_bubble)
	if _pending_text != "":
		_bubble.text = _pending_text
		_bubble_panel.modulate.a = 1.0
		_place_bubble()


func react(new_mood: int, text: String = "", seconds: float = 1.6) -> void:
	mood = new_mood
	_mood_left = seconds
	_hold = maxf(seconds, 1.4) + 1.0   # stays visible a moment after the line ends (auto_hide only)
	if new_mood in [Mood.HAPPY, Mood.CHEER]:
		_hop = 1.0
	if new_mood == Mood.CHEER:
		bloom = 1.0
	if text != "":
		_pending_text = text
		if _bubble != null:
			_bubble.text = text
			_bubble_panel.modulate.a = 1.0
			_place_bubble()
		_bubble_left = maxf(seconds, 1.4)


## Sizes the bubble to its text (constant on-screen size even when the mascot is scaled) and keeps it on screen.
func _place_bubble() -> void:
	_bubble_panel.above = bubble_above
	var w := clampf(UIKit.font().get_string_size(_bubble.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 56.0, 200.0, 640.0)
	_bubble_panel.size = Vector2(w, 64)
	_bubble.size = _bubble_panel.size
	_bubble_panel.scale = Vector2(1.0 / scale.x, 1.0 / scale.y)
	var screen := global_position + walk + (Vector2(0, (74.0 - 246.0 * walk_scale) * scale.y) if bubble_above else Vector2(bubble_side_offset.x * scale.x, bubble_side_offset.y * scale.y))
	if bubble_above:
		screen.x -= w * 0.5
		screen.y -= 40.0
	screen.x = clampf(screen.x, 12.0, 708.0 - w)
	screen.y = maxf(screen.y, bubble_min_y)
	_bubble_panel.position = (screen - global_position) / scale


## The spot for trip number `n` out of what the provider returned (one Vector2 or an Array of them): the spots
## take turns; ones closer than 30 px are not worth a walk. ZERO when there is none.
static func water_spot(spots: Variant, n: int) -> Vector2:
	var list: Array = []
	if spots is Vector2:
		list.append(spots)
	elif spots is Array:
		list = spots
	var ok: Array = []
	for v in list:
		if v is Vector2 and (v as Vector2).length() > 30.0:
			ok.append(v)
	return Vector2.ZERO if ok.is_empty() else ok[posmod(n, ok.size())]


## Sends her to water at `off` (screen px from where she stands) right now, e.g. where the player double-tapped.
## It takes over whatever mood she is in (a greeting line, say). False when she cannot: reduced effects, already on a
## watering trip, or the spot is too close.
func water_at(off: Vector2, route := PackedVector2Array(), far_dy := -1.0, cross := 1.0, lead := PackedVector2Array(), lead_cross := -1.0) -> bool:
	var was_trip := _idle == Idle.WATER
	if EffectsPref.reduced or (off - (walk if was_trip else Vector2.ZERO)).length() <= 30.0 or (not was_trip and off.length() <= 30.0):
		return false
	mood = Mood.IDLE
	_mood_left = 0.0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_trip_to = off
	_trip_far_dy = far_dy
	_idle = Idle.WATER
	_idle_last = Idle.WATER
	_idle_t = 0.0
	_idle_wait = rng.randf_range(6.0, 12.0)
	pour_left = off.x < 0.0
	if was_trip and lead.size() > 1:   # called elsewhere while on her way: she walks from where she stands (along the path), home is still the old way
		_trip_route = lead
		_trip_cross = lead_cross
		_trip_back = route
		_trip_back_cross = cross
	else:
		_trip_route = route
		_trip_cross = cross
		_trip_back = PackedVector2Array()
		_trip_back_cross = -1.0
	return true


## The next idle behaviour: never the same twice in a row. Pure so the variety can be tested.
static func next_idle(rng: RandomNumberGenerator, last: int, can_water := false) -> int:
	var pool := [Idle.LOOK, Idle.WAVE, Idle.STRETCH, Idle.SKIP]
	if can_water:
		pool.append(Idle.WATER)
	pool.erase(last)
	return pool[rng.randi_range(0, pool.size() - 1)]


## Whole-body transform of a behaviour at `t` seconds: {"rot": radians, "scale": Vector2, "lift": px, "pose": ""}
## ("pose" names a painted pose to show instead of idle). Rotation/scale pivot on the feet.
static func idle_motion(kind: int, t: float, to := Vector2.ZERO, pour_left := true, stride_px := DEFAULT_STRIDE_PX, route := PackedVector2Array(), far_dy := -1.0, cross := 1.0, back := PackedVector2Array(), back_cross := -1.0) -> Dictionary:
	var dur: float = IDLE_LEN.get(kind, 1.0) if kind != Idle.WATER else trip_len(to, route, back)
	var k := clampf(t / dur, 0.0, 1.0)
	var env := sin(k * PI)   # fade in and out so behaviours never pop
	match kind:
		Idle.LOOK:
			return {"rot": 0.05 * sin(k * TAU * 1.5) * env, "scale": Vector2.ONE, "lift": 0.0, "pose": ""}
		Idle.WAVE:
			return {"rot": 0.07 * sin(t * 11.0) * env, "scale": Vector2.ONE, "lift": 0.0, "pose": "wave"}
		Idle.STRETCH:
			return {"rot": 0.0, "scale": Vector2(1.0 - 0.025 * env, 1.0 + 0.06 * env), "lift": 0.0, "pose": ""}
		Idle.WATER:
			if to == Vector2.ZERO:   # nowhere to walk: pour on the spot
				if GardenerRig.available():
					return {"rot": 0.03 * env, "scale": Vector2.ONE, "lift": 0.0, "pose": "rig_walk", "alt": "", "blend": 0.0, "step": 0.0,
						"pos": Vector2.ZERO, "flip": pour_left, "far": 0.0, "reach": 0.0, "pour": clampf(env * 2.5, 0.0, 1.0)}
				return {"rot": 0.04 * env, "scale": Vector2.ONE, "lift": 0.0, "pose": "water"}
			var w := water_trip(t, to, pour_left, stride_px, route, far_dy, cross, back, back_cross)
			var pouring: bool = w["pose"] == "water"
			var stride := sin(float(w["step"]))
			# with painted walking frames (walk_a / walk_b) the body needs no code bounce
			var sided := side_frames()
			var framed := sided or (ArtLib.has("gardener_walk_a") and ArtLib.has("gardener_walk_b"))
			var pose: String = w["pose"]
			var alt := ""
			var blend := 0.0
			if GardenerRig.available():   # jointed painted parts: a continuous walk, and the pouring too
				var rrot := ((-1.0 if pour_left else 1.0) * 0.12 * float(w.get("reach", 0.0))) if pouring else 0.0
				return {"rot": rrot, "scale": Vector2.ONE, "lift": 0.0, "pose": "rig_walk", "alt": "", "blend": 0.0,
					"step": float(w["step"]), "pos": w["pos"], "flip": w["flip"], "far": w["far"], "reach": w.get("reach", 0.0), "pour": w.get("pour", 0.0), "dir": w.get("dir", Vector2.ZERO)}
			if not pouring and sided:   # profile walking pictures cross-fade into each other: no hard frame swap
				pose = "side_walk_a"
				alt = "side_walk_b"
				blend = clampf(0.5 - stride * 4.0, 0.0, 1.0)   # one clean picture almost all the time; a very short melt at the swap (a wide one shows two girls)
			elif not pouring and framed:
				pose = "walk_a" if stride >= 0.0 else "walk_b"
			var bounce := 0.0 if (pouring or (framed and not sided)) else absf(stride) * (4.0 if sided else 3.0)
			var rch := float(w.get("reach", 0.0))
			var lean := (-1.0 if pour_left else 1.0) * 0.12 * rch if pouring else 0.0   # bends forward over the bed to pour
			return {"rot": (0.04 * env + lean) if pouring else (0.0 if framed else 0.05 * stride), "scale": Vector2.ONE,
				"lift": -bounce, "pose": pose, "alt": alt, "blend": blend, "pos": w["pos"], "flip": w["flip"], "far": w["far"], "reach": rch}
		Idle.SKIP:
			return {"rot": 0.0, "scale": Vector2.ONE, "lift": -absf(sin(k * TAU)) * 16.0 * env, "pose": ""}
	return {"rot": 0.0, "scale": Vector2.ONE, "lift": 0.0, "pose": ""}


## True when both profile walking pictures ship.
static func side_frames() -> bool:
	return ArtLib.has("gardener_side_walk_a") and ArtLib.has("gardener_side_walk_b")


## Length of the walk out: along `route` (waypoints from home, first = ZERO, last = `to`), or straight to `to`.
static func route_length(to: Vector2, route := PackedVector2Array()) -> float:
	if route.size() < 2:
		return to.length()
	var total := 0.0
	for i in range(1, route.size()):
		total += route[i].distance_to(route[i - 1])
	return total


## The point a fraction `k` (0..1) of the way along the route, and the direction of travel there.
static func route_point(to: Vector2, route: PackedVector2Array, k: float) -> Dictionary:
	if route.size() < 2:
		return {"pos": to * k, "dir": to}
	var want := route_length(to, route) * clampf(k, 0.0, 1.0)
	for i in range(1, route.size()):
		var seg := route[i].distance_to(route[i - 1])
		if want <= seg or i == route.size() - 1:
			var f := 1.0 if seg < 0.001 else clampf(want / seg, 0.0, 1.0)
			return {"pos": route[i - 1].lerp(route[i], f), "dir": route[i] - route[i - 1]}
		want -= seg
	return {"pos": to, "dir": Vector2.ZERO}


## Seconds each walking leg takes for a trip of offset `to` (distance based, so a long climb is not a sprint).
static func trip_leg(to: Vector2, route := PackedVector2Array()) -> float:
	return maxf(route_length(to, route) / WALK_SPEED, 0.5)   # one speed for every trip


static func trip_len(to: Vector2, route := PackedVector2Array(), back := PackedVector2Array()) -> float:
	return TRIP_TURN + trip_leg(to, route) + trip_leg(to, back if back.size() > 1 else route) + TRIP_POUR + TRIP_END


## The watering trip at `t` seconds: {"pos": offset from home (px), "far": 0..1 how far up she is, "flip": facing left,
## "pose": "" (walking) or "water", "step": stride phase}. `to` = offset of the flowers (x < 0: they are to the left).
## With a `route` she follows its bends and faces the way she walks; `far_dy` > 0 makes the perspective follow her
## height (FAR_SCALE after climbing that many px, further up still smaller) instead of the walk length.
static func water_trip(t: float, to: Vector2, pour_left := true, stride_px := DEFAULT_STRIDE_PX, route := PackedVector2Array(), far_dy := -1.0, cross := 1.0, back := PackedVector2Array(), back_cross := -1.0) -> Dictionary:
	var bk := back if back.size() > 1 else route   # the way home: the out route reversed unless the trip was redirected
	var bc := back_cross if back.size() > 1 else cross
	var leg := trip_leg(to, route)
	var leg_b := trip_leg(to, bk)
	var rl := route_length(to, route)
	var rl_b := route_length(to, bk)
	var out_at := TRIP_TURN
	var pour_at := out_at + leg
	var back_at := pour_at + TRIP_POUR
	var end_at := back_at + leg_b
	var toward := to.x < 0.0   # walking out to the left
	var far_end := clampf(to.length() / FAR_PX, 0.0, 1.0)
	if t < out_at:
		var p0: Vector2 = route[0] if route.size() > 1 else Vector2.ZERO
		return {"pos": p0, "far": clampf(-p0.y / far_dy, 0.0, 2.2) if far_dy > 0.0 else 0.0, "flip": toward, "pose": "", "step": 0.0, "dir": Vector2(route_point(to, route, 0.0)["dir"])}
	if t < pour_at:
		var e := (t - out_at) / leg   # constant speed
		var rp := route_point(to, route, e)
		var pos: Vector2 = rp["pos"]
		var dir: Vector2 = rp["dir"]
		var far_now := clampf(-pos.y / far_dy, 0.0, 2.2) if far_dy > 0.0 else far_end * e
		return {"pos": pos, "far": far_now, "flip": (dir.x < 0.0) if absf(dir.x) > 0.5 else toward, "pose": "", "step": rl * e / stride_px, "reach": reach_at(e, cross), "dir": dir}
	if t < back_at:
		var far_pour := clampf(-to.y / far_dy, 0.0, 2.2) if far_dy > 0.0 else far_end
		var pl := t - pour_at
		var pour := smoothstep(0.0, 0.7, pl) * (1.0 - smoothstep(TRIP_POUR - 0.7, TRIP_POUR, pl))
		return {"pos": to, "far": far_pour, "flip": pour_left, "pose": "water", "step": 0.0, "reach": 1.0 if cross < 1.0 else 0.0, "pour": pour, "dir": Vector2.ZERO}
	if t < end_at:
		var k := (t - back_at) / leg_b
		var e := 1.0 - k
		var rp := route_point(to, bk, e)
		var pos: Vector2 = rp["pos"]
		var dir: Vector2 = rp["dir"]
		var far_now := clampf(-pos.y / far_dy, 0.0, 2.2) if far_dy > 0.0 else far_end * e
		return {"pos": pos, "far": far_now, "flip": (dir.x > 0.0) if absf(dir.x) > 0.5 else not toward, "pose": "", "step": (rl + rl_b * k) / stride_px, "reach": reach_at(e, bc), "dir": -dir}
	return {"pos": Vector2.ZERO, "far": 0.0, "flip": not toward, "pose": "", "step": 0.0}


## How much of the careful stepping-over pose she shows at route fraction `e`: none on the path, easing in over the
## last stretch before the kerb and fully on once she is in the bed. `cross` = route fraction of the kerb (1 = no bed).
static func reach_at(e: float, cross: float) -> float:
	if cross >= 1.0:
		return 0.0
	return smoothstep(cross - 0.12, cross + 0.04, e)


## Which face the jointed body shows: 1 = a blink (every 3.4 s), 2 = a closed smile for a while, 0 = the open smile.
func face_now() -> int:
	if _blink > 3.22:
		return 1
	return 2 if fmod(_t, 11.0) > 7.5 and fmod(_t, 11.0) < 9.5 else 0


## Pixels of travel per stride radian for the mascot's current size (she is smaller far up the garden).
func _stride_px() -> float:
	var leg := GardenerRig.leg_units() if GardenerRig.available() else 100.0
	return maxf(GardenerRig.LEG_SWING * leg * absf(scale.x) * lerpf(1.0, FAR_SCALE, 0.5) * STRIDE_SLIP, 12.0)


## Idle up-and-down sway; none with reduced effects (no jump either, see _process).
func _bob() -> float:
	return 0.0 if EffectsPref.reduced else sin(_t * 2.4) * 3.0


func _process(delta: float) -> void:
	_t += delta
	if auto_hide:
		_hold = maxf(0.0, _hold - delta)
		modulate.a = move_toward(modulate.a, 1.0 if _hold > 0.0 else 0.0, delta * 4.0)
	_hop = 0.0 if EffectsPref.reduced else maxf(0.0, _hop - delta * 2.2)
	if _was_hop > 0.0 and _hop <= 0.0:
		_squash = 1.0   # landed
	_was_hop = _hop
	_squash = maxf(0.0, _squash - delta * 4.5)
	_step_idle(delta)
	bloom = maxf(0.0, bloom - delta * 0.12) if mood != Mood.CHEER else bloom
	if _mood_left > 0.0:
		_mood_left -= delta
		if _mood_left <= 0.0 and mood != Mood.SAD:
			mood = Mood.IDLE
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if walk != Vector2.ZERO:
			_place_bubble()   # what she says stays above her head while she is away
		if _bubble_left <= 0.0:
			_bubble_panel.modulate.a = 0.0
	_blink = fmod(_blink + delta, 3.4)
	queue_redraw()


## Which part of the watering trip the clock is in: 0 setting off, 1 walking out, 2 at the flowers, 3 walking home, 4 home; when that part ends,
## and how many px it covers.
func _trip_part() -> Dictionary:
	var at := TRIP_TURN
	if _idle_t < at:
		return {"n": 0, "end": at, "px": 0.0, "len": at}
	var out := trip_leg(_trip_to, _trip_route)
	if _idle_t < at + out:
		return {"n": 1, "end": at + out, "px": route_length(_trip_to, _trip_route), "len": out}
	at += out + TRIP_POUR
	if _idle_t < at:
		return {"n": 2, "end": at, "px": 0.0, "len": TRIP_POUR}
	var bk := _trip_back if _trip_back.size() > 1 else _trip_route
	var home := trip_leg(_trip_to, bk)
	if _idle_t < at + home:
		return {"n": 3, "end": at + home, "px": route_length(_trip_to, bk), "len": home}
	return {"n": 4, "end": at + home + TRIP_END, "px": 0.0, "len": TRIP_END}


func _trip_at(t: float) -> Dictionary:
	return water_trip(t, _trip_to, pour_left, _stride_px(), _trip_route, _trip_far_dy, _trip_cross, _trip_back, _trip_back_cross)


## Screen px per picture pixel at her size now.
func _px() -> float:
	return WalkMesh.unit() * maxf(absf(scale.x), 0.01) * walk_scale


## Runs the clock of the trip: while she walks it follows her speed (up from standing, slower in a turn, down to standing at the end).
func _run_trip(delta: float) -> void:
	var part := _trip_part()
	var talking := mood != Mood.IDLE and int(part["n"]) != 2   # she stops where she is, says it to the player, and goes on
	if float(part["px"]) <= 0.0:
		_speed = 0.0
		var arriving: bool = int(part["n"]) == 2 and float(part["end"]) - _idle_t > TRIP_POUR - 0.05 and _turn_left() > 12.0   # first she faces the flowers
		if not talking and not arriving:
			_idle_t += delta
		return
	var per_s := float(part["px"]) / float(part["len"])
	var full := Gait.full_speed(Vector2(_trip_at(_idle_t).get("dir", Vector2.DOWN)), _px())
	var speed_up := full / START_TIME
	var goal := 0.0
	if not talking and not _turn_hold:
		goal = full * clampf(1.0 - (_turn_left() - 15.0) / 90.0, 0.45, 1.0)
		goal = minf(goal, sqrt(2.0 * speed_up * (float(part["end"]) - _idle_t) * per_s) + 12.0)
	_speed = move_toward(_speed, goal, speed_up * delta * (1.0 if goal >= _speed else 1.6))
	_idle_t = minf(_idle_t + delta * _speed / per_s, float(part["end"]) + 0.0001)


var _want := 0.0   # the way she wants to face


func _turn_left() -> float:
	return absf(wrapf(_want - _yaw, -180.0, 180.0))


func _step_idle(delta: float) -> void:
	if EffectsPref.reduced or (auto_hide and modulate.a < 0.5):
		_idle = Idle.NONE
		_drops.clear()
		_stand_home()
		return
	if mood != Mood.IDLE and _idle != Idle.WATER:
		_idle = Idle.NONE
	elif _idle == Idle.NONE:
		_idle_wait -= delta
		if _idle_wait <= 0.0:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			var to: Variant = water_provider.call() if water_provider.is_valid() else Vector2.ZERO
			var off := water_spot(to, _water_i)
			_idle = next_idle(rng, _idle_last, off.length() > 30.0)
			_trip_to = off
			_trip_route = PackedVector2Array()
			_trip_far_dy = -1.0
			_trip_cross = 1.0
			_trip_back = PackedVector2Array()
			_trip_back_cross = -1.0
			if _idle == Idle.WATER:
				_water_i += 1
				pour_left = off.x < 0.0   # she faces the bed she is watering
			_idle_last = _idle
			_idle_t = 0.0
			_idle_wait = rng.randf_range(6.0, 12.0)
	elif _idle == Idle.WATER:
		_run_trip(delta)
		if _idle_t >= trip_len(_trip_to, _trip_route, _trip_back):
			_idle = Idle.NONE
	else:
		_idle_t += delta
		if _idle_t >= float(IDLE_LEN[_idle]):
			_idle = Idle.NONE
	if _idle == Idle.WATER:
		var w := _trip_at(_idle_t)
		walk = Vector2(w["pos"])
		# size follows where she really is (a redirected trip starts mid-way: the route's own far value would make her jump in size)
		var far_now: float = clampf(-walk.y / _trip_far_dy, 0.0, 2.2) if _trip_far_dy > 0.0 else float(w["far"])
		walk_scale = lerpf(1.0, FAR_SCALE, far_now)
		_flip = bool(w["flip"])
	else:
		walk = Vector2.ZERO
		walk_scale = 1.0
		_flip = false
	if (side_frames() or GardenerRig.available()) and ArtLib.has("gardener_turn_34"):
		# the turn picture also bridges front <-> profile: shown whenever the walking picture set starts or ends
		var side_now := false
		if _idle == Idle.WATER:
			var np := String(idle_motion(_idle, _idle_t, _trip_to, pour_left, _stride_px(), _trip_route, _trip_far_dy, _trip_cross, _trip_back, _trip_back_cross)["pose"])
			side_now = np.begins_with("side_walk") or np == "rig_walk"
		if side_now != _was_side:
			_was_side = side_now
			_turn_t = 0.0 if EffectsPref.reduced else TURN_SHOW
	if ArtLib.has("gardener_turn_34"):
		# a painted three-quarter picture carries the turn: the body is never squashed
		if _flip != _facing_left:
			_facing_left = _flip
			_turn_t = 0.0 if EffectsPref.reduced else TURN_SHOW
		_turn_t = maxf(_turn_t - delta, 0.0)
		_turn_x = -1.0 if _flip else 1.0
	else:
		_turn_x = move_toward(_turn_x, -1.0 if _flip else 1.0, TURN_SPEED * delta)
	_turn_vis = move_toward(_turn_vis, _turn_x, delta * (100.0 if EffectsPref.reduced else 7.0))
	_want = _want_yaw(delta)
	var dyaw := wrapf(_want - _yaw, -180.0, 180.0)
	# eased angular speed: it ramps up with YAW_ACCEL, and is capped so she can stop exactly on the target angle
	var w_goal := signf(dyaw) * minf(YAW_SPEED, sqrt(2.0 * YAW_ACCEL * absf(dyaw)) + 6.0)
	_yaw_w = move_toward(_yaw_w, w_goal, YAW_ACCEL * delta)
	dyaw = signf(dyaw) * minf(absf(dyaw), absf(_yaw_w) * delta) if signf(_yaw_w) == signf(dyaw) else 0.0
	_yaw = fposmod(_yaw + dyaw, 360.0)
	# a big turn is made on the spot, with small steps; the rest she does while walking
	_turn_hold = _idle == Idle.WATER and _turn_left() > (35.0 if _turn_hold else 80.0)
	if _pouring():
		gait.start(walk)
	else:
		var turning := clampf(absf(_yaw_w) / YAW_SPEED, 0.0, 1.0) if _turn_left() > 1.0 else 0.0
		gait.step(delta, walk, int(Turntable.pick(_yaw)["index"]), _px(), turning, _dir_s)
		if gait.landed >= 0 and gait.amp > 0.5:
			_footfall(gait.landed)
	_sync_follow()
	for d in _drops:
		d[0] += d[1] * delta
		d[1] += Vector2(0, 220) * delta
		d[2] -= delta * 1.3
	_drops = _drops.filter(func(d): return d[2] > 0.0 and d[0].y < 80.0)
	_tread = maxf(0.0, _tread - delta * 6.0)
	for p in _dust:
		p[0] += p[1] * delta
		p[1] *= maxf(0.0, 1.0 - 4.0 * delta)
		p[2] += delta
	_dust = _dust.filter(func(p): return p[2] < DUST_LIFE)


## The way she wants to face, in degrees: standing or talking = toward us, walking = along her path a moment ahead, pouring = toward the bed.
func _want_yaw(delta: float) -> float:
	if _idle != Idle.WATER or not GardenerRig.available():
		return 0.0
	var part := int(_trip_part()["n"])
	if mood != Mood.IDLE and part != 2:
		return 0.0
	var here: Vector2 = _trip_at(_idle_t)["pos"]
	_leaving = part == 2 and (Vector2(_trip_at(_idle_t + LEAVE_LOOKAHEAD)["pos"]) - here).length() > 0.5
	if part == 2 and not _leaving:
		_dir_s = Turntable.screen_dir(_yaw)   # the walk that follows starts from how she really faces, not from an old heading
		return POUR_YAW_LEFT if _flip else POUR_YAW_RIGHT
	if _leaving:   # the pour is ending: she turns toward the way home before she starts walking
		_walk_dir = Turntable.walk_heading(Turntable.ground_angle(Vector2(_trip_at(_idle_t + LEAVE_LOOKAHEAD + 0.3)["pos"]) - here), _walk_dir)
		_dir_s = Turntable.screen_dir(_yaw)
		return _walk_dir
	var raw := Vector2(_trip_at(_idle_t + 0.6)["pos"]) - here
	if raw.length() <= 0.5:
		return 0.0 if part == 4 else _walk_dir
	raw = raw.normalized()
	_dir_s = _dir_s.lerp(raw, 1.0 - exp(-delta / 0.25)).normalized() if _dir_s.dot(raw) > -0.98 else raw
	_walk_dir = Turntable.walk_heading(Turntable.ground_angle(_dir_s), _walk_dir)
	return _walk_dir


## True while the pouring pictures show: she stands at the flowers and has turned to them.
func _pouring() -> bool:
	return _idle == Idle.WATER and not _leaving and int(_trip_part()["n"]) == 2 and float(_trip_at(_idle_t).get("pour", 0.0)) > 0.02 and Turntable.has_pour()


## A boot comes down: a little soil flies up behind it and her shadow spreads under her weight.
func _footfall(which: int) -> void:
	_tread = 1.0
	if EffectsPref.reduced:
		return
	var ws := walk_scale
	var fwd := Turntable.screen_dir(_yaw)
	var at: Vector2 = gait.ground[which] / maxf(absf(scale.x), 0.01) + Vector2(0.0, 72.0)
	for i in DUST_PER_STEP:
		if _dust.size() >= DUST_MAX:
			_dust.pop_front()
		var v := (-fwd * randf_range(12.0, 46.0) + Vector2(randf_range(-26.0, 26.0), randf_range(-30.0, -6.0))) * ws
		_dust.append([at + Vector2(randf_range(-7.0, 7.0), randf_range(-2.0, 2.0)) * ws, v, 0.0, randf_range(5.5, 9.5) * ws])


func _sync_follow() -> void:
	if follow != null:
		follow.position = Vector2(_follow_x + walk.x, _follow_y + walk.y)   # Control or Node2D: both have position
		follow.scale = Vector2(walk_scale * (1.0 + 0.07 * _tread), walk_scale)   # smaller up the garden, like her


## Straight back to the standing place, facing us (reduced effects, or while nobody sees her).
func _stand_home() -> void:
	walk = Vector2.ZERO
	walk_scale = 1.0
	_flip = false
	_speed = 0.0
	_yaw = 0.0
	_yaw_w = 0.0
	_turn_hold = false
	gait.start(walk)
	_sync_follow()


## One painted picture, bent so that her boots stay where they are: `id`, `n` name it for WalkMesh.
func _paint(base: Transform2D, tex: Texture2D, id: Variant, n := 0, a := Vector2.ZERO, b := Vector2.ZERO, body := Vector2.ZERO, lean := 0.0) -> void:
	var hat := WalkMesh.hat(id, n)
	_hat = hat if _hat == Vector3.ZERO or EffectsPref.reduced else _hat.lerp(hat, 1.0 - exp(-get_process_delta_time() / 0.07))
	WalkMesh.draw(self, base, tex, id, n, a, b, body, lean, _hat)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw() -> void:
	var bob := _bob()
	var wp := walk / maxf(scale.x, 0.01)   # walking offset in local units
	var ws := walk_scale
	var hop := -absf(sin(_hop * PI)) * 46.0 * _hop
	# Ground shadow
	draw_set_transform(Vector2(wp.x, 66 + wp.y), 0.0, Vector2(ws, 0.28 * ws))
	draw_circle(Vector2.ZERO, 58.0 * maxf(0.55, 1.0 + hop * 0.006), Color(0, 0, 0, 0.18 * maxf(0.4, 1.0 + hop * 0.01)))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for p in _dust:
		var dk: float = p[2] / DUST_LIFE
		draw_circle(p[0], p[3] * (0.6 + 1.1 * dk), Color(0.93, 0.85, 0.68, 0.6 * (1.0 - dk) * (1.0 - dk)))
	draw_set_transform(Vector2(0, bob + hop), 0.0, Vector2.ONE)
	var pose_name: String = ["idle", "happy", "cheer", "oops", "worried", "sad"][clampi(mood, 0, 5)]
	var im := idle_motion(_idle, _idle_t, _trip_to, pour_left, _stride_px(), _trip_route, _trip_far_dy, _trip_cross, _trip_back, _trip_back_cross) if _idle != Idle.NONE else {"rot": 0.0, "scale": Vector2.ONE, "lift": 0.0, "pose": ""}
	if im["pose"] != "" and mood == Mood.IDLE:   # called while she is away: she shows her face, not the walk
		pose_name = im["pose"]
	if USE_FULL_BODY and GardenerRig.available() and Turntable.available() and WalkMesh.has_view(0):
		_draw_painted(wp, ws, hop, im, pose_name)
		return
	var stand_mods := {}
	if _idle != Idle.WATER and GardenerRig.available() and pose_name in ["idle", "happy", "cheer", "oops", "worried", "sad", "wave"]:
		stand_mods = {"wave": 1.0 if pose_name in ["wave", "cheer"] else 0.0, "droop": 0.2 if pose_name == "sad" else (0.1 if pose_name in ["worried", "oops"] else 0.0)}
	var rig_now := (pose_name == "rig_walk" or not stand_mods.is_empty()) and GardenerRig.available()
	if rig_now:
		var rsc: Vector2 = im["scale"] * ws
		var pick := GardenerRig.set_for(_yaw)
		if bool(pick["mirror"]):
			rsc.x *= -1.0
		var base := Transform2D(float(im["rot"]), rsc, 0.0, Vector2(wp.x, 74.0 + wp.y + (bob + hop + float(im["lift"])) * ws))
		GardenerRig.draw(self, base, float(im.get("step", 0.0)), float(im.get("reach", 0.0)), face_now(), float(im.get("pour", 0.0)), _t, 1.0, stand_mods, String(pick["view"]))
		draw_set_transform(Vector2(0, bob + hop), 0.0, Vector2.ONE)
		return
	var pose := ArtLib.tex("gardener_" + pose_name)
	if pose != null:   # painted full-body gardener, feet on the ground shadow
		var k := 232.0 / 520.0     # all poses share one scale (idle = 520 px) and one canvas, soles on the bottom edge
		var sz := Vector2(pose.get_width(), pose.get_height()) * k
		var breath := 1.0 if EffectsPref.reduced else 1.0 + 0.012 * sin(_t * 1.9)
		var sc: Vector2 = im["scale"] * Vector2(breath * (1.0 + 0.07 * _squash), (2.0 - breath) * (1.0 - 0.09 * _squash))
		# pivot on the soles: rotation and scale never lift her off the ground
		sc *= ws   # perspective: smaller the farther up the garden she is
		sc.x *= _turn_x   # facing left: mirror about the soles' axis, eased through the turn
		draw_set_transform(Vector2(wp.x, 74.0 + wp.y + (bob + hop + im["lift"]) * ws), im["rot"], sc)
		draw_texture_rect(pose, Rect2(Vector2(-sz.x * 0.5, -sz.y), sz), false)
		var alt_tex: Texture2D = ArtLib.tex("gardener_" + String(im.get("alt", ""))) if String(im.get("alt", "")) != "" else null
		if alt_tex != null and float(im["blend"]) > 0.01:   # walking frames melt into each other
			draw_texture_rect(alt_tex, Rect2(Vector2(-sz.x * 0.5, -sz.y), sz), false, Color(1, 1, 1, float(im["blend"])))
		var turn_tex := ArtLib.tex("gardener_turn_34") if _turn_t > 0.0 else null
		if turn_tex != null:   # the three-quarter picture fades in and out over the pose underneath
			var prog := 1.0 - _turn_t / TURN_SHOW
			var a := clampf(sin(prog * PI) * 4.0, 0.0, 1.0)
			draw_texture_rect(turn_tex, Rect2(Vector2(-sz.x * 0.5, -sz.y), sz), false, Color(1, 1, 1, a))
		draw_set_transform(Vector2(0, bob + hop), 0.0, Vector2.ONE)
		for d in _drops:
			draw_circle(d[0], 4.0 * clampf(d[2], 0.3, 1.0), Color("8FD8F2", clampf(d[2], 0.0, 1.0)))
		return
	var skin := Color("F8D3B0")
	var skin_edge := Color("E0AE85")
	var overall := Color("4F86C6")
	var overall_dark := Color("3A6AA6")
	var shirt := Color("FFF3D6")
	var hair := Color("6B4430")
	var arms_up := mood in [Mood.CHEER, Mood.HAPPY]
	# boots
	for sx in [-1.0, 1.0]:
		draw_circle(Vector2(26 * sx, 62), 15.0, Color("5E3B20"))
		draw_rect(Rect2(26 * sx - 15, 52, 30, 10), Color("5E3B20"))
	# trousers + bib
	draw_rect(Rect2(-36, 28, 72, 30), overall)
	draw_rect(Rect2(-2, 34, 4, 22), overall_dark)
	_rr(Rect2(-38, -4, 76, 40), 16.0, overall)
	_rr(Rect2(-24, -2, 48, 32), 10.0, overall_dark)
	_rr(Rect2(-16, 8, 32, 20), 6.0, overall)             # pocket
	draw_circle(Vector2(0, 14), 6.0, Color("F2A7C3"))     # flower in the pocket
	draw_circle(Vector2(0, 14), 2.5, Color("FFD35A"))
	for sx in [-1.0, 1.0]:                                # straps + buttons
		draw_line(Vector2(20 * sx, -2), Vector2(28 * sx, -22), overall, 9.0, true)
		draw_circle(Vector2(20 * sx, 2), 4.0, Color("FFD35A"))
	# sleeves + arms
	var a_l := Vector2(-58, -28 if arms_up else 18)
	var a_r := Vector2(58, -28 if arms_up else 18)
	draw_line(Vector2(-34, -6), a_l, shirt, 15.0, true)
	draw_line(Vector2(34, -6), a_r, shirt, 15.0, true)
	draw_circle(a_l, 9.5, skin)
	draw_circle(a_r, 9.5, skin)
	if not arms_up:
		_watering_can(a_r)
	else:
		_trowel(a_l)
	# head
	var hc := Vector2(0, -38)
	draw_circle(hc + Vector2(-46, 10), 13.0, hair)          # braids
	draw_circle(hc + Vector2(46, 10), 13.0, hair)
	draw_circle(hc + Vector2(-46, 10), 5.0, Color("F2A7C3"))
	draw_circle(hc + Vector2(46, 10), 5.0, Color("F2A7C3"))
	draw_circle(hc, 52.0, skin_edge)
	draw_circle(hc, 49.5, skin)
	draw_arc(hc + Vector2(0, -6), 50.0, PI * 1.05, PI * 1.95, 20, hair, 12.0, true)   # fringe
	# face (reuses the mood faces; scaled to fit the head)
	draw_set_transform(Vector2(0, bob + hop) + hc + Vector2(0, 6), 0.0, Vector2(0.8, 0.8))
	_face()
	draw_set_transform(Vector2(0, bob + hop), 0.0, Vector2.ONE)
	# straw hat
	var brim := PackedVector2Array()
	for i in 29:
		var a := TAU * i / 28.0
		brim.append(hc + Vector2(0, -34) + Vector2(cos(a) * 70, sin(a) * 17))
	draw_colored_polygon(brim, Color("C9A24E"))
	var brim_top := PackedVector2Array()
	for i in 29:
		var a := TAU * i / 28.0
		brim_top.append(hc + Vector2(0, -37) + Vector2(cos(a) * 66, sin(a) * 14))
	draw_colored_polygon(brim_top, Color("E8C97A"))
	var dome := PackedVector2Array()
	for i in 17:
		var a := PI + PI * i / 16.0
		dome.append(hc + Vector2(0, -38) + Vector2(cos(a) * 36, sin(a) * 34))
	draw_colored_polygon(dome, Color("F0D88E"))
	draw_rect(Rect2(hc.x - 36, hc.y - 50, 72, 11), Color("B5524A"))   # hat band
	for i in 5:   # straw texture
		draw_line(hc + Vector2(-60 + i * 30, -38), hc + Vector2(-56 + i * 30, -32), Color("C9A24E", 0.7), 2.0)
	_flower(hc + Vector2(30, -58), maxf(bloom, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## She is always ONE painted full-body picture (per direction, step, mood or pour), bent a little by WalkMesh: her boots stay on the ground and
## everything above them breathes, leans and dips.
func _draw_painted(wp: Vector2, ws: float, hop: float, im: Dictionary, pose_name: String) -> void:
	var calm := EffectsPref.reduced
	var base := Transform2D(0.0, Vector2(ws, ws), 0.0, Vector2(wp.x, 74.0 + wp.y + ((hop if gait.resting else 0.0) + float(im["lift"])) * ws))
	var lean := float(im["rot"]) * LEAN_PX
	var rest := Vector2.ZERO if calm else Vector2(1.6 * sin(_t * 0.9), 2.0 * sin(_t * 2.4))   # standing: she breathes and shifts her weight a little
	rest.y += 12.0 * sin(clampf(_squash, 0.0, 1.0) * PI) - (float(Vector2(im["scale"]).y) - 1.0) * LEAN_PX
	if _pouring():
		var pr := float(im.get("pour", 0.0))
		var tilt := Turntable.pour_picture(pr, pour_left)
		_paint(base, ArtLib.tex(tilt["tex"]), tilt["tex"], 0, Vector2.ZERO, Vector2.ZERO, rest, lean)
		if not calm and pr > 0.55:   # a few round drops falling away from the spout (pure function of time)
			var spout: Vector2 = base * ((Vector2(tilt["spout"]) + rest + Vector2(lean * 0.4, 0.0)) * WalkMesh.unit())
			var fwd := -1.0 if pour_left else 1.0
			for i in 8:
				var dt := fposmod(_t * 1.5 + float(i) / 8.0, 1.0)
				draw_circle(spout + Vector2(fwd * (4.0 + 18.0 * dt), -2.0 + 80.0 * dt * dt) * ws, 2.4 * (1.0 - 0.4 * dt), Color(0.56, 0.85, 0.95, clampf((pr - 0.55) * 3.0, 0.0, 1.0) * (1.0 - dt * dt)))
		return
	if not gait.resting or gait.view != 0:
		_paint(base, ArtLib.tex("gw_%d_%d" % [gait.view, gait.frame]), gait.view, gait.frame, gait.pull[0], gait.pull[1], gait.body)
		return
	var face := "gs_0"
	if pose_name in ["wave", "cheer", "oops", "worried", "sad"]:
		face = "gm_" + pose_name
	elif not calm and fposmod(_t, 4.3) < 0.12:
		face = "gm_blink"
	if not ArtLib.has(face):
		face = "gs_0"
	_paint(base, ArtLib.tex(face), face, 0, Vector2.ZERO, Vector2.ZERO, rest, lean)


func _rr(r: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _watering_can(hand: Vector2) -> void:
	var tilt := 0.35 if mood == Mood.HAPPY else 0.0
	draw_set_transform(Vector2(0, _bob() - absf(sin(_hop * PI)) * 46.0 * _hop) + hand, tilt, Vector2.ONE)
	_rr(Rect2(-4, -14, 34, 26), 7.0, Color("6FA8DC"))
	_rr(Rect2(-4, -14, 34, 9), 6.0, Color("9CC8EE"))
	draw_line(Vector2(0, -12), Vector2(-14, -26), Color("4F86C6"), 4.0, true)      # handle
	draw_line(Vector2(-14, -26), Vector2(-2, -22), Color("4F86C6"), 4.0, true)
	draw_line(Vector2(28, 0), Vector2(46, -12), Color("4F86C6"), 6.0, true)        # spout
	draw_circle(Vector2(48, -13), 5.0, Color("9CC8EE"))
	if mood == Mood.HAPPY:
		for i in 3:
			var p := Vector2(52 + i * 3, -4 + fmod(_t * 70.0 + i * 17.0, 40.0))
			draw_circle(p, 2.6, Color("BFE3F8", 0.9))
	draw_set_transform(Vector2(0, _bob() - absf(sin(_hop * PI)) * 46.0 * _hop), 0.0, Vector2.ONE)


func _trowel(hand: Vector2) -> void:
	draw_line(hand, hand + Vector2(-6, -26), Color("8A5A34"), 7.0, true)
	draw_colored_polygon(PackedVector2Array([hand + Vector2(-14, -26), hand + Vector2(2, -26), hand + Vector2(-6, -48)]), Color("C9CED6"))


func _face() -> void:
	var ink := Palette.INK
	var blink := _blink > 3.25
	var ey := 2.0
	for sx in [-1.0, 1.0]:
		var c := Vector2(24.0 * sx, ey)
		match mood:
			Mood.HAPPY, Mood.CHEER:
				draw_arc(c + Vector2(0, 4), 11.0, PI * 1.1, PI * 1.9, 10, ink, 5.0, true)
			Mood.SAD:
				draw_line(c + Vector2(-9, -4 * sx), c + Vector2(9, 4 * sx), ink, 5.0, true)
				draw_circle(c + Vector2(0, 2), 3.5, ink)
			_:
				if blink:
					draw_line(c + Vector2(-9, 0), c + Vector2(9, 0), ink, 5.0, true)
				else:
					draw_circle(c, 10.0, ink)
					draw_circle(c + Vector2(-3, -4), 3.4, Color.WHITE)
	draw_circle(Vector2(-46, 18), 9.0, Color("F2A7C3", 0.8))
	draw_circle(Vector2(46, 18), 9.0, Color("F2A7C3", 0.8))
	match mood:
		Mood.HAPPY, Mood.CHEER:
			draw_arc(Vector2(0, 22), 15.0, 0.1, PI - 0.1, 12, ink, 5.0, true)
			draw_colored_polygon(_semi(Vector2(0, 22), 14.0), Color("D9627F"))
		Mood.OOPS, Mood.WORRIED:
			draw_circle(Vector2(0, 32), 7.0, ink)
		Mood.SAD:
			draw_arc(Vector2(0, 42), 13.0, PI * 1.15, PI * 1.85, 10, ink, 5.0, true)
		_:
			draw_arc(Vector2(0, 24), 11.0, 0.2, PI - 0.2, 10, ink, 4.5, true)


func _semi(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 11:
		var a := 0.1 + (PI - 0.2) * i / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


func _leaf(base: Vector2, angle: float, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 11:
		var a := float(i) / 10.0
		pts.append(Vector2(sin(PI * a) * 17.0 * s, -a * 56.0 * s))
	for i in range(10, -1, -1):
		var a := float(i) / 10.0
		pts.append(Vector2(-sin(PI * a) * 17.0 * s, -a * 56.0 * s))
	var xf := Transform2D(angle, base)
	var out := PackedVector2Array()
	for p in pts:
		out.append(xf * p)
	draw_colored_polygon(out, col)
	draw_polyline(PackedVector2Array([xf * Vector2.ZERO, xf * Vector2(0, -50.0 * s)]), Color(1, 1, 1, 0.35), 3.0, true)


func _flower(c: Vector2, k: float) -> void:
	var r := 11.0 + 9.0 * k
	for i in 6:
		var a := TAU * i / 6.0 + _t * 0.4
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.8, r * 0.62, Color("F2A7C3"))
	draw_circle(c, r * 0.5, Color("FFD35A"))


## Parchment speech bubble with a wooden outline and a small tail towards the gardener.
class _BubbleBox:
	extends Control
	var above := false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = Color(0.25, 0.15, 0.06, 0.25)
		shadow.set_corner_radius_all(26)
		shadow.anti_aliasing = true
		draw_style_box(shadow, Rect2(0, 5, w, h))
		var tail := PackedVector2Array()
		if above:   # tail points down at the head
			tail = PackedVector2Array([Vector2(w * 0.5 - 14, h - 4), Vector2(w * 0.5 + 14, h - 4), Vector2(w * 0.5, h + 18)])
		else:       # tail points left at the gardener
			tail = PackedVector2Array([Vector2(4, h * 0.5 - 14), Vector2(4, h * 0.5 + 14), Vector2(-18, h * 0.5 + 8)])
		var edge := StyleBoxFlat.new()
		edge.bg_color = Color("FFF8E6")
		edge.border_color = Color("8A5A32")
		edge.set_border_width_all(4)
		edge.set_corner_radius_all(26)
		edge.anti_aliasing = true
		var outline := PackedVector2Array(tail)
		outline.append(tail[0])
		draw_colored_polygon(tail, Color("8A5A32"))
		draw_style_box(edge, Rect2(0, 0, w, h))
		# paint over the part of the tail root that lies inside the box so the outline stays closed
		var inner := PackedVector2Array()
		if above:
			inner = PackedVector2Array([Vector2(w * 0.5 - 9, h - 6), Vector2(w * 0.5 + 9, h - 6), Vector2(w * 0.5, h + 9)])
		else:
			inner = PackedVector2Array([Vector2(6, h * 0.5 - 9), Vector2(6, h * 0.5 + 9), Vector2(-9, h * 0.5 + 5)])
		draw_colored_polygon(inner, Color("FFF8E6"))
