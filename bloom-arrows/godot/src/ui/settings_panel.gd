class_name SettingsPanel
extends RefCounted
## Shared settings controls (home settings + pause): SFX volume, music volume, vibration strength, reduced effects.
## Changes apply immediately and are saved (volumes: on release, to avoid writing the file while dragging).

static var _knob: ImageTexture


static func _knob_tex() -> ImageTexture:
	if _knob == null:
		var n := 48
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c := Vector2(n * 0.5, n * 0.5)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				var col := Color(0, 0, 0, 0)
				if d <= n * 0.5 - 1.0:
					col = Palette.INK if d > n * 0.5 - 6.0 else Palette.PAPER
				img.set_pixel(x, y, col)
		_knob = ImageTexture.create_from_image(img)
	return _knob


static func _slider(parent: Control, label: String, value: float, pos: Vector2, w: float, on_change: Callable, on_release: Callable) -> void:
	var l := UIKit.label(label, 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	l.position = pos
	l.size = Vector2(w, 40)
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.position = pos + Vector2(0, 46)
	s.size = Vector2(w, 52)   # >= 48 dp touch height
	s.focus_mode = Control.FOCUS_NONE
	for k in ["slider", "grabber_area", "grabber_area_highlight"]:
		var sb := UIKit.box(Color("E3D3AE") if k == "slider" else Palette.BUTTON, 12)
		sb.content_margin_top = 12   # StyleBoxFlat has no height of its own: this makes the track 24 px thick
		sb.content_margin_bottom = 12
		s.add_theme_stylebox_override(k, sb)
	s.add_theme_icon_override("grabber", _knob_tex())
	s.add_theme_icon_override("grabber_highlight", _knob_tex())
	s.add_theme_constant_override("center_grabber", 0)
	s.value_changed.connect(func(v: float): on_change.call(v))
	s.drag_ended.connect(func(_changed: bool): on_release.call())
	parent.add_child(s)


## Adds the controls into `parent` starting at `y`; returns the y just below them.
static func build(parent: Control, audio: GameAudio, meta: MetaService, x: float, y: float, w: float, with_effects_toggle: bool, on_language: Callable = Callable()) -> float:
	var save := func():
		if meta != null:
			meta.profile.sfx_volume = audio.volume
			meta.profile.music_volume = audio.music_volume
			meta.profile.vibration_level = audio.vibration_level
			meta.profile.sound_on = audio.volume > 0.0
			meta.profile.music_on = audio.music_on
			meta.profile.vibration_on = audio.vibration_on
			meta.save()
	_slider(parent, Loc.t("효과음"), audio.volume if audio.sound_on else 0.0, Vector2(x, y), w,
		func(v: float):
			audio.set_sfx_volume(v)
			audio.sound_on = v > 0.0,
		func():
			audio.play("pop")
			save.call())
	y += 110.0
	_slider(parent, Loc.t("음악"), audio.music_volume if audio.music_on else 0.0, Vector2(x, y), w,
		func(v: float):
			audio.set_music_volume(v)
			var want := v > 0.0
			if want != audio.music_on:
				audio.set_music_on(want),
		func(): save.call())
	y += 110.0
	var vl := UIKit.label(Loc.t("진동"), 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	vl.position = Vector2(x, y)
	vl.size = Vector2(w, 40)
	parent.add_child(vl)
	var names := [Loc.t("끔"), Loc.t("약"), Loc.t("보통"), Loc.t("강")]
	var btns: Array[Button] = []
	var seg_w := (w - 3 * 10.0) / 4.0
	var refresh := func():
		var cur := 0 if not audio.vibration_on else audio.vibration_level
		for i in 4:
			btns[i].add_theme_stylebox_override("normal", UIKit._chunky(Palette.BUTTON, Palette.BUTTON_EDGE, 8) if i == cur else UIKit._chunky(Palette.BTN_CREAM, Palette.BTN_CREAM_EDGE, 8))
	for i in 4:
		var b := UIKit.button(names[i], Vector2(seg_w, 80), Palette.PAPER, Palette.INK, 30)
		b.position = Vector2(x + i * (seg_w + 10.0), y + 46)
		var idx := i
		b.pressed.connect(func():
			audio.vibration_on = idx > 0
			if idx > 0:
				audio.vibration_level = idx
				audio.haptic(40)   # feel the new strength immediately
			refresh.call()
			save.call())
		parent.add_child(b)
		btns.append(b)
	refresh.call()
	y += 150.0
	if with_effects_toggle and meta != null:
		y = _screen_box(parent, meta, x, y, w)
	if on_language.is_valid() and meta != null:
		var lb := UIKit.button(Loc.t("언어: %s") % Loc.pref_label(meta.profile.language), Vector2(w, 90), Palette.PAPER, Palette.INK, 30)
		lb.position = Vector2(x, y)
		lb.pressed.connect(func():
			meta.profile.language = Loc.next_pref(meta.profile.language)
			Loc.set_pref(meta.profile.language)
			meta.save()
			on_language.call())   # the screen is rebuilt so every label picks up the new language
		parent.add_child(lb)
		y += 110.0
	return y


## One cream box for everything about how the screen looks: "블록 입체감" (three presets for the tile 3D look) and the
## "화면 효과 줄이기" switch. Both apply and save immediately. Returns the y below the box.
const BOX_PAD := 16.0
const STYLE_H := 140.0   # extra height of the block-style row on top
const BOX_H := 286.0 + STYLE_H
const EFFECTS_ROW_Y := 164.0 + STYLE_H
const EFFECTS_ROW_H := 110.0


static func _screen_box(parent: Control, meta: MetaService, x: float, y: float, w: float) -> float:
	var box := Panel.new()
	box.name = "ScreenBox"
	box.position = Vector2(x, y)
	box.size = Vector2(w, BOX_H)
	box.add_theme_stylebox_override("panel", UIKit._chunky(Palette.BTN_CREAM, Palette.BTN_CREAM_EDGE, 8))
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(box)
	# block style: clay (default) or classic
	var sl := UIKit.label(Loc.t("블록 스타일"), 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	sl.position = Vector2(BOX_PAD + 4.0, 12)
	sl.size = Vector2(w - 2.0 * BOX_PAD, 40)
	box.add_child(sl)
	var snames := [Loc.t("기본"), Loc.t("클레이")]
	var sbtns: Array[Button] = []
	var sseg_w := (w - 2.0 * BOX_PAD - 10.0) / 2.0
	var srefresh := func():
		for i in 2:
			sbtns[i].add_theme_stylebox_override("normal", UIKit._chunky(Palette.BUTTON, Palette.BUTTON_EDGE, 8) if i == meta.profile.tile_style else UIKit._chunky(Palette.PAPER, Palette.BTN_CREAM_EDGE, 8))
	for i in 2:
		var sb := UIKit.button(snames[i], Vector2(sseg_w, 70), Palette.PAPER, Palette.INK, 30)
		sb.name = "Style%d" % i
		sb.position = Vector2(BOX_PAD + i * (sseg_w + 10.0), 56)
		var sidx := i
		sb.pressed.connect(func():
			meta.profile.tile_style = sidx
			TileArt.style = sidx
			srefresh.call()
			meta.save())
		box.add_child(sb)
		sbtns.append(sb)
	srefresh.call()
	var sline := ColorRect.new()
	sline.color = Palette.BTN_CREAM_EDGE
	sline.color.a = 0.45
	sline.position = Vector2(BOX_PAD, STYLE_H - 8.0)
	sline.size = Vector2(w - 2.0 * BOX_PAD, 2)
	sline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sline)
	# block depth
	var tl := UIKit.label(Loc.t("블록 입체감"), 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	tl.position = Vector2(BOX_PAD + 4.0, 12 + STYLE_H)
	tl.size = Vector2(w - 2.0 * BOX_PAD, 40)
	box.add_child(tl)
	var names := [Loc.t("약하게"), Loc.t("보통"), Loc.t("강하게")]
	var btns: Array[Button] = []
	var seg_w := (w - 2.0 * BOX_PAD - 2.0 * 10.0) / 3.0
	var refresh := func():
		for i in 3:
			btns[i].add_theme_stylebox_override("normal", UIKit._chunky(Palette.BUTTON, Palette.BUTTON_EDGE, 8) if i == meta.profile.tile_depth else UIKit._chunky(Palette.PAPER, Palette.BTN_CREAM_EDGE, 8))
	for i in 3:
		var b := UIKit.button(names[i], Vector2(seg_w, 80), Palette.PAPER, Palette.INK, 30)
		b.name = "Depth%d" % i
		b.position = Vector2(BOX_PAD + i * (seg_w + 10.0), 58 + STYLE_H)
		var idx := i
		b.pressed.connect(func():
			meta.profile.tile_depth = idx
			TileArt.depth = idx
			refresh.call()
			meta.save())
		box.add_child(b)
		btns.append(b)
	refresh.call()
	var line := ColorRect.new()
	line.color = Palette.BTN_CREAM_EDGE
	line.color.a = 0.45
	line.position = Vector2(BOX_PAD, 152 + STYLE_H)
	line.size = Vector2(w - 2.0 * BOX_PAD, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	# reduced effects
	var row := Panel.new()
	row.name = "EffectsRow"
	row.position = Vector2(0, EFFECTS_ROW_Y)
	row.size = Vector2(w, EFFECTS_ROW_H)
	row.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(row)
	var sw := ToggleSwitch.new()
	sw.name = "EffectsSwitch"
	sw.position = Vector2(w - ToggleSwitch.SIZE_PX.x - BOX_PAD - 4.0, (EFFECTS_ROW_H - ToggleSwitch.SIZE_PX.y) * 0.5)
	sw.set_on(meta.profile.reduced_effects)
	row.add_child(sw)
	var text_w := w - ToggleSwitch.SIZE_PX.x - 2.0 * BOX_PAD - 24.0
	var el := UIKit.label(Loc.t("화면 효과 줄이기"), 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	el.position = Vector2(BOX_PAD + 4.0, 6)
	el.size = Vector2(text_w, 40)
	UIKit.fit(el, 24)
	row.add_child(el)
	var dl := UIKit.label(Loc.t("켜면 움직임이 줄어요. 느린 폰에 좋아요"), 20, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # before the size: an unwrapped label is never narrower than its text
	dl.position = Vector2(BOX_PAD + 4.0, 46)
	dl.size = Vector2(text_w, 60)
	row.add_child(dl)
	# A phone tap arrives as an emulated mouse press (the touch event itself is ignored): handling both would flip the switch twice.
	row.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			meta.profile.reduced_effects = not meta.profile.reduced_effects
			EffectsPref.reduced = meta.profile.reduced_effects
			meta.save()
			sw.set_on(meta.profile.reduced_effects))
	return y + BOX_H + 20.0
