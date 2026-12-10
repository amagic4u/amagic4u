class_name GardenShowcase
extends Control
## Full-screen showcase of one merge level: no frames, just a meadow of that level's flower filling the screen
## (small and faint in the back rows, large in front), with glow, rising motes and a "꽃말"-style message card.

signal closed

const ROWS := 7
const GROUND_START := 0.30   # share of the meadow height left empty above the first row (sky/trees)
const CARD_H := 176.0

var level := 1
var _meta: MetaService
var _lay: Dictionary
var _t := 0.0
var _title: Label
var _key_label: Label
var _line_label: Label
var _cost_label: Label
var _lv_label: Label
var _prev: Button
var _next: Button
var _field: _Field
var field_rect := Rect2()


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
	var top := float(lay["top"])

	# bottom-up stack: close, nav row, message card; the meadow takes everything above
	var bottom := h - float(lay["bottom"]) - Metrics.GAP_M
	var close_y := bottom - 90.0
	var nav_y := close_y - Metrics.GAP_S - 90.0
	var card_y := nav_y - Metrics.GAP_S - CARD_H
	field_rect = Rect2(0.0, 150.0 + top, 720.0, card_y - Metrics.GAP_XS - (150.0 + top))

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
	_key_label = UIKit.label("", 40, Palette.INK)
	_key_label.position = card.position + Vector2(Metrics.GAP_S, 12)
	_key_label.size = Vector2(card.size.x - 2.0 * Metrics.GAP_S, 56)
	add_child(_key_label)
	_line_label = UIKit.label("", 28, Palette.INK)
	_line_label.position = card.position + Vector2(Metrics.GAP_S, 70)
	_line_label.size = Vector2(card.size.x - 2.0 * Metrics.GAP_S, 44)
	add_child(_line_label)
	_cost_label = UIKit.label("", Metrics.FONT_SMALL, Color("7A5C3E"))
	_cost_label.position = card.position + Vector2(Metrics.GAP_S, 122)
	_cost_label.size = Vector2(card.size.x - 2.0 * Metrics.GAP_S, 40)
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
	var close := UIKit.button(Loc.t("닫기"), Vector2(300, 90), Palette.PAPER, Palette.INK, 32)
	close.position = Vector2(210, close_y)
	close.pressed.connect(func(): closed.emit())
	add_child(close)
	_refresh()


static func _outlined(l: Label, outline: int) -> Label:
	l.add_theme_color_override("font_outline_color", Color("3B2614"))
	l.add_theme_constant_override("outline_size", outline)
	return l


func _go(d: int) -> void:
	level = clampi(level + d, 1, maxi(1, _meta.profile.garden.best_level))
	_refresh()


func _refresh() -> void:
	var best := _meta.profile.garden.best_level
	_title.text = Loc.t("Lv%d 꽃밭") % level
	_lv_label.text = "Lv %d" % level
	_key_label.text = FlowerLore.keyword(level)
	_line_label.text = FlowerLore.line(level)
	UIKit.fit(_line_label, Metrics.FONT_SMALL)
	_cost_label.text = Loc.t("씨앗 %d개로 키운 꽃이에요") % GardenState.seed_cost(level)
	_prev.disabled = level <= 1
	_next.disabled = level >= best


func _process(delta: float) -> void:
	if not _meta.profile.reduced_effects:
		_t += delta
	_field.queue_redraw()


## Flower positions for the meadow, back row first: [centre, size, phase]. Deterministic (no RNG) so it never jumps.
func meadow() -> Array:
	var out := []
	for r in ROWS:
		var k := float(r) / float(ROWS - 1)
		var y := lerpf(field_rect.position.y + field_rect.size.y * GROUND_START, field_rect.end.y - 24.0, pow(k, 0.85))
		var sz := lerpf(70.0, 170.0, k)
		var n := int(round(lerpf(9.0, 4.0, k)))
		var step := 720.0 / float(n)
		for i in n:
			var jitter := sin(float(r * 31 + i * 17)) * step * 0.18
			var x := step * (float(i) + 0.5 + (0.5 if r % 2 == 1 else 0.0)) + jitter
			if x > 720.0 + sz * 0.2:
				x -= 720.0   # wrap the staggered row so both screen edges stay full
			out.append([Vector2(x, y + sin(float(i * 13 + r * 7)) * 8.0), sz, float(r * 5 + i) * 0.37])
	return out


class _Bg extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("3C4A2A"))
		var bg := ArtLib.tex("bg_full")
		if bg != null:
			var k := maxf(size.x / bg.get_width(), size.y / bg.get_height())
			var sz := Vector2(bg.get_width(), bg.get_height()) * k
			draw_texture_rect(bg, Rect2((size - sz) * 0.5, sz), false)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.06))


class _Field extends Control:
	var owner_node: GardenShowcase

	func _draw() -> void:
		var o := owner_node
		var fr := o.field_rect
		# soft grass floor so the front flowers have something to stand on
		for i in 10:
			var a := 0.05 + 0.02 * i
			draw_rect(Rect2(0.0, fr.position.y + fr.size.y * (GROUND_START - 0.02 + 0.07 * i), 720.0, fr.size.y), Color(0.26, 0.42, 0.18, a))
		for f in o.meadow():
			var c: Vector2 = f[0]
			var s: float = f[1]
			if o.level >= 6:
				draw_circle(c + Vector2(0, -s * 0.25), s * 0.55, Color(1.0, 0.9, 0.5, 0.14 + 0.05 * sin(o._t * 2.0 + float(f[2]))))
			FlowerArt.draw(self, c, s, o.level, 1.0, o._t + float(f[2]))
		var n := 8 + o.level * 2
		for k in n:
			var ph := fmod(o._t * 0.12 + k * 0.618, 1.0)
			var px := fmod(k * 97.0, 700.0) + 10.0
			var py := fr.end.y - ph * fr.size.y
			draw_circle(Vector2(px, py), 3.0 + (k % 3), Color(1, 0.95, 0.7, 0.6 * (1.0 - ph)))
