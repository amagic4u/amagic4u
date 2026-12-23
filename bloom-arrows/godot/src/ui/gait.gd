class_name Gait
extends RefCounted
## Her walk. The boot that stands is tied to one point of the ground until the other one lands, the body passes over it, and the free boot swings
## to where the next step begins. The step beat is the same in every direction and at every distance; what changes is how far a step carries her.
## Knows nothing about drawing: `step` is told where her body is, and says which picture to show and where to pull its boots (WalkMesh).
## A cycle is two steps: phase 0 = boot a lands, 0.5 = boot b lands.

const BEAT := 1.05           # cycles per second at full speed
## How far one cycle carries her, as a share of her height: sideways as painted (the boots of the side pictures travel 0.70), toward and away from
## the viewer the ground is foreshortened (painted 0.10 - 0.21; a little more here so that she gets up the garden in time) [추정].
const CYCLE_SIDE := 0.70
const CYCLE_DEPTH := 0.30
const HEIGHT := 640.0        # her height in picture pixels
const SMALL_STEP := 0.3      # length of the steps when she hardly moves, as a share of a full one
const TURN_BEAT := 1.5       # cycles per second of the small steps while she turns on the spot
const REACH := 52.0          # a boot is never pulled farther than this from where it is painted (picture px); past it the ground point gives way
const REACH_TURN := 110.0     # the same while she turns: there the body stays and only the pictures change
const BOB := 5.0             # her body is lowest just after a boot lands and highest above the standing leg (picture px)

var phase := 0.0
var amp := 0.0                         # 0 standing ... 1 full stride
var view := 0
var frame := 0
var pull := [Vector2.ZERO, Vector2.ZERO]
var body := Vector2.ZERO
var stands := 0                        # the boot that carries her now
var landed := -1                       # the boot that came down in this step (-1: none)
var resting := true                    # both boots on the ground and nothing to do
var ground := [Vector2.ZERO, Vector2.ZERO]   # where each boot is, or was last, on the ground (screen px, same space as `pos`)
var _shown := 0                        # picture of the present step (0 = the boot lands)
var _reach := REACH
var _pos := Vector2.ZERO
var _dir := Vector2(0, 1)
var _off := [Vector2.ZERO, Vector2.ZERO]     # boots relative to her body (picture px)
var _seen := [Vector2.ZERO, Vector2.ZERO]    # the same as drawn (a painted boot cannot follow everywhere)
var _low := Vector2.ZERO               # the point of the ground below the free boot
var _from := [Vector2.ZERO, Vector2.ZERO]    # where the swing of each boot began

static var _plans := {}


## Picture pixels one full cycle carries her in screen direction `dir`.
static func cycle_len(dir: Vector2) -> float:
	var d := dir.normalized()
	return HEIGHT / maxf(Vector2(d.x / CYCLE_SIDE, d.y / CYCLE_DEPTH).length(), 0.001)


## Full walking speed in screen px per second; `px` = screen px per picture pixel (her size now).
static func full_speed(dir: Vector2, px: float) -> float:
	return BEAT * cycle_len(dir) * px


## What the painted frames of a view say: when each frame is shown, where each boot stands on average, and how the free boot moves and lifts.
static func plan(v: int) -> Dictionary:
	if _plans.has(v):
		return _plans[v]
	var n: int = (WalkMesh.keys(v)["a"] as Array).size()
	var half := n / 2
	var depth := v == 0 or v == 8 or v == 7 or v == 14 or v == 15 or v == 1   # the painted stride runs into the picture: its pace cannot be read off
	var at := PackedFloat32Array()
	at.resize(n)
	var mid := []
	var swing := []
	for w in 2:
		var start := half * w                 # the frame this boot lands on
		var stop := (start + half) % n        # the frame the other one lands on
		var front := WalkMesh.boot(v, w, start)
		var rear := WalkMesh.boot(v, w, stop)
		mid.append((front + rear) * 0.5)
		var line := front - rear
		for i in half:                        # standing: half an even beat, half as far as the painted boot has travelled
			var even := float(i) / float(half)
			var far := clampf((front - WalkMesh.boot(v, w, (start + i) % n)).dot(line) / maxf(line.length_squared(), 1.0), 0.0, 1.0)
			at[(start + i) % n] = 0.5 * (float(w) + (even if depth else (even + far) * 0.5))
	for w in 2:
		var stop := (half * w + half) % n
		var front := WalkMesh.boot(v, w, half * w)
		var rear := WalkMesh.boot(v, w, stop)
		var line := front - rear
		var ts := PackedFloat32Array([0.0])
		var qs := PackedFloat32Array([0.0])
		var ls := PackedFloat32Array([0.0])
		for i in range(1, half):
			var f := (stop + i) % n
			var t := (at[f] - at[stop]) * 2.0
			var p := WalkMesh.boot(v, w, f)
			var q := smoothstep(0.0, 1.0, t)
			if not depth:
				q = (q + clampf((p - rear).dot(line) / maxf(line.length_squared(), 1.0), 0.0, 1.1)) * 0.5
			ts.append(t)
			qs.append(q)
			ls.append(maxf(0.0, rear.lerp(front, q).y - p.y))
		ts.append(1.0)
		qs.append(1.0)
		ls.append(0.0)
		swing.append([ts, qs, ls])
	_plans[v] = {"n": n, "at": at, "mid": mid, "swing": swing}
	return _plans[v]


## Smooth curve through the knots (no corners at the pictures).
static func _curve(ts: PackedFloat32Array, vs: PackedFloat32Array, t: float) -> float:
	var i := 1
	while i < ts.size() - 1 and t > ts[i]:
		i += 1
	var h := maxf(ts[i] - ts[i - 1], 0.0001)
	var s := clampf((t - ts[i - 1]) / h, 0.0, 1.0)
	var m0 := 0.0 if i == 1 else (vs[i] - vs[i - 2]) / maxf(ts[i] - ts[i - 2], 0.0001) * h
	var m1 := 0.0 if i == ts.size() - 1 else (vs[i + 1] - vs[i - 1]) / maxf(ts[i + 1] - ts[i - 1], 0.0001) * h
	var s2 := s * s
	var s3 := s2 * s
	return (2.0 * s3 - 3.0 * s2 + 1.0) * vs[i - 1] + (s3 - 2.0 * s2 + s) * m0 + (3.0 * s2 - 2.0 * s3) * vs[i] + (s3 - s2) * m1


## Boots painted close together cannot be pulled into each other or far apart: they would be squeezed or swell. `gap` = from the standing boot
## to the free one as painted, `more` = what the pulls would add to it; returns what may be added.
static func _unfolded(gap: Vector2, more: Vector2) -> Vector2:
	var l := gap.length()
	return more.limit_length(maxf(14.0, l * lerpf(0.3, 0.7, smoothstep(80.0, 130.0, l))))


## Frame `f` of view `v` pulled so that its boots come as near as they can to `off` (boot `standing` first of all): the two pulls, and what it costs
## (boots that end up elsewhere count most, a picture that must bend a lot counts a little).
static func fit(v: int, standing: int, f: int, off: Array, reach: float) -> Dictionary:
	var ps := WalkMesh.boot(v, standing, f)
	var pf := WalkMesh.boot(v, 1 - standing, f)
	var s: Vector2 = (off[standing] - ps).limit_length(reach)
	var more: Vector2 = _unfolded(pf - ps, off[1 - standing] - pf - s)
	return {"s": s, "f": s + more, "cost": 3.0 * (off[standing] - ps - s).length() + 1.5 * (off[1 - standing] - pf - s - more).length() + 0.5 * s.length() + 1.0 * more.length()}


## The picture that fits best among those of the present step from `first` on (0 = the boot lands): in full stride that plays the painted cycle in
## order, with small steps it stays on the pictures with the feet under her body.
static func best_frame(v: int, standing: int, off: Array, first: int, reach := REACH) -> int:
	var half: int = int(plan(v)["n"]) / 2
	var best := first
	var cost := INF
	for i in range(first, half):
		var c: float = fit(v, standing, half * standing + i, off, reach)["cost"] + (6.0 if i > first else 0.0)   # no change of picture for next to nothing
		if c < cost:
			cost = c
			best = i
	return best


func start(pos: Vector2) -> void:
	_pos = pos
	phase = 0.0
	amp = 0.0
	resting = true
	stands = 0
	_shown = 0
	_off = [Vector2.ZERO, Vector2.ZERO]


## She has turned to another painted view: her boots stay where they are and the step goes on from there. Which boot is called a and which b is not
## the same on every sheet, so the pair is matched by where the boots are.
func _change_view(v: int) -> void:
	view = v
	_shown = 0
	if resting:
		return
	_off = _seen.duplicate()
	var other := [_off[1], _off[0]]
	var half := int(plan(v)["n"]) / 2
	var keep: float = fit(v, stands, half * stands + best_frame(v, stands, _off, 0, REACH_TURN), _off, REACH_TURN)["cost"]
	var swap: float = fit(v, 1 - stands, half * (1 - stands) + best_frame(v, 1 - stands, other, 0, REACH_TURN), other, REACH_TURN)["cost"]
	if swap + 8.0 < keep:
		_off = other
		_seen = other.duplicate()
		_from = [_from[1], _from[0]]
		ground = [ground[1], ground[0]]
		stands = 1 - stands
		phase = fposmod(phase + 0.5, 1.0)
	var free := 1 - stands   # the swing goes on from where the free boot is, along the new view's curve
	var sw: Array = plan(v)["swing"][free]
	var s := (phase - 0.5 * stands) * 2.0
	var q := _curve(sw[0], sw[1], s)
	if q < 0.75:
		var to: Vector2 = plan(v)["mid"][free]
		_low = _off[free] + Vector2(0.0, _curve(sw[0], sw[2], s) * lerpf(0.5, 1.0, amp))
		_from[free] = (_low - to * q) / (1.0 - q)


## One moment of her walk. `pos` = the ground point under her body (screen px), `v` = the painted view, `px` = screen px per picture pixel,
## `turning` 0 ... 1 = how fast she comes round, `toward` = where she is heading (used before she has moved).
func step(delta: float, pos: Vector2, v: int, px: float, turning := 0.0, toward := Vector2.ZERO) -> void:
	landed = -1
	var moved := pos - _pos
	_pos = pos
	var dist := moved.length()
	if dist > 0.01:
		_dir = moved / dist
	elif toward.length() > 0.01:
		_dir = toward.normalized()
	if v != view:
		_change_view(v)
	var goes := dist > 0.01 or turning > 0.05
	if resting and not goes:
		body = body.move_toward(Vector2.ZERO, delta * 40.0)
		return
	var pl := plan(v)
	if resting:   # the first step: boot b carries her, boot a swings out
		resting = false
		phase = 0.5
		stands = 1
		for w in 2:
			_off[w] = (pl["mid"][w] as Vector2)
			_seen[w] = _off[w]
			_from[w] = _off[w]
			ground[w] = pos + _off[w] * px
	var share := clampf(dist / maxf(delta, 0.0001) / full_speed(_dir, px), 0.0, 1.2)
	amp = move_toward(amp, minf(share, 1.0), delta * 4.0)
	var cyc := cycle_len(_dir) * lerpf(SMALL_STEP, 1.0, amp)
	var adv := maxf(dist / (cyc * px), turning * TURN_BEAT * delta)
	if not goes:   # she has stopped: the boot in the air still comes down
		adv = TURN_BEAT * delta
	var was := phase
	phase = fposmod(phase + adv, 1.0)
	var now := 0 if phase < 0.5 else 1
	if now != stands:
		landed = now
		_from[stands] = _off[stands]
		stands = now
		_shown = 0
		_off[now] = _low   # on the ground, wherever its picture was in the air
		ground[now] = pos + _off[now] * px
		if not goes:
			phase = 0.5 * now
			resting = true
	elif not goes and was > phase:
		resting = true
	var u := _dir * cyc
	var free := 1 - stands
	# the boot that stands: its point of the ground, seen from her body
	_off[stands] = (ground[stands] - pos) / px
	# the free boot: from where it left the ground to where the next step begins, lifted as painted
	var s := (phase - 0.5 * stands) * 2.0
	var sw: Array = pl["swing"][free]
	var q := _curve(sw[0], sw[1], s)
	var to: Vector2 = pl["mid"][free] + u * 0.25
	_low = (_from[free] as Vector2).lerp(to, q)
	_off[free] = _low + Vector2(0.0, -_curve(sw[0], sw[2], s) * lerpf(0.5, 1.0, amp))
	if turning > 0.05:
		_reach = REACH_TURN
	elif landed >= 0:   # never while the boot stands: it would be dragged along
		_reach = REACH
	_shown = best_frame(v, stands, _off, _shown, _reach)
	frame = int(pl["n"]) / 2 * stands + _shown
	var got := fit(v, stands, frame, _off, _reach)
	pull[stands] = got["s"]
	pull[free] = got["f"]
	var at: Vector2 = WalkMesh.boot(v, stands, frame) + pull[stands]
	if at.distance_to(_off[stands]) > 0.01:   # too far to stay: the ground point follows
		_off[stands] = at
		ground[stands] = pos + at * px
	_seen[stands] = _off[stands]
	_seen[free] = WalkMesh.boot(v, free, frame) + pull[free]
	var side := clampf((float(pl["mid"][0].x) - float(pl["mid"][1].x)) * 0.5, -5.0, 5.0)   # her weight goes over the standing leg (seen from the front or the back)
	body = Vector2(side * sin(TAU * phase), BOB * cos(2.0 * TAU * (phase - 0.05))) * maxf(amp, 0.35)
