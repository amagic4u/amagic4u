class_name GardenShowcase
extends Control
## Full-screen showcase of one merge level: no frames, just a meadow of that level's flower filling the screen
## (small and faint in the back rows, large in front), with glow, rising motes and a "꽃말"-style message card.

signal closed

const HORIZON := 0.22        # share of the meadow height above the horizon line (sky / trees)
const ROW_SHRINK := 1.2     # each row further back is this much smaller (perspective)
const MIN_SCALE := 0.14     # stop adding rows when a flower would be smaller than this share of the front size
const FRONT_SIZE := 170.0
const WORLD_SPACING := 190.0 # distance between flowers in the world; on screen it shrinks with depth
const CARD_H := 272.0
const BG_HORIZON := 0.24     # where the lawn starts in the showcase backdrops (share of the image height)
const GOLD_FROM := 6         # levels from here on use the golden-hour backdrop (and stronger light effects)
const FADE_TIME := 0.3

var level := 1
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
var field_rect := Rect2()
var horizon_y := 0.0         # screen y where the lawn starts (aligned with the backdrop image)
var _bg: _Bg
var _screen := Vector2(720, 1280)


func setup(meta: MetaService, lay: Dictionary, start_level: int) -> void:
	_meta = meta
	_lay = lay
	level = clampi(start_level, 1, maxi(1, meta.profile.garden.best_level))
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
	_name_label.text = FlowerLore.flower_name(level)
	_key_label.text = Loc.t("꽃말: %s") % FlowerLore.keyword(level)
	_story_label.text = FlowerLore.story(level)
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


## Perspective meadow, farthest row first. Each row: {"base_y", "size", "xs": [x...], "phase0"}.
## Row k sits at depth z = ROW_SHRINK^k: its size and its distance below the horizon both scale by 1/z, so
## far rows are small, dense and close to the horizon while near rows are large and spaced out.
func rows() -> Array:
	var horizon := horizon_y
	var ground := field_rect.end.y - 6.0
	var out := []
	var k := 0
	var scale := 1.0
	while scale >= MIN_SCALE:
		var spacing := WORLD_SPACING * scale
		var n := int(ceil(720.0 / spacing)) + 1
		var xs := []
		for i in n:
			var jitter := sin(float(k * 31 + i * 17)) * spacing * 0.28
			xs.append(spacing * (float(i) + (0.5 if k % 2 == 1 else 0.0)) + jitter)
		out.push_front({"base_y": horizon + (ground - horizon) * scale, "size": FRONT_SIZE * scale, "xs": xs, "phase0": float(k) * 1.7})
		scale /= ROW_SHRINK
		k += 1
	return out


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
		var rows := o.rows()
		var hz := Color(1.0, 0.88, 0.58, 0.06) if gold else Color(0.86, 0.95, 0.98, 0.06)
		var shadow := Vector2(1.55, 0.2) if gold else Vector2(1.0, 0.22)   # golden hour: long shadows
		var shadow_dx := 0.16 if gold else 0.0
		for r in rows:
			var s: float = r["size"]
			var by: float = r["base_y"]
			for x in r["xs"]:
				var base := Vector2(x, by)
				draw_set_transform(base + Vector2(s * shadow_dx, 0.0), 0.0, shadow)
				draw_circle(Vector2.ZERO, s * 0.3, Color(0.08, 0.14, 0.04, 0.22))   # contact shadow
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				for b in 3:   # grass blades at the stem foot
					var dx := (float(b) - 1.0) * s * 0.11
					draw_line(base + Vector2(dx, 2.0), base + Vector2(dx * 1.8, -s * (0.13 + 0.03 * float(b % 2))), Color(0.22, 0.45, 0.2), maxf(1.5, s * 0.025), true)
				if o.level >= 6:
					var warm := Color(1.0, 0.86, 0.42, 0.14 + 0.05 * sin(o._t * 2.0 + x)) if gold else Color(1.0, 0.9, 0.5, 0.12 + 0.05 * sin(o._t * 2.0 + x))
					draw_circle(base + Vector2(0, -s * 0.5), s * 0.5, warm)
				FlowerArt.draw(self, base - Vector2(0, s * 0.52), s, o.level, 1.0, o._t + float(r["phase0"]) + x * 0.01)
				if gold and s > 60.0:   # back-light rim: a thin bright arc on the sun side of the bloom
					draw_arc(base - Vector2(0, s * 0.55), s * 0.34, PI * 1.05, PI * 1.55, 10, Color(1.0, 0.93, 0.62, 0.35), maxf(2.0, s * 0.03), true)
			# haze over everything behind the row just drawn: far rows fade into the garden
			var top_y := horizon - 140.0   # fades in from nothing, so the haze has no visible edge
			var clear := Color(hz.r, hz.g, hz.b, 0.0)
			draw_polygon(PackedVector2Array([Vector2(0, top_y), Vector2(720, top_y), Vector2(720, by), Vector2(0, by)]), PackedColorArray([clear, clear, hz, hz]))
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
