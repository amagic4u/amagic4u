class_name GardenScreen
extends Control
## 3x4 flower bed. Tap an empty bed to plant a seed, tap mature flowers to select three of the same level and merge.

signal closed

const COLS := 3
const BED := 200.0
const GAP := 20.0
const ORIGIN := Vector2(40, 250)

var meta: MetaService
var audio: GameAudio
var mascot: Mascot
var _selected: Array[int] = []
var _book: FlowerBook
var _t := 0.0
var _coins_label: Label
var _seeds_label: Label
var _merge_btn: Button
var _boost_btn: Button
var _on_boost_request: Callable   # () -> void, set by Main (shows the rewarded ad)
var _boost_allowed: Callable      # () -> bool, true when the ad policy and provider allow an offer
var _grid: Node2D
var _lay: Dictionary = {}
var _top := 0.0
var _by := 0.0
var _dy := 0.0   # grid shift
var _bed := BED  # plot size, shrunk on short screens so 4 rows fit between the header and the buttons
var _gx := 40.0  # grid left edge


func start(p_meta: MetaService, p_audio: GameAudio) -> void:
	meta = p_meta
	audio = p_audio
	theme = UIKit.make_theme()
	_lay = Layout.apply(self)
	_top = _lay["top"]
	_by = float(_lay["h"]) - Layout.MIN_H - float(_lay["bottom"])
	# rows must fit between the header band (bottom = 206 + top) and the button row (top = 1130 + _by)
	var grid_top := 222.0 + _top
	var grid_bottom := 1130.0 + _by - 16.0
	_bed = clampf((grid_bottom - grid_top - 3.0 * GAP) / 4.0, 120.0, BED)
	var grid_h := 4.0 * _bed + 3.0 * GAP
	var spare := maxf(0.0, grid_bottom - grid_top - grid_h)
	_dy = grid_top - ORIGIN.y + spare * 0.5
	_gx = (720.0 - (3.0 * _bed + 2.0 * GAP)) * 0.5
	add_child(Backdrop.new())
	var band := SignPanel.new()
	band.position = Vector2(14, 12 + _top)
	band.size = Vector2(692, 194)
	band.frame = 10.0
	band.radius = 34.0
	add_child(band)
	var back := UIKit.button("‹", Vector2(88, 88), Palette.PAPER, Palette.INK, 44)
	back.position = Vector2(30, 30 + _top)
	back.pressed.connect(func():
		closed.emit())
	add_child(back)
	var book := UIKit.button("도감", Vector2(104, 88), Palette.PAPER, Palette.INK, 28)
	book.position = Vector2(590, 30 + _top)
	book.pressed.connect(_show_book)
	add_child(book)
	var title := UIKit.label("나의 정원", 44, Palette.INK)
	title.position = Vector2(140, 30 + _top)
	title.size = Vector2(440, 70)
	add_child(title)
	_coins_label = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_coins_label.position = Vector2(70, 120 + _top)
	var gci := UIKit.icon("coin", 40.0)
	if gci != null:
		gci.position = Vector2(66, 126 + _top)
		add_child(gci)
		_coins_label.position.x = 112
	_coins_label.size = Vector2(300, 50)
	add_child(_coins_label)
	_seeds_label = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_seeds_label.position = Vector2(350, 120 + _top)
	_seeds_label.size = Vector2(300, 50)
	var gsi := UIKit.icon("seed", 40.0)
	if gsi != null:
		gsi.position = Vector2(612, 126 + _top)
		add_child(gsi)
		_seeds_label.position.x = 306
	add_child(_seeds_label)

	_grid = _Grid.new()
	_grid.owner_screen = self
	add_child(_grid)

	_merge_btn = UIKit.button("합치기 (같은 꽃 3개)", Vector2(360, 96), Palette.ACCENT, Palette.INK, 32)
	_merge_btn.position = Vector2(40, 1130 + _by)
	_merge_btn.pressed.connect(_on_merge)
	add_child(_merge_btn)
	_boost_btn = UIKit.ad_button("성장 가속", Vector2(224, 96), Palette.PAPER, 26)
	_boost_btn.position = Vector2(405, 1130 + _by)
	_boost_btn.pressed.connect(_on_boost)
	add_child(_boost_btn)
	mascot = Mascot.new()
	mascot.position = Vector2(655, 1200 + _by)
	mascot.scale = Vector2(0.8, 0.8)
	mascot.bubble_above = true
	mascot.z_index = 5
	add_child(mascot)
	_hint_for_state()
	_refresh()


func set_boost_handler(cb: Callable, allowed: Callable) -> void:
	_on_boost_request = cb
	_boost_allowed = allowed
	_refresh()


## Called by Main after the ad was watched and the slot was boosted.
func on_boost_done() -> void:
	audio.play("bloom")
	mascot.react(Mascot.Mood.CHEER, "쑥쑥 자랐어요!", 2.0)
	_refresh()


func handle_back() -> bool:
	if _book != null:
		_book.closed.emit()
		return true
	closed.emit()
	return true


func _process(delta: float) -> void:
	_t += delta
	_grid.queue_redraw()
	_refresh_timers()


func slot_rect(i: int) -> Rect2:
	return Rect2(Vector2(_gx, ORIGIN.y + _dy) + Vector2((i % COLS) * (_bed + GAP), (i / COLS) * (_bed + GAP)), Vector2(_bed, _bed))


func _input(event: InputEvent) -> void:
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
			mascot.react(Mascot.Mood.HAPPY, "무럭무럭 자라요!", 1.6)
		else:
			audio.play("reject")
			mascot.react(Mascot.Mood.OOPS, "씨앗이 없어요. 퍼즐을 풀어 봐요!", 2.0)
	elif g.is_mature(i, now):
		if _selected.has(i):
			_selected.erase(i)
		elif int(g.slots[i]["level"]) >= GardenState.MAX_LEVEL:
			mascot.react(Mascot.Mood.CHEER, "최고 단계예요!", 1.6)
		else:
			var need := GardenState.merge_need(int(g.slots[i]["level"]))
			if _selected.size() >= need or (not _selected.is_empty() and g.slots[_selected[0]]["level"] != g.slots[i]["level"]):
				_selected.clear()
			_selected.append(i)
		audio.play("button")
	else:
		mascot.react(Mascot.Mood.IDLE, "아직 자라는 중이에요", 1.4)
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
			mascot.react(Mascot.Mood.OOPS, "같은 꽃이 %d개 필요해요" % _selected_need(), 1.8)
			return
		_selected.clear()
		for i in found:
			_selected.append(i)
	if meta.merge(_selected.duplicate()):
		audio.play("bloom")
		audio.haptic(30)
		var br: Dictionary = meta.last_book_reward
		if int(br["level"]) > 0:
			audio.play("win")
			mascot.react(Mascot.Mood.CHEER, "도감에 Lv%d 추가! 코인 +%d" % [br["level"], br["coins"]], 3.0)
		else:
			mascot.react(Mascot.Mood.CHEER, "더 큰 꽃이 피었어요!", 2.0)
	_selected.clear()
	_refresh()


func _show_book() -> void:
	if _book != null:
		return
	_book = FlowerBook.new()
	_book.setup(meta, float(_lay["h"]), _lay)
	_book.closed.connect(func():
		_book.queue_free()
		_book = null)
	add_child(_book)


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
		mascot.react(Mascot.Mood.HAPPY, "빈 화단을 눌러 씨앗을 심어요!", 5.0)
	else:
		mascot.react(Mascot.Mood.IDLE, "", 0.1)


func _refresh() -> void:
	_coins_label.text = "코인 %d" % meta.profile.coins
	_seeds_label.text = "씨앗 %d" % meta.profile.seeds
	_merge_btn.text = "합치기 (같은 꽃 %d개)" % _selected_need()
	var can_merge := (not _selected.is_empty() and _selected.size() == _selected_need()) or not meta.profile.garden.find_merge(meta.now()).is_empty()
	_merge_btn.disabled = not can_merge
	_boost_btn.visible = _on_boost_request.is_valid() and _boost_allowed.is_valid() and _boost_allowed.call() and growing_slot() >= 0
	_grid.queue_redraw()


func _refresh_timers() -> void:
	if Engine.get_process_frames() % 30 == 0:
		_refresh()


class _Grid:
	extends Node2D
	var owner_screen: GardenScreen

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
				draw_texture_rect(plot, r, false)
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
			var growth := 1.0 if mature else clampf(1.0 - g.remaining(i, now) / GardenState.GROW_SECONDS, 0.0, 0.95)
			FlowerArt.draw(self, c + Vector2(0, 14), r.size.x * 0.6, int(slot["level"]), growth, s._t)
			if mature:
				var lvl := UIKit.font()
				var pos := r.position + Vector2(0, r.size.y - 9)
				draw_string_outline(lvl, pos, "Lv%d" % int(slot["level"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, 6, Color("3B2614"))
				draw_string(lvl, pos, "Lv%d" % int(slot["level"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, Color.WHITE)
			else:
				var secs := int(ceil(g.remaining(i, now)))
				var tpos := r.position + Vector2(0, r.size.y - 9)
				draw_string_outline(UIKit.font(), tpos, "%d:%02d" % [secs / 60, secs % 60], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, 6, Color("3B2614"))
				draw_string(UIKit.font(), tpos, "%d:%02d" % [secs / 60, secs % 60], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color.WHITE)
			if s._selected.has(i):
				var ring := PackedVector2Array()
				for k in 25:
					var a := TAU * k / 24.0
					ring.append(c + Vector2(cos(a), sin(a)) * (r.size.x * 0.47))
				draw_polyline(ring, Color.WHITE, 5.0, true)
