extends TestCase
## Nothing is cut off, covered or wider than its frame, in Korean and in English (the longer language).

const SAVE := "user://test_ui_fit.json"


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.highest_cleared = 20
	m.profile.coins = 98765
	m.profile.seeds = 120
	return m


func _audio() -> GameAudio:
	var a := GameAudio.new()
	a.sound_on = false
	TestCase.tree.root.add_child(a)
	return a


## The painted wooden frame makes a wide button at least BUTTON_MIN_H tall (tests run outside the tree, where Godot does not say so).
func _real(c: Control) -> Rect2:
	var sz := c.size.max(c.get_combined_minimum_size())
	if c is Button and absf(sz.x - sz.y) > 6.0:
		sz.y = maxf(sz.y, UIKit.BUTTON_MIN_H)
	return Rect2(c.position, sz * c.scale)


func _text_w(l: Label) -> float:
	var w := 0.0
	for line in l.text.split("\n"):
		w = maxf(w, l.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
	return w


func _app_w(l: Label) -> float:   # with the font of the app's theme
	var w := 0.0
	for line in l.text.split("\n"):
		w = maxf(w, UIKit.font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
	return w


func test_yard_tray_buttons_are_whole() -> void:
	var ys := YardScreen.new()
	TestCase.tree.root.add_child(ys)
	ys.start(_meta(), _audio())
	var n := 0
	for card in ys._tray.get_children():
		for b in card.find_children("*", "Button", true, false):
			n += 1
			var r := _real(b)
			r = Rect2(b.get_parent().position + r.position * b.get_parent().scale, r.size * b.get_parent().scale)
			check(r.end.y <= YardScreen.TRAY_H and r.end.x <= YardScreen.CARD_W, "%s stays inside its card, got %s" % [b.name, r])
	check(n > 10, "the tray has cards")
	ys.free()


func test_popup_titles_stay_on_their_board() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		for key in ["이번 주 챌린지", "오늘의 미션", "오늘의 보드", "이번 주 목표", "7일 출석", "아늑함 보상", "비밀 정원", "꽃 도감", "의뢰", "설정"]:
			var host := Control.new()
			host.theme = UIKit.make_theme()
			TestCase.tree.root.add_child(host)
			var t := PopupStyle.add_title(host, Loc.t(key), 40.0, 100.0, 640.0)
			var board := PopupStyle.board_width(Loc.t(key))
			check(_app_w(t) <= board - 2.0 * PopupStyle.BOARD_PAD + 1.0, "%s '%s' is %d wide on a board of %d" % [lang, t.text, _app_w(t), board])
			check(board <= PopupStyle.BOARD_MAX, "the board stays clear of the flowers")
			check(t.get_theme_font_size("font_size") >= 30, "%s '%s' stays readable" % [lang, t.text])
			host.free()
	Loc.set_pref("ko")


func test_settings_text_stays_clear_of_the_switch() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		var host := Control.new()
		TestCase.tree.root.add_child(host)
		SettingsPanel.build(host, _audio(), _meta(), 104.0, 0.0, 430.0, true)
		var sw := host.find_child("EffectsSwitch", true, false) as Control
		var n := 0
		for l in sw.get_parent().find_children("*", "Label", false, false):
			n += 1
			check(_real(l).end.x <= sw.position.x, "%s: '%s' ends at %d, the switch starts at %d" % [lang, l.text, _real(l).end.x, sw.position.x])
		eq(n, 2, "title and description")
		host.free()
	Loc.set_pref("ko")


func test_how_to_buttons_do_not_touch() -> void:
	var host := Control.new()
	TestCase.tree.root.add_child(host)
	HowToPanel.build(host, Rect2(0, 0, 512, 580), HowToPanel.page_count() - 1, func(): pass, func(): pass)
	var story := _real(host.find_child("StoryButton", true, false))
	var prev := _real(host.find_child("PrevButton", true, false))
	check(story.end.y <= prev.position.y, "story button ends at %d, the arrow starts at %d" % [story.end.y, prev.position.y])
	host.free()


func test_ad_badge_stays_on_the_face_of_the_button() -> void:
	for h in [64.0, 76.0, 96.0, 104.0]:
		var b := UIKit.ad_button("x", Vector2(250, h), Palette.PAPER, 28)
		TestCase.tree.root.add_child(b)
		var full := _real(b).size.y
		var badge := b.find_children("*", "AdBadge", true, false)[0] as Control
		var caption := badge.position.y + badge.size.y * 0.94 + 4.0   # lowest pixel of the caption
		check(caption <= full - UIKit.BUTTON_LIP, "asked %d: the caption ends at %d, the face at %d" % [h, caption, full - UIKit.BUTTON_LIP])
		check(badge.position.y >= 4.0, "and it does not stick out above")
		b.free()


func test_money_pills_hold_big_numbers() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		var h := HomeScreen.new()
		TestCase.tree.root.add_child(h)
		h.start(_meta(), _audio())
		check(h._coins.position.x + _text_w(h._coins) <= h._seed_icon_x, "%s home: coins '%s' end before the seed" % [lang, h._coins.text])
		check(h._seeds.position.x + _text_w(h._seeds) <= Metrics.EDGE + 424.0 - 12.0, "%s home: seeds end inside the pill" % lang)
		h.free()
		var g := GardenScreen.new()
		TestCase.tree.root.add_child(g)
		g.start(_meta(), _audio())
		check(g._coins_label.position.x + _text_w(g._coins_label) <= g._seed_icon_x, "%s garden: coins end before the seed" % lang)
		check(g._seeds_label.position.x + _text_w(g._seeds_label) <= 436.0 - 12.0, "%s garden: seeds end inside the pill" % lang)
		g.free()
	Loc.set_pref("ko")


func test_attendance_cells_hold_their_text() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		var h := HomeScreen.new()
		TestCase.tree.root.add_child(h)
		var m := _meta()
		m.claim_attendance()
		h.start(m, _audio())
		h._show_attendance()
		var cells := 0
		for l in h._overlay.find_children("*", "Label", true, false):
			if l.has_meta("axis"):
				cells += 1
				check(_text_w(l) <= 118.0 - 8.0, "%s day %d: text %d wide in a 118 cell" % [lang, cells, _text_w(l)])
		eq(cells, 7)
		var tick := h._overlay.find_child("Tick1", true, false) as Control
		check(tick != null and tick.position.y < h._overlay.find_child("Day1", true, false).position.y, "the tick sits on the corner, not on the text")
		h.free()
	Loc.set_pref("ko")
