class_name SecretPanel
extends Control
## "비밀 정원" popup: one tab per secret puzzle, how complete the garden is and what still raises it, the five boards that
## open one after another, the next reward and the play button. Tap outside the card to close.

signal closed
signal play_requested

const CARD_H := 1008.0
const ROW_H := 50.0
const TAB := Vector2(126, 84)
const TAB_GAP := 5.0

var kind := 0
var _meta: MetaService
var _top := 0.0
var _body: Control   # everything that changes with the tab


func setup(meta: MetaService, lay: Dictionary, p_kind: int = 0) -> void:
	_meta = meta
	size = Vector2(Layout.COLUMN_W, lay["h"])
	z_index = 30
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.position = Vector2(-float(lay["ox"]), 0)
	dim.size = Vector2(lay["w"], lay["h"])
	add_child(dim)
	_top = (float(lay["h"]) - CARD_H) * 0.5
	var card := SignPanel.new()
	card.position = Vector2(PopupStyle.CARD_X, _top)
	card.size = Vector2(PopupStyle.CARD_W, CARD_H)
	card.ropes = true
	card.ribbon_y = 14.0
	card.ribbon_h = 100.0
	add_child(card)
	PopupStyle.add_title(self, Loc.t("비밀 정원"), PopupStyle.CARD_X, _top, PopupStyle.CARD_W)
	PopupStyle.dismiss_on_outside(dim, Rect2(card.position, card.size), func(): closed.emit())
	show_kind(p_kind)


func show_kind(p_kind: int) -> void:
	kind = p_kind
	_meta.secret_seen(kind)
	if _body != null:
		remove_child(_body)
		_body.queue_free()
	_body = Control.new()
	_body.size = size
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	var st := _meta.secret_status(kind)
	var y := _top + 118.0
	for k in SecretGarden.KINDS:
		var tab := _Tab.new()
		tab.name = "Tab%d" % k
		tab.setup(k, k == kind, bool(_meta.secret_status(k)["open"]))
		tab.position = Vector2(PopupStyle.center_x((TAB.x + TAB_GAP) * SecretGarden.KINDS.size() - TAB_GAP) + (TAB.x + TAB_GAP) * k, y)
		var to: int = k
		tab.pressed.connect(func():
			if to != kind:
				show_kind(to))
		_body.add_child(tab)
		if _meta.secret_news(k):
			NotifyDot.attach(tab).visible = true
	y += TAB.y + 8.0
	var head := PopupStyle.line(_body, Loc.t("정원 완성도 %d%%") % int(st["percent"]), y, 38, Palette.INK)
	head.size.y = 52
	y += 58.0
	var track := _Track.new()
	track.st = st
	track.kind = kind
	track.position = Vector2(PopupStyle.INNER_X, y)
	track.size = Vector2(PopupStyle.INNER_W, 96)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(track)
	y += 106.0
	for r in GardenProgress.rows(_meta.profile.garden, _meta.yard()):
		_row(r, y)
		y += ROW_H
	y += 14.0
	_reward(st["reward"], y)
	y += 150.0
	var note := Loc.t("정원 완성도 %d%%에 열려요") % int(st["need"])
	if st["open"]:
		note = [Loc.t("나비가 앉은 칸을 모두 지나가요"), Loc.t("빛을 넓혀 달맞이꽃을 모두 깨워요"), Loc.t("씨앗을 밟지 말고 옆 칸을 이어요"), Loc.t("나비, 씨앗, 달맞이꽃을 모두 챙겨요")][kind]
	elif st["tomorrow"]:
		note = [Loc.t("내일 새 나비 길이 열려요"), Loc.t("내일 새 달빛 정원이 열려요"), Loc.t("내일 새 씨앗 지키기가 열려요"), Loc.t("내일 새 꿈의 정원이 열려요")][kind]
	var nl := PopupStyle.line(_body, note, y, 28, Palette.INK)
	nl.size.y = 40
	y += 48.0
	var go_text: String = [Loc.t("나비 길 %d 시작"), Loc.t("달빛 정원 %d 시작"), Loc.t("씨앗 지키기 %d 시작"), Loc.t("꿈의 정원 %d 시작")][kind]
	var go := UIKit.button(go_text % int(st["number"]), Vector2(440, 92), Palette.ACCENT, Palette.INK, 34)
	go.name = "SecretGo"
	go.position = Vector2(PopupStyle.center_x(440.0), y)
	go.disabled = not st["open"]
	go.pressed.connect(func(): play_requested.emit())
	_body.add_child(go)


func _row(r: Dictionary, y: float) -> void:
	var done := int(r["have"]) >= int(r["need"])
	var nm := UIKit.label(str(r["name"]), 27, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	nm.position = Vector2(PopupStyle.INNER_X + 14.0, y)
	nm.size = Vector2(190, ROW_H)
	UIKit.fit(nm, 20)
	_body.add_child(nm)
	var b := _Bar.new()
	b.k = float(r["have"]) / float(maxi(1, int(r["need"])))
	b.position = Vector2(PopupStyle.INNER_X + 212.0, y + ROW_H * 0.5 - 8.0)
	b.size = Vector2(180, 16)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(b)
	var v := UIKit.label("%d / %d" % [int(r["have"]), int(r["need"])], 25, Palette.GOOD if done else Palette.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	v.position = Vector2(PopupStyle.INNER_X + 400.0, y)
	v.size = Vector2(108, ROW_H)
	UIKit.fit(v, 18)
	_body.add_child(v)


## What the current board gives: the decoration's picture when there is one, coins and seeds.
func _reward(rw: Dictionary, y: float) -> void:
	var box := Panel.new()
	box.position = Vector2(PopupStyle.INNER_X + 8.0, y)
	box.size = Vector2(PopupStyle.INNER_W - 16.0, 134)
	box.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.85), 28))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(box)
	var gift := str(rw["gift"])
	var pic := _Pic.new()
	pic.id = gift
	pic.kind = kind
	pic.position = Vector2(PopupStyle.INNER_X + 22.0, y + 8.0)
	pic.size = Vector2(118, 118)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(pic)
	var t := UIKit.label(Loc.t("전용 장식: %s") % Loc.t(str(Yard.item(gift)["name"])) if gift != "" else Loc.t("클리어 보상"), 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	t.position = Vector2(PopupStyle.INNER_X + 156.0, y + 22.0)
	t.size = Vector2(340, 44)
	UIKit.fit(t, 20)
	_body.add_child(t)
	var c := UIKit.label(Loc.t("코인 +%d  씨앗 +%d") % [int(rw["coins"]), int(rw["seeds"])], 26, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	c.position = Vector2(PopupStyle.INNER_X + 156.0, y + 72.0)
	c.size = Vector2(340, 40)
	UIKit.fit(c, 20)
	_body.add_child(c)


## The completion bar with the sign of the puzzle over each opening point: coloured = cleared, bright = open now, faint = still closed.
class _Track extends Control:
	var st: Dictionary
	var kind := 0

	func _draw() -> void:
		var needs: Array = SecretGarden.NEEDS[kind]
		SecretButton.bar(self, Rect2(12, 52, size.x - 24.0, 20), int(st["percent"]), needs)
		var same: bool = needs[0] == needs[-1]   # all wait at one point: the signs stand side by side over it
		var tight := not same and size.x * float(needs[1] - needs[0]) / 100.0 < 45.0   # opening points close together: smaller signs, plain numbers
		var n := int(st["number"])
		for i in needs.size():
			var x := 12.0 + (size.x - 24.0) * float(needs[i]) / 100.0
			var sx := x + (float(i) - (needs.size() - 1) * 0.5) * 46.0 if same else x
			var done := i + 1 < n
			var now := i + 1 == n and bool(st["open"])
			SecretButton.icon(self, Vector2(sx, 26), (18.0 if tight else (22.0 if same else 24.0)) if now else (14.0 if tight else 19.0), kind, 1.0 if done or now else 0.35, done)
			if same and i > 0:
				continue
			draw_string(UIKit.font(), Vector2(x - 34.0, 96), ("%d" if tight else "%d%%") % needs[i], HORIZONTAL_ALIGNMENT_CENTER, 68, 20, Palette.INK)


class _Bar extends Control:
	var k := 0.0

	func _draw() -> void:
		SecretButton.bar(self, Rect2(Vector2.ZERO, size), int(k * 100.0), [])


class _Pic extends Control:
	var id := ""
	var kind := 0

	func _draw() -> void:
		if id == "":
			SecretButton.icon(self, size * 0.5, 44.0, kind)
			return
		var sz := YardArt.size_of(id)
		var ink := Ink.new(self)
		YardArt.draw(ink, id, Vector2(size.x * 0.5, size.y - 4.0), 0.0, true, minf(size.y / sz.y, size.x / sz.x) * 0.94)
		ink.flush()


## Tab of one puzzle: its sign over its name; the chosen one is lit, a closed one is faint.
class _Tab extends Button:
	var _kind := 0
	var _open := false

	func setup(p_kind: int, on: bool, p_open: bool) -> void:
		_kind = p_kind
		_open = p_open
		size = TAB
		custom_minimum_size = TAB
		focus_mode = Control.FOCUS_NONE
		tooltip_text = SecretGarden.name_of(p_kind)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, UIKit.box(Color("FFE9A8") if on else Color("F1E4C6"), 24, Color("A86F3E") if on else Color("CDB48A"), 5 if on else 3))

	func _draw() -> void:
		SecretButton.icon(self, Vector2(size.x * 0.5, 28), 21.0, _kind, 1.0 if _open else 0.5)
		var text := SecretGarden.name_of(_kind)
		var px := UIKit.fit_font(text, 24, int(size.x - 16.0), 14)
		draw_string(UIKit.font(), Vector2(8, 73), text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, px, Palette.INK)
