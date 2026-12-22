class_name UIKit
extends RefCounted
## Small helpers to build readable, touch-friendly UI in code.

static var _font: SystemFont
## Set by Main: called on every button press (plays the click sound). Null in tests.
static var press_hook: Callable = Callable()


static func font() -> SystemFont:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Noto Sans CJK KR", "Noto Sans KR", "Noto Sans CJK JP", "Roboto", "sans-serif"])
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _font


static var _bold: SystemFont

## Heavier face of the same family for HUD headlines (stage plaque, moves number, combo): reads from a distance.
static func bold_font() -> SystemFont:
	if _bold == null:
		_bold = SystemFont.new()
		_bold.font_names = font().font_names
		_bold.font_weight = 800
		_bold.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _bold


static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = font()
	th.default_font_size = 30
	return th


static func box(color: Color, radius: int = 24, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.anti_aliasing = true
	return sb


## Chunky "3D" button face: thick darker bottom edge, light top rim; pressed state sinks.
static func _chunky(fill: Color, edge: Color, depth: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(28)
	sb.border_color = edge
	sb.border_width_bottom = depth
	sb.border_width_top = 2
	sb.border_width_left = 2
	sb.border_width_right = 2
	if ArtLib.has("tile_c0"):   # illustrated mode: wood-framed like the tiles (rim wood, thick base)
		sb.set_corner_radius_all(22)
		sb.border_color = Color("8A5A32")
		sb.border_width_top = 5
		sb.border_width_left = 5
		sb.border_width_right = 5
		sb.border_width_bottom = depth + 4
		sb.shadow_color = Color(0.25, 0.15, 0.06, 0.35)
	sb.anti_aliasing = true
	sb.content_margin_top = 8 - (8 - depth) if depth < 8 else 0
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 4)
	return sb


## Small painted icon (coin, seed, ...) or null when the image is missing.
static func icon(name: String, px: float) -> TextureRect:
	var t := ArtLib.tex(name)
	if t == null:
		return null
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Height of the thick lower rim of the painted wooden button (nothing may be written on it).
const BUTTON_LIP := 28.0
const BUTTON_MIN_H := 96.0   # the painted frame never gets lower than this


## Rewarded-ad button: TV badge (with "광고" caption) on the left, short reward text centred.
static func ad_button(text: String, sz: Vector2, color: Color, font_px: int = 30) -> Button:
	var b := button(text, sz, color, Palette.INK, font_px)
	var badge := AdBadge.new()
	var px := 52.0
	var face := maxf(BUTTON_MIN_H, sz.y) - BUTTON_LIP   # the frame can make the button taller than asked
	badge.size = Vector2(px, px)
	badge.position = Vector2(26.0, (face - px) * 0.5 + 4.0)   # the caption hangs low: keep it on the face
	b.add_child(badge)
	# keep the label clear of the badge: left content margin = badge end + gap
	var left := 26.0 + px + 8.0
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := b.get_theme_stylebox(st)
		if sb != null:
			sb = sb.duplicate()
			sb.content_margin_left = left
			sb.content_margin_right = 12.0
			b.add_theme_stylebox_override(st, sb)
	return b


## Coin-priced button: the action text on the left, a coin icon plus a bold price on the right, so a bare number is never
## mistaken for a score. An empty `text` centres the coin and price alone. The price turns red when it cannot be paid.
static func coin_button(text: String, price: int, sz: Vector2, color: Color, font_px: int = 28, affordable: bool = true) -> Button:
	var b := button(text, sz, color, Palette.INK, font_px)
	apply_coin_price(b, text, price, affordable, font_px)
	return b


## (Re)builds the coin + price tag on a button made by `button`; `clear_coin_price` removes it again.
static func apply_coin_price(b: Button, text: String, price: int, affordable: bool, font_px: int = 28) -> void:
	clear_coin_price(b)
	var pf := maxi(font_px, 24)
	var px := maxf(34.0, 1.15 * float(pf))   # the coin grows with a big font
	var tw := bold_font().get_string_size(str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, pf).x + 4.0
	var bw := px + 6.0 + tw
	var edge := 18.0
	# anchored to the button's real height (the wood frame makes it taller than the size asked for), so the tag
	# is centred the same way as the button's own text
	var tag := Control.new()
	tag.name = "CoinTag"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.anchor_top = 0.0
	tag.anchor_bottom = 1.0
	tag.offset_bottom = -6.0
	if text == "":
		tag.anchor_left = 0.5
		tag.anchor_right = 0.5
		tag.offset_left = -bw * 0.5
		tag.offset_right = bw * 0.5
	else:
		tag.anchor_left = 1.0
		tag.anchor_right = 1.0
		tag.offset_left = -edge - bw
		tag.offset_right = -edge
	b.add_child(tag)
	var ic := icon("coin", px)
	if ic != null:
		ic.name = "CoinIcon"
		ic.anchor_top = 0.5
		ic.anchor_bottom = 0.5
		ic.offset_top = -px * 0.5
		ic.offset_bottom = px * 0.5
		ic.offset_left = 0.0
		ic.offset_right = px
		tag.add_child(ic)
	var l := label(str(price), pf, Color("5A3A1E") if affordable else Palette.WARN, HORIZONTAL_ALIGNMENT_LEFT)
	l.name = "CoinPrice"
	l.add_theme_font_override("font", bold_font())
	l.anchor_bottom = 1.0
	l.offset_left = px + 6.0
	l.offset_right = bw
	tag.add_child(l)
	b.text = text
	if text != "":
		var room := b.size.x - (bw + edge + 10.0) - 14.0
		b.add_theme_font_size_override("font_size", fit_font(text, font_px, room, Metrics.FONT_SMALL - 4))
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			var sb := b.get_theme_stylebox(st)
			if sb != null:
				sb = sb.duplicate()
				sb.content_margin_left = 14.0
				sb.content_margin_right = bw + edge + 10.0
				b.add_theme_stylebox_override(st, sb)


static func clear_coin_price(b: Button) -> void:
	var old := b.get_node_or_null("CoinTag")
	if old != null:
		b.remove_child(old)
		old.queue_free()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			var sb := b.get_theme_stylebox(st)
			if sb != null:
				sb = sb.duplicate()
				sb.content_margin_left = -1.0
				sb.content_margin_right = -1.0
				b.add_theme_stylebox_override(st, sb)


## Largest font size <= `max_px` (not below `min_px`) at which the widest line of `text` fits in `max_w`.
## Keeps long translations on one line per line-break instead of clipping or wrapping mid-word.
static func fit_font(text: String, max_px: int, max_w: float, min_px: int = Metrics.FONT_MIN_FIT, f: Font = null) -> int:
	if f == null:
		f = font()
	var px := max_px
	while px > min_px:
		var widest := 0.0
		for line in text.split("\n"):
			widest = maxf(widest, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		if widest <= max_w or widest <= 0.0:
			break
		px -= 1
	return px


## Shrinks a label's font so its text fits its current width. Call after `size` is set (and again after changing text).
static func fit(l: Label, min_px: int = Metrics.FONT_MIN_FIT) -> void:
	var base := int(l.get_meta("base_px", l.get_theme_font_size("font_size")))
	l.set_meta("base_px", base)
	l.add_theme_font_size_override("font_size", fit_font(l.text, base, l.size.x - 10.0 if l.has_theme_font_override("font") else l.size.x, min_px, l.get_theme_font("font")))


## Puts the text's visual middle (about 0.36 em above the baseline for digits, Latin and Hangul) on the middle of `r`,
## using the real metrics of whichever font the label ends up with, so it looks centred on any phone's system font.
static func center_on_baseline(l: Label, r: Rect2) -> void:
	var f: Font = l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.size = Vector2(r.size.x, f.get_height(px))
	l.position = Vector2(r.position.x, r.get_center().y + 0.36 * float(px) - f.get_ascent(px))
	l.set_meta("center_rect", r)


## Re-centres after the text or the size changed.
static func recenter(l: Label) -> void:
	if l.has_meta("center_rect"):
		center_on_baseline(l, l.get_meta("center_rect"))


## Cream pill with a wooden-tan edge that carries one short line of text (not clickable). The label is `chip.get_child(0)`.
static func chip(text: String, size: Vector2, font_px: int = 26) -> Panel:
	var p := Panel.new()
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Palette.BTN_CREAM, 0.94)
	sb.border_color = Palette.BTN_CREAM_EDGE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(size.y * 0.5))
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	p.add_theme_stylebox_override("panel", sb)
	var l := label(text, font_px, Color("5A3A1E"), HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", bold_font())
	l.size = Vector2(size.x - 28.0, size.y)
	l.position = Vector2(14.0, 0.0)
	p.add_child(l)
	fit(l, 18)
	center_on_baseline(l, Rect2(Vector2(14.0, 0.0), Vector2(size.x - 28.0, size.y)))
	return p


static func label(text: String, size: int, color: Color = Palette.INK, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Rounded button with >= 96px touch height by default.
static func button(text: String, size: Vector2, fill: Color = Palette.ACCENT, text_color: Color = Palette.INK, font_size: int = 34) -> Button:
	var art_name := "button_green" if fill == Palette.ACCENT else ("button_cream" if fill == Palette.PAPER else "")
	var edge := Palette.darken(fill, 0.28)
	if fill == Palette.ACCENT:        # every "primary" button becomes leaf green
		fill = Palette.BUTTON
		edge = Palette.BUTTON_EDGE
	elif fill == Palette.PAPER:       # every "secondary" button becomes cream paper
		fill = Palette.BTN_CREAM
		edge = Palette.BTN_CREAM_EDGE
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fit_font(text, font_size, size.x - 40.0, Metrics.FONT_SMALL - 4))   # long translations shrink instead of clipping
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(c, text_color)
	b.add_theme_stylebox_override("normal", _chunky(fill, edge, 8))
	b.add_theme_stylebox_override("hover", _chunky(fill, edge, 8))
	b.add_theme_stylebox_override("pressed", _chunky(Palette.darken(fill, 0.06), edge, 3))
	if ArtLib.has("tile_c0"):   # keep the wood frame, just muted
		b.add_theme_stylebox_override("disabled", _chunky(fill.lerp(Color("B9B29A"), 0.65), edge, 4))
	else:
		b.add_theme_stylebox_override("disabled", box(Palette.darken(fill, 0.35).lerp(Palette.BG, 0.5), 28))
	var small := size.x <= 130.0 and size.y <= 130.0 and absf(size.x - size.y) <= 6.0 and ArtLib.has("btn_round")   # round art only on squares, never stretched into an ellipse
	if small:
		art_name = "btn_round"
	if art_name != "" and ArtLib.has(art_name):   # painted wooden button (9-slice), tinted for pressed / disabled
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sb := ArtLib.nine(art_name, 0, 0, 0, 0) if small else ArtLib.nine(art_name, 25, 24, 25, 36)
			if st == "pressed":
				sb.modulate_color = Color(0.86, 0.86, 0.86)
			elif st == "disabled":
				sb.modulate_color = Color(0.62, 0.62, 0.58, 0.9)
			b.add_theme_stylebox_override(st, sb)
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.pivot_offset = size * 0.5
	b.button_down.connect(func():
		if b.disabled:
			return
		if press_hook.is_valid():
			press_hook.call()
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.94, 0.94), 0.06))
	b.button_up.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.0, 1.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	return b
