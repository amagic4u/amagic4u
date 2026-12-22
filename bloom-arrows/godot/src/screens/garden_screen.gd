class_name GardenScreen
extends Control
## 3x4 flower bed. Tap an empty bed to plant a seed, tap mature flowers to select three of the same level and merge.

signal closed
signal yard_requested
signal secret_requested(kind: int)

const COLS := 3
const BED := 176.0   # leaves a free strip above the buttons for the mascot bubble
const GAP := 20.0
const BTN_W := 300.0                       # merge + boost buttons: one right-aligned column
const BOOST_W := 200.0
const BOOST_H := 64.0
const BTN_TOP := 1026.0                    # top of the merge button; boost sits under it, the gardener stands to the left
const ORIGIN := Vector2(40, 250)

var meta: MetaService
var audio: GameAudio
var mascot: Mascot
var _selected: Array[int] = []
var _book: FlowerBook
var _book_dot: Control   # a flower-book milestone is waiting
var _t := 0.0
var _coins_label: Label
var _seeds_label: Label
var _seed_icon_x := 252.0
var _merge_btn: Button
var _boost_btn: Button
var _boost_face: _BoostFace
var _on_boost_request: Callable   # () -> void, set by Main (shows the rewarded ad)
var _boost_state: Callable        # () -> Dictionary {state: AdPolicy.Status, left: seconds} from the ad gate
var _tick := 0.0
var _grid: Node2D
var _lay: Dictionary = {}
var _top := 0.0
var _by := 0.0
var _dy := 0.0   # grid shift
var _bed := BED  # plot size, shrunk on short screens so 4 rows fit between the header and the buttons
var _gx := 40.0  # grid left edge
var _backdrop: Node
var _header: GardenHeader
var _shop: CosmeticShop
var _secret: SecretPanel
var _secret_btn: SecretButton
var _secret_dot: Control
var _ambient: Node2D
var bed_tint := Color.WHITE   # cosmetic: tint of the painted planters
var _fx: Fx
var _anim: Dictionary = {}     # slot -> {kind: "bloom"/"plant"/"mature", t: seconds (negative = waiting), gold: bool}
var _ghosts: Array = []        # merged flowers flying into the result slot: {from, to, level, variant, t}
var _prev_mature: Dictionary = {}   # slot -> was it mature last frame (to spot the ripening moment)


func start(p_meta: MetaService, p_audio: GameAudio) -> void:
	meta = p_meta
	audio = p_audio
	theme = UIKit.make_theme()
	_lay = Layout.apply(self)
	_top = _lay["top"]
	_by = float(_lay["h"]) - Layout.MIN_H - float(_lay["bottom"])
	# rows must fit between the header band (bottom = 206 + top) and the right-aligned button stack (top = BTN_TOP + _by)
	var grid_top := 208.0 + _top
	var grid_bottom := BTN_TOP + _by - 16.0
	_bed = clampf((grid_bottom - grid_top - 3.0 * GAP) / 4.0, 120.0, BED)
	var grid_h := 4.0 * _bed + 3.0 * GAP
	var spare := maxf(0.0, grid_bottom - grid_top - grid_h)
	_dy = grid_top - ORIGIN.y + spare * 0.3   # bias upward: the strip above the button row hosts the bubble
	_gx = (720.0 - (3.0 * _bed + 2.0 * GAP)) * 0.5
	_backdrop = Backdrop.new()
	add_child(_backdrop)
	# header in the same style as the home screen: round buttons + cream resource pill, wooden title plank
	var res_box := StyleBoxFlat.new()
	res_box.bg_color = Color(Color("FBF3DF"), 0.94)
	res_box.border_color = Color("A86F3E")
	res_box.set_border_width_all(6)
	res_box.set_corner_radius_all(38)
	res_box.anti_aliasing = true
	res_box.shadow_color = Color(0, 0, 0, 0.18)
	res_box.shadow_size = 6
	res_box.shadow_offset = Vector2(0, 3)
	var pill := Panel.new()
	pill.add_theme_stylebox_override("panel", res_box)
	pill.position = Vector2(20, 112 + _top)
	pill.size = Vector2(416, 76)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pill)
	_header = GardenHeader.new().setup(_top, Loc.t("나의 정원"), "", func(): closed.emit(), _show_book, 76.0)
	add_child(_header)
	_header.right.tooltip_text = Loc.t("도감")
	Glyph.attach(_header.right, Glyph.Kind.BOOK)
	_book_dot = NotifyDot.attach(_header.right)
	_book_dot.name = "BookDot"
	var row_y := 112.0 + _top
	_coins_label = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_coins_label.position = Vector2(90, row_y)
	_coins_label.size = Vector2(_seed_icon_x - 90.0 - 6.0, 76)
	var gci := UIKit.icon("coin", 46.0)
	if gci != null:
		gci.position = Vector2(34, row_y + 15)
		add_child(gci)
	add_child(_coins_label)
	_seeds_label = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_seeds_label.position = Vector2(_seed_icon_x + 50.0, row_y)
	_seeds_label.size = Vector2(436.0 - 14.0 - _seeds_label.position.x, 76)
	var gsi := UIKit.icon("seed", 46.0)
	if gsi != null:
		gsi.position = Vector2(_seed_icon_x, row_y + 15)
		add_child(gsi)
	add_child(_seeds_label)
	var shop_btn := UIKit.button("", Vector2(76, 76), Palette.PAPER, Palette.INK, 28)
	shop_btn.name = "ShopButton"
	shop_btn.tooltip_text = Loc.t("내 뜰")
	Glyph.attach(shop_btn, Glyph.Kind.HOUSE)
	shop_btn.position = Vector2(720.0 - 20.0 - 2.0 * 76.0 - 12.0, row_y)
	shop_btn.pressed.connect(func(): yard_requested.emit())
	add_child(shop_btn)
	var style_btn := UIKit.button("", Vector2(76, 76), Palette.PAPER, Palette.INK, 28)
	style_btn.name = "StyleButton"
	style_btn.tooltip_text = Loc.t("스타일")
	Glyph.attach(style_btn, Glyph.Kind.PALETTE)
	style_btn.position = Vector2(720.0 - 20.0 - 76.0, row_y)
	style_btn.pressed.connect(_show_shop)
	add_child(style_btn)
	if meta.yard_gift_ready():   # a visitor gift is waiting in the yard
		NotifyDot.attach(shop_btn).name = "YardDot"

	_grid = _Grid.new()
	_grid.owner_screen = self
	add_child(_grid)
	_ambient = _Ambient.new()
	_ambient.owner_screen = self
	_ambient.z_index = 3
	add_child(_ambient)
	_fx = Fx.new()
	add_child(_fx)
	_fx.z_index = 4

	_merge_btn = UIKit.button("", Vector2(76, 76), Palette.ACCENT, Palette.INK, 30)   # an icon: two flowers into one
	_merge_btn.name = "MergeButton"
	Glyph.attach(_merge_btn, Glyph.Kind.MERGE)
	_merge_btn.position = Vector2(720.0 - Metrics.EDGE - 76.0, BTN_TOP + _by + 6.0)
	_merge_btn.pressed.connect(_on_merge)
	add_child(_merge_btn)
	_boost_btn = UIKit.button("", Vector2(BOOST_W, BOOST_H), Palette.PAPER, Palette.INK, 28)   # a wide pill: TV + big "x2" + a small line
	_boost_btn.name = "BoostButton"
	_boost_btn.position = Vector2(720.0 - Metrics.EDGE - BOOST_W, BTN_TOP + 88.0 + Metrics.GAP_S + _by)
	_boost_btn.pressed.connect(_on_boost)
	add_child(_boost_btn)
	_boost_face = _BoostFace.new()
	_boost_face.name = "BoostFace"
	_boost_face.size = _boost_btn.size
	_boost_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boost_btn.add_child(_boost_face)
	_secret_btn = SecretButton.new()   # garden completion; opens the secret puzzle panel
	_secret_btn.name = "SecretButton"
	_secret_btn.position = Vector2(226, BTN_TOP + _by + 6.0)
	_secret_btn.setup(Vector2(_merge_btn.position.x - 12.0 - 226.0, 76))
	_secret_btn.pressed.connect(_show_secret)
	add_child(_secret_btn)
	_secret_dot = NotifyDot.attach(_secret_btn)
	mascot = Mascot.new()
	mascot.position = Vector2(120, 1181 + _by)   # feet stay put while she grows to the in-game size
	mascot.scale = Vector2(1.45, 1.45)   # same size as in the puzzle screen
	mascot.bubble_above = true
	mascot.z_index = 5
	mascot.water_provider = _water_offset
	add_child(mascot)
	apply_cosmetics()
	_hint_for_state()
	_refresh()


func set_boost_handler(cb: Callable, state: Callable) -> void:
	_on_boost_request = cb
	_boost_state = state
	_refresh()


## Called by Main after the ad was watched and the slot was boosted.
func on_boost_done() -> void:
	audio.play("bloom")
	mascot.react(Mascot.Mood.CHEER, Loc.t("2배로 쑥쑥 자라요!"), 2.0)
	_refresh()


func handle_back() -> bool:
	if _secret != null:
		_secret.closed.emit()
		return true
	if _shop != null:
		_shop.closed.emit()
		return true
	if _book != null:
		return _book.back()
	closed.emit()
	return true


func _process(delta: float) -> void:
	if not EffectsPref.reduced:   # reduced effects: flowers stop swaying, the ticking refresh below still redraws
		_t += delta
		_grid.queue_redraw()
		_ambient.queue_redraw()
	if not _anim.is_empty() or not _ghosts.is_empty():
		_step_anim(delta)
		_grid.queue_redraw()
	_refresh_timers(delta)
	_watch_ripening()


func slot_rect(i: int) -> Rect2:
	return Rect2(Vector2(_gx, ORIGIN.y + _dy) + Vector2((i % COLS) * (_bed + GAP), (i / COLS) * (_bed + GAP)), Vector2(_bed, _bed))


func _input(event: InputEvent) -> void:
	if _shop != null or _book != null or _secret != null:   # a popup is open: its taps never reach the beds behind it
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in GardenState.SLOTS:
			if slot_rect(i).has_point(event.position - position):
				_tap(i)
				return


func _tap(i: int) -> void:
	var g := meta.profile.garden
	var now := meta.now()
	if g.is_empty_slot(i):
		if meta.plant(i):
			audio.play("pop")
			audio.haptic(15)
			_start_plant(i)
			mascot.react(Mascot.Mood.HAPPY, Loc.t("무럭무럭 자라요!"), 1.6)
		else:
			audio.play("reject")
			mascot.react(Mascot.Mood.OOPS, Loc.t("씨앗이 없어요. 퍼즐을 풀어 봐요!"), 2.0)
	elif g.is_mature(i, now):
		if _selected.has(i):
			_selected.erase(i)
		elif int(g.slots[i]["level"]) >= GardenState.MAX_LEVEL:
			mascot.react(Mascot.Mood.CHEER, Loc.t("최고 단계예요!"), 1.6)
		else:
			var need := GardenState.merge_need(int(g.slots[i]["level"]))
			if _selected.size() >= need or (not _selected.is_empty() and g.slots[_selected[0]]["level"] != g.slots[i]["level"]):
				_selected.clear()
			_selected.append(i)
		audio.play("button")
	elif meta.water(i):
		audio.play("pop")
		audio.haptic(10)
		mascot.react(Mascot.Mood.HAPPY, Loc.t("물을 줬어요! 쑥쑥 자라요"), 1.6)
	else:
		mascot.react(Mascot.Mood.IDLE, Loc.t("아직 자라는 중이에요"), 1.4)
	_refresh()


func _selected_need() -> int:
	if _selected.is_empty():
		var found := meta.profile.garden.find_merge(meta.now())
		if found.is_empty():
			return 3
		return found.size()
	return GardenState.merge_need(int(meta.profile.garden.slots[_selected[0]]["level"]))


func _on_merge() -> void:
	if _selected.size() != _selected_need() or _selected.is_empty():
		var found := meta.profile.garden.find_merge(meta.now())
		if found.is_empty():
			mascot.react(Mascot.Mood.OOPS, Loc.t("같은 꽃이 %d개 필요해요") % _selected_need(), 1.8)
			return
		_selected.clear()
		for i in found:
			_selected.append(i)
	var before := _snapshot(_selected)
	if meta.merge(_selected.duplicate()):
		audio.play("bloom")
		audio.haptic(30)
		var br: Dictionary = meta.last_book_reward
		_start_bloom(before, int(br["level"]) > 0)
		if int(br["level"]) > 0:
			audio.play("win")
			mascot.react(Mascot.Mood.CHEER, Loc.t("도감에 Lv%d 추가! 코인 +%d") % [br["level"], br["coins"]], 3.0)
		elif int(meta.last_variant["level"]) > 0:
			audio.play("win")
			if bool(meta.last_variant["new"]):
				mascot.react(Mascot.Mood.CHEER, Loc.t("변종 발견! 코인 +%d") % int(meta.last_variant["coins"]), 3.0)
			else:
				mascot.react(Mascot.Mood.CHEER, Loc.t("또 변종이에요!"), 2.0)
		else:
			mascot.react(Mascot.Mood.CHEER, Loc.t("더 큰 꽃이 피었어요!"), 2.0)
		var names: Array[String] = []
		for id in meta.pop_new_badges():
			names.append(Loc.t(str(Achievements.entry(id)[1])))
		if not names.is_empty():
			mascot.react(Mascot.Mood.CHEER, Loc.t("배지 획득! %s") % ", ".join(names), 3.0)
	_selected.clear()
	_refresh()


## Level and variant of each selected flower, taken before the merge changes the garden.
func _snapshot(idx: Array) -> Array:
	var out: Array = []
	for i in idx:
		var sl: Variant = meta.profile.garden.slots[i]
		if sl != null:
			out.append({"slot": int(i), "level": int(sl["level"]), "variant": int(sl.get("variant", 0))})
	return out


## Merge: the merged flowers fly into the first slot, then the new flower pops open there with a ring and petals.
func _start_bloom(before: Array, new_book: bool) -> void:
	if before.is_empty():
		return
	var reduced := EffectsPref.reduced
	var result: int = int(before[0]["slot"])
	var sl: Variant = meta.profile.garden.slots[result]
	if sl == null:
		return
	var level := int(sl["level"])
	var variant := int(sl.get("variant", 0))
	var gold := BloomFx.is_gold(level, variant, new_book)
	_ghosts.clear()
	if not reduced:
		for k in range(1, before.size()):
			_ghosts.append({"from": slot_rect(int(before[k]["slot"])).get_center(), "to": slot_rect(result).get_center(),
				"level": int(before[k]["level"]), "variant": int(before[k]["variant"]), "t": 0.0})
	_anim[result] = {"kind": "bloom", "t": 0.0 if reduced else -BloomFx.SUCK, "gold": gold, "level": level, "fired": false}
	_grid.queue_redraw()


func _start_plant(i: int) -> void:
	_anim[i] = {"kind": "plant", "t": 0.0, "gold": false, "level": 1, "fired": false}
	if not EffectsPref.reduced:
		_fx.reduced = false
		_fx.burst(slot_rect(i).get_center() + Vector2(0, 30), Color("8F6E4A"), 4, 150.0, 2)
		_fx.burst(slot_rect(i).get_center() + Vector2(0, 20), Color("57B86A"), 3, 130.0, 0)


## Spots a growing flower turning mature and rings it once.
## Where the gardener goes to water, relative to where she stands now: in front of (and a little right of) the nearest growing
## flower, so the water falls on it (she faces left). A ripe flower will do when nothing grows; ZERO when the garden is empty.
func _water_offset() -> Vector2:
	var g := meta.profile.garden
	var now := meta.now()
	var feet := mascot.position + Vector2(0.0, 74.0 * mascot.scale.y)
	var best := -1
	var best_key := INF
	for i in GardenState.SLOTS:
		if g.slots[i] == null:
			continue
		var d := slot_rect(i).get_center().distance_to(feet)
		var key := d + (0.0 if not g.is_mature(i, now) else 5000.0)   # growing flowers first, then the nearest
		if key < best_key:
			best_key = key
			best = i
	if best < 0:
		return Vector2.ZERO
	var c := slot_rect(best).get_center()
	var stand := Vector2(clampf(c.x + 70.0, 60.0, 660.0), c.y + 110.0)
	var off := stand - feet
	return off if off.length() > 40.0 else Vector2.ZERO


func _watch_ripening() -> void:
	var g := meta.profile.garden
	var now := meta.now()
	for i in GardenState.SLOTS:
		if g.slots[i] == null:
			_prev_mature.erase(i)
			continue
		var m := g.is_mature(i, now)
		if _prev_mature.has(i) and not bool(_prev_mature[i]) and m and not _anim.has(i):
			_anim[i] = {"kind": "mature", "t": 0.0, "gold": false, "level": int(g.slots[i]["level"]), "fired": false}
			if not EffectsPref.reduced:
				_fx.ring(slot_rect(i).get_center(), Color(1.0, 0.95, 0.6), 20.0, r_of(i), 0.4)
				_fx.burst(slot_rect(i).get_center(), Color(1.0, 0.95, 0.6), 4, 170.0, 3)
		_prev_mature[i] = m


func r_of(i: int) -> float:
	return slot_rect(i).size.x * 0.5


func _step_anim(delta: float) -> void:
	var reduced := EffectsPref.reduced
	for q in _ghosts:
		q["t"] += delta / BloomFx.SUCK
	_ghosts = _ghosts.filter(func(q): return q["t"] < 1.0)
	for i in _anim.keys():
		var a: Dictionary = _anim[i]
		var before: float = a["t"]
		a["t"] = before + delta
		if a["kind"] == "bloom" and not bool(a["fired"]) and a["t"] >= 0.0:
			a["fired"] = true
			_fire_bloom(i, a)
		if a["t"] >= BloomFx.duration(a["kind"], reduced):
			_anim.erase(i)


## The burst at the moment the flower opens: white rings, petals in the flower's colour, gold on special results.
func _fire_bloom(i: int, a: Dictionary) -> void:
	if EffectsPref.reduced:
		return
	var c := slot_rect(i).get_center()
	var level: int = a["level"]
	var col := BloomFx.petal_color(level)
	_fx.reduced = false
	_fx.ring(c, Color.WHITE, 16.0, r_of(i) * 1.15, 0.4)
	_fx.ring(c, Color(1, 1, 1, 0.7), 8.0, r_of(i) * 0.8, 0.3)
	_fx.burst(c, col, BloomFx.burst_count(level), 300.0, 0)
	if a["gold"]:
		_fx.ring(c, Color("FFD35A"), 24.0, r_of(i) * 1.4, 0.55)
		_fx.burst(c, Color("FFE08A"), 8, 240.0, 3)


## Size multiplier of a slot's flower right now (1.0 when nothing animates there).
func anim_scale(i: int) -> float:
	if not _anim.has(i):
		return 1.0
	var a: Dictionary = _anim[i]
	return BloomFx.slot_scale(a["kind"], a["t"], EffectsPref.reduced)


func _show_book() -> void:
	if _book != null:
		return
	_book = FlowerBook.new()
	_book.setup(meta, float(_lay["h"]), _lay)
	_book.closed.connect(func():
		_book.queue_free()
		_book = null
		_refresh())
	add_child(_book)


func _show_shop() -> void:
	if _shop != null:
		return
	_shop = CosmeticShop.new()
	_shop.setup(meta, float(_lay["h"]), _lay)
	_shop.changed.connect(func():
		apply_cosmetics()
		_refresh())
	_shop.closed.connect(func():
		_shop.queue_free()
		_shop = null
		_refresh())
	add_child(_shop)


func _show_secret() -> void:
	if _secret != null:
		return
	_secret = SecretPanel.new()
	_secret.setup(meta, _lay, meta.secret_pick())
	_secret.play_requested.connect(func(): secret_requested.emit(_secret.kind))
	_secret.closed.connect(func():
		_secret.queue_free()
		_secret = null
		_refresh())
	add_child(_secret)
	audio.play("button")


## Applies the equipped cosmetics: backdrop, title plank, planter tint (the ambient effect reads its own setting).
func apply_cosmetics() -> void:
	var bg_name := meta.equipped_value(Cosmetics.BG)
	var tex := ArtLib.tex(bg_name) if bg_name != "" else null
	var want_photo := tex != null
	var is_photo := _backdrop is _Photo
	if want_photo != is_photo or (want_photo and (_backdrop as _Photo).tex != tex):
		_backdrop.queue_free()
		if want_photo:
			var ph := _Photo.new()
			ph.tex = tex
			_backdrop = ph
		else:
			_backdrop = Backdrop.new()
		add_child(_backdrop)
		move_child(_backdrop, 0)
	var pc := Cosmetics.plank_colors(meta.equipped_value(Cosmetics.PLANK))
	_header.set_plank(pc[0], pc[1])
	bed_tint = Color(meta.equipped_value(Cosmetics.BED))
	_ambient.visible = meta.equipped_value(Cosmetics.FX) != "" and not meta.profile.reduced_effects
	_grid.queue_redraw()


func _on_boost() -> void:
	if _on_boost_request.is_valid():
		_on_boost_request.call()


## Picks the first growing slot (used by the boost button).
func growing_slot() -> int:
	for i in GardenState.SLOTS:
		var s: Variant = meta.profile.garden.slots[i]
		if s != null and not meta.profile.garden.is_mature(i, meta.now()):
			return i
	return -1


func _hint_for_state() -> void:
	if meta.profile.seeds > 0 and meta.profile.garden.flower_count() == 0:
		mascot.react(Mascot.Mood.HAPPY, Loc.t("빈 화단을 눌러 씨앗을 심어요!"), 5.0)
	elif meta.secret_news():
		mascot.react(Mascot.Mood.CHEER, Loc.t("비밀 퍼즐이 열렸어요!"), 5.0)
	else:
		mascot.react(Mascot.Mood.IDLE, "", 0.1)


func _refresh() -> void:
	_coins_label.text = Loc.t("코인 %d") % meta.profile.coins
	_seeds_label.text = Loc.t("씨앗 %d") % meta.profile.seeds
	UIKit.fit(_coins_label)
	UIKit.fit(_seeds_label)
	_merge_btn.tooltip_text = Loc.t("합치기 (같은 꽃 %d개)") % _selected_need()
	var can_merge := (not _selected.is_empty() and _selected.size() == _selected_need()) or not meta.profile.garden.find_merge(meta.now()).is_empty()
	_merge_btn.disabled = not can_merge
	_refresh_boost()
	_secret_btn.show_status(meta.secret_summary())
	_secret_dot.visible = meta.secret_news()
	_book_dot.visible = BookRewards.claimable(meta.profile.garden, meta.profile.book_claimed) >= 0
	_grid.queue_redraw()


## The boost button is shown whenever a flower is growing and ads are possible at all; its label says what to expect:
## ready (time saved), cooling down (live countdown) or used up for today.
func _refresh_boost() -> void:
	var st := {"state": AdPolicy.Status.HIDDEN, "left": 0.0}
	if _on_boost_request.is_valid() and _boost_state.is_valid() and growing_slot() >= 0:
		st = _boost_state.call()
	var state := int(st["state"])
	_boost_btn.visible = state != AdPolicy.Status.HIDDEN
	_boost_btn.disabled = state != AdPolicy.Status.READY
	var tip := ""
	var clock := ""
	var mins := int(GardenState.BOOST_BUFF_SECONDS) / 60
	var buff := int(ceil(meta.profile.garden.buff_left(meta.now())))
	match state:
		AdPolicy.Status.READY:
			if buff > 0:
				tip = Loc.t("2배 %d:%02d\n+%d분 연장") % [buff / 60, buff % 60, mins]
				clock = "%d:%02d" % [buff / 60, buff % 60]
			else:
				tip = Loc.t("성장 2배\n%d분") % mins
				clock = Loc.t("%d분") % mins
		AdPolicy.Status.COOLDOWN:
			var left := int(ceil(float(st["left"])))
			tip = Loc.t("다시 보기\n%d:%02d") % [left / 60, left % 60]
			clock = "%d:%02d" % [left / 60, left % 60]
		AdPolicy.Status.CAP:
			tip = Loc.t("내일 다시")
			clock = tip
	_boost_btn.tooltip_text = tip.replace("\n", " ")
	_boost_btn.self_modulate = Color(1.0, 0.92, 0.55) if buff > 0 else Color.WHITE   # a running x2 glows gold
	_boost_face.set_state(clock, state == AdPolicy.Status.READY, buff > 0, state == AdPolicy.Status.COOLDOWN)


func _refresh_timers(delta: float) -> void:
	_tick += delta
	if _tick >= 0.5:
		_tick = 0.0
		_refresh()


class _Grid:
	extends Node2D
	var owner_screen: GardenScreen

	const PILL_H := 40.0
	const PILL_PX := 28

	## Translucent brown badge centred at the top inside the plot: growth time (with a clock) or the flower level.
	## Sized from the text so it never touches the plot frame, and it stays off the lower frame where it used to collide.
	func _pill(r: Rect2, text: String, clock: bool) -> void:
		var f := UIKit.font()
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PILL_PX).x
		var icon := 30.0 if clock else 0.0
		var w := minf(tw + icon + 28.0, r.size.x - 16.0)
		var box := Rect2(r.position.x + (r.size.x - w) * 0.5, r.position.y + 14.0, w, PILL_H)
		draw_style_box(UIKit.box(Color(0.23, 0.15, 0.08, 0.82), int(PILL_H * 0.5)), box)
		var tx := box.position.x + 14.0 + icon
		if clock:
			var cc := Vector2(box.position.x + 14.0 + 11.0, box.position.y + PILL_H * 0.5)
			draw_arc(cc, 10.0, 0.0, TAU, 24, Color("FFF3D6"), 2.5, true)
			draw_line(cc, cc + Vector2(0, -7), Color("FFF3D6"), 2.5, true)
			draw_line(cc, cc + Vector2(5, 3), Color("FFF3D6"), 2.5, true)
		var base := box.position.y + (PILL_H - f.get_height(PILL_PX)) * 0.5 + f.get_ascent(PILL_PX)
		draw_string(f, Vector2(tx, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, PILL_PX, Color.WHITE)

	func _draw() -> void:
		var s := owner_screen
		var g := s.meta.profile.garden
		var now := s.meta.now()
		for i in GardenState.SLOTS:
			var r := s.slot_rect(i)
			var c := r.get_center()
			var slot: Variant = g.slots[i]
			var plot := ArtLib.tex("plot_empty")
			if plot != null:   # painted planter; the green cross invites planting while seeds are in hand
				if slot == null and s.meta.profile.seeds > 0 and ArtLib.has("plot_grow"):
					plot = ArtLib.tex("plot_grow")
				elif s._selected.has(i) and ArtLib.has("plot_ready"):
					plot = ArtLib.tex("plot_ready")
				draw_texture_rect(plot, r, false, s.bed_tint)
			else:
				var soil := UIKit.box(Color("7A5C3E"), 36, Color("5C432C"), 6)
				draw_style_box(soil, r)
				draw_style_box(UIKit.box(Color("8F6E4A"), 30), Rect2(r.position + Vector2(10, 10), r.size - Vector2(20, 26)))
			if slot == null:
				if plot != null:
					continue
				draw_circle(c + Vector2(0, 6), 16.0, Color(1, 1, 1, 0.18))
				draw_line(c + Vector2(-12, 6), c + Vector2(12, 6), Color(1, 1, 1, 0.5), 5.0, true)
				draw_line(c + Vector2(0, -6), c + Vector2(0, 18), Color(1, 1, 1, 0.5), 5.0, true)
				continue
			var mature := g.is_mature(i, now)
			var growth := 1.0 if mature else clampf(1.0 - g.work_left(i, now) / GardenState.GROW_SECONDS, 0.0, 0.95)
			var variant := int(slot.get("variant", 0))
			var fs := s.anim_scale(i)
			if fs > 0.001:
				FlowerArt.draw(self, c + Vector2(0, 14), r.size.x * 0.6 * fs, int(slot["level"]), growth, s._t, variant)
			if fs < 0.001:
				continue
			if mature:
				_pill(r, (Loc.t("Lv%d 변종") if variant > 0 else "Lv%d") % int(slot["level"]), false)
			else:
				var secs := int(ceil(g.remaining(i, now)))
				_pill(r, ("%d:%02d  x2" if g.buff_left(now) > 0.0 else "%d:%02d") % [secs / 60, secs % 60], true)
			if s._selected.has(i):
				var ring := PackedVector2Array()
				for k in 25:
					var a := TAU * k / 24.0
					ring.append(c + Vector2(cos(a), sin(a)) * (r.size.x * 0.47))
				draw_polyline(ring, Color.WHITE, 5.0, true)
		for q in s._ghosts:
			var k: float = q["t"]
			var gp := BloomFx.suck_pos(q["from"], q["to"], k)
			FlowerArt.draw(self, gp + Vector2(0, 14), s._bed * 0.6 * BloomFx.suck_scale(k), int(q["level"]), 1.0, s._t, int(q["variant"]))


## Cosmetic backdrop: a painted picture cover-fitted over the whole viewport (same fit as the flower showcase).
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


## Cosmetic effect over the planters: drifting petals or blinking fireflies (a fixed 14 sprites, no particle nodes).
class _Ambient:
	extends Node2D
	var owner_screen: GardenScreen
	const N := 14

	func _draw() -> void:
		var s := owner_screen
		var kind := s.meta.equipped_value(Cosmetics.FX)
		if kind == "":
			return
		var t := s._t
		for i in N:
			var ph := float(i) * 1.618
			if kind == "petals":
				var x := fposmod(60.0 + i * 47.0 + sin(t * 0.8 + ph) * 36.0, 720.0)
				var y := fposmod(float(i) * 97.0 + t * (46.0 + 4.0 * (i % 4)), 1280.0)
				draw_circle(Vector2(x, y), 6.0 + float(i % 3), Color(1.0, 0.72, 0.8, 0.8))
			else:
				var x := 60.0 + fposmod(float(i) * 83.0 + sin(t * 0.5 + ph) * 40.0, 600.0)
				var y := 280.0 + fposmod(float(i) * 131.0 + cos(t * 0.4 + ph) * 36.0, 760.0)
				var a := 0.25 + 0.65 * (0.5 + 0.5 * sin(t * 2.2 + ph * 2.0))
				draw_circle(Vector2(x, y), 8.0, Color(1.0, 0.95, 0.55, a * 0.35))
				draw_circle(Vector2(x, y), 3.5, Color(1.0, 0.97, 0.7, a))


## The face of the boost pill: a TV (the ad), a big "x2" and one small line (minutes saved / countdown / "tomorrow").
class _BoostFace extends Control:
	var sub := ""
	var lit := true
	var active := false
	var clock := false
	var _tv: AdBadge

	func _init() -> void:
		_tv = AdBadge.new()
		_tv.size = Vector2(46, 46)
		_tv.position = Vector2(13, 6)
		add_child(_tv)

	func set_state(text: String, is_ready: bool, buff: bool, cooling: bool) -> void:
		sub = text
		lit = is_ready
		active = buff
		clock = cooling or buff
		_tv.modulate = Color.WHITE if is_ready else Color(1, 1, 1, 0.8)
		queue_redraw()

	var _t := 0.0

	func _process(delta: float) -> void:
		if lit and visible and not EffectsPref.reduced:   # only a ready button twinkles
			_t += delta
			queue_redraw()

	func _star(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 8:
			var rr := r if i % 2 == 0 else r * 0.32
			var a := TAU * float(i) / 8.0 - PI * 0.5
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var f := UIKit.font()
		var ink := Color("5A3A1E")
		var plate := StyleBoxFlat.new()   # a cream plaque with a thin gold rim so the words read on the wood in every state
		plate.bg_color = Color("FFF3D6") if lit else Color("E6DFC9")
		plate.set_corner_radius_all(18)
		plate.set_border_width_all(2)
		plate.border_color = Color("F2C766") if lit else Color("C9C1A6")
		draw_style_box(plate, Rect2(Vector2(6, 3), size - Vector2(12, 6)))
		var big := Color("F0661F") if lit else Color("9A947F")
		if active:
			big = Color("E0A010")
		var x0 := 64.0
		var w := size.x - x0 - 12.0
		var bp := Vector2(x0, 40.0)
		draw_string(f, bp + Vector2(0, 2.5), "x2", HORIZONTAL_ALIGNMENT_CENTER, w, 42, Color(ink, 0.35 if lit else 0.15))   # soft drop shadow
		draw_string_outline(f, bp, "x2", HORIZONTAL_ALIGNMENT_CENTER, w, 42, 9, ink if lit else Color("6F6A58"))
		draw_string(f, bp, "x2", HORIZONTAL_ALIGNMENT_CENTER, w, 42, big)
		if lit:   # growth sparkles
			var k := 0.8 + 0.2 * sin(_t * 4.0)
			var k2 := 0.8 + 0.2 * sin(_t * 4.0 + 2.0)
			_star(Vector2(size.x - 20.0, 16.0), 9.0 * k, Color("F2B01E"))
			_star(Vector2(x0 - 2.0, 18.0), 6.0 * k2, Color("F2B01E"))
		if sub != "":
			var px := UIKit.fit_font(sub, 19, int(w - (19.0 if clock else 0.0) - 8.0), 12)
			var tw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var total := tw + (19.0 if clock else 0.0)
			var sx := x0 + (w - total) * 0.5
			var chip := StyleBoxFlat.new()   # the small line sits on its own chip
			chip.bg_color = Color(0.36, 0.23, 0.12, 0.12)
			chip.set_corner_radius_all(10)
			draw_style_box(chip, Rect2(Vector2(sx - 6.0, 43.0), Vector2(total + 12.0, 17.0)))
			if clock:
				var cc := Vector2(sx + 6.0, 51.5)
				draw_circle(cc, 6.5, ink)
				draw_circle(cc, 5.0, Color("FFF8E6"))
				draw_line(cc, cc + Vector2(0, -3.6), ink, 1.5, true)
				draw_line(cc, cc + Vector2(3.0, 1.2), ink, 1.5, true)
				sx += 19.0
			draw_string(f, Vector2(sx, 57.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


