class_name YardAmbience
extends Control
## Living scenery for the yard's full view: butterflies, birds, fireflies, falling petals / leaves / snow, a moon and
## a seasonal tint. Everything is drawn in code from fixed pools (no allocation while running).

class _P:
	var x := 0.0
	var y := 0.0
	var vx := 0.0
	var vy := 0.0
	var ph := 0.0
	var sz := 1.0
	var k := 0
	var st := 0        # butterflies: 0 flying about, 1 leaving the screen, 2 away (sheltering), 3 coming back in
	var wait := 0.0

## Where the night backdrop paints its moon: x, y (share of the screen) and radius (share of the width).
const METEOR_SECS := 1.1
const METEOR_TAIL := 0.07          # streak tail, share of the width
const METEOR_DIR := Vector2(-0.9602, 0.2801)   # (-0.96, 0.28) normalised
const MOON_R := 0.034              # drawn moon radius, share of the width
const PAINTED_MOON := Vector3(0.858, 0.056, 0.074)
const BUTTERFLY_COLORS := [Color("E69F00"), Color("56B4E9"), Color("F4A6B7"), Color("FFD35A")]

var season := YardSky.Season.SPRING
var phase := YardSky.Phase.DAY
var reduced := false
var moon_at := Vector2(0.5, 0.03)   # where the drawn moon hangs (see YardSky.moon_pos)
var moon_on := true               # the moon is not out every night
var sky := Rect2(0.2, 0.01, 0.75, 0.09)   # where stars may twinkle (see YardSky.sky_rect)
var painted_moon := false       # the backdrop already paints a moon (night background): only add its glow
var horizon := 0.26             # where the painted ground starts (share of the height); the rainbow stands behind it
var lights: Array = []          # lantern positions (local coordinates)
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _redraw := 0.0
var _fall: Array[_P] = []
var _fly: Array[_P] = []
var _glow: Array[_P] = []
var _bird: Array[_P] = []
var _stars: Array[Vector3] = []
var n_fall := 0
var n_fly := 0
var n_glow := 0
var n_bird := 0
var _met_t := -1.0              # shooting star progress (-1 = none)
var _met_wait := 4.0
var _met_from := Vector2.ZERO
var _met_to := Vector2.ZERO
var _eaten := [false, false, false, false]   # persimmons the player has touched away


func setup(p_size: Vector2, seed_value: int = 7) -> void:
	size = p_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = seed_value
	_fall = _pool(YardSky.MAX_FALL)
	_fly = _pool(YardSky.MAX_BUTTERFLY)
	_glow = _pool(YardSky.MAX_FIREFLY)
	_bird = _pool(YardSky.MAX_BIRD)
	_stars.clear()
	for i in YardSky.MAX_STARS:
		_stars.append(Vector3(_rng.randf() * size.x, _rng.randf() * size.y * 0.32, _rng.randf() * TAU))


func _pool(n: int) -> Array[_P]:
	var out: Array[_P] = []
	for i in n:
		var p := _P.new()
		p.x = _rng.randf() * size.x
		p.y = _rng.randf() * size.y
		p.ph = _rng.randf() * TAU
		p.sz = 0.7 + _rng.randf() * 0.6
		p.k = _rng.randi_range(0, 3)
		out.append(p)
	return out


func set_env(p_season: int, p_phase: int, p_reduced: bool) -> void:
	season = p_season
	phase = p_phase
	reduced = p_reduced
	_t = 0.0
	_met_t = -1.0
	_met_wait = 3.0
	var c := YardSky.counts(season, phase, reduced)
	n_fall = int(c["fall"])
	n_fly = int(c["butterfly"])
	n_glow = int(c["firefly"])
	n_bird = int(c["bird"])
	# start the falling things spread over the screen, the birds at different heights
	for i in _fall.size():
		_fall[i].y = _rng.randf() * size.y
		_fall[i].x = _rng.randf() * size.x
		_fall[i].vy = 40.0 + _rng.randf() * 50.0
		if season == YardSky.Season.WINTER:
			_fall[i].vy = 22.0 + 28.0 * _fall[i].sz   # big slow flakes (hambak-nun)
		elif season == YardSky.Season.SUMMER:
			_fall[i].vy = 620.0 + _rng.randf() * 260.0   # rain
	for i in _fly.size():
		_fly[i].x = _rng.randf() * size.x
		_fly[i].y = size.y * (0.3 + _rng.randf() * 0.45)
		_fly[i].vx = _rng.randf() * TAU   # heading
		_fly[i].vy = 60.0 + _rng.randf() * 40.0   # speed
		_fly[i].st = 0
		_fly[i].wait = _rng.randf() * 3.0
	for i in _glow.size():
		_glow[i].x = _rng.randf() * size.x
		_glow[i].y = _glow_top() + pow(_rng.randf(), 0.6) * (size.y * 0.95 - _glow_top())   # more of them near the viewer
	for i in _bird.size():
		_bird[i].vx = (70.0 + _rng.randf() * 40.0) * (1.0 if i % 2 == 0 else -1.0)
		_bird_rest(_bird[i], 6.0 + 14.0 * float(i) + _rng.randf() * 10.0)
	queue_redraw()


## Advances the scene; with reduced effects everything stands still.
func step(dt: float) -> void:
	if reduced:
		return
	_t += dt
	var wind := 14.0 if season != YardSky.Season.SUMMER else 6.0
	for i in n_fall:
		var p := _fall[i]
		p.y += p.vy * dt
		if season == YardSky.Season.SUMMER:
			p.x -= 60.0 * dt   # rain slants with the wind
		else:
			p.x += (sin(_t * 1.2 + p.ph) * 22.0 + wind) * dt
		if p.y > size.y + 16.0:
			p.y = -16.0 - _rng.randf() * 40.0
			p.x = _rng.randf() * size.x
		if p.x > size.x + 16.0:
			p.x = -16.0
		elif p.x < -16.0:
			p.x = size.x + 16.0
	var away := _shower_near()
	for i in n_fly:
		var p := _fly[i]
		match p.st:
			1:   # leaving: fly off the nearest side, then wait out the rain
				p.x += cos(p.vx) * p.vy * 1.4 * dt
				p.y += sin(p.vx) * p.vy * 0.5 * dt + sin(_t * 6.0 + p.ph) * 12.0 * dt
				if p.x < -30.0 or p.x > size.x + 30.0:
					p.st = 2
					p.wait = float(i) * 2.2 + _rng.randf() * 3.0   # they come back one at a time
			2:
				if not away:
					p.wait -= dt
					if p.wait <= 0.0:   # re-enter from a side
						var from_left := _rng.randf() < 0.5
						p.x = -24.0 if from_left else size.x + 24.0
						p.y = size.y * (0.4 + _rng.randf() * 0.3)
						p.vx = 0.0 if from_left else PI
						p.st = 3
			3:
				p.vx += (sin(_t * 1.3 + p.ph) * 1.2) * dt
				p.x += cos(p.vx) * p.vy * dt
				p.y += sin(p.vx) * p.vy * 0.6 * dt
				if p.x > 40.0 and p.x < size.x - 40.0:
					p.st = 0
					p.wait = _rng.randf() * 4.0
			_:
				if away:
					p.wait -= dt
					if p.wait <= 0.0:   # leave, spread over a few seconds
						p.st = 1
						p.vx = atan2(-0.15, 1.0 if p.x > size.x * 0.5 else -1.0)
						continue
				p.vx += (sin(_t * 1.3 + p.ph) * 2.2 + cos(_t * 0.7 + p.ph * 2.0) * 1.2) * dt   # wandering heading
				var cx := size.x * 0.5 - p.x
				var cy := size.y * 0.58 - p.y
				if p.x < 30.0 or p.x > size.x - 30.0 or p.y < size.y * 0.26 or p.y > size.y * 0.82:
					p.vx = lerp_angle(p.vx, atan2(cy, cx), minf(1.0, dt * 3.0))
				p.x = clampf(p.x + cos(p.vx) * p.vy * dt, 8.0, size.x - 8.0)
				p.y = clampf(p.y + sin(p.vx) * p.vy * dt * 0.6, size.y * 0.2, size.y * 0.9)
	for i in n_glow:
		var p := _glow[i]
		p.x = clampf(p.x + (sin(_t * 0.6 + p.ph) * 26.0 + cos(_t * 1.3 + p.ph * 2.0) * 10.0) * dt, 6.0, size.x - 6.0)
		p.y = clampf(p.y + (cos(_t * 0.5 + p.ph * 1.7) * 18.0 + sin(_t * 1.1 + p.ph) * 8.0) * dt, _glow_top(), size.y * 0.95)
	for i in n_bird:
		var p := _bird[i]
		if p.vy > 0.0:   # off screen, waiting for the next pass
			p.vy -= dt
			continue
		p.x += p.vx * dt
		p.y += sin(_t * 2.0 + p.ph) * 4.0 * dt
		if p.x > size.x + 50.0 or p.x < -50.0:
			_bird_rest(p, 25.0 + _rng.randf() * 35.0)
	if season == YardSky.Season.SUMMER and phase == YardSky.Phase.NIGHT:
		_step_meteor(dt)
	_redraw += dt
	if _redraw >= 1.0 / 30.0:
		_redraw = 0.0
		queue_redraw()


## A bird leaves the screen and comes back after `wait` seconds, from a random side and a random (high) height.
func _bird_rest(p: _P, wait: float) -> void:
	var right := _rng.randf() < 0.5
	p.vy = wait
	p.vx = (70.0 + _rng.randf() * 40.0) * (1.0 if right else -1.0)
	p.x = -60.0 if right else size.x + 60.0
	p.y = size.y * (0.02 + _rng.randf() * 0.05)


## True from a few seconds before a summer-day shower until it has stopped (the butterflies fly off meanwhile).
func _shower_near() -> bool:
	if season != YardSky.Season.SUMMER or phase != YardSky.Phase.DAY:
		return false
	return float(YardSky.rain_phase(_t)["rain"]) > 0.0 or float(YardSky.rain_phase(_t + 6.0)["rain"]) > 0.0


## Fireflies live over the ground: the highest they float is a little below the horizon of the backdrop.
func _glow_top() -> float:
	return size.y * (horizon + 0.12)


func _step_meteor(dt: float) -> void:
	if _met_t >= 0.0:
		_met_t += dt
		if _met_t > METEOR_SECS:
			_met_t = -1.0
			_met_wait = 5.0 + _rng.randf() * 5.0
		return
	_met_wait -= dt
	if _met_wait <= 0.0:
		var path := meteor_path(_sky_px(), _moon_avoid(), _rng.randf(), _rng.randf(), size.x * METEOR_TAIL, size.x * 0.4)
		if path.is_empty():   # no open sky on this backdrop: stay quiet
			_met_wait = 8.0
			return
		_met_t = 0.0
		_met_from = path[0]
		_met_to = path[1]


func _sky_px() -> Rect2:
	return Rect2(sky.position * size, sky.size * size)


## The moon (centre and radius in pixels) the shooting star keeps clear of; radius 0 = none.
func _moon_avoid() -> Vector3:
	if not moon_on:
		return Vector3.ZERO
	if painted_moon:
		return Vector3(size.x * PAINTED_MOON.x, size.y * PAINTED_MOON.y, size.x * PAINTED_MOON.z)
	return Vector3(size.x * moon_at.x, size.y * moon_at.y, size.x * MOON_R)


## Where a shooting star runs: the head goes from path[0] to path[1], and the whole streak (tail included) stays inside the
## open sky `sky_px`, away from the moon `avoid` (cx, cy, r), so it never crosses a tree, the arch or the fence. `u1`, `u2`
## in 0..1 pick the spot. Empty when there is no room for a streak of at least `min_len`.
static func meteor_path(sky_px: Rect2, avoid: Vector3, u1: float, u2: float, tail: float, max_len: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if sky_px.size.x <= 0.0 or sky_px.size.y <= 0.0:
		return out
	var x0 := sky_px.position.x
	var x1 := sky_px.end.x
	if avoid.z > 0.0:
		var left := avoid.x - avoid.z * 1.6
		var right := avoid.x + avoid.z * 1.6
		if left > x0 and right < x1:   # the moon is inside the sky patch: use the roomier side
			if left - x0 >= x1 - right:
				x1 = left
			else:
				x0 = right
		elif left <= x0 and right > x0 and right < x1:
			x0 = right
		elif right >= x1 and left > x0 and left < x1:
			x1 = left
	var dir := METEOR_DIR
	var span := minf(max_len + tail, minf((x1 - x0) * 0.9 / absf(dir.x), sky_px.size.y * 0.9 / dir.y))
	if span < tail + 40.0:
		return out
	var dx := absf(dir.x) * span
	var dy := dir.y * span
	# the upper right end of the streak (tail tip) and the lower left end (the head's finish)
	var tip_x := lerpf(x0 + dx, x1, clampf(u1, 0.0, 1.0)) if x1 - x0 > dx else x1
	var tip_y := lerpf(sky_px.position.y, sky_px.end.y - dy, clampf(u2, 0.0, 1.0))
	var tip := Vector2(tip_x, tip_y)
	out.append(tip + dir * tail)
	out.append(tip + dir * span)
	return out


func _draw() -> void:
	var tint := YardSky.tint(season, phase)
	if tint.a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), tint)
	var night := phase == YardSky.Phase.NIGHT
	if night:
		_draw_sky()
	elif season == YardSky.Season.SUMMER and phase == YardSky.Phase.DAY:
		_draw_rays()
	if night or phase == YardSky.Phase.DUSK:
		_draw_lights(1.0 if night else 0.6)
	var wx := {"rain": 0.0, "bow": 0.0}
	if season == YardSky.Season.SUMMER and phase == YardSky.Phase.DAY:   # only in daylight
		wx = {"rain": 0.0, "bow": 1.0} if reduced else YardSky.rain_phase(_t)   # reduced: still, just the rainbow
	if float(wx["bow"]) > 0.0:
		_draw_rainbow(float(wx["bow"]))
	if season == YardSky.Season.AUTUMN:
		_draw_meadow()
	elif season == YardSky.Season.WINTER:
		_draw_persimmons()
	for i in n_fall:
		if season == YardSky.Season.SUMMER:
			if float(wx["rain"]) > 0.0:
				_draw_rain(_fall[i], float(wx["rain"]))
		else:
			_draw_fall(_fall[i])
	if season == YardSky.Season.WINTER:
		_draw_snow_cover()
	if _met_t >= 0.0:
		_draw_meteor()
	for i in n_glow:
		var p := _glow[i]
		var a := 0.35 + 0.65 * maxf(0.0, sin(_t * 2.2 + p.ph))
		var near := clampf((p.y - _glow_top()) / maxf(1.0, size.y * 0.95 - _glow_top()), 0.0, 1.0)   # closer to the viewer = lower and bigger
		var k := 0.6 + 0.9 * near
		draw_circle(Vector2(p.x, p.y), 16.0 * k, Color(1.0, 0.95, 0.5, 0.12 * a))
		draw_circle(Vector2(p.x, p.y), 5.5 * k, Color(1.0, 0.97, 0.6, 0.95 * a))
	var raining := float(wx["rain"]) > 0.02   # butterflies and birds shelter from the rain
	for i in n_fly:
		if _fly[i].st == 2:
			continue
		if season == YardSky.Season.AUTUMN:
			_draw_dragonfly(_fly[i])
		else:
			_draw_butterfly(_fly[i])
	for i in n_bird:
		if raining or _bird[i].vy > 0.0:
			continue
		_draw_bird(_bird[i])


func _draw_sky() -> void:
	var gain := YardSky.star_gain(season)
	for i in (0 if sky.size == Vector2.ZERO else mini(YardSky.star_count(season), _stars.size())):
		var s := _stars[i]
		var a := (0.35 + 0.65 * (0.5 + 0.5 * sin(_t * 1.8 + s.z))) * gain
		# map the pooled spot (0..w, 0..0.32h) into the open patch of sky
		var sp := Vector2(size.x * (sky.position.x + sky.size.x * s.x / size.x), size.y * (sky.position.y + sky.size.y * s.y / (size.y * 0.32)))
		draw_circle(sp, (1.6 + 0.8 * a) * (1.0 + 0.25 * (gain - 0.6)), Color(1, 1, 0.92, a))
	if not moon_on:
		return
	var mc := Vector2(size.x * PAINTED_MOON.x, size.y * PAINTED_MOON.y) if painted_moon else Vector2(size.x * moon_at.x, size.y * moon_at.y)
	_draw_moonlight(mc)
	if painted_moon:   # same place and size as the painted moon: a soft pulsing halo, no second disc
		var pm := Vector2(size.x * PAINTED_MOON.x, size.y * PAINTED_MOON.y)
		var pr := size.x * PAINTED_MOON.z
		var pulse := 1.0 if reduced else 1.0 + 0.04 * sin(_t * 0.9)
		draw_circle(pm, pr * 2.1 * pulse, Color(0.9, 0.94, 1.0, 0.05))
		draw_circle(pm, pr * 1.55 * pulse, Color(0.92, 0.95, 1.0, 0.08))
		draw_circle(pm, pr * 1.2 * pulse, Color(0.95, 0.97, 1.0, 0.1))
		return
	var m := Vector2(size.x * moon_at.x, size.y * moon_at.y)
	var mr := size.x * MOON_R
	draw_circle(m, mr * 2.2, Color(0.95, 0.96, 1.0, 0.07))
	draw_circle(m, mr * 1.6, Color(0.95, 0.96, 1.0, 0.12))
	draw_circle(m, mr, Color("F4F1DC"))
	draw_circle(m + Vector2(-0.3, 0.12) * mr, mr * 0.18, Color(0.85, 0.83, 0.7, 0.55))
	draw_circle(m + Vector2(0.26, -0.26) * mr, mr * 0.13, Color(0.85, 0.83, 0.7, 0.45))


## Moonlight: a wide cool wash around the moon and a few faint shafts of light falling over the scene. It shimmers
## very slowly (still with reduced effects).
func _draw_moonlight(m: Vector2) -> void:
	var breathe := 1.0 if reduced else 1.0 + 0.08 * sin(_t * 0.7)
	for k in 8:   # soft wash, many faint layers so it has no visible rings
		var f := float(k) / 7.0
		draw_circle(m, size.x * (0.9 - 0.7 * f) * breathe, Color(0.75, 0.85, 1.0, 0.018))
	var a := 0.045 * breathe
	var spread := size.x * 0.16
	for k in 3:   # shafts: from the moon down and across to the lower left
		var drift := (float(k) - 1.0) * size.x * 0.22
		var tip := m + Vector2(-size.x * 0.28 + drift, size.y * 0.62)
		var side := Vector2(spread, 0.0) * (0.6 + 0.2 * float(k))
		draw_colored_polygon(PackedVector2Array([m + Vector2(-8.0, 0.0), m + Vector2(8.0, 0.0), tip + side, tip - side]), Color(0.82, 0.9, 1.0, a))


func _draw_rays() -> void:
	var a := 0.07 + (0.0 if reduced else 0.03 * sin(_t * 0.8))
	for k in 3:
		var x0 := -40.0 + float(k) * 150.0
		draw_colored_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + 70.0, 0), Vector2(x0 + 420.0, size.y * 0.7), Vector2(x0 + 300.0, size.y * 0.7)]), Color(1.0, 0.97, 0.8, a))


func _draw_lights(strength: float) -> void:
	var f := 1.0 if reduced else 0.92 + 0.08 * sin(_t * 3.0)
	for p in lights:
		draw_circle(p, 74.0 * f, Color(1.0, 0.85, 0.4, 0.07 * strength))
		draw_circle(p, 48.0 * f, Color(1.0, 0.85, 0.4, 0.12 * strength))
		draw_circle(p, 24.0 * f, Color(1.0, 0.92, 0.55, 0.22 * strength))


func _draw_fall(p: _P) -> void:
	var c := Vector2(p.x, p.y)
	match season:
		YardSky.Season.WINTER:   # big soft flakes
			var r := 4.5 + 4.0 * p.sz
			draw_circle(c, r * 1.5, Color(1, 1, 1, 0.22))
			draw_circle(c, r, Color(1, 1, 1, 0.92))
		YardSky.Season.AUTUMN:
			var a := _t * 2.0 + p.ph
			if p.k == 3:   # ginkgo: a yellow fan
				draw_colored_polygon(_ginkgo(c, a, 11.0 * p.sz), Color("F2C230"))
			else:
				draw_colored_polygon(_leaf(c, a, 11.0 * p.sz), Color("D9822B") if p.k % 2 == 0 else Color("A5562B"))
		_:
			var a2 := _t * 1.6 + p.ph
			if p.k == 0:   # forsythia yellow pollen
				draw_circle(c, 3.0 + 2.0 * p.sz, Color(0.98, 0.84, 0.2, 0.85))
			else:   # cherry blossom petals, a few white
				draw_colored_polygon(_leaf(c, a2, 10.0 * p.sz), Color("F7B6C8") if p.k != 2 else Color("FFEFF3"))


func _ginkgo(c: Vector2, ang: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array([c])
	for k in 5:
		out.append(c + Vector2.from_angle(ang + (float(k) - 2.0) * 0.42) * r * (1.0 if k % 2 == 0 else 0.88))
	return out


func _draw_rain(p: _P, amount: float) -> void:
	var c := Vector2(p.x, p.y)
	draw_line(c, c + Vector2(-5.0, 20.0 + 6.0 * p.sz), Color(0.72, 0.84, 1.0, 0.85 * amount), 2.5)


## A far rainbow: a big faint arc across the sky behind the hills. It need not fit the picture, it runs off the
## screen sides and its feet vanish behind the horizon of the painted backdrop.
func _draw_rainbow(amount: float) -> void:
	var hy := size.y * horizon
	var r := size.x * 0.75
	var center := Vector2(size.x * 0.55, size.y * 0.09 + r)
	var cols := [Color("E5483B"), Color("F29B38"), Color("F6DB4A"), Color("5DB85E"), Color("4A9BE0"), Color("4B58C4"), Color("8A56C2")]
	var band := maxf(6.0, size.x * 0.014)
	for i in cols.size():
		var col: Color = cols[i]
		col.a = 0.12 * amount
		var rr := r - band * float(i)
		var ext := asin(clampf((center.y - hy) / rr, 0.0, 1.0))   # stop where the arc meets the horizon
		draw_arc(center, rr, PI + ext, TAU - ext, 72, col, band)


## Korean autumn meadow: silver grass (eoksae) and cosmos swaying along the bottom edge.
func _draw_meadow() -> void:
	var wind := 0.0 if reduced else 1.0
	for i in 7:
		var base := Vector2(size.x * (0.04 + 0.15 * float(i)), size.y + 2.0)
		var ph := float(i) * 1.7
		var cosmos := i % 3 == 1
		var h := 95.0 + 18.0 * float((i * 5) % 4) if cosmos else 120.0 + 22.0 * float((i * 3) % 4)
		for s in (1 if cosmos else 3):
			var sway := sin(_t * 1.4 + ph + float(s)) * 9.0 * wind
			var b := base + Vector2(float(s - 1) * 16.0, 0)
			var tip := b + Vector2(sway + (10.0 if cosmos else 14.0 * float(s - 1) + 6.0), -h)
			var mid := b.lerp(tip, 0.55) + Vector2(sway * 0.3, 0)
			if cosmos:
				draw_polyline(PackedVector2Array([b, mid, tip]), Color(0.36, 0.55, 0.3, 0.95), 3.0, true)
				var pc := Color("F48FB1") if i % 2 == 0 else Color("FFE3EC")
				for k in 8:
					draw_circle(tip + Vector2.from_angle(float(k) * TAU / 8.0) * 9.0, 6.5, pc)
				draw_circle(tip, 4.5, Color("F2B820"))
			else:
				draw_polyline(PackedVector2Array([b, mid, tip]), Color(0.78, 0.7, 0.45, 0.95), 3.0, true)
				var dir := (tip - mid).normalized()
				var side := dir.orthogonal()
				draw_colored_polygon(PackedVector2Array([tip, tip - dir * 14.0 + side * 8.0, tip - dir * 52.0 + side * 3.0, tip - dir * 52.0 - side * 3.0, tip - dir * 14.0 - side * 8.0]), Color(0.93, 0.89, 0.76, 0.9))


## Magpie food (kkachi-bap): persimmons left on the bare branch for the birds, with a cap of snow.
func _persimmon_top(k: int) -> Vector2:
	var a := Vector2(size.x * 0.02, size.y * 0.045)
	var b := Vector2(size.x * 0.36, size.y * 0.075)
	return a.lerp(b, 0.3 + 0.2 * float(k))


## A touch on a persimmon takes it away (the magpies got it); they all hang again the next time the full view opens.
## Returns whether the touch hit one.
func tap_persimmon(pos: Vector2) -> bool:
	if season != YardSky.Season.WINTER:
		return false
	for k in 4:
		if _eaten[k]:
			continue
		if pos.distance_to(_persimmon_top(k) + Vector2(0, 26.0)) <= 34.0:
			_eaten[k] = true
			return true
	return false


func restore_persimmons() -> void:
	_eaten = [false, false, false, false]


func _draw_persimmons() -> void:
	var a := Vector2(size.x * 0.02, size.y * 0.045)
	var b := Vector2(size.x * 0.36, size.y * 0.075)
	draw_line(a, b, Color("5A3A1E"), 5.0)
	for k in 4:
		if _eaten[k]:
			continue
		var top := _persimmon_top(k)
		var c := top + Vector2(0, 26.0)
		draw_line(top, c, Color("5A3A1E"), 2.0)
		draw_circle(c, 14.0, Color("E8731A"))
		draw_circle(c + Vector2(-4, -4), 4.0, Color(1, 0.85, 0.6, 0.55))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -13), c + Vector2(-8, -9), c + Vector2(8, -9)]), Color("5C8A3A"))
		draw_circle(c + Vector2(0, -15), 7.0, Color(1, 1, 1, 0.92))


func _draw_snow_cover() -> void:
	var h := 26.0 + minf(22.0, _t * 0.4)
	var pts := PackedVector2Array([Vector2(0, size.y + 2.0)])
	var x := 0.0
	while x <= size.x + 24.0:
		pts.append(Vector2(x, size.y - h * (0.7 + 0.3 * sin(x * 0.045 + 1.0))))
		x += 24.0
	pts.append(Vector2(size.x + 24.0, size.y + 2.0))
	draw_colored_polygon(pts, Color(0.97, 0.98, 1.0, 0.88))


func _draw_meteor() -> void:
	# a far-away streak: short, shallow and faint, kept inside the open sky (see meteor_path)
	var dir := METEOR_DIR
	var k := _met_t / METEOR_SECS
	var head := _met_from.lerp(_met_to, k)
	var fade := sin(PI * clampf(k, 0.0, 1.0))
	var tail := size.x * METEOR_TAIL   # at the start the tail tip sits at the streak's upper end, still in the sky
	for k2 in 4:
		var f := float(k2) / 4.0
		draw_line(head - dir * tail * f, head - dir * tail * (f + 0.25), Color(1, 1, 0.92, 0.6 * fade * (1.0 - f)), 2.4 - 1.4 * f)
	draw_circle(head, 2.2, Color(1, 1, 0.95, 0.8 * fade))


func _leaf(c: Vector2, ang: float, r: float) -> PackedVector2Array:
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	var w := r * (0.35 + 0.35 * absf(sin(ang * 1.7)))
	return PackedVector2Array([c + d * r, c + n * w, c - d * r, c - n * w])


func _draw_butterfly(p: _P) -> void:
	var c := Vector2(p.x, p.y)
	var col: Color = BUTTERFLY_COLORS[p.k % BUTTERFLY_COLORS.size()]
	var flap := 0.35 + 0.65 * absf(sin(_t * 12.0 + p.ph))
	var up := Vector2(0, -1)
	var w := 15.0 * p.sz
	for sx in [-1.0, 1.0]:
		var side := Vector2(sx * w * flap, 0)
		draw_colored_polygon(PackedVector2Array([c, c + side + up * w * 0.9, c + side * 1.2 + up * w * 0.1, c + side * 0.6 + Vector2(0, w * 0.7)]), col)
	draw_line(c + Vector2(0, -7), c + Vector2(0, 7), Color("5A3A1E"), 3.0)


func _draw_dragonfly(p: _P) -> void:
	var c := Vector2(p.x, p.y)
	var d := Vector2.from_angle(p.vx)
	var n := d.orthogonal()
	var flap := 0.5 + 0.5 * absf(sin(_t * 30.0 + p.ph))
	draw_line(c - d * 16.0, c + d * 12.0, Color("D8352A"), 3.5)
	draw_circle(c + d * 14.0, 3.5, Color("B8261C"))
	for k in 2:
		var o := d * (4.0 - 8.0 * float(k))
		draw_line(c + o, c + o + n * 16.0 * flap, Color(1, 1, 1, 0.65), 3.0)
		draw_line(c + o, c + o - n * 16.0 * flap, Color(1, 1, 1, 0.65), 3.0)


## A magpie (kkachi): black wings and long tail with a white belly patch.
func _draw_magpie(p: _P) -> void:
	var c := Vector2(p.x, p.y)
	var dir := 1.0 if p.vx >= 0.0 else -1.0
	var flap := sin(_t * 7.0 + p.ph) * 5.0
	var a := _bird_alpha(p) * 1.4
	draw_polyline(PackedVector2Array([c + Vector2(-17.0 * dir, -flap * 1.6), c + Vector2(-6.0 * dir, -3.0), c, c + Vector2(6.0 * dir, -3.0), c + Vector2(17.0 * dir, -flap * 1.6)]), Color(0.1, 0.12, 0.2, a), 3.0, true)
	draw_line(c, c - Vector2(19.0 * dir, -2.0), Color(0.1, 0.12, 0.2, a), 2.0)
	draw_circle(c + Vector2(0, 3.0), 3.5, Color(1, 1, 1, a))


## Birds are far away: small, faint and only visible in the middle of their pass.
func _bird_alpha(p: _P) -> float:
	return 0.45 * pow(sin(PI * clampf(p.x / size.x, 0.0, 1.0)), 2.0)


func _draw_bird(p: _P) -> void:
	if season == YardSky.Season.WINTER:
		_draw_magpie(p)
		return
	var c := Vector2(p.x, p.y)
	var dir := 1.0 if p.vx >= 0.0 else -1.0
	var flap := sin(_t * 7.0 + p.ph) * 4.0
	var col := Color(0.2, 0.17, 0.17, _bird_alpha(p))
	draw_polyline(PackedVector2Array([c + Vector2(-16.0 * dir, -flap * 1.6), c + Vector2(-6.0 * dir, -3.0), c, c + Vector2(6.0 * dir, -3.0), c + Vector2(16.0 * dir, -flap * 1.6)]), col, 2.5, true)
