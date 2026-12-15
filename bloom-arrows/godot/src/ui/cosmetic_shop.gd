class_name CosmeticShop
extends Control
## "꾸미기" popup: spend coins on garden looks (backdrop, title plank, bed tint, ambient effect). Scrollable list with a
## swatch, the name and one button per item (사용 중 / 장착 / price). Tap outside the card to close.

signal closed
signal changed   # something was bought or equipped: the garden screen re-applies its looks

const CARD_H := 900.0
const ROW_H := 108.0
const HEAD_H := 64.0
const BTN := Vector2(168, 64)

var _meta: MetaService
var _coins: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _dragged := false      # true once a finger moved far enough to scroll: the release must not press a button
var _drag_from := Vector2.ZERO
var _touch_seen := false
const DRAG_SLOP := 12.0


func setup(meta: MetaService, view_h: float, lay: Dictionary) -> void:
	_meta = meta
	size = Vector2(Layout.COLUMN_W, view_h)
	z_index = 30
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.position = Vector2(-float(lay["ox"]), 0)
	dim.size = Vector2(lay["w"], lay["h"])
	add_child(dim)
	var card_y := (view_h - CARD_H) / 2.0
	var card := SignPanel.new()
	card.position = Vector2(PopupStyle.CARD_X, card_y)
	card.size = Vector2(PopupStyle.CARD_W, CARD_H)
	card.ropes = true
	card.ribbon_y = 14.0
	card.ribbon_h = 100.0
	add_child(card)
	PopupStyle.add_title(self, Loc.t("꾸미기"), PopupStyle.CARD_X, card_y, PopupStyle.CARD_W)
	PopupStyle.dismiss_on_outside(dim, Rect2(card.position, card.size), func(): closed.emit())
	_coins = PopupStyle.line(self, "", card_y + 120.0, 32, Palette.INK)
	_scroll = ScrollContainer.new()
	_scroll.name = "ShopScroll"
	_scroll.position = Vector2(PopupStyle.INNER_X, card_y + 184.0)
	_scroll.size = Vector2(PopupStyle.INNER_W, CARD_H - 184.0 - 96.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(PopupStyle.INNER_W, 0)
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	_rebuild()


## Drag-to-scroll that works from anywhere in the list (on buttons, swatches and empty space too), not only on text.
## Buttons and other children consume touches, so the ScrollContainer alone never sees a drag that starts on them.
func _input(event: InputEvent) -> void:
	if _scroll == null:
		return
	var area := _scroll.get_global_rect()
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch_seen = true
	if event is InputEventScreenTouch:
		if event.pressed:
			_dragged = false
			_drag_from = event.position
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_dragged = false
		_drag_from = event.position
		return
	var rel := Vector2.ZERO
	var pos := Vector2.ZERO
	if event is InputEventScreenDrag:
		rel = event.relative
		pos = event.position
	elif event is InputEventMouseMotion and not _touch_seen and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		rel = event.relative
		pos = event.position
	else:
		return
	if not _dragged and not area.has_point(_drag_from):
		return
	if not _dragged and pos.distance_to(_drag_from) < DRAG_SLOP:
		return
	_dragged = true
	_scroll.scroll_vertical -= int(rel.y)
	if is_inside_tree():
		get_viewport().set_input_as_handled()   # the built-in drag must not scroll a second time


## Rebuilds the rows (keeps the scroll position) after a purchase or a change of the equipped item.
func _rebuild() -> void:
	var keep := _scroll.scroll_vertical
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_coins.text = Loc.t("코인 %d") % _meta.profile.coins
	for cat in Cosmetics.CATEGORIES:
		var head := UIKit.label(Loc.t(Cosmetics.CATEGORY_NAMES[cat]), 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		head.custom_minimum_size = Vector2(PopupStyle.INNER_W, HEAD_H)
		_list.add_child(head)
		for it in Cosmetics.items_in(cat):
			_list.add_child(_row(it))
	_scroll.scroll_vertical = keep


func _row(it: Dictionary) -> Control:
	var row := Control.new()
	row.name = "Row_" + str(it["id"])
	row.custom_minimum_size = Vector2(PopupStyle.INNER_W, ROW_H)
	var sw := _Swatch.new()
	sw.item = it
	sw.position = Vector2(4, 24)
	sw.size = Vector2(60, 60)
	row.add_child(sw)
	var name_l := UIKit.label(Loc.t(str(it["name"])), 28, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.position = Vector2(80, 0)
	name_l.size = Vector2(PopupStyle.INNER_W - 80.0 - BTN.x - 12.0, ROW_H)
	UIKit.fit(name_l, 22)
	row.add_child(name_l)
	var id := str(it["id"])
	var owned := _meta.is_owned(id)
	var on := _meta.equipped_id(str(it["cat"])) == id
	var text := ""
	var priced := false
	if on:
		text = Loc.t("사용 중")
	elif owned:
		text = Loc.t("장착")
	else:
		text = Loc.t("구매")
		priced = true
	var b := UIKit.button(text, BTN, Palette.PAPER, Palette.INK, 26)
	if priced:
		UIKit.apply_coin_price(b, text, int(it["price"]), _meta.can_afford(int(it["price"])), 26)
	b.name = "Btn_" + id
	b.position = Vector2(PopupStyle.INNER_W - BTN.x - 4.0, 6)
	b.disabled = on or (not owned and not _meta.can_afford(int(it["price"])))
	b.pressed.connect(func():
		if _dragged:   # the finger scrolled the list; it did not tap the button
			return
		if not owned:
			if not _meta.buy_cosmetic(id):
				return
		_meta.equip(id)   # buying equips straight away: that is what people expect
		changed.emit()
		_rebuild())
	row.add_child(b)
	return row


class _Swatch extends Control:
	var item: Dictionary

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var v := str(item["value"])
		match str(item["cat"]):
			Cosmetics.BG:
				var c := Color("9CCB7A")
				if v == "showcase_bg_day":
					c = Color("8CC8F0")
				elif v == "showcase_bg_gold":
					c = Color("F2B652")
				elif v == "showcase_bg_spring":
					c = Color("F4B6CC")
				elif v == "showcase_bg_autumn":
					c = Color("E8892E")
				elif v == "showcase_bg_winter":
					c = Color("DCE6F7")
				elif v == "showcase_bg_night":
					c = Color("22407E")
				draw_style_box(UIKit.box(c, 14, Color("5A3A1E"), 4), r)
			Cosmetics.PLANK:
				var pc := Cosmetics.plank_colors(v)
				draw_style_box(UIKit.box(pc[0], 14, pc[1], 4), r)
			Cosmetics.BED:
				draw_style_box(UIKit.box(Color(v).darkened(0.25), 14, Color("5A3A1E"), 4), r)
				draw_style_box(UIKit.box(Color(v), 10), Rect2(r.position + Vector2(10, 10), r.size - Vector2(20, 20)))
			_:
				draw_style_box(UIKit.box(Color("DCEFD0") if v == "" else Color("3E5A3A"), 14, Color("5A3A1E"), 4), r)
				if v == "petals":
					for p in [Vector2(18, 20), Vector2(40, 34), Vector2(26, 46)]:
						draw_circle(p, 6, Color("FFB7CE"))
				elif v == "fireflies":
					for p in [Vector2(18, 22), Vector2(42, 30), Vector2(28, 46)]:
						draw_circle(p, 5, Color("FFE98A"))
