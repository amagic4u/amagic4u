class_name HomeScreen
extends Control
## Title/home: play next stage, garden, daily missions, attendance, settings. Red dots show claimable rewards.

signal play_requested
signal garden_requested

var meta: MetaService
var audio: GameAudio
var mascot: Mascot
var _overlay: Control
var _lay: Dictionary = {}
var _top := 0.0
var _mid := 0.0   # vertical shift of centre content
var _by := 0.0    # vertical shift of bottom content
var _badges := {}
var _coins: Label
var _seeds: Label
var _play: Button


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
	var title := UIKit.label("Bloom Arrows", 76, Palette.INK)
	title.add_theme_color_override("font_outline_color", Palette.PAPER)
	title.add_theme_constant_override("outline_size", 16)
	title.position = Vector2(30, 150 + _top + _mid * 0.6)
	title.size = Vector2(660, 110)
	add_child(title)
	var sub := UIKit.label("화살표를 이어 정원을 가꿔요", 30, Palette.INK)
	sub.position = Vector2(30, 262 + _top + _mid * 0.6)
	sub.size = Vector2(660, 44)
	add_child(sub)

	var top := Panel.new()
	top.position = Vector2(14, 14 + _top)
	top.size = Vector2(692, 96)
	top.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.8), 40))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	_coins = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_coins.position = Vector2(44, 32 + _top)
	_coins.size = Vector2(200, 52)
	add_child(_coins)
	_seeds = UIKit.label("", 32, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_seeds.position = Vector2(250, 32 + _top)
	_seeds.size = Vector2(200, 52)
	add_child(_seeds)
	var gear := UIKit.button("설정", Vector2(150, 76), Palette.PAPER, Palette.INK, 28)
	gear.position = Vector2(548, 24 + _top)
	gear.pressed.connect(_show_settings)
	add_child(gear)

	mascot = Mascot.new()
	mascot.position = Vector2(360, 640 + _mid)
	mascot.scale = Vector2(1.6, 1.6)
	mascot.z_index = 3
	mascot.bubble_above = true
	add_child(mascot)
	mascot.react(Mascot.Mood.HAPPY, _greeting(), 4.0)

	_play = UIKit.button("", Vector2(560, 132), Palette.ACCENT, Palette.INK, 48)
	_play.position = Vector2(80, 880 + _mid)
	_play.pressed.connect(func():
		audio.play("button")
		play_requested.emit())
	add_child(_play)

	var defs := [["정원", "garden", Vector2(40, 1050 + _by)], ["미션", "missions", Vector2(260, 1050 + _by)], ["출석", "attendance", Vector2(480, 1050 + _by)]]
	for d in defs:
		var b := UIKit.button(d[0], Vector2(200, 110), Palette.PAPER, Palette.INK, 34)
		b.position = d[2]
		var key: String = d[1]
		b.pressed.connect(func(): _on_tab(key))
		add_child(b)
		var dot := Panel.new()
		dot.size = Vector2(30, 30)
		dot.position = d[2] + Vector2(160, 8)
		dot.add_theme_stylebox_override("panel", UIKit.box(Palette.WARN, 15, Palette.PAPER, 4))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		dot.z_index = 4
		add_child(dot)
		_badges[key] = dot


func _greeting() -> String:
	if meta.should_prompt_garden():
		return "씨앗이 생겼어요! 정원으로 가요"
	if meta.profile.highest_cleared == 0:
		return "처음이에요? 같이 시작해요!"
	return "오늘도 꽃을 피워 볼까요?"


func _refresh() -> void:
	_coins.text = "코인 %d" % meta.profile.coins
	_seeds.text = "씨앗 %d" % meta.profile.seeds
	_play.text = "스테이지 %d 시작" % meta.next_stage()
	DailyMissions.ensure_today(meta.profile.missions, meta.today())
	var claimable := false
	for it in meta.profile.missions["items"]:
		if DailyMissions.is_complete(it) and not it["claimed"]:
			claimable = true
	_badges["missions"].visible = claimable
	_badges["attendance"].visible = Attendance.can_claim(meta.profile.attendance, meta.today())
	_badges["garden"].visible = meta.should_prompt_garden() or not meta.profile.garden.find_merge(meta.now()).is_empty()


func _on_tab(key: String) -> void:
	audio.play("button")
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
	dim.color = Color(0, 0, 0, 0.55)
	dim.position = Vector2(-float(_lay["ox"]), 0)
	dim.size = Vector2(_lay["w"], _lay["h"])
	_overlay.add_child(dim)
	var card := Panel.new()
	card.position = Vector2(40, (float(_lay["h"]) - height) / 2.0)
	card.size = Vector2(640, height)
	card.add_theme_stylebox_override("panel", UIKit.box(Palette.BG, 40, Palette.PAPER, 6))
	_overlay.add_child(card)
	var t := UIKit.label(title, 52, Palette.INK)
	t.position = Vector2(40, card.position.y + 24)
	t.size = Vector2(640, 80)
	_overlay.add_child(t)
	var close := UIKit.button("닫기", Vector2(300, 90), Palette.PAPER, Palette.INK, 32)
	close.position = Vector2(210, card.position.y + height - 114)
	close.pressed.connect(func():
		audio.play("button")
		close_overlay()
		_refresh())
	_overlay.add_child(close)
	_overlay.z_index = 20
	add_child(_overlay)
	return _overlay


func close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


func _show_missions() -> void:
	var ov := _panel("오늘의 미션", 760)
	var y := 400.0
	var items: Array = meta.profile.missions["items"]
	for idx in items.size():
		var it: Dictionary = items[idx]
		var row := Panel.new()
		row.position = Vector2(70, y)
		row.size = Vector2(580, 150)
		row.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.85), 28))
		ov.add_child(row)
		var txt := UIKit.label(DailyMissions.title(it), 30, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		txt.position = Vector2(92, y + 12)
		txt.size = Vector2(380, 50)
		ov.add_child(txt)
		var prog := UIKit.label("%d / %d   코인 +%d 씨앗 +%d" % [it["progress"], it["target"], it["coins"], it["seeds"]], 24, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
		prog.position = Vector2(92, y + 70)
		prog.size = Vector2(380, 40)
		ov.add_child(prog)
		var claim := UIKit.button("받기" if not it["claimed"] else "완료", Vector2(130, 80), Palette.ACCENT, Palette.INK, 28)
		claim.position = Vector2(500, y + 36)
		claim.disabled = it["claimed"] or not DailyMissions.is_complete(it)
		var i := idx
		claim.pressed.connect(func():
			var r := meta.claim_mission(i)
			if r["ok"]:
				audio.play("bloom")
				_show_missions())
		ov.add_child(claim)
		y += 170.0


func _show_attendance() -> void:
	var ov := _panel("7일 출석", 820)
	var today := meta.today()
	var next := Attendance.next_day(meta.profile.attendance, today)
	var can := Attendance.can_claim(meta.profile.attendance, today)
	var done := int(meta.profile.attendance["streak"]) if not can else next - 1
	for d in 7:
		var col := d % 4
		var row := d / 4
		var r := Panel.new()
		r.position = Vector2(66 + col * 150, 410 + row * 190)
		r.size = Vector2(136, 170)
		var got := d < done
		var cur := can and d == next - 1
		r.add_theme_stylebox_override("panel", UIKit.box(Palette.ACCENT if cur else (Color("CFE8C4") if got else Color(1, 1, 1, 0.85)), 24, Palette.WARN if cur else Color(0, 0, 0, 0), 4))
		ov.add_child(r)
		var rw: Array = Attendance.REWARDS[d]
		var l := UIKit.label("%d일\n코인 %d\n씨앗 %d" % [d + 1, rw[0], rw[1]], 24, Palette.INK)
		l.position = r.position
		l.size = r.size
		ov.add_child(l)
		if got:
			var ck := UIKit.label("✓", 44, Palette.GOOD)
			ck.position = r.position + Vector2(0, -6)
			ck.size = Vector2(136, 50)
			ov.add_child(ck)
	var claim := UIKit.button("오늘 출석 받기" if can else "내일 또 만나요", Vector2(420, 100), Palette.ACCENT, Palette.INK, 34)
	claim.position = Vector2(150, 820)
	claim.disabled = not can
	claim.pressed.connect(func():
		var res := meta.claim_attendance()
		if res["ok"]:
			audio.play("win")
			_show_attendance())
	ov.add_child(claim)


func _show_settings() -> void:
	audio.play("button")
	var ov := _panel("설정", 640)
	var defs := [["소리", "sound"], ["음악", "music"], ["진동", "vibration"]]
	var y := 400.0
	for d in defs:
		var key: String = d[1]
		var b := UIKit.button("", Vector2(480, 96), Palette.PAPER, Palette.INK, 32)
		b.position = Vector2(120, y)
		var upd := func():
			var on: bool = (audio.sound_on if key == "sound" else (audio.music_on if key == "music" else audio.vibration_on))
			b.text = "%s: %s" % [d[0], "켜짐" if on else "꺼짐"]
		upd.call()
		b.pressed.connect(func():
			match key:
				"sound":
					audio.sound_on = not audio.sound_on
				"music":
					audio.set_music_on(not audio.music_on)
				_:
					audio.vibration_on = not audio.vibration_on
			meta.profile.sound_on = audio.sound_on
			meta.profile.music_on = audio.music_on
			meta.profile.vibration_on = audio.vibration_on
			meta.save()
			upd.call())
		ov.add_child(b)
		y += 116.0
