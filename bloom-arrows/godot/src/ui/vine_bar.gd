class_name VineBar
extends Control
## Goal progress bar of the game HUD, drawn in code in the same dark wood + gold as the moves plate:
## a round medallion with the goal item on the left, a groove that fills with a flowing green vine (shine stripes,
## petals drifting off the growing tip, buds that bloom at 1/3 and 2/3) and three stars on the right that show
## which stars the player is currently on track for. `ratio` is tweened by the owner.

const WOOD_DK := Color("5A3A1E")
const GROOVE := Color("2E1B0C")
const GOLD := Color("D9B46C")
const CREAM := Color("FFF3D6")
const STAR_ON := Color("FFD35A")
const STAR_ON_EDGE := Color("9A6A10")
const STAR_OFF := Color("8B6B4A")
const STAR_BLOCK_W := 136.0
const STAR_CX_FROM_RIGHT := 80.0   # centre of the star trio = centre of the moves plate above (160 wide, right edge shared)
const STAR_GAP := 38.0
const STAR_R := 17.0
const MEDAL_R := 25.0
const TICK := 1.0 / 24.0     # redraw rate of the shimmer (keeps the bar cheap on weak phones)
const MAX_PETALS := 14

var ratio := 0.0:
	set(v):
		ratio = clampf(v, 0.0, 1.0)
		queue_redraw()
var flower_color := Color("F2A7C3")
var caption := "":   # e.g. "씨앗 0 / 16", so an empty bar never looks broken
	set(v):
		caption = v
		queue_redraw()
var icon_tile: Tile = null:   # the item to collect; null draws a gold star coin (score goal)
	set(v):
		icon_tile = v
		queue_redraw()
var secret_kind := -1:   # SecretGarden.Kind: the goal is counted in butterflies, moonflowers, grown seeds or all of them
	set(v):
		secret_kind = v
		queue_redraw()
var reduced := false:
	set(v):
		reduced = v
		set_process(not reduced)
var stars := [true, false, false]
var _pulse := 0.0
var _ink: Ink
var _clock := 0.0
var _acc := 0.0
var _star_pop := [0.0, 0.0, 0.0]   # >0 = just lit (pop), <0 = just lost (shake)
var _petals: Array = []             # [Vector2 pos, Vector2 vel, float life]
var _stars_seen := false            # the first set_stars only sets the start state (no pop)


func pulse() -> void:
	_pulse = 1.0
	if reduced:
		queue_redraw()
		return
	var tip := _tip()
	for i in 4:
		if _petals.size() >= MAX_PETALS:
			break
		_petals.append([tip, Vector2(randf_range(-70.0, -20.0), randf_range(-60.0, 10.0)), 1.0])


## The three stage stars are separate goals (cleared / bonus shape / moves left), so the lit ones can be 1 and 3.
## The HUD shows only HOW MANY would be earned, filled from the left, exactly like the result screen.
static func fill_left(p_lit: Array) -> Array:
	var n := 0
	for v in p_lit:
		if v:
			n += 1
	return [n >= 1, n >= 2, n >= 3]


## [bool, bool, bool]: which stars the player would earn if the stage ended now (shown filled from the left).
func set_stars(p_lit: Array) -> void:
	var fill := fill_left(p_lit)
	for i in 3:
		var on: bool = fill[i]
		if _stars_seen and on and not stars[i]:
			_star_pop[i] = 1.0
		elif _stars_seen and not on and stars[i]:
			_star_pop[i] = -1.0
	_stars_seen = true
	stars = fill
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(not reduced)


func _process(delta: float) -> void:
	_clock += delta
	_pulse = maxf(0.0, _pulse - delta * 2.5)
	for i in 3:
		_star_pop[i] = move_toward(_star_pop[i], 0.0, delta * 2.2)
	for p in _petals:
		p[0] += p[1] * delta
		p[1] += Vector2(0.0, 40.0) * delta
		p[2] -= delta * 1.4
	_petals = _petals.filter(func(p): return p[2] > 0.0)
	_acc += delta
	if _acc >= TICK:
		_acc = 0.0
		queue_redraw()


func _track() -> Rect2:
	return Rect2(MEDAL_R, 0.0, size.x - STAR_BLOCK_W - MEDAL_R - 8.0, size.y)


## Where the caption starts: on the empty right side while the vine is short, on the filled left side once it has grown
## past the middle, sliding between the two so the growing flower never sits behind the text.
static func caption_x(track: Rect2, text_w: float, p_ratio: float, p_reduced: bool) -> float:
	var rad := track.size.y * 0.5
	var left_x := track.position.x + rad + 20.0
	var right_x := track.end.x - rad - 6.0 - text_w
	var k := clampf((p_ratio - 0.44) / 0.12, 0.0, 1.0)
	if p_reduced:
		k = 1.0 if p_ratio >= 0.5 else 0.0
	return lerpf(right_x, left_x, k)


func _tip() -> Vector2:
	var tr := _track()
	return Vector2(tr.position.x + maxf(tr.size.y, tr.size.x * ratio) - tr.size.y * 0.5, tr.get_center().y)


func _box(r: Rect2, col: Color, rad: float, border := 0, border_col := Color.TRANSPARENT) -> void:
	_ink.box(r, rad, col, border, border_col)


static func star_poly(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.46
		var a := -PI * 0.5 + TAU * i / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


func _draw_star(c: Vector2, r: float, on: bool, pop: float) -> void:
	var k := 1.0 + (0.45 * sin(clampf(pop, 0.0, 1.0) * PI) if pop > 0.0 else 0.0)
	if pop < 0.0:
		c.x += sin(_clock * 60.0) * 3.0 * absf(pop)
	var poly := star_poly(c + Vector2(0, 1.5), r * k)
	_ink.draw_colored_polygon(poly, Color(0, 0, 0, 0.25))
	poly = star_poly(c, r * k)
	_ink.draw_colored_polygon(poly, STAR_ON if on else Color(STAR_OFF, 0.55))
	var line := poly.duplicate()
	line.append(poly[0])
	_ink.draw_polyline(line, STAR_ON_EDGE if on else Color(WOOD_DK, 0.7), 2.2, true)
	if on:
		_ink.draw_circle(c + Vector2(-r * 0.22, -r * 0.22) * k, r * 0.16 * k, Color(1, 1, 1, 0.65))


func _draw() -> void:
	_ink = Ink.new(self)
	var tr := _track()
	var h := size.y
	var rad := h * 0.5
	# groove: dark wood with a fine gold edge, like the moves plate
	_box(tr, WOOD_DK, rad, 3, Color(GOLD, 0.85))
	var groove := tr.grow(-5.0)
	_box(groove, GROOVE, groove.size.y * 0.5)
	var run := groove.size.x * ratio
	if run > 1.0:
		var fill := Rect2(groove.position, Vector2(maxf(run, groove.size.y), groove.size.y))
		_box(fill, Color("5FAE4E"), fill.size.y * 0.5)
		_box(Rect2(fill.position + Vector2(4, 3), Vector2(fill.size.x - 8, fill.size.y * 0.42)), Color("A5DB7C"), fill.size.y * 0.22)
		if not reduced:   # shine stripes flowing along the vine
			var x0 := fill.position.x + fill.size.y * 0.5
			var x1 := fill.end.x - fill.size.y * 0.5
			var y0 := fill.position.y + 4.0
			var y1 := fill.end.y - 4.0
			var off := fmod(_clock * 46.0, 56.0)
			var sx := x0 - 56.0 + off
			while sx < x1:
				var a := clampf(sx, x0, x1)
				var b := clampf(sx + 16.0, x0, x1)
				var a2 := clampf(sx + 10.0, x0, x1)
				var b2 := clampf(sx + 26.0, x0, x1)
				if b > a and b2 > a2:
					_ink.draw_colored_polygon(PackedVector2Array([Vector2(a, y1), Vector2(b, y1), Vector2(b2, y0), Vector2(a2, y0)]), Color(1, 1, 1, 0.16))
				sx += 56.0
	# buds at 1/3 and 2/3 that bloom once the vine passes them
	for i in 2:
		var bx := groove.position.x + groove.size.x * (i + 1) / 3.0
		var by := groove.get_center().y
		if ratio >= (i + 1) / 3.0 - 0.001:
			for k in 5:
				var an := TAU * k / 5.0 + 0.4
				_ink.draw_circle(Vector2(bx, by) + Vector2(cos(an), sin(an)) * 6.0, 4.6, Color(flower_color, 0.95))
			_ink.draw_circle(Vector2(bx, by), 3.4, Color("FFD35A"))
	# the growing flower at the tip
	if ratio > 0.02:
		var c := _tip()
		var r := (groove.size.y * 0.42) * (1.0 + 0.3 * sin(_pulse * PI))
		_ink.draw_circle(c + Vector2(0, 2), r * 1.15, Color(0, 0, 0, 0.18))
		for i in 6:
			var a := TAU * i / 6.0 + 0.3 + (sin(_clock * 1.6) * 0.12 if not reduced else 0.0)
			_ink.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.62, r * 0.46, flower_color)
		_ink.draw_circle(c, r * 0.42, Color("FFD35A"))
	for p in _petals:
		var a2: float = clampf(p[2], 0.0, 1.0)
		_ink.draw_circle(p[0], 4.5 * a2 + 1.0, Color(flower_color, a2 * 0.9))
	# caption inside the groove
	if caption != "":
		var f := UIKit.font()
		var fs := int(minf(h * 0.54, 26.0))
		while fs > 18 and f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > tr.size.x - rad * 2.0:
			fs -= 1
		var tw := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var tp := Vector2(caption_x(tr, tw.x, ratio, reduced), tr.get_center().y + fs * 0.35)
		_ink.flush()   # what the words lie on
		draw_string_outline(f, tp, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(WOOD_DK, 0.95))
		draw_string(f, tp, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("FFF8E6"))
	# medallion with the goal item
	var mc := Vector2(MEDAL_R, h * 0.5)
	_ink.draw_circle(mc + Vector2(0, 2.5), MEDAL_R + 3.0, Color(0, 0, 0, 0.22))
	_ink.draw_circle(mc, MEDAL_R + 3.0, WOOD_DK)
	_ink.draw_circle(mc, MEDAL_R, GOLD)
	_ink.draw_circle(mc, MEDAL_R - 3.5, CREAM)
	if secret_kind == SecretGarden.Kind.BUTTERFLY:
		ButterflyArt.draw(_ink, mc, MEDAL_R - 5.0)
	elif secret_kind == SecretGarden.Kind.MOON:
		MoonArt.flower(_ink, mc, MEDAL_R - 6.0)
	elif secret_kind == SecretGarden.Kind.SEED:
		SeedArt.flower(_ink, mc, MEDAL_R - 7.0)
	elif secret_kind == SecretGarden.Kind.DREAM:
		DreamArt.flower(_ink, mc, MEDAL_R - 6.0)
	elif icon_tile != null:
		_ink.flush()
		TileArt.draw_tile(self, mc, (MEDAL_R - 3.0) * 2.0, icon_tile, {})
	else:
		var poly := star_poly(mc, MEDAL_R - 8.0)
		_ink.draw_colored_polygon(poly, STAR_ON)
		var line := poly.duplicate()
		line.append(poly[0])
		_ink.draw_polyline(line, STAR_ON_EDGE, 2.0, true)
	# the three stars
	var scx := size.x - STAR_CX_FROM_RIGHT
	for i in 3:
		_draw_star(Vector2(scx + (i - 1) * STAR_GAP, h * 0.5 + 1.0), STAR_R, stars[i], _star_pop[i])
	_ink.flush()
