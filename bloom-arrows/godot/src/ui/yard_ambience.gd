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

const BUTTERFLY_COLORS := [Color("E69F00"), Color("56B4E9"), Color("F4A6B7"), Color("FFD35A")]

var season := YardSky.Season.SPRING
var phase := YardSky.Phase.DAY
var reduced := false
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
	var c := YardSky.counts(season, phase, reduced)
	n_fall = int(c["fall"])
	n_fly = int(c["butterfly"])
	n_glow = int(c["firefly"])
	n_bird = int(c["bird"])
	# start the falling things spread over the screen, the birds at different heights
	for i in _fall.size():
		_fall[i].y = _rng.randf() * size.y
		_fall[i].x = _rng.randf() * size.x
		_fall[i].vy = 40.0 + _rng.randf() * 50.0 if season != YardSky.Season.WINTER else 30.0 + _rng.randf() * 45.0 * _fall[i].sz
	for i in _fly.size():
		_fly[i].x = _rng.randf() * size.x
		_fly[i].y = size.y * (0.3 + _rng.randf() * 0.45)
		_fly[i].vx = _rng.randf() * TAU   # heading
		_fly[i].vy = 60.0 + _rng.randf() * 40.0   # speed
	for i in _glow.size():
		_glow[i].x = _rng.randf() * size.x
		_glow[i].y = size.y * (0.35 + _rng.randf() * 0.5)
	for i in _bird.size():
		_bird[i].x = _rng.randf() * size.x
		_bird[i].y = size.y * (0.06 + 0.07 * float(i) + _rng.randf() * 0.04)
		_bird[i].vx = (70.0 + _rng.randf() * 40.0) * (1.0 if i % 2 == 0 else -1.0)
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
		p.x += (sin(_t * 1.2 + p.ph) * 22.0 + wind) * dt
		if p.y > size.y + 16.0:
			p.y = -16.0 - _rng.randf() * 40.0
			p.x = _rng.randf() * size.x
		if p.x > size.x + 16.0:
			p.x = -16.0
		elif p.x < -16.0:
			p.x = size.x + 16.0
	for i in n_fly:
		var p := _fly[i]
		p.vx += (sin(_t * 1.3 + p.ph) * 2.2 + cos(_t * 0.7 + p.ph * 2.0) * 1.2) * dt   # wandering heading
		var cx := size.x * 0.5 - p.x
		var cy := size.y * 0.58 - p.y
		if p.x < 30.0 or p.x > size.x - 30.0 or p.y < size.y * 0.26 or p.y > size.y * 0.82:
			p.vx = lerp_angle(p.vx, atan2(cy, cx), minf(1.0, dt * 3.0))
		p.x = clampf(p.x + cos(p.vx) * p.vy * dt, 8.0, size.x - 8.0)
		p.y = clampf(p.y + sin(p.vx) * p.vy * dt * 0.6, size.y * 0.2, size.y * 0.9)
	for i in n_glow:
		var p := _glow[i]
		p.x = clampf(p.x + sin(_t * 0.6 + p.ph) * 14.0 * dt, 6.0, size.x - 6.0)
		p.y = clampf(p.y + cos(_t * 0.5 + p.ph * 1.7) * 10.0 * dt, size.y * 0.3, size.y * 0.92)
	for i in n_bird:
		var p := _bird[i]
		p.x += p.vx * dt
		p.y += sin(_t * 2.0 + p.ph) * 8.0 * dt
		if p.x > size.x + 50.0:
			p.x = -50.0
		elif p.x < -50.0:
			p.x = size.x + 50.0
	_redraw += dt
	if _redraw >= 1.0 / 30.0:
		_redraw = 0.0
		queue_redraw()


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
	for i in n_fall:
		_draw_fall(_fall[i])
	for i in n_glow:
		var p := _glow[i]
		var a := 0.35 + 0.65 * maxf(0.0, sin(_t * 2.2 + p.ph))
		draw_circle(Vector2(p.x, p.y), 16.0, Color(1.0, 0.95, 0.5, 0.12 * a))
		draw_circle(Vector2(p.x, p.y), 5.5, Color(1.0, 0.97, 0.6, 0.95 * a))
	for i in n_fly:
		_draw_butterfly(_fly[i])
	for i in n_bird:
		_draw_bird(_bird[i])


func _draw_sky() -> void:
	var gain := YardSky.star_gain(season)
	for i in mini(YardSky.star_count(season), _stars.size()):
		var s := _stars[i]
		var a := (0.35 + 0.65 * (0.5 + 0.5 * sin(_t * 1.8 + s.z))) * gain
		draw_circle(Vector2(s.x, s.y), (1.6 + 0.8 * a) * (1.0 + 0.25 * (gain - 0.6)), Color(1, 1, 0.92, a))
	var m := Vector2(size.x * 0.8, size.y * 0.1)
	draw_circle(m, 70.0, Color(0.95, 0.96, 1.0, 0.07))
	draw_circle(m, 50.0, Color(0.95, 0.96, 1.0, 0.12))
	draw_circle(m, 34.0, Color("F4F1DC"))
	draw_circle(m + Vector2(-10, 4), 6.0, Color(0.85, 0.83, 0.7, 0.55))
	draw_circle(m + Vector2(9, -9), 4.5, Color(0.85, 0.83, 0.7, 0.45))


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
		YardSky.Season.WINTER:
			draw_circle(c, 3.0 + 3.0 * p.sz, Color(1, 1, 1, 0.92))
		YardSky.Season.AUTUMN:
			var col := Color("D9822B") if p.k % 2 == 0 else Color("A5562B")
			var a := _t * 2.0 + p.ph
			draw_colored_polygon(_leaf(c, a, 15.0 * p.sz), col)
		_:
			var a2 := _t * 1.6 + p.ph
			draw_colored_polygon(_leaf(c, a2, 12.0 * p.sz), Color("F7B6C8"))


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


func _draw_bird(p: _P) -> void:
	var c := Vector2(p.x, p.y)
	var dir := 1.0 if p.vx >= 0.0 else -1.0
	var flap := sin(_t * 7.0 + p.ph) * 7.0
	var col := Color(0.2, 0.17, 0.17, 0.85)
	draw_polyline(PackedVector2Array([c + Vector2(-28.0 * dir, -flap * 1.6), c + Vector2(-11.0 * dir, -5.0), c, c + Vector2(11.0 * dir, -5.0), c + Vector2(28.0 * dir, -flap * 1.6)]), col, 4.0, true)
