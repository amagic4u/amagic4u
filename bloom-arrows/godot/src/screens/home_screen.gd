class_name HomeScreen
extends Control
## Title/home: play next stage, garden, daily missions, attendance, settings. Red dots show claimable rewards.

signal play_requested
signal garden_requested
signal story_requested
signal language_changed

var meta: MetaService
var ads: AdGate
var _box_btn: Button
var audio: GameAudio
var mascot: Mascot
var _overlay: Control
var _lay: Dictionary = {}
var _card_y := 0.0   # top of the open popup card (content is positioned relative to it)
var _top := 0.0
var _mid := 0.0   # vertical shift of centre content
var _by := 0.0    # vertical shift of bottom content
var _badges := {}
var _coins: Label
var _seeds: Label
var _play: Button
var _time_clock: Control


func start(p_meta: MetaService, p_audio: GameAudio) -> void:
	meta = p_meta
	audio = p_audio
	theme = UIKit.make_theme()
	_lay = Layout.apply(self)
	_top = _lay["top"]
	var extra: float = _lay["h"] - Layout.MIN_H
	_mid = extra * 0.45
	_by = extra - _lay["bottom"]
	add_child(Backdrop.new())
	_build()
	audio.play_music("calm")
	_refresh()


func _build() -> void:
	var title := UIKit.label(Tips.APP_NAME, 76, Palette.INK)
	title.add_theme_color_override("font_outline_color", Palette.PAPER)
	title.add_theme_constant_override("outline_size", 16)
	title.position = Vector2(30, 122 + _top + _mid * 0.6)
	title.size = Vector2(660, 110)
	add_child(title)
	var sub := UIKit.label(Loc.t("같은 꽃씨를 이어 정원을 가꿔요"), 30, Palette.INK)
	sub.position = Vector2(30, 234 + _top + _mid * 0.6)
	sub.size = Vector2(660, 44)
	add_child(sub)

	# resource res_box: same height and baseline as the two round buttons on its right
	var top := Panel.new()
	var res_box := StyleBoxFlat.new()
	res_box.bg_color = Color(Color("FBF3DF"), 0.94)
	res_box.border_color = Color("A86F3E")
	res_box.set_border_width_all(6)
	res_box.set_corner_radius_all(38)
	res_box.anti_aliasing = true
	res_box.shadow_color = Color(0, 0, 0, 0.18)
	res_box.shadow_size = 6
	res_box.shadow_offset = Vector2(0, 3)
	top.add_theme_stylebox_override("panel", res_box)
	top.position = Vector2(Metrics.EDGE, 24 + _top)
	top.size = Vector2(424, 76)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var row_y := 24.0 + _top
	_coins = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_coins.position = Vector2(90, row_y)
	var ci := UIKit.icon("coin", 46.0)
	if ci != null:
		ci.position = Vector2(34, row_y + 15)
		add_child(ci)
	_coins.size = Vector2(130, 76)
	add_child(_coins)
	_seeds = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_seeds.position = Vector2(292, row_y)
	var si := UIKit.icon("seed", 46.0)
	if si != null:
		si.position = Vector2(236, row_y + 15)
		add_child(si)
	_seeds.size = Vector2(140, 76)
	add_child(_seeds)
	var how := UIKit.button("?", Vector2(76, 76), Palette.PAPER, Palette.INK, 36)
	how.position = Vector2(720.0 - Metrics.EDGE - 150.0 - Metrics.GAP_S - 76.0, 24 + _top)
	how.pressed.connect(_show_how_to)
	add_child(how)
	var gear := UIKit.button(Loc.t("설정"), Vector2(150, 76), Palette.PAPER, Palette.INK, 28)
	gear.position = Vector2(720.0 - Metrics.EDGE - 150.0, 24 + _top)
	gear.pressed.connect(_show_settings)
	add_child(gear)

	mascot = Mascot.new()
	# Feet must end above the start button (top = 880 + _mid) with a gap, so she never stands on it.
	const FEET_DY := 143.0   # mascot origin -> soles, at scale 2.3 (measured on a phone screenshot)
	var feet_y := 880.0 + _mid - Metrics.GAP_M
	var shadow := GroundShadow.new()
	shadow.radius = 120.0
	shadow.position = Vector2(372, feet_y - 4.0)
	shadow.z_index = 2
	add_child(shadow)
	mascot.position = Vector2(372, feet_y - FEET_DY)
	mascot.scale = Vector2(2.3, 2.3)
	mascot.z_index = 3
	mascot.bubble_above = true
	mascot.bubble_min_y = 282.0 + _top + _mid * 0.6   # below the title + subtitle block
	add_child(mascot)
	mascot.react(Mascot.Mood.HAPPY, _greeting(), 4.0)

	_box_btn = UIKit.ad_button(Loc.t("선물 상자"), Vector2(250, 84), Palette.PAPER, 28)
	_box_btn.position = Vector2(720.0 - Metrics.EDGE - 250.0, 880.0 + _mid - Metrics.GAP_S - 84.0)
	_box_btn.pressed.connect(_on_box)
	add_child(_box_btn)

	_play = UIKit.button("", Vector2(720.0 - 2.0 * Metrics.EDGE, 132), Palette.ACCENT, Palette.INK, 48)
	_play.position = Vector2(Metrics.EDGE, 880 + _mid)
	_play.pressed.connect(func():
		play_requested.emit())
	add_child(_play)
	_time_clock = _PlayClock.new()   # clock on the start button marks a timed stage
	_time_clock.position = Vector2(34, 132.0 * 0.5 - 28.0)
	_time_clock.size = Vector2(56, 56)
	_time_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_clock.visible = false
	_play.add_child(_time_clock)
	var map_btn := UIKit.button(Loc.t("지도"), Vector2(150, 84), Palette.PAPER, Palette.INK, 28)
	map_btn.position = Vector2(Metrics.EDGE + Metrics.GAP_XS, 880.0 + _mid - Metrics.GAP_S - 84.0)
	map_btn.pressed.connect(_show_stage_map)
	add_child(map_btn)

	var tab_w := (720.0 - 2.0 * Metrics.EDGE - 2.0 * Metrics.GAP_M) / 3.0
	var tab_y := 1044.0 + _by
	var defs := [[Loc.t("정원"), "garden", Vector2(Metrics.EDGE, tab_y)], [Loc.t("미션"), "missions", Vector2(Metrics.EDGE + tab_w + Metrics.GAP_M, tab_y)], [Loc.t("출석"), "attendance", Vector2(Metrics.EDGE + 2.0 * (tab_w + Metrics.GAP_M), tab_y)]]
	for d in defs:
		var b := UIKit.button(d[0], Vector2(tab_w, 110), Palette.PAPER, Palette.INK, 34)
		b.position = d[2]
		var key: String = d[1]
		b.pressed.connect(func(): _on_tab(key))
		add_child(b)
		var dot := Panel.new()
		dot.size = Vector2(30, 30)
		dot.position = d[2] + Vector2(tab_w - 40.0, 8)
		dot.add_theme_stylebox_override("panel", UIKit.box(Palette.WARN, 15, Palette.PAPER, 4))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		dot.z_index = 4
		add_child(dot)
		_badges[key] = dot


func _greeting() -> String:
	if meta.should_prompt_garden():
		return Loc.t("씨앗이 생겼어요! 정원으로 가요")
	if meta.profile.highest_cleared == 0:
		return Loc.t("처음이에요? 같이 시작해요!")
	return Loc.t("오늘도 꽃을 피워 볼까요?")


func _refresh() -> void:
	_coins.text = Loc.t("코인 %d") % meta.profile.coins
	_seeds.text = Loc.t("씨앗 %d") % meta.profile.seeds
	_play.text = Loc.t("스테이지 %d 시작") % meta.next_stage()
	var _lv := LevelLoader.load_stage(maxi(meta.next_stage(), 1))
	_time_clock.visible = _lv["ok"] and _lv["level"].time_limit > 0
	DailyMissions.ensure_today(meta.profile.missions, meta.today())
	var claimable := false
	for it in meta.profile.missions["items"]:
		if DailyMissions.is_complete(it) and not it["claimed"]:
			claimable = true
	_box_btn.visible = ads != null and ads.can_offer(AdPolicy.Placement.DAILY_BOX)
	_badges["missions"].visible = claimable
	_badges["attendance"].visible = Attendance.can_claim(meta.profile.attendance, meta.today())
	_badges["garden"].visible = meta.should_prompt_garden() or not meta.profile.garden.find_merge(meta.now()).is_empty()


func _on_box() -> void:
	if ads == null:
		return
	ads.request(AdPolicy.Placement.DAILY_BOX, "", func():
		var r := meta.claim_daily_box()
		audio.play("bloom")
		mascot.react(Mascot.Mood.CHEER, Loc.t("코인 +%d, 씨앗 +%d") % [r["coins"], r["seeds"]], 3.0)
		_refresh())


## Offered right after start-up when seeds were earned offline: one more copy for an ad.
func offer_offline_double(seeds: int) -> void:
	if ads == null or seeds <= 0 or not ads.can_offer(AdPolicy.Placement.OFFLINE_DOUBLE, "offline"):
		return
	var ov := _panel(Loc.t("자는 동안 모은 씨앗"), 470)
	var y := _card_y
	var l := UIKit.label(Loc.t("씨앗 %d개를 받았어요") % seeds, 38, Palette.INK)
	l.position = Vector2(40, y + 190)
	l.size = Vector2(640, 60)
	ov.add_child(l)
	var b := UIKit.ad_button("×2  (+%d)" % seeds, Vector2(460, 96), Palette.ACCENT, 36)
	b.position = Vector2(130, y + 290)
	b.pressed.connect(func():
		ads.request(AdPolicy.Placement.OFFLINE_DOUBLE, "offline", func():
			meta.grant_offline_double(seeds)
			close_overlay()
			mascot.react(Mascot.Mood.CHEER, Loc.t("씨앗이 두 배가 됐어요!"), 3.0)
			_refresh()))
	ov.add_child(b)


func _on_tab(key: String) -> void:
	match key:
		"garden":
			garden_requested.emit()
		"missions":
			_show_missions()
		"attendance":
			_show_attendance()


func _panel(title: String, height: float) -> Control:
	close_overlay()
	_overlay = Control.new()
	_overlay.size = Vector2(Layout.COLUMN_W, _lay["h"])
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.66)
	dim.position = Vector2(-float(_lay["ox"]), 0)
	dim.size = Vector2(_lay["w"], _lay["h"])
	_overlay.add_child(dim)
	var card := SignPanel.new()
	card.position = Vector2(40, (float(_lay["h"]) - height) / 2.0)
	_card_y = card.position.y
	card.size = Vector2(640, height)
	card.ropes = true
	card.ribbon_y = 14.0
	card.ribbon_h = 100.0
	_overlay.add_child(card)
	PopupStyle.add_title(_overlay, title, 40.0, card.position.y, 640.0)
	PopupStyle.dismiss_on_outside(dim, Rect2(card.position, card.size), func():
		close_overlay()
		_refresh())
	_overlay.z_index = 20
	add_child(_overlay)
	return _overlay


func handle_back() -> bool:
	if _overlay != null:
		close_overlay()
		_refresh()
		return true
	return false


func close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


func _show_missions() -> void:
	var ov := _panel(Loc.t("오늘의 미션"), 720)
	var y := _card_y + 140.0
	var items: Array = meta.profile.missions["items"]
	for idx in items.size():
		var it: Dictionary = items[idx]
		var row := Panel.new()
		row.position = Vector2(PopupStyle.INNER_X, y)
		row.size = Vector2(PopupStyle.INNER_W, 160)
		row.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.85), 28))
		ov.add_child(row)
		var txt := UIKit.label(DailyMissions.title(it), 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		txt.position = Vector2(124, y + 12)
		txt.size = Vector2(350, 50)
		ov.add_child(txt)
		var extra := Loc.t("  힌트 +1") if int(it["kind"]) in MetaService.HINT_MISSION_KINDS else ""
		if int(it["kind"]) in MetaService.BUFF_MISSION_KINDS:
			extra = Loc.t("  성장 2배")
		var prog := UIKit.label(Loc.t("진행 %d / %d") % [it["progress"], it["target"]], 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		prog.position = Vector2(124, y + 66)
		prog.size = Vector2(350, 34)
		ov.add_child(prog)
		var rew := UIKit.label(Loc.t("코인 +%d  씨앗 +%d%s") % [it["coins"], it["seeds"], extra], 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		rew.position = Vector2(124, y + 104)
		rew.size = Vector2(350, 34)
		ov.add_child(rew)
		var claim := UIKit.button(Loc.t("받기") if not it["claimed"] else Loc.t("완료"), Vector2(116, 76), Palette.ACCENT, Palette.INK, 28)
		claim.position = Vector2(490, y + 42)
		claim.set_meta("axis", "row")   # right end of a mission row, not a centred button
		claim.disabled = it["claimed"] or not DailyMissions.is_complete(it)
		var i := idx
		claim.pressed.connect(func():
			var r := meta.claim_mission(i)
			if r["ok"]:
				audio.play("bloom")
				_show_missions())
		ov.add_child(claim)
		y += 176.0


func _show_attendance() -> void:
	var ov := _panel(Loc.t("7일 출석"), 760)
	var today := meta.today()
	var next := Attendance.next_day(meta.profile.attendance, today)
	var can := Attendance.can_claim(meta.profile.attendance, today)
	var done := int(meta.profile.attendance["streak"]) if not can else next - 1
	for d in 7:
		var col := d % 4
		var row := d / 4
		var r := Panel.new()
		r.position = Vector2(PopupStyle.INNER_X + col * 134, _card_y + 180.0 + row * 190)
		r.size = Vector2(118, 170)
		var got := d < done
		var cur := can and d == next - 1
		r.add_theme_stylebox_override("panel", UIKit.box(Palette.ACCENT if cur else (Color("CFE8C4") if got else Color(1, 1, 1, 0.85)), 24, Palette.WARN if cur else Color(0, 0, 0, 0), 4))
		ov.add_child(r)
		var rw: Array = Attendance.REWARDS[d]
		var hint_line := Loc.t("\n힌트 1") if (d + 1) in MetaService.HINT_ATTENDANCE_DAYS else ""
		if (d + 1) in MetaService.BUFF_ATTENDANCE_DAYS:
			hint_line = Loc.t("\n성장 2배")
		var l := UIKit.label(Loc.t("%d일\n코인 %d\n씨앗 %d%s") % [d + 1, rw[0], rw[1], hint_line], 24, Palette.INK)
		l.position = r.position
		l.size = r.size
		l.set_meta("axis", "grid")   # one cell of the 4-column grid: centred in its cell, not on the popup axis
		ov.add_child(l)
		if got:
			var ck := UIKit.label("✓", 44, Palette.GOOD)
			ck.position = r.position + Vector2(76, 2)
			ck.size = Vector2(40, 40)
			ov.add_child(ck)
	var claim := UIKit.button(Loc.t("오늘 출석 받기") if can else Loc.t("내일 또 만나요"), Vector2(420, 100), Palette.ACCENT, Palette.INK, 34)
	claim.position = Vector2(150, _card_y + 590.0)
	claim.disabled = not can
	claim.pressed.connect(func():
		Trace.mark("attendance claim pre")
		var res := meta.claim_attendance()
		Trace.mark("attendance claim saved ok=%s" % str(res["ok"]))
		if res["ok"]:
			audio.play("win")
			Trace.mark("attendance rebuild pre")
			_show_attendance()
			Trace.mark("attendance rebuild post"))
	ov.add_child(claim)


func _show_stage_map() -> void:
	const H := 900.0
	var ov := _panel(Loc.t("스테이지 지도"), H)
	var card_y := (float(_lay["h"]) - H) / 2.0
	var sc := ScrollContainer.new()
	sc.position = Vector2(PopupStyle.INNER_X + 4, card_y + 126)
	sc.size = Vector2(PopupStyle.INNER_W - 8, 600)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ov.add_child(sc)
	var map := StageMap.new()
	map.setup(meta.profile.highest_cleared, sc.size.x)
	map.custom_minimum_size = map.size
	sc.add_child(map)
	var cur := mini(meta.next_stage(), StageMap.COUNT)
	sc.set_deferred("scroll_vertical", int(maxf(0.0, map.node_y(cur) - sc.size.y * 0.5)))
	var legend := _Legend.new()
	legend.position = Vector2(PopupStyle.INNER_X, card_y + 126 + 612)
	legend.size = Vector2(PopupStyle.INNER_W, 40)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(legend)
	PopupStyle.line(ov, Loc.t("스테이지 %d / %d") % [cur, StageMap.COUNT], card_y + 126 + 656, 28, Palette.INK)


func _show_how_to() -> void:
	var ov := _panel(Loc.t("게임 방법"), 780)
	var card_y := (float(_lay["h"]) - 780.0) / 2.0
	HowToPanel.build(ov, Rect2(PopupStyle.INNER_X + 4, card_y + 130, PopupStyle.INNER_W - 8, 580), 0, func():
		close_overlay()
		story_requested.emit())


func _show_settings() -> void:
	const SETTINGS_H := 760.0   # tall enough for every row incl. the language button
	var ov := _panel(Loc.t("설정"), SETTINGS_H)
	var card_y := (float(_lay["h"]) - SETTINGS_H) / 2.0
	SettingsPanel.build(ov, audio, meta, PopupStyle.INNER_X + 4, card_y + 130.0, PopupStyle.INNER_W - 8, true, func(): language_changed.emit())


class _PlayClock extends Control:
	func _draw() -> void:
		StageMap.clock(self, size * 0.5, 26.0)


## Legend under the stage map: boss star and timed-stage clock.
class _Legend extends Control:
	func _draw() -> void:
		var f := UIKit.font()
		var y := size.y * 0.5
		StarRow.star(self, Vector2(90, y), 13.0, Color("F2B01E"))
		draw_string(f, Vector2(110, y + 9), Loc.t("보스"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.INK)
		StageMap.clock(self, Vector2(250, y), 13.0)
		draw_string(f, Vector2(270, y + 9), Loc.t("시간 제한"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.INK)
