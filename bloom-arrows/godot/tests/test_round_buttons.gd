extends TestCase
## Round button art is only used on square buttons; wide small buttons use the 9-slice wood art (no squashed ellipses).


func test_round_art_only_on_squares() -> void:
	if not ArtLib.has("btn_round"):
		return
	var sq := UIKit.button("", Vector2(84, 84), Palette.PAPER, Palette.INK, 28)
	var wide := UIKit.button("", Vector2(112, 72), Palette.PAPER, Palette.INK, 28)
	var a := sq.get_theme_stylebox("normal") as StyleBoxTexture
	var b := wide.get_theme_stylebox("normal") as StyleBoxTexture
	check(a != null and b != null, "both use painted art")
	if a != null and b != null:
		check(a.texture != b.texture, "wide button does not reuse the round texture")
	sq.free()
	wide.free()
