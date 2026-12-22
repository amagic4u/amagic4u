class_name SecretPanel
extends Control
## "비밀 정원" popup: how complete the garden is and what still raises it, the five butterflies that open one after
## another, the next reward and the play button. Tap outside the card to close.

signal closed
signal play_requested

const CARD_H := 916.0
const ROW_H := 50.0


func setup(meta: MetaService, lay: Dictionary) -> void:
	size = Vector2(Layout.COLUMN_W, lay["h"])
	z_index = 30
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.position = Vector2(-float(lay["ox"]), 0)
	dim.size = Vector2(lay["w"], lay["h"])
	add_child(dim)
	var top := (float(lay["h"]) - CARD_H) * 0.5
	var card := SignPanel.new()
	card.position = Vector2(PopupStyle.CARD_X, top)
	card.size = Vector2(PopupStyle.CARD_W, CARD_H)
	card.ropes = true
	card.ribbon_y = 14.0
	card.ribbon_h = 100.0
	add_child(card)
	PopupStyle.add_title(self, Loc.t("비밀 정원"), PopupStyle.CARD_X, top, PopupStyle.CARD_W)
	PopupStyle.dismiss_on_outside(dim, Rect2(card.position, card.size), func(): closed.emit())
	var st := meta.secret_status()
	var y := top + 120.0
	var head := PopupStyle.line(self, Loc.t("정원 완성도 %d%%") % int(st["percent"]), y, 38, Palette.INK)
	head.size.y = 52
	y += 58.0
	var track := _Track.new()
	track.st = st
	track.position = Vector2(PopupStyle.INNER_X, y)
	track.size = Vector2(PopupStyle.INNER_W, 96)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(track)
	y += 106.0
	for r in GardenProgress.rows(meta.profile.garden, meta.yard()):
		_row(r, y)
		y += ROW_H
	y += 14.0
	_reward(st["reward"], y)
	y += 150.0
	var n := int(st["number"])
	var note := ""
	if st["open"]:
		note = Loc.t("나비가 앉은 칸을 모두 지나가요")
	elif st["tomorrow"]:
		note = Loc.t("내일 새 나비 길이 열려요")
	else:
		note = Loc.t("정원 완성도 %d%%에 열려요") % int(st["need"])
	var nl := PopupStyle.line(self, note, y, 28, Palette.INK)
	nl.size.y = 40
	y += 48.0
	var go := UIKit.button(Loc.t("나비 길 %d 시작") % n, Vector2(440, 92), Palette.ACCENT, Palette.INK, 34)
	go.name = "SecretGo"
	go.position = Vector2(PopupStyle.center_x(440.0), y)
	go.disabled = not st["open"]
	go.pressed.connect(func(): play_requested.emit())
	add_child(go)


func _row(r: Dictionary, y: float) -> void:
	var done := int(r["have"]) >= int(r["need"])
	var nm := UIKit.label(str(r["name"]), 27, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	nm.position = Vector2(PopupStyle.INNER_X + 14.0, y)
	nm.size = Vector2(190, ROW_H)
	UIKit.fit(nm, 20)
	add_child(nm)
	var b := _Bar.new()
	b.k = float(r["have"]) / float(maxi(1, int(r["need"])))
	b.position = Vector2(PopupStyle.INNER_X + 212.0, y + ROW_H * 0.5 - 8.0)
	b.size = Vector2(180, 16)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	var v := UIKit.label("%d / %d" % [int(r["have"]), int(r["need"])], 25, Palette.GOOD if done else Palette.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	v.position = Vector2(PopupStyle.INNER_X + 400.0, y)
	v.size = Vector2(108, ROW_H)
	UIKit.fit(v, 18)
	add_child(v)


## What the current board gives: the decoration's picture when there is one, coins and seeds.
func _reward(rw: Dictionary, y: float) -> void:
	var box := Panel.new()
	box.position = Vector2(PopupStyle.INNER_X + 8.0, y)
	box.size = Vector2(PopupStyle.INNER_W - 16.0, 134)
	box.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.85), 28))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var gift := str(rw["gift"])
	var pic := _Pic.new()
	pic.id = gift
	pic.position = Vector2(PopupStyle.INNER_X + 22.0, y + 8.0)
	pic.size = Vector2(118, 118)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	var t := UIKit.label(Loc.t("전용 장식: %s") % Loc.t(str(Yard.item(gift)["name"])) if gift != "" else Loc.t("클리어 보상"), 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	t.position = Vector2(PopupStyle.INNER_X + 156.0, y + 22.0)
	t.size = Vector2(340, 44)
	UIKit.fit(t, 20)
	add_child(t)
	var c := UIKit.label(Loc.t("코인 +%d  씨앗 +%d") % [int(rw["coins"]), int(rw["seeds"])], 26, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	c.position = Vector2(PopupStyle.INNER_X + 156.0, y + 72.0)
	c.size = Vector2(340, 40)
	UIKit.fit(c, 20)
	add_child(c)


## The completion bar with one butterfly over each opening point: coloured = cleared, bright = open now, faint = still closed.
class _Track extends Control:
	var st: Dictionary

	func _draw() -> void:
		SecretButton.bar(self, Rect2(12, 52, size.x - 24.0, 20), int(st["percent"]), SecretGarden.NEEDS)
		var n := int(st["number"])
		for i in SecretGarden.NEEDS.size():
			var x := 12.0 + (size.x - 24.0) * float(SecretGarden.NEEDS[i]) / 100.0
			var done := i + 1 < n
			var now := i + 1 == n and bool(st["open"])
			ButterflyArt.draw(self, Vector2(x, 26), 24.0 if now else 19.0, 1.0, 1.0 if done or now else 0.35, 2 if done else 0)
			draw_string(UIKit.font(), Vector2(x - 34.0, 96), "%d%%" % SecretGarden.NEEDS[i], HORIZONTAL_ALIGNMENT_CENTER, 68, 20, Palette.INK)


class _Bar extends Control:
	var k := 0.0

	func _draw() -> void:
		SecretButton.bar(self, Rect2(Vector2.ZERO, size), int(k * 100.0), [])


class _Pic extends Control:
	var id := ""

	func _draw() -> void:
		if id == "":
			ButterflyArt.draw(self, size * 0.5, 44.0)
			return
		var sz := YardArt.size_of(id)
		YardArt.draw(self, id, Vector2(size.x * 0.5, size.y - 4.0), 0.0, true, minf(size.y / sz.y, size.x / sz.x) * 0.94)
