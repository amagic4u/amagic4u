extends TestCase
## Home screen bottom block: gift/challenge row, the card (stage line, booster row, start button) and the tabs stack
## top to bottom without touching, inside the screen, with and without the booster row (stage 52 / stage 1).


func _home(cleared: int) -> HomeScreen:
	var m := MetaService.new("user://_test_home_layout.json", func() -> float: return 1000.0)
	m.load_or_new()
	m.profile.highest_cleared = cleared
	var hs := HomeScreen.new()
	TestCase.tree.root.add_child(hs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	hs.start(m, audio)
	return hs


func test_card_rows_stack_inside_the_screen() -> void:
	for cleared in [0, 51]:
		var hs := _home(cleared)
		var card: HomeCard = hs._card
		var with_boost: bool = cleared >= 9
		eq(card.size.y, HomeCard.height_for(with_boost), "card height follows the booster row")
		check(hs._boost_row != null if with_boost else hs._boost_row == null, "booster row only from stage 10")
		var r := HomeCard.rects(card.size.x, with_boost)
		var st: Rect2 = r["stage"]
		var pl: Rect2 = r["play"]
		check(st.end.y <= pl.position.y, "stage line above the start button")
		if with_boost:
			var br: Rect2 = r["boost"]
			check(st.end.y <= br.position.y and br.end.y <= pl.position.y, "booster row between them")
		check(pl.end.y + HomeCard.PAD <= card.size.y + 0.5, "start button inside the card")
		check(hs._challenge_btn.position.y + hs._challenge_btn.size.y <= card.position.y, "gift row above the card")
		check(card.position.y + card.size.y < 1280.0, "card inside the screen")
		for key in ["garden", "missions", "attendance"]:
			var tab: Control = hs._badges[key].get_parent()
			check(tab.position.y >= card.position.y + card.size.y, "%s tab under the card" % key)
			check(tab.position.y + tab.size.y <= float(hs._lay["h"]) + 0.5, "%s tab inside the screen" % key)
		hs.queue_free()


func test_title_logo_words_fit() -> void:
	var f := UIKit.bold_font()
	for t in ["꽃길 정원", "Petal Garden", "Flower Path Garden"]:
		var ws := TitleLogo.words(t)
		var px := TitleLogo.word_px(ws, TitleLogo.SIZE_PX.x - 130.0, 22.0, f)
		var total := 22.0 * float(ws.size() - 1)
		for w in ws:
			total += f.get_string_size(String(w), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		check(total <= TitleLogo.SIZE_PX.x - 130.0 + 1.0 or px <= TitleLogo.MIN_WORD_PX, "%s fits at %d px" % [t, px])
