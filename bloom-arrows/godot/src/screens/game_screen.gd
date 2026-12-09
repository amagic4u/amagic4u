class_name GameScreen
extends Control
## One puzzle attempt. Touch: press a tile, drag through connected tiles, release to confirm.
## Dragging back onto the previous tile removes the last step. Ads are never offered during play.

signal finished(cleared: bool, stage_id: int, score: int, collected: int)
signal quit_requested
signal open_garden

const BOARD_ORIGIN_Y := 300.0

var _lay: Dictionary = {}
var _top := 0.0      # notch inset
var _by := 0.0       # bottom UI shift (extra height minus gesture inset)
var _board_dy := 0.0 # board shift: notch plus 40% of extra height

var level: LevelDef
var session: PuzzleSession
var audio: GameAudio
var view: BoardView
var rng := RandomNumberGenerator.new()

var _path: Array[Vector2i] = []
var _dragging := false
var _paused := false
var _ended := false

var _moves_label: Label
var _stage_label: Label
var _goal_label: Label
var _score_label: Label
var _combo_label: Label
var _bar_bg: Panel
var _bar_fill: Panel
var _toast: Label
var _overlay: Control
var mascot: Mascot
var meta: MetaService
var bloom_paths := 0
var _reward: Dictionary = {}


func start(p_level: LevelDef, p_audio: GameAudio, p_meta: MetaService = null) -> void:
	level = p_level
	audio = p_audio
	meta = p_meta
	rng.randomize()
	theme = UIKit.make_theme()
	_lay = Layout.apply(self)
	_top = _lay["top"]
	var extra: float = _lay["h"] - Layout.MIN_H
	_by = extra - _lay["bottom"]
	_board_dy = _top + extra * 0.4
	session = level.new_session(rng)
	_build_ui()
	view = BoardView.new()
	add_child(view)
	view.setup(session.board, Vector2(24, BOARD_ORIGIN_Y + _board_dy), 672.0)
	_refresh_hud()
	audio.play_music("garden")


func _build_ui() -> void:
	add_child(Backdrop.new())
	var band := Panel.new()
	band.position = Vector2(14, 14 + _top)
	band.size = Vector2(692, 246)
	band.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.78), 36))
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)

	_stage_label = UIKit.label("스테이지 %d" % level.stage_id, 34, Palette.INK)
	_stage_label.position = Vector2(130, 36 + _top)
	_stage_label.size = Vector2(340, 56)
	add_child(_stage_label)

	var portrait := Gardener.new()
	portrait.position = Vector2(70, 66 + _top)
	add_child(portrait)
	var tools := ToolIcons.new()
	tools.position = Vector2(300, 1168 + _by)
	add_child(tools)
	var pause := UIKit.button("II", Vector2(84, 84), Palette.PAPER, Palette.INK, 34)
	pause.position = Vector2(620, 1130 + _by)
	pause.pressed.connect(_on_pause)
	add_child(pause)

	var moves_title := UIKit.label("남은 이동", 24, Palette.INK)
	moves_title.position = Vector2(480, 30 + _top)
	moves_title.size = Vector2(216, 32)
	add_child(moves_title)
	_moves_label = UIKit.label("0", 72, Palette.INK)
	_moves_label.position = Vector2(480, 56 + _top)
	_moves_label.size = Vector2(216, 90)
	add_child(_moves_label)

	_goal_label = UIKit.label("", 34, Palette.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_goal_label.position = Vector2(40, 124 + _top)
	_goal_label.size = Vector2(440, 50)
	add_child(_goal_label)

	_bar_bg = Panel.new()
	_bar_bg.position = Vector2(40, 176 + _top)
	_bar_bg.size = Vector2(640, 30)
	_bar_bg.add_theme_stylebox_override("panel", UIKit.box(Palette.PANEL, 15))
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_bg)
	_bar_fill = Panel.new()
	_bar_fill.position = _bar_bg.position + Vector2(4, 4)
	_bar_fill.size = Vector2(0, 22)
	_bar_fill.add_theme_stylebox_override("panel", UIKit.box(Palette.TILE_COLORS[0], 11))
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_fill)

	_score_label = UIKit.label("0", 30, Palette.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_score_label.position = Vector2(440, 214 + _top)
	_score_label.size = Vector2(240, 34)
	add_child(_score_label)
	_combo_label = UIKit.label("", 34, Palette.WARN, HORIZONTAL_ALIGNMENT_LEFT)
	_combo_label.position = Vector2(40, 210 + _top)
	_combo_label.size = Vector2(300, 40)
	add_child(_combo_label)

	_toast = UIKit.label("", 64, Palette.PAPER)
	_toast.add_theme_color_override("font_outline_color", Palette.INK)
	_toast.add_theme_constant_override("outline_size", 14)
	_toast.position = Vector2(60, 560 + _board_dy)
	_toast.z_index = 10
	_toast.size = Vector2(600, 100)
	_toast.modulate.a = 0.0
	add_child(_toast)

	mascot = Mascot.new()
	mascot.position = Vector2(120, 1140 + _by)
	mascot.z_index = 5
	add_child(mascot)
	mascot.react(Mascot.Mood.HAPPY, "이어 볼까요?", 2.4)


func _refresh_hud() -> void:
	_moves_label.text = str(session.moves_left)
	_moves_label.add_theme_color_override("font_color", Palette.WARN if session.moves_left <= 3 else Palette.INK)
	var o := session.objective
	var cur := session.collected if o.type == PuzzleSession.ObjectiveType.COLLECT_COLOR else session.score
	var ratio := clampf(float(cur) / maxf(1.0, o.target_count), 0.0, 1.0)
	if o.type == PuzzleSession.ObjectiveType.COLLECT_COLOR:
		_goal_label.text = "%s %d / %d 모으기" % [_glyph_word(o.target_color), mini(cur, o.target_count), o.target_count]
		_bar_fill.add_theme_stylebox_override("panel", UIKit.box(Palette.tile_color(o.target_color), 11))
	else:
		_goal_label.text = "점수 %d / %d" % [mini(cur, o.target_count), o.target_count]
	_score_label.text = "점수 %d" % session.score if o.type == PuzzleSession.ObjectiveType.COLLECT_COLOR else ""
	_bar_fill.size.x = maxf(0.0, (_bar_bg.size.x - 8.0) * ratio)
	_combo_label.text = "콤보 x%.1f" % Combo.multiplier_for(session.combo.combo) if session.combo.combo >= 2 else ""


static func _glyph_word(color_id: int) -> String:
	return ["●", "◆", "▲", "★", "✿"][posmod(color_id, 5)]


func _input(event: InputEvent) -> void:
	if _paused or _ended or view == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var c := view.point_to_cell(event.position - position)
			if c.x >= 0 and session.board.get_tile(c).type != Tile.Type.EMPTY:
				_dragging = true
				_path = [c]
				audio.play_step(0)
				audio.haptic(10)
				view.set_path(_path)
		elif _dragging:
			_dragging = false
			_commit()
	elif event is InputEventMouseMotion and _dragging:
		_drag_to(event.position - position)


func _drag_to(pt: Vector2) -> void:
	var c := view.point_to_cell(pt)
	if c.x < 0 or c == _path[-1]:
		return
	if _path.size() >= 2 and c == _path[-2]:
		_path.pop_back()  # backtrack cancels the last step
		audio.play_step(_path.size() - 1)
	elif not _path.has(c) and PathRules.is_step_allowed(session.board, _path[-1], c):
		_path.append(c)
		if _path.size() == Combo.BLOOM_LENGTH:
			mascot.react(Mascot.Mood.HAPPY, "블룸 간다!", 1.0)
		audio.play_step(_path.size() - 1)
		audio.haptic(8)
	else:
		return
	view.set_path(_path)


func _commit() -> void:
	var path := _path.duplicate()
	_path = []
	view.set_path(_path)
	if path.size() < PathRules.MIN_PATH_LENGTH:
		return  # a tap or too-short drag is silent: no penalty, no noise
	var removed_preview: Array = []
	if PathRules.validate_path(session.board, path) == PathRules.Result.VALID:
		removed_preview = PathRules.resolve_effects(session.board, path).removed.keys()
	var snap := view.snapshot_removed(removed_preview)
	var r := session.try_apply_path(path)
	if not r.applied:
		audio.play("reject")
		audio.haptic(25)
		_show_toast(_reason_text(r.validation), Palette.WARN, 44)
		mascot.react(Mascot.Mood.OOPS, "앗, 안 이어져요", 1.4)
		return
	view.play_removal(snap)
	if r.tier != Combo.Tier.NONE:
		bloom_paths += 1
	match r.tier:
		Combo.Tier.FULL_BLOOM:
			audio.play("full_bloom")
			audio.haptic(40)
			_show_toast("풀 블룸! +%d" % r.score_gained, Palette.PAPER, 64)
			mascot.react(Mascot.Mood.CHEER, "대단해요!", 1.8)
		Combo.Tier.BLOOM:
			audio.play("bloom")
			audio.haptic(30)
			_show_toast("블룸! +%d" % r.score_gained, Palette.PAPER, 56)
			mascot.react(Mascot.Mood.CHEER, "꽃이 피었어요!", 1.6)
		_:
			audio.play("pop")
			_show_toast("+%d" % r.score_gained, Palette.PAPER, 48)
			mascot.react(Mascot.Mood.HAPPY, "좋아요!", 1.0)
	if r.soft_refreshed and r.state == PuzzleSession.State.IN_PROGRESS:
		_show_toast("보드를 섞었어요", Palette.PAPER, 40)
	_refresh_hud()
	if r.state == PuzzleSession.State.IN_PROGRESS and session.moves_left <= 3:
		mascot.react(Mascot.Mood.WORRIED, "이동이 얼마 안 남았어요", 2.0)
	if r.state != PuzzleSession.State.IN_PROGRESS:
		_end(r.state == PuzzleSession.State.CLEARED)


static func _reason_text(v: int) -> String:
	match v:
		PathRules.Result.COLOR_MISMATCH:
			return "같은 모양, 색만 이어져요"
		PathRules.Result.THORN_BLOCKED:
			return "가시는 지나갈 수 없어요"
		PathRules.Result.NOT_CONNECTED:
			return "이어진 칸만 연결돼요"
		_:
			return "다시 해 보세요"


func _show_toast(text: String, color: Color, size_px: int) -> void:
	_toast.text = text
	_toast.add_theme_font_size_override("font_size", size_px)
	_toast.add_theme_color_override("font_color", color)
	_toast.modulate.a = 1.0
	_toast.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(_toast, "modulate:a", 0.0, 0.9).set_delay(0.35)


func _end(cleared: bool) -> void:
	_ended = true
	if meta != null:
		if cleared:
			_reward = meta.on_stage_cleared(level.stage_id, session.score, bloom_paths)
		else:
			meta.on_stage_failed(session.score, bloom_paths)
	audio.play("win" if cleared else "lose")
	mascot.react(Mascot.Mood.CHEER if cleared else Mascot.Mood.SAD, "해냈어요!" if cleared else "다시 해 봐요", 5.0)
	audio.haptic(50 if cleared else 30)
	await get_tree().create_timer(0.55).timeout
	_show_result(cleared)


func _overlay_base(title: String, title_color: Color) -> Control:
	if _overlay != null:
		_overlay.queue_free()
	_overlay = Control.new()
	_overlay.position = Vector2(-float(_lay["ox"]), 0)
	_overlay.size = Vector2(_lay["w"], _lay["h"])
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.size = _overlay.size
	_overlay.add_child(dim)
	var content := Control.new()   # 720-wide column, vertically centred
	content.position = Vector2(_lay["ox"], (float(_lay["h"]) - Layout.MIN_H) * 0.5)
	content.size = Vector2(Layout.COLUMN_W, Layout.MIN_H)
	_overlay.add_child(content)
	var card := Panel.new()
	card.position = Vector2(60, 330)
	card.size = Vector2(600, 660)
	card.add_theme_stylebox_override("panel", UIKit.box(Palette.BG, 40, Palette.PAPER, 6))
	content.add_child(card)
	var t := UIKit.label(title, 64, title_color)
	t.position = Vector2(60, 370)
	t.size = Vector2(600, 100)
	content.add_child(t)
	add_child(_overlay)
	return content


func _show_result(cleared: bool) -> void:
	audio.play_music("calm")
	var ov := _overlay_base("클리어!" if cleared else "아쉬워요", Palette.GOOD if cleared else Palette.INK)
	var stat := UIKit.label("점수 %d   남은 이동 %d" % [session.score, session.moves_left], 34)
	stat.position = Vector2(60, 470)
	stat.size = Vector2(600, 60)
	ov.add_child(stat)
	if cleared and not _reward.is_empty():
		var rw := UIKit.label("코인 +%d    씨앗 +%d" % [_reward["coins"], _reward["seeds"]], 40, Palette.GOOD)
		rw.position = Vector2(60, 540)
		rw.size = Vector2(600, 64)
		ov.add_child(rw)
	var y := 640.0
	if cleared and meta != null and meta.should_prompt_garden():
		var g := UIKit.button("정원에 심으러 가기", Vector2(480, 100), Palette.ACCENT)
		g.position = Vector2(120, y)
		g.pressed.connect(func(): open_garden.emit())
		ov.add_child(g)
		mascot.react(Mascot.Mood.CHEER, "씨앗을 심어 꽃을 피워요!", 6.0)
		y += 112.0
	var main_btn := UIKit.button("다음 스테이지" if cleared else "다시 도전", Vector2(480, 100), Palette.ACCENT if y == 640.0 else Palette.PAPER)
	main_btn.position = Vector2(120, y)
	main_btn.pressed.connect(func(): finished.emit(cleared, level.stage_id, session.score, session.collected))
	ov.add_child(main_btn)
	y += 112.0
	var menu := UIKit.button("메뉴", Vector2(480, 90), Palette.PAPER, Palette.INK, 30)
	menu.position = Vector2(120, y)
	menu.pressed.connect(func(): quit_requested.emit())
	ov.add_child(menu)


func _on_pause() -> void:
	if _ended:
		return
	audio.play("button")
	_paused = true
	audio.duck(true)
	_dragging = false
	_path = []
	view.set_path(_path)
	var ov := _overlay_base("일시정지", Palette.INK)
	var resume := UIKit.button("계속하기", Vector2(480, 110), Palette.ACCENT)
	resume.position = Vector2(120, 490)
	resume.pressed.connect(func():
		_paused = false
		audio.duck(false)
		_overlay.queue_free())
	ov.add_child(resume)
	var snd := UIKit.button("", Vector2(480, 96), Palette.PAPER, Palette.INK, 32)
	var vib := UIKit.button("", Vector2(480, 96), Palette.PAPER, Palette.INK, 32)
	var refresh := func():
		snd.text = "소리: " + ("켜짐" if audio.sound_on else "꺼짐")
		vib.text = "진동: " + ("켜짐" if audio.vibration_on else "꺼짐")
	refresh.call()
	snd.position = Vector2(120, 620)
	vib.position = Vector2(120, 730)
	snd.pressed.connect(func():
		audio.sound_on = not audio.sound_on
		audio.set_music_on(audio.sound_on)
		refresh.call())
	vib.pressed.connect(func():
		audio.vibration_on = not audio.vibration_on
		refresh.call())
	ov.add_child(snd)
	ov.add_child(vib)
	var quit := UIKit.button("메뉴로", Vector2(480, 96), Palette.PAPER, Palette.INK, 32)
	quit.position = Vector2(120, 810)
	quit.pressed.connect(func(): quit_requested.emit())
	ov.add_child(quit)
