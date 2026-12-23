class_name YardScreen
extends Control
## "내 뜰": a decoration space apart from the merge garden. Buy plots and items with coins, place them by dragging,
## and earn a daily visitor gift and coziness milestones. Layout state lives in Yard / MetaService.

signal closed

const FIELD_TOP := 214.0
const TRAY_H := 200.0
const TAB_H := 76.0
const ACTION_H := 76.0
const ICON_BTN := 76.0          # every icon button is a square, so the round wooden art is never stretched
const TOOL_H := 86.0           # height reserved for the tool row: it sits in the sky strip at the top of the field
const TOOL_GAP := 16.0
const TRAY_DEADZONE := 14.0     # px of sideways movement before a press on a card becomes a tray drag
const CLOSE_SHOW := 3.0        # full view: how long the close button stays after a tap
const WIND_VIEW := 2.5
const CARD_W := 150.0   # four cards and a peek of the fifth: the tray scrolls sideways
const CARD_GAP := 10.0
const CARD_BTN := 0.5   # scale of the button on a card: its wooden frame is too thick at full size
const CARD_BTN_H := 67.0   # and its height on the screen
const TAB_ITEMS := 0
const TAB_FLOWERS := 1

var meta: MetaService
var audio: GameAudio
var _lay: Dictionary = {}
var _top := 0.0
var _backdrop: Node
var _field: _Field
var _header: GardenHeader
var _coins_label: Label
var _cozy_label: Label
var _tray: Control
var _tab := TAB_ITEMS
var _tray_clip: Control
var _tab_items_btn: Button
var _tab_flowers_btn: Button
var _tray_scroll := 0.0
var _tray_vel := 0.0
var _tray_press := Vector2(-1e6, -1e6)
var _tray_down := false
var _tray_swiped := false      # true from the moment a drag starts until the next press: the buttons under it ignore the release
var _expand_btn: Button
var _order_dot: Control
var _action_y := 0.0
var _field_h := 0.0
var _selected := -1
var _remove_btn: Button
var _discard_btn: Button
var _store_hover := false
var _rot_btn: Button
var _rot_back_btn: Button
var _tool_hint: Label
var _tool_y := 0.0
var _touches := {}           # finger index -> position (screen coordinates)
var _twist_active := false
var _twist_deg := 0.0        # live tilt while two fingers twist the selected piece
var _pinch_size := 1.0       # live size while two fingers pinch the selected piece
var _pinch_start_size := 1.0
var _pinch_start_dist := 1.0
var _size_dn_btn: Button
var _size_up_btn: Button
var _overlay: Control
var _card_y := 0.0
var _toast_label: Label
var _toast_t := 0.0
var _t := 0.0
var _redraw := 0.0
var _view_mode := false
var _v_pos := Vector2.ZERO
var _chrome: Array[Control] = []        # everything the full view hides
var _ambience: YardAmbience
var _view_input: Control
var _view_close: Button
var _view_label: Label
var _view_season := 0
var _view_phase := 0
var _vclock := 0.0
var _view_night_btn: Button
var _v_close_t := 0.0
var _v_label_t := 0.0


func start(p_meta: MetaService, p_audio: GameAudio) -> void:
	meta = p_meta
	audio = p_audio
	theme = UIKit.make_theme()
	_lay = Layout.apply(self)
	_top = _lay["top"]
	var tray_bottom := float(_lay["h"]) - float(_lay["bottom"]) - 20.0
	var tray_y := tray_bottom - TRAY_H
	var tab_y := tray_y - TAB_H - 16.0
	_action_y = tab_y   # tabs (left) and the plot / reward icons (right) share one row
	var field_y := FIELD_TOP + _top
	_field_h = maxf(200.0, _action_y - 8.0 - field_y)   # the lawn runs down to the action row, nothing is cut off below
	_tool_y = field_y + 4.0                              # the tool row lives in the sky strip (nothing can stand there)
	_backdrop = Backdrop.new()
	add_child(_backdrop)
	_field = _Field.new()
	_field.screen = self
	_field.position = Vector2(0, field_y)
	_field.size = Vector2(720, _field_h)
	add_child(_field)
	_header = GardenHeader.new().setup(_top, Loc.t("내 뜰"), "", func(): closed.emit(), func(): enter_view(), 76.0)
	add_child(_header)
	var eye := _header.right   # the full-view button is an eye icon (round, square)
	eye.tooltip_text = Loc.t("감상")
	Glyph.attach(eye, Glyph.Kind.EYE)
	var pill := Panel.new()
	pill.add_theme_stylebox_override("panel", UIKit.box(Color(Color("FBF3DF"), 0.94), 38, Color("A86F3E"), 6))
	pill.position = Vector2(20, 112 + _top)
	pill.size = Vector2(680, 76)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pill)
	var gci := UIKit.icon("coin", 46.0)
	if gci != null:
		gci.position = Vector2(34, 127 + _top)
		add_child(gci)
	_coins_label = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_coins_label.position = Vector2(90, 112 + _top)
	_coins_label.size = Vector2(200, 76)
	add_child(_coins_label)
	_cozy_label = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_cozy_label.position = Vector2(300, 112 + _top)
	_cozy_label.size = Vector2(320, 76)
	add_child(_cozy_label)
	_expand_btn = UIKit.button("", Vector2(56, 56), Palette.ACCENT, Palette.INK, 26)   # + more room, at the end of the count
	_expand_btn.name = "ExpandButton"
	_expand_btn.position = Vector2(20.0 + 680.0 - 10.0 - 56.0, 112.0 + _top + 10.0)
	_expand_btn.pressed.connect(_show_expand)
	_expand_btn.tooltip_text = Loc.t("자리 +%d") % Yard.EXPAND_STEP
	Glyph.attach(_expand_btn, Glyph.Kind.GRID_PLUS)
	add_child(_expand_btn)
	# action row: yard (icon) / coziness rewards (icon); the visitor gift is handed over on the first visit of the day
	var order_btn := _icon_button("OrderButton", Glyph.Kind.ORDER, Loc.t("의뢰"), _show_orders)
	order_btn.position = Vector2(700.0 - 3.0 * ICON_BTN - 24.0, _action_y)
	_order_dot = NotifyDot.attach(order_btn)
	var plot_btn := _icon_button("PlotButton", Glyph.Kind.FENCE, Loc.t("뜰 바꾸기"), _show_plots)
	plot_btn.position = Vector2(700.0 - 2.0 * ICON_BTN - 12.0, _action_y)
	var mile_btn := _icon_button("MilestoneButton", Glyph.Kind.GIFT, Loc.t("아늑함 보상"), _show_milestones)
	mile_btn.position = Vector2(700.0 - ICON_BTN, _action_y)
	# tabs (icons) + expand
	_tab_items_btn = _icon_button("TabItems", Glyph.Kind.TREE, Loc.t("아이템"), func(): _set_tab(TAB_ITEMS))
	_tab_items_btn.position = Vector2(20, tab_y)
	_tab_flowers_btn = _icon_button("TabFlowers", Glyph.Kind.FLOWER, Loc.t("내 꽃"), func(): _set_tab(TAB_FLOWERS))
	_tab_flowers_btn.position = Vector2(20.0 + ICON_BTN + 12.0, tab_y)
	_tray_clip = Control.new()   # the visible window of the tray; the cards slide inside it (drag sideways)
	_tray_clip.name = "TrayClip"
	_tray_clip.position = Vector2(20, tray_y)
	_tray_clip.size = Vector2(680, TRAY_H)
	_tray_clip.clip_contents = true
	_tray_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tray_clip)
	_tray = Control.new()
	_tray.name = "Tray"
	_tray.size = Vector2(680, TRAY_H)
	_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray_clip.add_child(_tray)
	_remove_btn = _tool_button("RemoveButton", Loc.t("보관함"), _remove_selected, Glyph.Kind.STORE)
	_discard_btn = _tool_button("DiscardButton", Loc.t("파기"), _discard_selected, Glyph.Kind.TRASH)
	_rot_back_btn = _tool_button("RotateBackButton", Loc.t("왼쪽 회전"), func(): _rotate_selected(-1), Glyph.Kind.ROT_L)
	_rot_btn = _tool_button("RotateButton", Loc.t("오른쪽 회전"), func(): _rotate_selected(1), Glyph.Kind.ROT_R)
	_size_dn_btn = _tool_button("SizeDownButton", Loc.t("작게"), func(): _resize_selected(-1), Glyph.Kind.SIZE_DOWN)
	_size_up_btn = _tool_button("SizeUpButton", Loc.t("크게"), func(): _resize_selected(1), Glyph.Kind.SIZE_UP)
	_tool_hint = UIKit.label(Loc.t("아이템을 눌러 고르세요"), 26, Color("FFF8E6"))
	_tool_hint.add_theme_color_override("font_outline_color", Color("5A3A1E"))
	_tool_hint.add_theme_constant_override("outline_size", 6)
	_tool_hint.position = Vector2(20, _tool_y)
	_tool_hint.size = Vector2(680, ICON_BTN)
	_tool_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tool_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tool_hint)
	_toast_label = UIKit.label("", 30, Color("FFF8E6"))
	_toast_label.add_theme_color_override("font_outline_color", Color("5A3A1E"))
	_toast_label.add_theme_constant_override("outline_size", 8)
	_toast_label.position = Vector2(20, field_y + ICON_BTN + 14.0)
	_toast_label.size = Vector2(680, 50)
	_toast_label.modulate.a = 0.0
	_toast_label.z_index = 7
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_label)
	for c in get_children():   # the full view hides all of these (the field, backdrop and toast stay)
		if c != _backdrop and c != _field and c != _toast_label:
			_chrome.append(c as Control)
	_ambience = YardAmbience.new()
	_ambience.name = "Ambience"
	_ambience.position = Vector2(-float(_lay["ox"]), 0)
	_ambience.z_index = 3
	_ambience.visible = false
	add_child(_ambience)
	_ambience.setup(Vector2(float(_lay["w"]), float(_lay["h"])))
	_view_input = _ViewInput.new()
	_view_input.name = "ViewInput"
	(_view_input as _ViewInput).screen = self
	_view_input.position = _ambience.position
	_view_input.size = _ambience.size
	_view_input.mouse_filter = Control.MOUSE_FILTER_STOP
	_view_input.z_index = 8
	_view_input.visible = false
	add_child(_view_input)
	_view_label = UIKit.label("", 34, Color("FFF8E6"))
	_view_label.name = "ViewLabel"
	_view_label.add_theme_color_override("font_outline_color", Color("5A3A1E"))
	_view_label.add_theme_constant_override("outline_size", 8)
	_view_label.position = Vector2(20, float(_lay["h"]) - float(_lay["bottom"]) - 170.0)
	_view_label.size = Vector2(680, 60)
	_view_label.modulate.a = 0.0
	_view_label.z_index = 9
	_view_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view_label)
	_view_close = UIKit.button("", Vector2(76, 76), Palette.PAPER, Palette.INK, 44)
	_view_close.name = "ViewClose"
	Glyph.attach(_view_close, Glyph.Kind.CLOSE)
	_view_close.position = Vector2(720.0 - 20.0 - 76.0, 24.0 + _top)
	_view_close.z_index = 10
	_view_close.visible = false
	_view_close.pressed.connect(func(): exit_view())
	add_child(_view_close)
	_view_night_btn = UIKit.button("", Vector2(76, 76), Palette.PAPER, Palette.INK, 30)
	_view_night_btn.name = "ViewNight"
	_view_night_btn.position = Vector2(720.0 - 20.0 - 2.0 * 76.0 - 12.0, 24.0 + _top)
	Glyph.attach(_view_night_btn, Glyph.Kind.SUN)
	_view_night_btn.pressed.connect(func():
		toggle_night()
		_view_keep())
	for vb in [_view_night_btn]:
		vb.z_index = 10
		vb.visible = false
		add_child(vb)
	_apply_plot()
	_refresh()
	_claim_gift()   # the visitor's gift is handed over on the first visit of the day (nothing happens otherwise)
	_collect_chapter_gifts()


func _exit_tree() -> void:
	Yard3D.release()
	_flush_save()
	FlowerArt.wind = 1.0


# --- state helpers ------------------------------------------------------------------------------------------------
func plot_id() -> String:
	return meta.yard_plot()


func layout() -> Array:
	return Yard.layout(meta.yard(), plot_id())


func _refresh() -> void:
	_coins_label.text = Loc.t("코인 %d") % meta.profile.coins
	_cozy_label.text = Loc.t("아늑함 %d  (%d/%d)") % [meta.yard_cozy(), layout().size(), Yard.max_placed(meta.yard())]
	UIKit.fit(_cozy_label, 20)
	_expand_btn.disabled = Yard.next_expand_price(meta.yard()) < 0
	_order_dot.visible = meta.yard_orders_ready()
	_selected = clampi(_selected, -1, layout().size() - 1)
	_update_tools()
	_build_tray()
	_field.queue_redraw()


func _apply_plot() -> void:
	var art := meta.equipped_value(Cosmetics.BG)   # "" = the painted default garden
	var tex := ArtLib.tex(art) if art != "" else null
	if tex != null:
		if not (_backdrop is _Photo) or (_backdrop as _Photo).tex != tex:
			_backdrop.queue_free()
			var ph := _Photo.new()
			ph.tex = tex
			_backdrop = ph
			add_child(_backdrop)
			move_child(_backdrop, 0)
	elif _backdrop is _Photo:
		_backdrop.queue_free()
		_backdrop = Backdrop.new()
		add_child(_backdrop)
		move_child(_backdrop, 0)
	var pc := Cosmetics.plank_colors(meta.equipped_value(Cosmetics.PLANK))
	_header.set_plank(pc[0], pc[1])


## Buys the next +10 places for the yard (coin sink that never runs out).
## Asks before spending the coins (the price is shown here, the button itself is just the + icon).
func _show_expand() -> void:
	var price := Yard.next_expand_price(meta.yard())
	if price < 0:
		return
	var ov := _popup(Loc.t("자리 +%d") % Yard.EXPAND_STEP, PopupStyle.height_for(124.0 + 230.0))
	var l1 := PopupStyle.line(ov, Loc.t("놓을 수 있는 자리가 %d칸 늘어요") % Yard.EXPAND_STEP, _card_y + 140.0, 30, Palette.INK)
	l1.size.y = 44
	var ok := UIKit.button("", Vector2(360, 88), Palette.ACCENT, Palette.INK, 30)
	ok.name = "ExpandConfirm"
	ok.position = Vector2(PopupStyle.CENTER_X - 180.0, _card_y + 210.0)
	UIKit.apply_coin_price(ok, Loc.t("확장"), price, meta.can_afford(price), 30)
	ok.disabled = not meta.can_afford(price)
	ok.pressed.connect(_expand)
	ov.add_child(ok)


func _expand() -> void:
	var price := Yard.next_expand_price(meta.yard())
	if price < 0:
		return
	if meta.yard_expand():
		close_popup()
		audio.play("bloom")
		_toast(Loc.t("자리가 %d칸 늘었어요") % Yard.EXPAND_STEP)
	else:
		_toast(Loc.t("코인이 %d 필요해요") % price)
	_refresh()


func _toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.modulate.a = 1.0
	_toast_t = 2.2


var _tray_cool := 0.0


var _save_wait := 0.0


func _flush_save() -> void:
	if _save_wait > 0.0:
		_flush_save_now()


func _flush_save_now() -> void:
	_save_wait = 0.0
	meta.save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_flush_save()


func _process(delta: float) -> void:
	if not _tray_down and absf(_tray_vel) > 20.0:   # the tray keeps gliding a moment after a flick
		_set_tray_scroll(_tray_scroll + _tray_vel * delta)
		_tray_vel *= pow(0.02, delta)
	elif not _tray_down:
		_tray_vel = 0.0
	if _save_wait > 0.0:
		_save_wait -= delta
		if _save_wait <= 0.0:
			_flush_save_now()
	_tray_cool -= delta
	if Yard3D.dirty:
		_field.queue_redraw()
		# the tray is rebuilt at most twice a second: every freshly baked sprite used to rebuild all of it
		if _tray_cool <= 0.0:
			Yard3D.dirty = false
			_tray_cool = 0.5
			_build_tray()
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast_label.modulate.a = clampf(_toast_t / 0.6, 0.0, 1.0)
	if _view_mode:
		view_tick(delta)
	if not meta.profile.reduced_effects:
		_t += delta
		_redraw += delta
		if _redraw >= (0.033 if _view_mode else 0.05):
			_redraw = 0.0
			_field.queue_redraw()


# --- tray (items / flowers, four cards per page) ---------------------------------------------------------------------
func _entries() -> Array:
	var out: Array = []
	if _tab == TAB_ITEMS:
		var bg := meta.equipped_id(Cosmetics.BG)
		var best := meta.profile.garden.best_level
		for it in Yard.ITEMS:
			var iid := str(it["id"])
			if Yard.sellable(iid, bg) or Yard.is_secret(iid) or Yard.owns_item(meta.yard(), iid, best):
				out.append(iid)
	else:
		for lv in range(1, meta.profile.garden.best_level + 1):
			out.append(Yard.flower_id(lv))
	return out


func _set_tab(tab: int) -> void:
	_tab = tab
	_tray_scroll = 0.0
	_build_tray()


func _build_tray() -> void:
	for c in _tray.get_children():
		_tray.remove_child(c)
		c.queue_free()
	var list := _entries()
	var warm_ids: Array = []
	for e in layout():
		warm_ids.append(str(e["id"]))
	Yard3D.warm(warm_ids + list)   # the 3D sprites of what is placed and what the tray shows load in the background
	_tab_items_btn.modulate = Color.WHITE if _tab == TAB_ITEMS else Color(0.72, 0.72, 0.72)   # the open tab is the bright one
	_tab_flowers_btn.modulate = Color.WHITE if _tab == TAB_FLOWERS else Color(0.72, 0.72, 0.72)
	if list.is_empty():
		var l := UIKit.label(Loc.t("아직 꽃이 없어요"), 28, Palette.INK)
		l.size = Vector2(680, 60)
		l.position = Vector2(0, 70)
		_tray.add_child(l)
	for k in list.size():
		_tray.add_child(_card(str(list[k]), Vector2(float(k) * (CARD_W + CARD_GAP), 0)))
	_tray.size = Vector2(maxf(680.0, float(list.size()) * (CARD_W + CARD_GAP) - CARD_GAP), TRAY_H)
	_set_tray_scroll(_tray_scroll)


## Slides the tray sideways (px from the first card), kept inside its content.
func _set_tray_scroll(v: float) -> void:
	_tray_scroll = clampf(v, 0.0, maxf(0.0, _tray.size.x - 680.0))
	_tray.position = Vector2(-_tray_scroll, 0)


func _card(id: String, pos: Vector2) -> Control:
	var card := Panel.new()
	card.position = pos
	card.size = Vector2(CARD_W, TRAY_H)
	card.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.9), 24, Color("A86F3E"), 4))
	var icon := _Icon.new()
	icon.id = id
	icon.position = Vector2(0, 12)
	icon.size = Vector2(CARD_W, 66)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(icon)
	var flower := Yard.is_flower(id)
	var name_text := Loc.t("Lv%d 꽃") % Yard.level_of(id) if flower else Loc.t(str(Yard.item(id)["name"]))
	var nm := UIKit.label(name_text, 26, Palette.INK)
	nm.position = Vector2(4, 75)
	nm.size = Vector2(CARD_W - 8, 30)
	UIKit.fit(nm, 18)
	card.add_child(nm)
	var best := meta.profile.garden.best_level
	var owned := Yard.owns_item(meta.yard(), id, best)
	var btn: Button
	var asked := Vector2(CARD_W - 16.0, CARD_BTN_H) / CARD_BTN
	var px := roundi(26.0 / CARD_BTN)
	if owned and not Yard.allowed_on(id, plot_id()):
		# a seasonal piece kept in storage until its season's garden is equipped
		btn = UIKit.button(Loc.t(str(Yard.ONLY_ON_SHORT.get(id, ""))), asked, Palette.PAPER, Palette.INK, px)
		var hid := id
		btn.pressed.connect(func():
			if not _tray_swiped:
				_toast(Loc.t(str(Yard.ONLY_ON_HINT.get(hid, "")))))
		btn.name = "Season_" + id
	elif owned:
		var used := Yard.count_placed(meta.yard(), plot_id(), id)
		var mx := Yard.max_copies(id)
		btn = UIKit.button(Loc.t("놓기 %d/%d") % [used, mx], asked, Palette.ACCENT, Palette.INK, px)
		var pid := id
		btn.pressed.connect(func(): _place(pid))
		btn.name = "Place_" + id
	elif Yard.is_secret(id):   # not for sale: the card says where it comes from
		btn = UIKit.button(Loc.t("비밀 퍼즐"), asked, Palette.PAPER, Palette.INK, px)
		var from := SecretGarden.source_of(id)
		btn.pressed.connect(func():
			if not _tray_swiped:
				_toast(Loc.t("정원의 %s %d에서 받아요") % [SecretGarden.name_of(from.x), from.y]))
		btn.name = "Secret_" + id
	else:
		var price := int(Yard.item(id)["price"])
		btn = UIKit.coin_button("", price, asked, Palette.PAPER, px, meta.can_afford(price))
		btn.disabled = not meta.can_afford(price)
		var pid2 := id
		btn.pressed.connect(func(): _buy(pid2))
		btn.name = "Buy_" + id
	var holder := Control.new()   # carries the scale: the button's own is used by its press animation
	holder.name = "BtnHolder"
	holder.scale = Vector2(CARD_BTN, CARD_BTN)
	holder.position = Vector2(8, TRAY_H - 5.0 - CARD_BTN_H)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(btn)
	card.add_child(holder)
	var cz := UIKit.label(Loc.t("아늑함 +%d") % Yard.cozy_of(id), 20, Color("7A5230"))
	cz.position = Vector2(4, 102)
	cz.size = Vector2(CARD_W - 8, 22)
	UIKit.fit(cz, 16)
	card.add_child(cz)
	return card


func _buy(id: String) -> void:
	if _tray_swiped:   # the finger was sliding the tray, not pressing the card
		return
	if meta.yard_buy_item(id):
		audio.play("bloom")
		# A bought piece goes straight into the yard so it never looks like it vanished.
		var i := meta.yard_place(id)
		if i >= 0:
			_selected = i
			_toast(Loc.t("샀어요! 뜰에 놓았어요"))
		elif layout().size() >= Yard.max_placed(meta.yard()):
			_toast(Loc.t("샀어요! 뜰이 가득 찼어요. 꽃이나 아이템을 보관함에 넣어 주세요"))
		else:
			_toast(Loc.t("샀어요!"))
		_refresh()


func _place(id: String) -> void:
	if _tray_swiped:
		return
	if not Yard.allowed_on(id, plot_id()):
		_toast(Loc.t(str(Yard.ONLY_ON_HINT.get(id, ""))))
		return
	var i := meta.yard_place(id)
	if i >= 0:
		audio.play("tick")
		_selected = i
		_refresh()
	elif layout().size() >= Yard.max_placed(meta.yard()):
		_toast(Loc.t("뜰이 가득 찼어요. 꽃이나 아이템을 보관함에 넣어 주세요"))
	else:
		_toast(Loc.t("이미 모두 놓았어요"))


func _remove_selected() -> void:
	store(_selected)


## Puts the piece back into the storage (the tray): it leaves the yard but stays owned.
func store(index: int) -> void:
	if index >= 0 and index < layout().size() and meta.yard_remove(index):
		audio.play("tick")
		_toast(Loc.t("보관함에 넣었어요. 아래 카드에서 다시 놓아요"))
		_selected = -1
		_store_hover = false
		_refresh()


## Asks before throwing a bought piece away for good.
func _discard_selected() -> void:
	if _selected < 0 or _selected >= layout().size():
		return
	var id := str(layout()[_selected]["id"])
	if Yard.is_flower(id):
		return
	var ov := _popup(Loc.t("파기"), PopupStyle.height_for(124.0 + 300.0))
	var n := Loc.t(str(Yard.item(id)["name"]))
	var l1 := PopupStyle.line(ov, Loc.t("%s을(를) 완전히 버려요") % n, _card_y + 140.0, 30, Palette.INK)
	l1.size.y = 44
	var l2 := PopupStyle.line(ov, Loc.t("뜰에 놓은 것도 모두 사라지고 환불은 없어요"), _card_y + 192.0, 24, Palette.INK)
	l2.size.y = 36
	var cancel := UIKit.button(Loc.t("취소"), Vector2(220, 80), Palette.PAPER, Palette.INK, 30)
	cancel.name = "DiscardCancel"
	cancel.position = Vector2(PopupStyle.CENTER_X - 232.0, _card_y + 260.0)
	cancel.pressed.connect(func(): close_popup())
	ov.add_child(cancel)
	var ok := UIKit.button(Loc.t("파기"), Vector2(220, 80), Palette.PAPER, Color("A33A32"), 30)
	ok.name = "DiscardConfirm"
	ok.position = Vector2(PopupStyle.CENTER_X + 12.0, _card_y + 260.0)
	ok.pressed.connect(func(): _confirm_discard(id))
	ov.add_child(ok)


func _confirm_discard(id: String) -> void:
	if meta.yard_discard(id):
		audio.play("tick")
		_toast(Loc.t("파기했어요"))
		_selected = -1
	close_popup()


func _tool_button(btn_name: String, tip: String, on_press: Callable, kind: Glyph.Kind) -> Button:
	var b := _icon_button(btn_name, kind, tip, on_press)
	b.visible = false
	b.z_index = 6
	return b


## A square icon button (wooden round art, a symbol on it, its name as the tooltip).
func _icon_button(btn_name: String, kind: Glyph.Kind, tip: String, on_press: Callable) -> Button:
	var b := UIKit.button("", Vector2(ICON_BTN, ICON_BTN), Palette.PAPER, Palette.INK, 28)
	b.name = btn_name
	b.tooltip_text = tip
	Glyph.attach(b, kind)
	b.pressed.connect(on_press)
	add_child(b)
	return b


## Turning only changes the picture, so it skips the disk write and the tray rebuild (both made every tap lag);
## the save follows once the player stops tapping.
func _rotate_selected(dir: int = 1) -> void:
	if _selected >= 0 and meta.yard_rotate(_selected, dir, false):
		audio.play("tick")
		_save_wait = 0.8
		_field.queue_redraw()


func _resize_selected(dir: int) -> void:
	if _selected >= 0 and meta.yard_resize(_selected, dir, false):
		audio.play("tick")
		_save_wait = 0.8
		_field.queue_redraw()


## Size factor shown for piece `i` (the live pinch size while two fingers are pinching it).
func shown_size(i: int, e: Dictionary) -> float:
	return _pinch_size if _twist_active and i == _selected else Yard.size_of_piece(e)


## Whole scale of a piece on screen: depth (further up the yard = smaller) times its own size.
func piece_scale(i: int, e: Dictionary) -> float:
	return Yard.depth_scale(float(e["y"])) * shown_size(i, e)


func _claim_gift() -> void:
	var r := meta.yard_claim_gift()
	if r["ok"]:
		audio.play("bloom")
		var s := Loc.t("방문객이 코인 %d개를 두고 갔어요") % int(r["coins"])
		if int(r["seeds"]) > 0:
			s = Loc.t("방문객 선물 코인 %d, 씨앗 %d") % [int(r["coins"]), int(r["seeds"])]
		_toast(s)
		_refresh()


## Decorations the finished chapters give (see Yard.CHAPTER_GIFTS): handed over when the yard opens, never twice.
func _collect_chapter_gifts() -> void:
	var got := meta.yard_collect_gifts()
	if got.is_empty():
		return
	audio.play("bloom")
	if got.size() == 1:
		_toast(Loc.t("제 %d장 선물: %s") % [int(got[0]["chapter"]), Loc.t(str(Yard.item(str(got[0]["id"]))["name"]))])
	else:
		_toast(Loc.t("장 완료 선물 %d개를 받았어요") % got.size())
	_refresh()


# --- selection / drag (called by the field) ------------------------------------------------------------------------
## Lays the tool row out in its fixed place in the sky strip at the top of the field (it never follows the piece).
func _update_tools() -> void:
	var ok := _selected >= 0 and _selected < layout().size() and not _view_mode
	_tool_hint.visible = not ok and not _view_mode
	for b in [_remove_btn, _discard_btn, _rot_back_btn, _rot_btn, _size_dn_btn, _size_up_btn]:
		b.visible = false
	if not ok:
		return
	var id := str(layout()[_selected]["id"])
	var tools: Array[Button] = [_remove_btn]
	if not Yard.is_flower(id) and not Yard.is_secret(id):
		tools.append(_discard_btn)
	if Yard.is_rotatable(id):
		tools.append_array([_rot_back_btn, _rot_btn])
	tools.append_array([_size_dn_btn, _size_up_btn])
	var total := float(tools.size()) * ICON_BTN + float(tools.size() - 1) * TOOL_GAP
	var x := (720.0 - total) * 0.5
	for b in tools:
		b.visible = true
		b.position = Vector2(x, _tool_y)
		x += ICON_BTN + TOOL_GAP


## Tilt shown for piece `i` (the live twist angle while two fingers are turning it).
func shown_rot(i: int, e: Dictionary) -> float:
	return _twist_deg if _twist_active and i == _selected else float(Yard.rot_of(e))


## Sideways drag on the tray (mouse events: a touch is turned into them on the phone). A drag past a few pixels slides the
## cards; the buttons under the finger then ignore that press (`_tray_swiped`).
func _tray_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_tray_swiped = false
			_tray_vel = 0.0
			_tray_down = _tray_clip.get_global_rect().has_point(event.position)
			_tray_press = event.position
		else:
			_tray_down = false
	elif event is InputEventMouseMotion and _tray_down:
		if not _tray_swiped and absf(event.position.x - _tray_press.x) > TRAY_DEADZONE:
			_tray_swiped = true
		if _tray_swiped:
			_set_tray_scroll(_tray_scroll - event.relative.x)
			_tray_vel = lerpf(_tray_vel, -event.velocity.x, 0.5)
			get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _overlay != null or _view_mode:
		return
	_tray_input(event)
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 2:
				_twist_begin()
		else:
			_touches.erase(event.index)
			if _touches.size() < 2:
				_twist_end()
	elif event is InputEventScreenDrag and _touches.has(event.index):
		var prev_pos: Vector2 = _touches[event.index]
		_touches[event.index] = event.position
		if _twist_active and _touches.size() == 2:
			var other := Vector2.ZERO
			for k in _touches:
				if k != event.index:
					other = _touches[k]
			_twist_deg += Yard.twist_delta(prev_pos, other, event.position, other)
			var ratio: float = event.position.distance_to(other) / maxf(_pinch_start_dist, 1.0)
			_pinch_size = _pinch_start_size if absf(ratio - 1.0) < 0.08 else Yard.clamp_size(_pinch_start_size * ratio)   # a pure twist leaves the size alone
			if _selected >= 0 and _selected < layout().size():
				var tid := str(layout()[_selected]["id"])
				if not Yard.is_yaw(tid):
					var m := float(Yard.max_rot(tid))
					_twist_deg = clampf(_twist_deg, -m, m)
			_update_tools()
			_field.queue_redraw()


## Two fingers on a tiltable selected piece start a twist; the first finger stops dragging it.
func _twist_begin() -> void:
	if _selected < 0 or _selected >= layout().size():
		return
	var e: Dictionary = layout()[_selected]
	if not Yard.is_rotatable(str(e["id"])):
		return
	_field.cancel_drag()
	_twist_active = true
	_twist_deg = float(Yard.rot_of(e))
	var pts: Array = _touches.values()
	_pinch_start_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
	_pinch_start_size = Yard.size_of_piece(e)
	_pinch_size = _pinch_start_size


func _twist_end() -> void:
	if not _twist_active:
		return
	_twist_active = false
	var changed := meta.yard_set_rot(_selected, _twist_deg)
	changed = meta.yard_set_size(_selected, _pinch_size) or changed
	if changed:
		audio.play("tick")
	_refresh()


## Topmost piece under `p` (field coordinates) or -1. Pieces are drawn back-to-front by y, so the largest y wins.
## The piece under a tap. First the core of each piece's box (its middle 76 percent): among those the tap lies deepest
## inside the piece it is closest to the middle of, so a small piece in front of a big, mostly empty box (a fence, a string
## of lights, a tree crown) is chosen by tapping it. A tap that misses every core falls back to the padded boxes, the
## front-most piece winning, so a fingertip near an edge still lands.
func pick(p: Vector2) -> int:
	var core := -1
	var core_d := 1.0e9
	var core_y := -1.0
	var edge := -1
	var edge_y := -1.0
	var l := layout()
	for i in l.size():
		var e: Dictionary = l[i]
		var id := str(e["id"])
		var at := Vector2(float(e["x"]) * 720.0, float(e["y"]) * _field_h)
		# into the piece's own (tilted) frame
		var rot := shown_rot(i, e)
		var local := YardArt.xform(id, at, piece_scale(i, e), YardArt.frame_rot(id, rot)).affine_inverse() * p
		var r := YardArt.local_rect(id, rot)
		var inner := r.grow_individual(-r.size.x * 0.12, -r.size.y * 0.12, -r.size.x * 0.12, -r.size.y * 0.12)
		if inner.has_point(local):
			var c := r.get_center()
			var d := maxf(absf(local.x - c.x) / maxf(r.size.x * 0.5, 1.0), absf(local.y - c.y) / maxf(r.size.y * 0.5, 1.0))
			if d < core_d - 0.0001 or (absf(d - core_d) <= 0.0001 and at.y >= core_y):
				core = i
				core_d = d
				core_y = at.y
		if r.grow(8.0).has_point(local) and at.y >= edge_y:
			edge = i
			edge_y = at.y
	return core if core >= 0 else edge


func drag_to(index: int, p: Vector2) -> void:
	var l := layout()
	if index < 0 or index >= l.size():
		return
	l[index]["x"] = clampf(p.x / 720.0, 0.0, 1.0)
	l[index]["y"] = Yard.clamp_y(p.y / _field_h)
	_update_tools()
	_field.queue_redraw()


func drop(index: int) -> void:
	var l := layout()
	if index >= 0 and index < l.size():
		meta.yard_move(index, float(l[index]["x"]), float(l[index]["y"]))


# --- full view (all controls hidden, living scenery) --------------------------------------------------------------------
## Opens the full view. `now` is a datetime dict (tests); empty = the device clock. The season and the day / night follow
## it (the season follows the background) until the player changes them by hand, and are not saved.
func enter_view(now: Dictionary = {}) -> void:
	if _view_mode:
		return
	close_popup()
	_field.cancel_drag()
	_selected = -1
	_store_hover = false
	_twist_active = false
	_touches.clear()
	var d := now if not now.is_empty() else Time.get_datetime_dict_from_system()
	# the season follows the painted background (snow on a green garden looks wrong); the clock only picks day / night
	# (the night background is always night)
	_view_season = YardSky.season_of(int(now["month"])) if now.has("month") else YardSky.season_for_plot(plot_id())
	_view_phase = YardSky.phase_for_plot(plot_id(), YardSky.phase_of(int(d["hour"])))
	_view_mode = true
	for c in _chrome:
		c.visible = false
	_update_tools()
	FlowerArt.wind = WIND_VIEW
	_ambience.lights = _lantern_lights()
	_apply_view_env()
	_ambience.visible = true
	_view_input.visible = true
	_vclock = 0.0
	_v_close_t = 0.0
	_show_view_buttons(false)
	if not meta.has_seen("yard_view"):
		meta.mark_seen("yard_view")
		_view_say(Loc.t("화면을 누르면 낮/밤 버튼이 나와요"), 3.5)
	_field.queue_redraw()


func exit_view() -> void:
	if not _view_mode:
		return
	_view_mode = false
	for c in _chrome:
		c.visible = true
	_ambience.visible = false
	_view_input.visible = false
	_show_view_buttons(false)
	_view_label.modulate.a = 0.0
	_v_label_t = 0.0
	FlowerArt.wind = 1.0
	_refresh()


func in_view() -> bool:
	return _view_mode


func _lantern_lights() -> Array:
	var out: Array = []
	for bl in YardSky.BACKDROP_LIGHTS.get(plot_id(), []):   # lights painted into the backdrop glow too
		out.append(Vector2(float(bl.x) * _ambience.size.x, float(bl.y) * _ambience.size.y))
	for e in layout():
		if Yard.LIGHT_AT.has(str(e["id"])):   # lanterns, campfires, string lights and the Christmas tree glow at night
			var sc := Yard.depth_scale(float(e["y"])) * Yard.size_of_piece(e)
			out.append(Vector2(float(_lay["ox"]), 0.0) + _field.position + Vector2(float(e["x"]) * 720.0, float(e["y"]) * _field_h - float(Yard.LIGHT_AT[str(e["id"])]) * sc))
	return out


func _apply_view_env() -> void:
	_ambience.painted_moon = plot_id() == "bg_night"
	_ambience.sky = YardSky.sky_rect(plot_id())
	_ambience.moon_on = YardSky.moon_shown(plot_id())
	_ambience.moon_at = YardSky.moon_pos(plot_id())
	_ambience.horizon = 0.24 if plot_id() != "bg_default" else 0.26   # the painted backdrops start their lawn at 24%
	_ambience.set_env(_view_season, _view_phase, meta.profile.reduced_effects)


func _view_say(text: String, secs: float = 1.2) -> void:
	_view_label.text = text
	UIKit.fit(_view_label, 24)
	_view_label.modulate.a = 1.0
	_v_label_t = secs


func toggle_night() -> void:
	if plot_id() == "bg_night":   # the painted moon is always up: this background has no day
		_view_phase = YardSky.Phase.NIGHT
		_view_say(Loc.t("달빛 정원은 언제나 밤이에요"))
		return
	_view_phase = YardSky.Phase.DAY if _view_phase == YardSky.Phase.NIGHT else YardSky.Phase.NIGHT
	_apply_view_env()
	audio.play("tick")
	_view_say(Loc.t("밤") if _view_phase == YardSky.Phase.NIGHT else Loc.t("낮"))


func view_press(_pos: Vector2 = Vector2(-1e6, -1e6)) -> void:
	pass   # only the release counts: a tap shows the buttons; there are no hidden hold / double-tap gestures any more


func view_release() -> void:
	_view_keep()


func _view_keep() -> void:
	_v_close_t = CLOSE_SHOW
	_show_view_buttons(true)
	_refresh_view_buttons()
	for vb in _view_buttons():
		vb.modulate.a = 1.0


func _view_buttons() -> Array:
	return [_view_close, _view_night_btn]


func _show_view_buttons(on: bool) -> void:
	for vb in _view_buttons():
		vb.visible = on


func _refresh_view_buttons() -> void:
	Glyph.of(_view_night_btn).set_kind(Glyph.Kind.MOON if _view_phase == YardSky.Phase.NIGHT else Glyph.Kind.SUN)


## Time-driven part of the full view (long press, close button fade, label fade, scenery).
func view_tick(dt: float) -> void:
	_vclock += dt
	if _v_close_t > 0.0:
		_v_close_t -= dt
		for vb in _view_buttons():
			vb.modulate.a = clampf(_v_close_t / 0.5, 0.0, 1.0)
		if _v_close_t <= 0.0:
			_show_view_buttons(false)
	if _v_label_t > 0.0:
		_v_label_t -= dt
		_view_label.modulate.a = clampf(_v_label_t / 0.4, 0.0, 1.0)
	if not meta.profile.reduced_effects:
		FlowerArt.wind = WIND_VIEW + 0.8 * sin(_vclock * 0.6)   # gentle gusts
	_ambience.step(dt)


## Catches the touches of the full view (a tap shows the close, season and day / night buttons).
class _ViewInput:
	extends Control
	var screen: YardScreen

	func _gui_input(event: InputEvent) -> void:
		if screen == null:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				screen.view_press(event.position)
			else:
				screen.view_release()


# --- popups ---------------------------------------------------------------------------------------------------------
func _popup(title: String, height: float) -> Control:
	close_popup()
	_overlay = Control.new()
	_overlay.size = Vector2(Layout.COLUMN_W, _lay["h"])
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.66)
	dim.position = Vector2(-float(_lay["ox"]), 0)
	dim.size = Vector2(_lay["w"], _lay["h"])
	_overlay.add_child(dim)
	var card := SignPanel.new()
	card.position = Vector2(40, (float(_lay["h"]) - height) / 2.0)
	_card_y = card.position.y
	card.size = Vector2(640, height)
	card.ropes = true
	card.ribbon_y = 14.0
	card.ribbon_h = 100.0
	_overlay.add_child(card)
	PopupStyle.add_title(_overlay, title, 40.0, card.position.y, 640.0)
	PopupStyle.dismiss_on_outside(dim, Rect2(card.position, card.size), func(): close_popup())
	_overlay.z_index = 20
	add_child(_overlay)
	return _overlay


func close_popup() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
		_refresh()


func handle_back() -> bool:
	if _view_mode:
		exit_view()
		return true
	if _overlay != null:
		close_popup()
		return true
	closed.emit()   # one step up, like the round button: never out of the app
	return true


func _row_panel(ov: Control, y: float, h: float) -> void:
	var row := Panel.new()
	row.position = Vector2(PopupStyle.INNER_X + 8.0, y)
	row.size = Vector2(PopupStyle.INNER_W - 16.0, h)
	row.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.85), 28))
	ov.add_child(row)


func _show_plots() -> void:
	var owned := meta.yard_owned_plots()
	var h := PopupStyle.height_for(124.0 + 150.0 * float(owned.size()) + 70.0)
	var ov := _popup(Loc.t("뜰 바꾸기"), h)
	var y := _card_y + 124.0
	for pid in owned:
		_row_panel(ov, y, 136.0)
		var nm := UIKit.label(Loc.t(str(Cosmetics.get_item(pid)["name"])), 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		nm.position = Vector2(124, y + 14)
		nm.size = Vector2(340, 50)
		UIKit.fit(nm, 24)
		ov.add_child(nm)
		var sub := UIKit.label(Loc.t("아늑함 %d") % Yard.cozy(meta.yard(), pid), 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		sub.position = Vector2(124, y + 74)
		sub.size = Vector2(340, 34)
		ov.add_child(sub)
		var btn: Button
		if pid == plot_id():
			btn = UIKit.button(Loc.t("사용 중"), Vector2(150, 76), Palette.PAPER, Palette.INK, 26)
			btn.disabled = true
		else:
			btn = UIKit.button(Loc.t("가기"), Vector2(150, 76), Palette.ACCENT, Palette.INK, 28)
			btn.pressed.connect(func():
				meta.yard_set_plot(pid)
				_selected = -1
				_apply_plot()
				close_popup())
		btn.name = "Plot_" + str(pid)
		btn.position = Vector2(458, y + 30)
		btn.set_meta("axis", "row")
		ov.add_child(btn)
		y += 150.0
	var hint := PopupStyle.line(ov, Loc.t("더 많은 배경은 나의 정원의 스타일에서 살 수 있어요"), y + 4.0, 24, Palette.INK)
	hint.size.y = 40


## Orders: three open requests. Each is done the moment the yard shows it; the reward is taken with the button.
func _show_orders() -> void:
	var rows := meta.yard_orders()
	var dl := meta.yard_daily()
	var n := rows.size() + 1
	var h := PopupStyle.height_for(124.0 + 124.0 * float(n) + 40.0)
	var ov := _popup(Loc.t("의뢰"), h)
	var y := _card_y + 124.0
	# today's order first, then the ladder
	var all: Array = [{"order": dl["order"], "have": dl["have"], "need": dl["need"], "done": bool(dl["done"]) and not bool(dl["claimed"]), "missing": "", "daily": true, "claimed": dl["claimed"]}]
	all.append_array(rows)
	for r in all:
		var o: Dictionary = r["order"]
		var is_daily := bool(r.get("daily", false))
		_row_panel(ov, y, 110.0)
		var title := Yard.order_text(o)
		if is_daily:
			title = Loc.t("오늘의 의뢰: %s") % title
		var nm := UIKit.label(title, 28, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		nm.position = Vector2(124, y + 8)
		nm.size = Vector2(350, 44)
		UIKit.fit(nm, 18)
		ov.add_child(nm)
		var sub := ""
		if str(r["missing"]) != "":
			var it := Yard.item(str(r["missing"]))
			sub = Loc.t("필요: %s (코인 %d)") % [Loc.t(str(it["name"])), int(it["price"])]
		else:
			sub = Loc.t("%d/%d   코인 +%d") % [int(r["have"]), int(r["need"]), int(o.get("coins", 0))]
			if int(o.get("seeds", 0)) > 0:
				sub += Loc.t("  씨앗 +%d") % int(o["seeds"])
			if int(o.get("hints", 0)) > 0:
				sub += Loc.t("  힌트 +%d") % int(o["hints"])
		var rew := UIKit.label(sub, 22, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		rew.position = Vector2(124, y + 58)
		rew.size = Vector2(350, 34)
		UIKit.fit(rew, 16)
		ov.add_child(rew)
		var oid := int(o["id"])
		var taken := is_daily and bool(r["claimed"])
		var btn := UIKit.button(Loc.t("완료") if taken else Loc.t("받기"), Vector2(116, 70), Palette.ACCENT, Palette.INK, 26)
		btn.name = "Order_%d" % oid
		btn.position = Vector2(482, y + 20)
		btn.set_meta("axis", "row")
		btn.disabled = taken or not bool(r["done"])
		btn.pressed.connect(func():
			var res := meta.yard_claim_daily() if is_daily else meta.yard_claim_order(oid)
			if res["ok"]:
				audio.play("bloom")
				_refresh()
				_show_orders())
		ov.add_child(btn)
		y += 124.0
	if rows.is_empty():
		var done := PopupStyle.line(ov, Loc.t("의뢰를 모두 마쳤어요"), y, 28, Palette.INK)
		done.size.y = 50


func _show_milestones() -> void:
	var h := PopupStyle.height_for(124.0 + 124.0 * float(Yard.MILESTONES.size()) + 40.0)
	var ov := _popup(Loc.t("아늑함 보상"), h)
	var y := _card_y + 124.0
	var best := Yard.best_cozy(meta.yard())
	var head := PopupStyle.line(ov, Loc.t("가장 아늑한 뜰 %d") % best, y - 4.0, 28, Palette.INK)
	head.size.y = 44
	y += 44.0
	for m in Yard.MILESTONES:
		_row_panel(ov, y, 110.0)
		var nm := UIKit.label(Loc.t("아늑함 %d") % int(m["id"]), 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		nm.position = Vector2(124, y + 10)
		nm.size = Vector2(330, 44)
		ov.add_child(nm)
		var extra := Loc.t("  힌트 +%d") % int(m["hints"]) if int(m["hints"]) > 0 else ""
		var rew := UIKit.label(Loc.t("코인 +%d  씨앗 +%d%s") % [int(m["coins"]), int(m["seeds"]), extra], 22, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		rew.position = Vector2(124, y + 58)
		rew.size = Vector2(330, 34)
		UIKit.fit(rew, 18)
		ov.add_child(rew)
		var mid := int(m["id"])
		var done: bool = (meta.yard()["claimed"] as Array).has(mid)
		var btn := UIKit.button(Loc.t("완료") if done else Loc.t("받기"), Vector2(116, 70), Palette.ACCENT, Palette.INK, 26)
		btn.name = "Mile_%d" % mid
		btn.position = Vector2(482, y + 20)
		btn.set_meta("axis", "row")
		btn.disabled = done or not Yard.milestone_ready(meta.yard(), m)
		btn.pressed.connect(func():
			if meta.yard_claim_milestone(mid)["ok"]:
				audio.play("bloom")
				_refresh()
				_show_milestones())
		ov.add_child(btn)
		y += 124.0


## Tray card picture: the piece scaled to fit a 96 px high box.
class _Icon:
	extends Control
	var id := ""

	func _draw() -> void:
		var sz := YardArt.size_of(id)
		var k := minf(size.y / sz.y, (size.x - 20.0) / sz.x)
		var ink := Ink.new(self)
		YardArt.draw(ink, id, Vector2(size.x * 0.5, size.y - 4.0), 0.0, true, k)
		ink.flush()


## Backdrop photo (cover fit) for the bought plots.
class _Photo:
	extends Node2D
	var tex: Texture2D

	func _ready() -> void:
		var d := Layout.of(get_viewport())
		position = Vector2(-float(d["ox"]), 0)
		z_index = -10
		set_meta("vw", float(d["w"]))
		set_meta("vh", float(d["h"]))

	func _draw() -> void:
		var sz := Vector2(float(get_meta("vw", 720.0)), float(get_meta("vh", 1280.0)))
		draw_texture_rect(tex, GardenShowcase.cover_rect(Vector2(tex.get_width(), tex.get_height()), sz), false)


## The yard: draws the layout back-to-front and moves pieces by dragging.
class _Field:
	extends Control
	var screen: YardScreen
	var _drag := -1
	var _grab := Vector2.ZERO

	func _draw() -> void:
		if screen == null or screen.meta == null:
			return
		var l := screen.layout()
		var order: Array[int] = []
		for i in l.size():
			order.append(i)
		order.sort_custom(func(a: int, b: int) -> bool: return float(l[a]["y"]) < float(l[b]["y"]))
		var frame := []
		var ink := Ink.new(self)
		for i in order:
			var e: Dictionary = l[i]
			var id := str(e["id"])
			var at := Vector2(float(e["x"]) * size.x, float(e["y"]) * size.y)
			var rot := screen.shown_rot(i, e)
			var sc := screen.piece_scale(i, e)
			var picked := i == screen._selected
			if picked:
				YardArt._ellipse(ink, at + Vector2(0, -2), YardArt.size_of(id).x * 0.5 * sc, 16.0 * sc, Color(1, 0.95, 0.6, 0.8))
			var lift := 6.0 if picked and _drag == i else 0.0
			if lift > 0.0:
				YardArt._ellipse(ink, at, YardArt.size_of(id).x * 0.42 * sc, 9.0 * sc, Color(0, 0, 0, 0.28))
			YardArt.draw(ink, id, at + Vector2(0, -lift), screen._t, true, sc, rot)
			if picked:
				frame = [id, at + Vector2(0, -lift), rot, sc]
		ink.flush()
		if screen._store_hover:
			var band := Rect2(0, size.y - 76.0, size.x, 76.0)
			draw_rect(band, Color(0.35, 0.22, 0.1, 0.72))
			draw_string(UIKit.font(), Vector2(0, size.y - 26.0), Loc.t("여기에 놓으면 보관함으로"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, Color("FFF8E6"))
		if not frame.is_empty():
			_draw_frame(frame[0], frame[1], frame[2], frame[3])
		if l.is_empty() and not screen._view_mode:
			var f := UIKit.font()
			draw_string(f, Vector2(0, size.y * 0.5), Loc.t("아래에서 아이템을 골라 놓아 보세요"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, Color("FFF8E6"))

	## Dashed frame with corner handles around the picked piece (follows its tilt).
	func _draw_frame(id: String, at: Vector2, rot: float, sc: float = 1.0) -> void:
		var c := YardArt.box_corners(id, at, rot, 8.0, sc)
		var a := 0.75 + (0.0 if screen.meta.profile.reduced_effects else 0.25 * sin(screen._t * 5.0))
		for k in 4:
			draw_line(c[k], c[(k + 1) % 4], Color(0.25, 0.15, 0.08, 0.55), 6.0)
			draw_dashed_line(c[k], c[(k + 1) % 4], Color(1, 1, 1, a), 3.5, 12.0)
		for p in c:
			draw_circle(p, 8.0, Color(1, 1, 1, 0.95))
			draw_arc(p, 8.0, 0.0, TAU, 16, Color("A86F3E"), 2.5)


	func cancel_drag() -> void:
		if _drag >= 0:
			screen.drop(_drag)
		_drag = -1


	func _gui_input(event: InputEvent) -> void:
		if screen == null:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_drag = screen.pick(event.position)
				screen._selected = _drag
				if _drag >= 0:
					var e: Dictionary = screen.layout()[_drag]
					_grab = Vector2(float(e["x"]) * size.x, float(e["y"]) * size.y) - event.position
				screen._update_tools()
				queue_redraw()
			else:
				if _drag >= 0:
					if screen._store_hover and not screen._twist_active:
						screen.store(_drag)
					else:
						screen.drop(_drag)
				screen._store_hover = false
				_drag = -1
				queue_redraw()
		elif event is InputEventMouseMotion and _drag >= 0 and not screen._twist_active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			# below the field = over the storage: letting go there puts the piece away
			screen._store_hover = event.position.y > size.y + 8.0
			if not screen._store_hover:
				screen.drag_to(_drag, event.position + _grab)
			queue_redraw()
