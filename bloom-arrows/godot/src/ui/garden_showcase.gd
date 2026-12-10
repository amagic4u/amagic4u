class_name GardenShowcase
extends Control
## Full-screen showcase of one merge level: no frames, just a meadow of that level's flower filling the screen
## (small and faint in the back rows, large in front), with glow, rising motes and a "꽃말"-style message card.

signal closed

const HORIZON := 0.22        # share of the meadow height above the horizon line (sky / trees)
const DEPTH_SHRINK := 1.13   # each depth step further back is this much smaller (perspective)
const DEPTH_SPACING := 150.0 # distance between flowers at the front; on screen it shrinks with depth
const PLANT_CAP := 150
const ARCH_X := 0.388        # where the backdrops' vine arch stands (share of the image width)
const MIN_SCALE := 0.14     # stop adding rows when a flower would be smaller than this share of the front size
const FRONT_SIZE := 170.0
const CARD_H := 316.0
const BG_HORIZON := 0.24     # where the lawn starts in the showcase backdrops (share of the image height)
const GOLD_FROM := 6         # levels from here on use the golden-hour backdrop (and stronger light effects)
const FADE_TIME := 0.3

var level := 1
var variant := 0             # 1 = showing the variant flower of this level
var _meta: MetaService
var _lay: Dictionary
var _t := 0.0
var _title: Label
var _name_label: Label
var _key_label: Label
var _story_label: Label
var _cost_label: Label
var _lv_label: Label
var _prev: Button
var _next: Button
var _field: _Field
var _info: Control
var _var_btn: Button
var field_rect := Rect2()
var horizon_y := 0.0         # screen y where the lawn starts (aligned with the backdrop image)
var _bg: _Bg
var _screen := Vector2(720, 1280)


func setup(meta: MetaService, lay: Dictionary, start_level: int, start_variant: int = 0) -> void:
	_meta = meta
	_lay = lay
	level = clampi(start_level, 1, maxi(1, meta.profile.garden.best_level))
	variant = start_variant if (level >= 2 and meta.profile.garden.variants_seen.has(str(level))) else 0
	var h := float(lay["h"])
	size = Vector2(Layout.COLUMN_W, h)
	z_index = 5
	var bgc := _Bg.new()
	bgc.position = Vector2(-float(lay["ox"]), 0)
	bgc.size = Vector2(lay["w"], lay["h"])
	bgc.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bgc)
	_bg = bgc
	_screen = bgc.size
	var top := float(lay["top"])

	# bottom-up stack: nav row, message card; the meadow takes everything above
	var bottom := h - float(lay["bottom"]) - Metrics.GAP_M
	var nav_y := bottom - 90.0
	var card_y := nav_y - Metrics.GAP_S - CARD_H
	field_rect = Rect2(0.0, 150.0 + top, 720.0, card_y - Metrics.GAP_XS - (150.0 + top))
	horizon_y = _horizon_for(level)

	_field = _Field.new()
	_field.owner_node = self
	_field.size = size
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_field)

	_title = _outlined(UIKit.label("", 44, Color("FFF8E6")), 8)
	_title.position = Vector2(60, 40 + top)
	_title.size = Vector2(600, 80)
	add_child(_title)
	var back := _XButton.new()   # visible way out (tapping the header strip and the back key still work)
	back.position = Vector2(Metrics.EDGE, 36.0 + top)
	back.size = Vector2(72, 72)
	back.pressed.connect(func(): closed.emit())
	add_child(back)
	_var_btn = UIKit.button("", Vector2(160, 64), Palette.PAPER, Palette.INK, 28)
	_var_btn.position = Vector2(720.0 - Metrics.EDGE - 160.0, 40.0 + top + 4.0)
	_var_btn.pressed.connect(_toggle_variant)
	add_child(_var_btn)

	var card := Panel.new()
	card.add_theme_stylebox_override("panel", UIKit.box(Color(0.99, 0.96, 0.88, 0.92), 30, Color("C9A66B"), 4))
	card.position = Vector2(Metrics.EDGE + Metrics.GAP_S, card_y)
	card.size = Vector2(720.0 - 2.0 * (Metrics.EDGE + Metrics.GAP_S), CARD_H)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var inner := Vector2(card.size.x - 2.0 * Metrics.GAP_S, 0.0)
	_name_label = UIKit.label("", 40, Palette.INK)
	_name_label.position = card.position + Vector2(Metrics.GAP_S, 8)
	_name_label.size = Vector2(inner.x, 50)
	add_child(_name_label)
	_key_label = UIKit.label("", 28, Color("9A5B1F"))
	_key_label.position = card.position + Vector2(Metrics.GAP_S, 58)
	_key_label.size = Vector2(inner.x, 38)
	add_child(_key_label)
	_story_label = UIKit.label("", 26, Palette.INK)
	_story_label.position = card.position + Vector2(Metrics.GAP_S, 100)
	_story_label.size = Vector2(inner.x, 104)
	add_child(_story_label)
	_cost_label = UIKit.label("", Metrics.FONT_SMALL - 2, Color("7A5C3E"))
	_cost_label.position = card.position + Vector2(Metrics.GAP_S, 222)
	_cost_label.size = Vector2(inner.x, 40)
	add_child(_cost_label)
	_info = _InfoRow.new()
	_info.owner_node = self
	_info.position = card.position + Vector2(Metrics.GAP_S, 266)
	_info.size = Vector2(inner.x, 40)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)

	_prev = UIKit.button("◀", Vector2(110, 90), Palette.PAPER, Palette.INK, 36)
	_prev.position = Vector2(Metrics.EDGE + Metrics.GAP_S, nav_y)
	_prev.pressed.connect(func(): _go(-1))
	add_child(_prev)
	_next = UIKit.button("▶", Vector2(110, 90), Palette.PAPER, Palette.INK, 36)
	_next.position = Vector2(720.0 - Metrics.EDGE - Metrics.GAP_S - 110.0, nav_y)
	_next.pressed.connect(func(): _go(1))
	add_child(_next)
	_lv_label = _outlined(UIKit.label("", 44, Color("FFF8E6")), 8)
	_lv_label.position = Vector2(180, nav_y + 10)
	_lv_label.size = Vector2(360, 70)
	add_child(_lv_label)
	# no close button: a tap on the header strip above the meadow or below the nav row dismisses (back key too)
	var live := Rect2(0.0, field_rect.position.y, 720.0, bottom - field_rect.position.y)
	PopupStyle.dismiss_on_outside(bgc, live, func(): closed.emit())
	_refresh()


static func _outlined(l: Label, outline: int) -> Label:
	l.add_theme_color_override("font_outline_color", Color("3B2614"))
	l.add_theme_constant_override("outline_size", outline)
	return l


func _go(d: int) -> void:
	level = clampi(level + d, 1, maxi(1, _meta.profile.garden.best_level))
	_refresh()


func _toggle_variant() -> void:
	if variant > 0:
		variant = 0
	elif level >= 2 and _meta.profile.garden.variants_seen.has(str(level)):
		variant = 1
	_refresh()


static func backdrop_name(lv: int) -> String:
	return "showcase_bg_gold" if lv >= GOLD_FROM else "showcase_bg_day"


## Rect that cover-fits `tex_size` into `area` (same rule the backdrop is drawn with).
static func cover_rect(tex_size: Vector2, area: Vector2) -> Rect2:
	var k := maxf(area.x / tex_size.x, area.y / tex_size.y)
	var sz := tex_size * k
	return Rect2((area - sz) * 0.5, sz)


## Lawn start on screen: from the backdrop image when it exists, else the old share of the meadow rect.
func _horizon_for(lv: int) -> float:
	var t := ArtLib.tex(backdrop_name(lv))
	if t != null:
		var r := cover_rect(Vector2(t.get_width(), t.get_height()), _screen)
		return r.position.y + r.size.y * BG_HORIZON
	return field_rect.position.y + field_rect.size.y * HORIZON


func is_gold() -> bool:
	return level >= GOLD_FROM


func _refresh() -> void:
	horizon_y = _horizon_for(level)
	if _bg != null:
		_bg.show_texture(ArtLib.tex(backdrop_name(level)), _meta.profile.reduced_effects)
	var best := _meta.profile.garden.best_level
	_title.text = Loc.t("Lv%d 꽃밭") % level
	_lv_label.text = "Lv %d" % level
	var seen_var: bool = level >= 2 and _meta.profile.garden.variants_seen.has(str(level))
	if variant > 0 and not seen_var:
		variant = 0
	_var_btn.visible = level >= 2
	_var_btn.text = Loc.t("일반종") if variant > 0 else (Loc.t("변종") if seen_var else Loc.t("변종 ?"))
	_var_btn.disabled = variant == 0 and not seen_var
	_name_label.text = FlowerLore.variant_name(level) if variant > 0 else FlowerLore.flower_name(level)
	_key_label.text = Loc.t("꽃말: %s") % (FlowerLore.variant_keyword(level) if variant > 0 else FlowerLore.keyword(level))
	_story_label.text = FlowerLore.variant_story(level) if variant > 0 else FlowerLore.story(level)
	_info.queue_redraw()
	_story_label.remove_theme_font_size_override("font_size")
	_story_label.set_meta("base_px", 26)
	UIKit.fit(_story_label, Metrics.FONT_SMALL)
	_cost_label.text = Loc.t("씨앗 %d개로 키운 꽃이에요") % GardenState.seed_cost(level)
	_prev.disabled = level <= 1
	_next.disabled = level >= best


func _process(delta: float) -> void:
	if not _meta.profile.reduced_effects:
		_t += delta
	if _bg != null and _bg.step(delta):
		_bg.queue_redraw()
	_field.queue_redraw()


## Organic meadow, farthest first. Each plant: {"x","base_y","size","s","phase","rare"}; s = depth 0 (lawn line) .. 1 (front).
## Flowers grow in drifts around a few hash-placed centres, leave a winding grass lane that leads from the backdrop's
## arch to the viewer, and a handful of rare blooms (bigger, glowing) sit among them. Deterministic per level.
static func _h(a: float, b: float, c: float) -> float:
	var v := sin(a * 127.1 + b * 311.7 + c * 13.3) * 43758.5453
	return v - floor(v)


## Column x of the backdrop's arch (where the lane starts); the middle when there is no backdrop.
func _arch_x() -> float:
	var t := ArtLib.tex(backdrop_name(level))
	if t == null:
		return 360.0
	var r := cover_rect(Vector2(t.get_width(), t.get_height()), _screen)
	return clampf(r.position.x + r.size.x * ARCH_X - float(_lay["ox"]), 120.0, 600.0)


## Centre x of the flower-free grass lane at depth s (0 far .. 1 near).
func lane_x(s: float) -> float:
	return lerpf(_arch_x(), 420.0, s) + sin((1.0 - s) * 5.0) * 38.0 * (1.0 - s)


func lane_half(s: float) -> float:
	return 70.0 * s + 8.0


func _density(x: float, s: float, drifts: Array) -> float:
	var off := absf(x - lane_x(s)) - lane_half(s)
	if off < 0.0:
		return 0.0
	var d := 0.32
	for c in drifts:
		var du: float = (x / 720.0 - c.x) / 0.16
		var dt: float = (s - c.y) / 0.22
		d += 0.9 * exp(-(du * du + dt * dt) * 0.5)
	if off < 40.0 * s + 10.0:
		d += 0.35   # the lane edge is lined with flowers
	return d


func plants() -> Array:
	var horizon := horizon_y
	var ground := field_rect.end.y - 6.0
	var span := ground - horizon
	var lv := float(level)
	var drifts := []
	for i in 6:
		drifts.append(Vector2(_h(float(i), 1.0, lv), 0.1 + 0.85 * _h(float(i), 2.0, lv)))
	var cand := []
	var scale := 1.0
	var k := 0
	while scale >= MIN_SCALE:
		var spacing := DEPTH_SPACING * scale
		var n := int(ceil(720.0 / spacing)) + 1
		for i in n:
			var a := float(k)
			var b := float(i)
			var x := spacing * (b + 0.5 + (_h(a, b, 3.0 + lv) - 0.5) * 0.9)
			var by := minf(horizon + span * scale * (1.0 + (_h(a, b, 7.0 + lv) - 0.5) * 0.18), ground)
			var s := clampf((by - horizon) / span, 0.02, 1.0)
			if x < 0.0 or x > 720.0:
				continue
			var keep := _density(x, s, drifts)
			var roll := _h(a, b, 17.0 + lv)
			if roll >= clampf(keep, 0.0, 1.0):
				continue
			cand.append({"x": x, "base_y": by, "size": FRONT_SIZE * s * (0.85 + 0.3 * _h(a, b, 11.0 + lv)), "s": s,
					"phase": _h(a, b, 23.0) * 6.28, "rare": false, "score": keep - roll})
		scale /= DEPTH_SHRINK
		k += 1
	cand.sort_custom(func(p, q): return p["score"] > q["score"])
	if cand.size() > PLANT_CAP:
		cand.resize(PLANT_CAP)
	# rare blooms: the best-scoring plants in the middle depths, away from the screen edges
	var want := 3 + level / 3
	for p in cand:
		if want <= 0:
			break
		if p["s"] >= 0.3 and p["s"] <= 0.85 and p["x"] > 60.0 and p["x"] < 660.0:
			p["rare"] = true
			p["size"] = p["size"] * 1.4
			want -= 1
	cand.sort_custom(func(p, q): return p["base_y"] < q["base_y"])
	return cand



## Rarity and difficulty stars under the story.
class _InfoRow extends Control:
	var owner_node: GardenShowcase

	func _draw() -> void:
		var o := owner_node
		var f := UIKit.font()
		var px := 24
		var base := (size.y - f.get_height(px)) * 0.5 + f.get_ascent(px)
		var ink := Color(Palette.INK, 0.9)
		var rar := GardenState.rarity(o.level, o.variant)
		var lab := Loc.t("희귀도")
		var w := f.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(f, Vector2(0, base), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		var sw := StarRow.draw(self, w + 8.0, size.y * 0.5, rar, 5, 10.0)
		draw_string(f, Vector2(w + 8.0 + sw + 6.0, base), FlowerLore.rarity_label(rar), HORIZONTAL_ALIGNMENT_LEFT, 110.0, px, Color("9A5B1F"))
		var x2 := size.x * 0.58
		var dl := Loc.t("난이도")
		var dw := f.get_string_size(dl, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(f, Vector2(x2, base), dl, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		StarRow.draw(self, x2 + dw + 8.0, size.y * 0.5, GardenState.difficulty(o.level), 5, 10.0, Color("6FA84A"))


class _XButton extends Button:
	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 32.0, Color(0.23, 0.15, 0.08, 0.62 if is_pressed() else 0.45))
		draw_arc(c, 32.0, 0.0, TAU, 32, Color(1, 0.97, 0.9, 0.9), 3.0, true)
		var d := 12.0
		draw_line(c + Vector2(-d, -d), c + Vector2(d, d), Color(1, 0.97, 0.9), 5.0, true)
		draw_line(c + Vector2(-d, d), c + Vector2(d, -d), Color(1, 0.97, 0.9), 5.0, true)


class _Bg extends Control:
	var cur: Texture2D
	var prev: Texture2D
	var fade := 1.0   # 0..1 progress of the cross-fade from `prev` to `cur`

	func show_texture(t: Texture2D, instant: bool) -> void:
		if t == cur:
			return
		prev = cur
		cur = t
		fade = 1.0 if (instant or prev == null) else 0.0
		queue_redraw()

	## Advances the cross-fade; true while it is still running.
	func step(delta: float) -> bool:
		if fade >= 1.0:
			return false
		fade = minf(1.0, fade + delta / GardenShowcase.FADE_TIME)
		return true

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("3C4A2A"))
		if cur == null:   # no showcase backdrop: the garden watercolour, as before
			var bg := ArtLib.tex("bg_full")
			if bg != null:
				draw_texture_rect(bg, GardenShowcase.cover_rect(Vector2(bg.get_width(), bg.get_height()), size), false)
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.06))
			return
		if prev != null and fade < 1.0:
			draw_texture_rect(prev, GardenShowcase.cover_rect(Vector2(prev.get_width(), prev.get_height()), size), false)
		draw_texture_rect(cur, GardenShowcase.cover_rect(Vector2(cur.get_width(), cur.get_height()), size), false, Color(1, 1, 1, fade))


class _Field extends Control:
	var owner_node: GardenShowcase

	## Sun beams slanting in from the top-left (where the backdrops' sun / light is).
	func _beams(o: GardenShowcase, horizon: float, str_lv: float) -> void:
		var gold := o.is_gold()
		var col := Color(1.0, 0.86, 0.5) if gold else Color(1.0, 0.98, 0.85)
		var base_a := (0.07 if gold else 0.05) + 0.05 * str_lv
		for i in 3:
			var pulse := 0.75 + 0.25 * sin(o._t * 0.6 + float(i) * 1.7)
			var x0 := -60.0 + float(i) * 150.0
			var w := 70.0 + float(i) * 18.0
			var top := Color(col.r, col.g, col.b, base_a * pulse)
			var low := Color(col.r, col.g, col.b, 0.0)
			draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + w, 0), Vector2(x0 + w + 330.0, horizon + 330.0), Vector2(x0 + 330.0, horizon + 330.0)]),
					PackedColorArray([top, top, low, low]))

	## Lv10: a crown of light fanning out above the middle of the meadow.
	func _crown(o: GardenShowcase, horizon: float) -> void:
		var c := Vector2(360.0, horizon - 40.0)
		for k in 9:
			var a := -PI * 0.5 + (float(k) - 4.0) * 0.2 + sin(o._t * 0.4) * 0.03
			var d := Vector2(cos(a), sin(a))
			var side := Vector2(-d.y, d.x) * 22.0
			var far := c + d * 520.0
			var cc := Color(1.0, 0.92, 0.6, 0.0)
			var near := Color(1.0, 0.92, 0.6, 0.10 + 0.04 * sin(o._t * 1.3 + float(k)))
			draw_polygon(PackedVector2Array([c, c + side * 0.2, far + side, far - side]), PackedColorArray([near, near, cc, cc]))

	func _haze(horizon: float, to_y: float, hz: Color) -> void:
		var top_y := horizon - 140.0   # fades in from nothing, so the haze has no visible edge
		var clear := Color(hz.r, hz.g, hz.b, 0.0)
		draw_polygon(PackedVector2Array([Vector2(-400, top_y), Vector2(1120, top_y), Vector2(1120, to_y), Vector2(-400, to_y)]), PackedColorArray([clear, clear, hz, hz]))

	func _draw() -> void:
		var o := owner_node
		var fr := o.field_rect
		var horizon := o.horizon_y
		var gold := o.is_gold()
		var str_lv := float(o.level - 1) / 9.0   # light effects grow with the level
		var has_bg := ArtLib.has(GardenShowcase.backdrop_name(o.level))
		if not has_bg:   # watercolour fallback: darken the grass a little towards the viewer so flowers pop
			for i in 12:
				var a := 0.015 + 0.012 * i
				draw_rect(Rect2(0.0, horizon + (fr.end.y - horizon) * float(i) / 12.0, 720.0, (fr.end.y - horizon) / 12.0 + 2.0), Color(0.2, 0.38, 0.14, a))
		_beams(o, horizon, str_lv)   # _t stands still with reduced effects, so the beams are static then
		var list := o.plants()
		var hz := Color(1.0, 0.88, 0.58, 0.09) if gold else Color(0.86, 0.95, 0.98, 0.09)
		var shadow := Vector2(1.55, 0.2) if gold else Vector2(1.0, 0.22)   # golden hour: long shadows
		var shadow_dx := 0.16 if gold else 0.0
		var span := fr.end.y - 6.0 - horizon
		for j in 10:   # grass tufts lining both sides of the lane
			var ts := (float(j) + 0.5) / 10.0
			for side in [-1.0, 1.0]:
				var tb := Vector2(o.lane_x(ts) + side * (o.lane_half(ts) + 6.0 * ts), horizon + span * ts)
				for bl in 3:
					var dx := (float(bl) - 1.0) * (3.0 + 6.0 * ts)
					draw_line(tb, tb + Vector2(dx * 1.6, -(10.0 + 26.0 * ts)), Color(0.24, 0.5, 0.2, 0.9), maxf(1.5, 3.0 * ts), true)
		var aura := Color(1.0, 0.82, 0.4) if gold else Color(1.0, 0.8, 0.92)
		var band := -1
		var last_by := horizon
		for pl in list:
			var s: float = pl["size"]
			var by: float = pl["base_y"]
			var x: float = pl["x"]
			var pb := int(float(pl["s"]) * 8.0)
			if band >= 0 and pb != band:   # haze over everything behind the band just drawn: far plants fade into the garden
				_haze(horizon, last_by, hz)
			band = pb
			last_by = by
			var base := Vector2(x, by)
			draw_set_transform(base + Vector2(s * shadow_dx, 0.0), 0.0, shadow)
			draw_circle(Vector2.ZERO, s * 0.3, Color(0.08, 0.14, 0.04, 0.22))   # contact shadow
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for b in 3:   # grass blades at the stem foot
				var dx := (float(b) - 1.0) * s * 0.11
				draw_line(base + Vector2(dx, 2.0), base + Vector2(dx * 1.8, -s * (0.13 + 0.03 * float(b % 2))), Color(0.22, 0.45, 0.2), maxf(1.5, s * 0.025), true)
			var centre := base - Vector2(0, s * 0.52)
			if pl["rare"]:   # pulsing halo behind the rare bloom
				var pulse := 0.5 + 0.5 * sin(o._t * 2.0 + float(pl["phase"]))
				draw_circle(centre, s * 0.85, Color(aura.r, aura.g, aura.b, 0.14 + 0.07 * pulse))
				draw_circle(centre, s * 0.58, Color(aura.r, aura.g, aura.b, 0.2 + 0.1 * pulse))
			elif o.level >= 6:
				var warm := Color(1.0, 0.86, 0.42, 0.14 + 0.05 * sin(o._t * 2.0 + x)) if gold else Color(1.0, 0.9, 0.5, 0.12 + 0.05 * sin(o._t * 2.0 + x))
				draw_circle(centre, s * 0.5, warm)
			FlowerArt.draw(self, centre, s, o.level, 1.0, o._t + float(pl["phase"]) + x * 0.01, o.variant)
			if gold and s > 60.0:   # back-light rim: a thin bright arc on the sun side of the bloom
				draw_arc(base - Vector2(0, s * 0.55), s * 0.34, PI * 1.05, PI * 1.55, 10, Color(1.0, 0.93, 0.62, 0.35), maxf(2.0, s * 0.03), true)
			if pl["rare"]:   # twinkling four-point sparkles orbiting the rare bloom
				for q in 3:
					var ang := float(pl["phase"]) + float(q) * 2.09 + o._t * 0.4
					var sp := centre + Vector2(cos(ang), sin(ang) * 0.8) * s * 0.55
					var tw := maxf(0.0, sin(o._t * 3.0 + float(q) * 2.1 + float(pl["phase"])))
					var r := s * 0.09 * (0.4 + tw)
					var sc := Color(1.0, 0.97, 0.8, 0.25 + 0.7 * tw)
					draw_line(sp - Vector2(r, 0), sp + Vector2(r, 0), sc, 2.0, true)
					draw_line(sp - Vector2(0, r), sp + Vector2(0, r), sc, 2.0, true)
		if band >= 0:
			_haze(horizon, last_by, hz)
		if o.level >= GardenState.MAX_LEVEL:
			_crown(o, horizon)
		# drifting pollen / fireflies, more of them at higher levels
		var n := 8 + o.level * 2
		var mote := Color(1.0, 0.86, 0.45) if gold else Color(1.0, 0.97, 0.82)
		for k in n:
			var ph := fmod(o._t * 0.12 + k * 0.618, 1.0)
			var px := fmod(k * 97.0, 700.0) + 10.0 + sin(o._t * 0.7 + float(k)) * 12.0
			var py := fr.end.y - ph * (fr.size.y * 0.8)
			draw_circle(Vector2(px, py), 3.0 + (k % 3), Color(mote.r, mote.g, mote.b, 0.6 * (1.0 - ph)))
