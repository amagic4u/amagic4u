class_name HowToPanel
extends RefCounted
## Paged "게임 방법" content (rules pages from Tips.PAGES plus an info page). Adds nodes to `parent` inside `rect`.


static func page_count() -> int:
	return Tips.PAGES.size() + 1


static func page(i: int) -> Dictionary:
	if i < Tips.PAGES.size():
		return Tips.page(i)
	var url: String = Tips.PRIVACY_URL if Tips.PRIVACY_URL != "" else Loc.t("준비 중")
	return {
		"title": Loc.t("정보"),
		"body": "%s  v%s" % [Tips.APP_NAME, Tips.INFO_VERSION],
		"url": Tips.PRIVACY_URL,
		"tiles": [],
	}


## Set by the home screen: lets the info page show the coin totals after five taps (diagnostic).
static var eco_meta: MetaService = null

const BTN_W := 84.0   # prev / next buttons
const DOT_GAP := 8.0


static func build(parent: Control, rect: Rect2, start_page: int = 0, on_story: Callable = Callable(), on_ending: Callable = Callable()) -> void:
	var holder := Control.new()
	holder.position = rect.position
	holder.size = rect.size
	parent.add_child(holder)
	var row_y := rect.size.y - 80.0   # bottom row: previous button, page dots, next button
	var sample := TileSample.new()
	sample.position = Vector2(0, 0)
	sample.size = Vector2(rect.size.x, 124)
	holder.add_child(sample)
	var title := UIKit.label("", 40, Palette.INK)
	title.position = Vector2(0, 136)
	title.size = Vector2(rect.size.x, 60)
	holder.add_child(title)
	var body := UIKit.label("", 28, Palette.INK)
	body.size = Vector2(rect.size.x, 200)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.add_theme_constant_override("line_spacing", 6)
	holder.add_child(body)
	var privacy := UIKit.button(Loc.t("개인정보 처리방침"), Vector2(380, 76), Palette.PAPER, Palette.INK, 28)
	privacy.position = Vector2((rect.size.x - 380.0) / 2.0, 180)
	privacy.visible = false
	privacy.pressed.connect(func():
		if Tips.PRIVACY_URL != "":
			OS.shell_open(Tips.PRIVACY_URL))
	holder.add_child(privacy)
	var note := UIKit.label("", 22, Color(Palette.INK, 0.75))
	note.position = Vector2(0, 268)
	note.size = Vector2(rect.size.x, 110)
	note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	holder.add_child(note)
	var eco := {"taps": 0}   # tapping the address line five times shows the coin totals (diagnostic)
	note.mouse_filter = Control.MOUSE_FILTER_STOP
	note.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			eco["taps"] += 1
			if eco["taps"] >= 5 and eco_meta != null:   # the fifth tap shows the coin totals, every further tap the next page
				var pg: int = (eco["taps"] - 5) % 3
				note.text = EconomyLog.summary(eco_meta.profile.economy) if pg == 0 else StageLog.report(eco_meta.profile.funnel, pg))
	var prev := UIKit.button("", Vector2(BTN_W, BTN_W), Palette.PAPER, Palette.INK, 28)
	prev.position = Vector2(0, row_y - 6.0)
	prev.name = "PrevButton"
	Glyph.attach(prev, Glyph.Kind.CHEV_L)
	holder.add_child(prev)
	var next := UIKit.button("", Vector2(BTN_W, BTN_W), Palette.PAPER, Palette.INK, 28)
	next.position = Vector2(rect.size.x - BTN_W, row_y - 6.0)
	next.name = "NextButton"
	Glyph.attach(next, Glyph.Kind.CHEV_R)
	holder.add_child(next)
	var dots := _Dots.new()
	dots.position = Vector2(BTN_W + DOT_GAP, row_y)
	dots.size = Vector2(rect.size.x - 2.0 * (BTN_W + DOT_GAP), 72)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(dots)
	var two := on_ending.is_valid()
	var btn_w := 244.0 if two else 260.0
	var btn_x := (rect.size.x - (2.0 * btn_w + 16.0 if two else btn_w)) / 2.0
	var story_btn := UIKit.button(Loc.t("이야기 보기"), Vector2(btn_w, 72), Palette.PAPER, Palette.INK, 28)
	story_btn.name = "StoryButton"
	story_btn.position = Vector2(btn_x, row_y - 116.0)   # the wooden frame makes it 96 tall: clear of the arrows
	story_btn.visible = false
	if on_story.is_valid():
		story_btn.pressed.connect(on_story)
	holder.add_child(story_btn)
	var ending_btn := UIKit.button(Loc.t("엔딩 보기"), Vector2(btn_w, 72), Palette.PAPER, Palette.INK, 28)
	ending_btn.name = "EndingButton"
	ending_btn.position = Vector2(btn_x + btn_w + 16.0, row_y - 116.0)
	ending_btn.visible = false
	if two:
		ending_btn.pressed.connect(on_ending)
	holder.add_child(ending_btn)
	var state := {"i": clampi(start_page, 0, page_count() - 1)}
	var refresh := func() -> void:
		var p := page(state["i"])
		title.text = p["title"]
		body.text = p["body"]
		var plain: bool = p["tiles"].is_empty()
		var is_info: bool = p.has("url")
		title.position.y = 24.0 if plain else 136.0
		body.position.y = title.position.y + 66.0
		var bottom := row_y - 12.0 - (98.0 if (plain and on_story.is_valid() and state["i"] == page_count() - 1) else 0.0)
		body.size.y = 60.0 if is_info else bottom - body.position.y
		var px := 28
		var f := UIKit.font()
		while px > 22:
			body.add_theme_font_size_override("font_size", px)
			var line_h := f.get_height(px) + 6.0
			if float(body.get_line_count()) * line_h <= body.size.y:
				break
			px -= 1   # long translations shrink instead of running into the buttons
		privacy.visible = is_info and Tips.PRIVACY_URL != ""
		note.text = (Tips.PRIVACY_URL.replace("https://", "")) if is_info else ""
		story_btn.visible = plain and on_story.is_valid() and state["i"] == page_count() - 1
		ending_btn.visible = story_btn.visible and two
		sample.setup(p["tiles"], 110.0)
		dots.set_page(state["i"], page_count())
		prev.disabled = state["i"] == 0
		next.disabled = state["i"] == page_count() - 1
	prev.pressed.connect(func():
		state["i"] = maxi(0, state["i"] - 1)
		refresh.call())
	next.pressed.connect(func():
		state["i"] = mini(page_count() - 1, state["i"] + 1)
		refresh.call())
	refresh.call()


## Page indicator drawn in code: the current page is a filled leaf-green dot, the others hollow rings.
class _Dots extends Control:
	var page := 0
	var count := 1

	func set_page(p: int, n: int) -> void:
		page = p
		count = n
		queue_redraw()

	func _draw() -> void:
		var step := minf(30.0, size.x / float(maxi(count, 1)))   # shrinks so the dots never reach the buttons
		var x0 := size.x * 0.5 - step * (count - 1) * 0.5
		for k in count:
			var c := Vector2(x0 + step * k, size.y * 0.5)
			if k == page:
				draw_circle(c, 9.0, Palette.BUTTON_EDGE)
			else:
				draw_arc(c, 7.0, 0.0, TAU, 20, Color(Palette.INK, 0.45), 2.5, true)
