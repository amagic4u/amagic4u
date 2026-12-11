class_name FlowerBook
extends Control
## Flower book: every merge level with its flower. Reached levels are shown in colour and open a garden showcase.

signal closed

const COLS := 2
const CELL := Vector2(252, 108)
const STEP := Vector2(268, 120)

var _meta: MetaService
var _lay: Dictionary
var _card_y := 0.0
var _t := 0.0
var _tiles: Control
var _note := ""
var _showcase: GardenShowcase
var _claim: Button


func setup(meta: MetaService, view_h: float, lay: Dictionary) -> void:
	_meta = meta
	_lay = lay
	size = Vector2(Layout.COLUMN_W, view_h)
	z_index = 30
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.position = Vector2(-float(lay["ox"]), 0)
	dim.size = Vector2(lay["w"], lay["h"])
	add_child(dim)
	var h := 990.0
	_card_y = (view_h - h) / 2.0
	var card := SignPanel.new()
	card.position = Vector2(PopupStyle.CARD_X, _card_y)
	card.size = Vector2(PopupStyle.CARD_W, h)
	card.ropes = true
	card.ribbon_y = 14.0
	card.ribbon_h = 100.0
	add_child(card)
	PopupStyle.add_title(self, Loc.t("꽃 도감"), PopupStyle.CARD_X, _card_y, PopupStyle.CARD_W)
	PopupStyle.dismiss_on_outside(dim, Rect2(card.position, card.size), func(): closed.emit())
	var tiles := _Tiles.new()
	tiles.book = self
	tiles.size = size
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tiles)
	_tiles = tiles
	for lv in range(1, GardenState.MAX_LEVEL + 1):
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		var r := cell_rect(lv)
		b.position = r.position
		b.size = r.size
		var level := lv
		b.pressed.connect(func(): _tap(level))
		add_child(b)
	_claim = UIKit.button(Loc.t("보상 받기"), Vector2(300, 72), Palette.ACCENT, Palette.INK, 32)
	_claim.name = "BookClaim"
	_claim.position = Vector2(PopupStyle.CENTER_X - 150.0, _card_y + 140 + 5 * STEP.y + 112)
	_claim.pressed.connect(_do_claim)
	add_child(_claim)
	_refresh_claim()


func _refresh_claim() -> void:
	_claim.visible = BookRewards.claimable(_meta.profile.garden, _meta.profile.book_claimed) >= 0


func _do_claim() -> void:
	var r := _meta.claim_book()
	if not bool(r["ok"]):
		return
	_note = Loc.t("보상! 코인 +%d 씨앗 +%d") % [r["coins"], r["seeds"]]
	if int(r["hint"]) > 0:
		_note += Loc.t(" 힌트 +%d") % int(r["hint"])
	_refresh_claim()


func _tap(level: int) -> void:
	if level > _meta.profile.garden.best_level:
		_note = Loc.t("Lv%d 은 아직 못 만났어요") % level
		return
	_note = ""
	open_showcase(level)


func open_showcase(level: int) -> void:
	if _showcase != null:
		return
	_showcase = GardenShowcase.new()
	_showcase.setup(_meta, _lay, level)
	_showcase.closed.connect(func():
		_showcase.queue_free()
		_showcase = null)
	add_child(_showcase)


## Back button: closes the showcase first, then the book. Always handled.
func back() -> bool:
	if _showcase != null:
		_showcase.closed.emit()
		return true
	closed.emit()
	return true


func _process(delta: float) -> void:
	_t += delta
	if _tiles != null:
		_tiles.queue_redraw()


func cell_rect(level: int) -> Rect2:
	var i := level - 1
	return Rect2(Vector2(PopupStyle.INNER_X, _card_y + 140) + Vector2((i % COLS) * STEP.x, (i / COLS) * STEP.y), CELL)


class _Tiles extends Control:
	var book: FlowerBook

	func _draw() -> void:
		book.paint(self)


func paint(c: Control) -> void:
	if _meta == null:
		return
	var best := _meta.profile.garden.best_level
	var f := UIKit.font()
	for lv in range(1, GardenState.MAX_LEVEL + 1):
		var r := cell_rect(lv)
		var got := lv <= best
		c.draw_style_box(UIKit.box(Color(1, 1, 1, 0.88) if got else Color(0.85, 0.82, 0.76, 0.7), 24), r)
		if got:
			FlowerArt.draw(c, r.position + Vector2(48, 48), 76.0, lv, 1.0, _t)
		else:
			c.draw_string(f, r.position + Vector2(0, 70), "?", HORIZONTAL_ALIGNMENT_CENTER, 96.0, 52, Color(0.5, 0.45, 0.4, 0.8))
		var tx := r.position.x + 100.0
		c.draw_string(f, Vector2(tx, r.position.y + 46), "Lv%d" % lv, HORIZONTAL_ALIGNMENT_LEFT, 140.0, 32, Palette.INK if got else Color(0.45, 0.4, 0.35))
		var line := Loc.t("씨앗 %d개") % GardenState.seed_cost(lv) if got else Loc.t("도전 중")
		c.draw_string(f, Vector2(tx, r.position.y + 98), line, HORIZONTAL_ALIGNMENT_LEFT, 146.0, PopupStyle.SMALL_MIN, Color(Palette.INK, 0.85))
		if got:
			StarRow.draw(c, tx, r.position.y + 66.0, GardenState.rarity(lv, 0), 5, 7.0)   # rarity
			if lv >= 2:   # variant badge: lit once that variant has been found
				StarRow.star(c, Vector2(r.end.x - 24, r.end.y - 26), 11.0, Color("E0559B") if _meta.profile.garden.variants_seen.has(str(lv)) else Color(0.45, 0.38, 0.3, 0.25))
			c.draw_string(f, Vector2(r.end.x - 34, r.position.y + 30), "›", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 32, Color(Palette.INK, 0.55))
	var y := _card_y + 140 + 5 * STEP.y + 28
	c.draw_string(f, Vector2(PopupStyle.INNER_X + 4, y), Loc.t("달성 %d / %d") % [best, GardenState.MAX_LEVEL], HORIZONTAL_ALIGNMENT_LEFT, 250.0, 30, Palette.INK)
	c.draw_string(f, Vector2(PopupStyle.INNER_X + 270, y), Loc.t("변종 %d / %d") % [_meta.profile.garden.variants_seen.size(), GardenState.MAX_LEVEL - 1], HORIZONTAL_ALIGNMENT_RIGHT, 246.0, 30, Color("C03C84"))
	var sub := _note
	if sub == "":
		sub = Loc.t("꽃을 누르면 정원을 볼 수 있어요") if best > 0 else ""
		if best < GardenState.MAX_LEVEL:
			sub = Loc.t("다음: 꽃 %d개 → Lv%d  코인 +%d") % [GardenState.merge_need(best), best + 1, MetaService.BOOK_COINS_PER_LEVEL * (best + 1)]
	c.draw_string(f, Vector2(PopupStyle.INNER_X + 4, y + 34), sub, HORIZONTAL_ALIGNMENT_LEFT, 516.0, PopupStyle.SMALL_MIN, Color(Palette.INK, 0.85))
	var n := BookRewards.collected(_meta.profile.garden)
	var ni := BookRewards.next_index(_meta.profile.garden)
	var ml := Loc.t("수집 %d / %d") % [n, BookRewards.total()]
	if BookRewards.claimable(_meta.profile.garden, _meta.profile.book_claimed) < 0 and ni >= 0:
		ml += Loc.t("  다음 보상 %d개") % int(BookRewards.MILESTONES[ni][0])
	elif ni < 0 and BookRewards.claimable(_meta.profile.garden, _meta.profile.book_claimed) < 0:
		ml += Loc.t("  모두 모았어요!")
	c.draw_string(f, Vector2(PopupStyle.INNER_X, y + 66), ml, HORIZONTAL_ALIGNMENT_CENTER, PopupStyle.INNER_W, UIKit.fit_font(ml, 30, PopupStyle.INNER_W, 24), Palette.INK)
