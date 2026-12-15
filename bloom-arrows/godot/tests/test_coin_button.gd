extends TestCase
## Coin-priced buttons show a coin icon next to the price so a bare number is not mistaken for a score.

func after_each() -> void:
	Loc.set_pref("ko")


## Horizontal extent of the tag from its anchors and offsets (the height follows the button, so only x matters).
func _tag_x(b: Button, tag: Control) -> Vector2:
	return Vector2(tag.anchor_left * b.size.x + tag.offset_left, tag.anchor_right * b.size.x + tag.offset_right)


func test_tag_has_icon_and_price_inside_the_button_and_clear_of_the_text() -> void:
	for lang in ["ko", "en"]:
		Loc.set_pref(lang)
		for price in [60, 250, 1200, 3200]:
			var sz := Vector2(236, 64)
			var text := Loc.t("이동 +%d") % 3
			var b := UIKit.coin_button(text, price, sz, Palette.PAPER, 26)
			check(b.size == sz, "button keeps its size")
			var tag: Control = b.get_node_or_null("CoinTag")
			check(tag != null, "tag exists")
			check(tag.get_node_or_null("CoinIcon") != null, "coin icon exists")
			var pl: Label = tag.get_node("CoinPrice")
			check(pl.text == str(price), "price text")
			var tx := _tag_x(b, tag)
			check(tx.x >= 0.0 and tx.y <= sz.x, "%s %d: tag inside button" % [lang, price])
			var f := b.get_theme_font("font")
			var px := b.get_theme_font_size("font_size")
			var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var left := b.get_theme_stylebox("normal").content_margin_left
			var text_end := left + (sz.x - left - b.get_theme_stylebox("normal").content_margin_right) * 0.5 + tw * 0.5
			check(text_end <= tx.x + 1.0, "%s %d: text ends before the coin tag" % [lang, price])
			b.free()


func test_price_turns_red_when_unaffordable() -> void:
	var ok := UIKit.coin_button("x", 100, Vector2(240, 64), Palette.PAPER, 26, true)
	var bad := UIKit.coin_button("x", 100, Vector2(240, 64), Palette.PAPER, 26, false)
	check(ok.get_node("CoinTag/CoinPrice").get_theme_color("font_color") != Palette.WARN, "affordable is not red")
	check(bad.get_node("CoinTag/CoinPrice").get_theme_color("font_color") == Palette.WARN, "unaffordable is red")
	ok.free()
	bad.free()


func test_empty_text_centres_the_tag() -> void:
	var b := UIKit.coin_button("", 250, Vector2(240, 56), Palette.PAPER, 26)
	var tx := _tag_x(b, b.get_node("CoinTag"))
	check(absf((tx.x + tx.y) * 0.5 - 120.0) < 1.0, "centred")
	b.free()


func test_clear_restores_a_plain_button() -> void:
	var b := UIKit.coin_button("a", 250, Vector2(240, 64), Palette.PAPER, 26)
	UIKit.clear_coin_price(b)
	check(b.get_node_or_null("CoinTag") == null or b.get_node("CoinTag").is_queued_for_deletion(), "tag removed")
	check(b.get_theme_stylebox("normal").content_margin_right < 0.0, "margin reset")
	UIKit.apply_coin_price(b, "a", 300, true, 26)
	var n := 0
	for c in b.get_children():
		if c.name.begins_with("CoinTag") and not c.is_queued_for_deletion():
			n += 1
	check(n == 1, "exactly one live tag after re-applying")
	b.free()
