class_name FlowerBook
extends Control
## Flower book: every merge level with its flower. Reached levels are shown in colour, the rest as "?".

signal closed

const COLS := 2
const CELL := Vector2(280, 116)
const STEP := Vector2(300, 128)

var _meta: MetaService
var _card_y := 0.0
var _t := 0.0
var _tiles: Control


func setup(meta: MetaService, view_h: float, lay: Dictionary) -> void:
	_meta = meta
	size = Vector2(Layout.COLUMN_W, view_h)
	z_index = 30
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.position = Vector2(-float(lay["ox"]), 0)
	dim.size = Vector2(lay["w"], lay["h"])
	add_child(dim)
	var h := 940.0
	_card_y = (view_h - h) / 2.0
	var card := SignPanel.new()
	card.position = Vector2(40, _card_y)
	card.size = Vector2(640, h)
	card.ropes = true
	card.ribbon_y = 14.0
	card.ribbon_h = 100.0
	add_child(card)
	var title := UIKit.label("꽃 도감", 52, Palette.PAPER)
	title.size = Vector2(640, 80)
	title.position = Vector2(40, _card_y + 24)
	add_child(title)
	SignPanel.style_title(title, _card_y + 48.0)
	var close := UIKit.button("닫기", Vector2(300, 90), Palette.PAPER, Palette.INK, 32)
	close.position = Vector2(210, _card_y + h - 114)
	close.pressed.connect(func(): closed.emit())
	add_child(close)
	var tiles := _Tiles.new()
	tiles.book = self
	tiles.size = size
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tiles)
	_tiles = tiles


func _process(delta: float) -> void:
	_t += delta
	if _tiles != null:
		_tiles.queue_redraw()


func cell_rect(level: int) -> Rect2:
	var i := level - 1
	return Rect2(Vector2(70, _card_y + 130) + Vector2((i % COLS) * STEP.x, (i / COLS) * STEP.y), CELL)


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
			FlowerArt.draw(c, r.position + Vector2(62, 52), 84.0, lv, 1.0, _t)
		else:
			c.draw_string(f, r.position + Vector2(0, 74), "?", HORIZONTAL_ALIGNMENT_CENTER, 124.0, 56, Color(0.5, 0.45, 0.4, 0.8))
		var tx := r.position.x + 128.0
		c.draw_string(f, Vector2(tx, r.position.y + 48), "Lv%d" % lv, HORIZONTAL_ALIGNMENT_LEFT, 140.0, 32, Palette.INK if got else Color(0.45, 0.4, 0.35))
		var line := "씨앗 %d개 분량" % GardenState.seed_cost(lv) if got else "아직 못 만났어요"
		c.draw_string(f, Vector2(tx, r.position.y + 82), line, HORIZONTAL_ALIGNMENT_LEFT, 150.0, 20, Color(Palette.INK, 0.8))
	var info := "달성 %d / %d" % [best, GardenState.MAX_LEVEL]
	var nxt := best + 1
	var sub := "" if best >= GardenState.MAX_LEVEL else "다음: 같은 꽃 %d개를 합쳐 Lv%d (코인 +%d)" % [GardenState.merge_need(best), nxt, MetaService.BOOK_COINS_PER_LEVEL * nxt]
	c.draw_string(f, Vector2(96, _card_y + 130 + 5 * STEP.y + 18), info, HORIZONTAL_ALIGNMENT_LEFT, 500.0, 28, Palette.INK)
	c.draw_string(f, Vector2(96, _card_y + 130 + 5 * STEP.y + 48), sub, HORIZONTAL_ALIGNMENT_LEFT, 560.0, 21, Color(Palette.INK, 0.85))
