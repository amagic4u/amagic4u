class_name IntroStory
extends Control
## Three-panel story shown on first launch (and replayable from the info page). Always skippable.

signal finished

var _i := 0
var _mascot: Mascot
var _text: Label
var _dots: Label
var _next: Button
var _lay: Dictionary = {}
var pages: Array = Story.INTRO   # set before start(); the ending passes Story.ENDING
var last_label := ""
var backdrop_meta: MetaService   # set before start() to show the player's best flower meadow behind the cards (ending)
var _scenery: GardenShowcase
var _slide: Tween
const SLIDE_X := [-34.0, 0.0, 34.0, 0.0]   # the meadow glides sideways from card to card
const SLIDE_ZOOM := 1.12                   # enlarged so the glide never reveals an edge


func start() -> void:
	theme = UIKit.make_theme()
	_lay = Layout.apply(self)
	z_index = 20
	var h: float = _lay["h"]
	var top: float = _lay["top"]
	if backdrop_meta != null:
		_scenery = GardenShowcase.new()
		_scenery.setup(backdrop_meta, _lay, backdrop_meta.profile.garden.best_level)
		_scenery.scenery_only()
		_scenery.z_index = 0
		_scenery.pivot_offset = Vector2(Layout.COLUMN_W * 0.5, h * 0.5)
		_scenery.scale = Vector2(SLIDE_ZOOM, SLIDE_ZOOM)
		add_child(_scenery)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.1, 0.05, 0.95) if _scenery == null else Color(0.04, 0.08, 0.04, 0.30)
	dim.position = Vector2(-float(_lay["ox"]), 0)
	dim.size = Vector2(_lay["w"], h)
	add_child(dim)

	_mascot = Mascot.new()
	_mascot.position = Vector2(360, h * 0.34)
	_mascot.scale = Vector2(1.8, 1.8)
	add_child(_mascot)

	var card := SignPanel.new()
	card.position = Vector2(40, h * 0.5)
	card.size = Vector2(640, 250)
	add_child(card)
	_text = UIKit.label("", 40, Palette.INK)
	_text.position = Vector2(60, h * 0.5 + 40)
	_text.size = Vector2(600, 170)
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_text)
	_dots = UIKit.label("", 30, Palette.PAPER)
	_dots.position = Vector2(0, h * 0.5 + 276)
	_dots.size = Vector2(720, 40)
	add_child(_dots)
	_next = UIKit.button(Loc.t("다음"), Vector2(300, 90), Palette.ACCENT, Palette.INK, 34)
	_next.position = Vector2(210, h * 0.5 + 330)
	_next.pressed.connect(_advance)
	add_child(_next)
	var skip := UIKit.button(Loc.t("건너뛰기"), Vector2(200, 72), Palette.PAPER, Palette.INK, 28)
	skip.position = Vector2(500, 24 + top)
	skip.pressed.connect(_finish)
	add_child(skip)
	_show()


func _show() -> void:
	var p: Dictionary = pages[_i]
	_text.text = Loc.t(str(p["text"]))
	_mascot.react(int(p["mood"]), "", 999.0)
	_slide_scenery()
	var d := ""
	for k in pages.size():
		d += "●" if k == _i else "○"
		if k < pages.size() - 1:
			d += " "
	_dots.text = d
	_next.text = (last_label if last_label != "" else Loc.t("시작")) if _i == pages.size() - 1 else Loc.t("다음")


func _slide_scenery() -> void:
	if _scenery == null:
		return
	var x: float = SLIDE_X[_i % SLIDE_X.size()]
	if _slide != null:
		_slide.kill()
	if backdrop_meta.profile.reduced_effects:
		_scenery.position.x = x
		return
	_slide = create_tween()
	_slide.tween_property(_scenery, "position:x", x, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _advance() -> void:
	if _i >= pages.size() - 1:
		_finish()
		return
	_i += 1
	_show()


func _finish() -> void:
	finished.emit()


func handle_back() -> bool:
	_finish()
	return true
