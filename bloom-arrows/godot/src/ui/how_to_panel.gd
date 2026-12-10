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


static func build(parent: Control, rect: Rect2, start_page: int = 0, on_story: Callable = Callable()) -> void:
	var holder := Control.new()
	holder.position = rect.position
	holder.size = rect.size
	parent.add_child(holder)
	var sample := TileSample.new()
	sample.position = Vector2(0, 0)
	sample.size = Vector2(rect.size.x, 140)
	holder.add_child(sample)
	var title := UIKit.label("", 44, Palette.INK)
	title.position = Vector2(0, 150)
	title.size = Vector2(rect.size.x, 64)
	holder.add_child(title)
	var body := UIKit.label("", 30, Palette.INK)
	body.position = Vector2(0, 226)
	body.size = Vector2(rect.size.x, 250)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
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
	note.size = Vector2(rect.size.x, 70)
	note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	holder.add_child(note)
	var dots := UIKit.label("", 30, Palette.INK)
	dots.position = Vector2(0, rect.size.y - 150)
	dots.size = Vector2(rect.size.x, 40)
	holder.add_child(dots)
	var prev := UIKit.button(Loc.t("이전"), Vector2(200, 84), Palette.PAPER, Palette.INK, 30)
	prev.position = Vector2(0, rect.size.y - 96)
	holder.add_child(prev)
	var next := UIKit.button(Loc.t("다음"), Vector2(200, 84), Palette.ACCENT, Palette.INK, 30)
	next.position = Vector2(rect.size.x - 200, rect.size.y - 96)
	holder.add_child(next)
	var story_btn := UIKit.button(Loc.t("이야기 보기"), Vector2(260, 72), Palette.PAPER, Palette.INK, 28)
	story_btn.position = Vector2((rect.size.x - 260.0) / 2.0, rect.size.y - 262.0)
	story_btn.visible = false
	if on_story.is_valid():
		story_btn.pressed.connect(on_story)
	holder.add_child(story_btn)
	var state := {"i": clampi(start_page, 0, page_count() - 1)}
	var refresh := func() -> void:
		var p := page(state["i"])
		title.text = p["title"]
		body.text = p["body"]
		var plain: bool = p["tiles"].is_empty()
		title.position.y = 60.0 if plain else 150.0
		body.position.y = 130.0 if plain else 226.0
		var is_info: bool = p.has("url")
		privacy.visible = is_info and Tips.PRIVACY_URL != ""
		note.text = Tips.PRIVACY_URL.replace("https://", "") if is_info else ""
		body.size.y = 60.0 if is_info else minf(250.0, dots.position.y - body.position.y - 8.0)   # never reaches the page dots
		var px := 30
		while px > 22 and UIKit.font().get_multiline_string_size(body.text, HORIZONTAL_ALIGNMENT_CENTER, body.size.x, px).y > body.size.y:
			px -= 1   # long translations shrink instead of running into the page dots
		body.add_theme_font_size_override("font_size", px)
		story_btn.visible = plain and on_story.is_valid() and state["i"] == page_count() - 1
		sample.setup(p["tiles"], 110.0)
		var s := ""
		for k in page_count():
			s += "●" if k == state["i"] else "○"
			if k < page_count() - 1:
				s += " "
		dots.text = s
		prev.disabled = state["i"] == 0
		next.disabled = state["i"] == page_count() - 1
	prev.pressed.connect(func():
		state["i"] = maxi(0, state["i"] - 1)
		refresh.call())
	next.pressed.connect(func():
		state["i"] = mini(page_count() - 1, state["i"] + 1)
		refresh.call())
	refresh.call()
