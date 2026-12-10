class_name GardenShowcase
extends Control
## Full-screen showcase of one merge level: a 3x4 garden bed filled with that level's flower, with glow and motes.

signal closed

const GAP := 14.0

var level := 1
var _meta: MetaService
var _lay: Dictionary
var _t := 0.0
var _bed := 160.0
var _gx := 0.0
var _gy := 0.0
var _title: Label
var _desc: Label
var _lv_label: Label
var _prev: Button
var _next: Button
var _grid: Control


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
	var plank_box := StyleBoxFlat.new()
	plank_box.bg_color = Color("9C6A3C")
	plank_box.border_color = Color("5A3A1E")
	plank_box.set_border_width_all(5)
	plank_box.border_width_bottom = 9
	plank_box.set_corner_radius_all(22)
	plank_box.anti_aliasing = true
	var plank := Panel.new()
	plank.add_theme_stylebox_override("panel", plank_box)
	plank.position = Vector2(110, 26 + top)
	plank.size = Vector2(500, 74)
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plank)
	_title = UIKit.label("", 40, Color("FFF8E6"))
	_title.add_theme_color_override("font_outline_color", Color("5A3A1E"))
	_title.add_theme_constant_override("outline_size", 8)
	_title.position = Vector2(110, 26 + top)
	_title.size = Vector2(500, 70)
	add_child(_title)
	var bottom_reserve := 330.0 + float(lay["bottom"])
	var grid_top := 130.0 + top
	var avail := h - bottom_reserve - grid_top
	_bed = clampf((avail - 3.0 * GAP) / 4.0, 100.0, 190.0)
	_gx = (720.0 - (3.0 * _bed + 2.0 * GAP)) * 0.5
	_gy = grid_top + maxf(0.0, avail - (4.0 * _bed + 3.0 * GAP)) * 0.5
	_grid = _Grid.new()
	(_grid as _Grid).owner_node = self
	_grid.size = size
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_grid)
	var row_y := h - float(lay["bottom"]) - 300.0
	_prev = UIKit.button("◀", Vector2(110, 90), Palette.PAPER, Palette.INK, 36)
	_prev.position = Vector2(60, row_y)
	_prev.pressed.connect(func(): _go(-1))
	add_child(_prev)
	_next = UIKit.button("▶", Vector2(110, 90), Palette.PAPER, Palette.INK, 36)
	_next.position = Vector2(550, row_y)
	_next.pressed.connect(func(): _go(1))
	add_child(_next)
	_lv_label = UIKit.label("", 44, Color("FFF8E6"))
	_lv_label.add_theme_color_override("font_outline_color", Color("3B2614"))
	_lv_label.add_theme_constant_override("outline_size", 8)
	_lv_label.position = Vector2(180, row_y + 8)
	_lv_label.size = Vector2(360, 70)
	add_child(_lv_label)
	_desc = UIKit.label("", 28, Color("FFF8E6"))
	_desc.add_theme_color_override("font_outline_color", Color("3B2614"))
	_desc.add_theme_constant_override("outline_size", 7)
	_desc.position = Vector2(60, row_y + 100)
	_desc.size = Vector2(600, 44)
	add_child(_desc)
	var close := UIKit.button(Loc.t("닫기"), Vector2(300, 90), Palette.PAPER, Palette.INK, 32)
	close.position = Vector2(210, row_y + 156)
	close.pressed.connect(func(): closed.emit())
	add_child(close)
	_refresh()


func _go(d: int) -> void:
	level = clampi(level + d, 1, maxi(1, _meta.profile.garden.best_level))
	_refresh()


func _refresh() -> void:
	var best := _meta.profile.garden.best_level
	_title.text = Loc.t("Lv%d 꽃밭") % level
	_lv_label.text = "Lv %d" % level
	_desc.text = Loc.t("씨앗 %d개로 키운 꽃이에요") % GardenState.seed_cost(level)
	_prev.disabled = level <= 1
	_next.disabled = level >= best


func _process(delta: float) -> void:
	if not _meta.profile.reduced_effects:
		_t += delta
	_grid.queue_redraw()


func bed_rect(i: int) -> Rect2:
	return Rect2(_gx + (i % 3) * (_bed + GAP), _gy + (i / 3) * (_bed + GAP), _bed, _bed)


class _Bg extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("3C4A2A"))
		var bg := ArtLib.tex("bg_full")
		if bg != null:
			var k := maxf(size.x / bg.get_width(), size.y / bg.get_height())
			var sz := Vector2(bg.get_width(), bg.get_height()) * k
			draw_texture_rect(bg, Rect2((size - sz) * 0.5, sz), false)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.12))


class _Grid extends Control:
	var owner_node: GardenShowcase

	func _draw() -> void:
		var o := owner_node
		var plot := ArtLib.tex("plot_empty")
		for i in GardenState.SLOTS:
			var r := o.bed_rect(i)
			var c := r.get_center()
			if plot != null:
				draw_texture_rect(plot, r, false)
			else:
				draw_style_box(UIKit.box(Color("7A5C3E"), 36, Color("5C432C"), 6), r)
			if o.level >= 6:
				draw_circle(c + Vector2(0, 4), r.size.x * 0.42, Color(1.0, 0.9, 0.5, 0.16 + 0.05 * sin(o._t * 2.0 + i)))
			FlowerArt.draw(self, c + Vector2(0, 14), r.size.x * 0.6, o.level, 1.0, o._t + i * 0.37)
		# rising motes: more of them on higher levels
		var n := 6 + o.level * 2
		for k in n:
			var ph := fmod(o._t * 0.12 + k * 0.618, 1.0)
			var px := o._gx + fmod(k * 97.0, 3.0 * o._bed)
			var py := o._gy + 4.0 * o._bed - ph * 4.0 * o._bed
			draw_circle(Vector2(px, py), 3.0 + (k % 3), Color(1, 0.95, 0.7, 0.55 * (1.0 - ph)))
