class_name GameScreen
extends Control
## One puzzle attempt. Touch: press a tile, drag through connected tiles, release to confirm.
## Dragging back onto the previous tile removes the last step. Ads are never offered during play.

signal finished(cleared: bool, stage_id: int, score: int, collected: int)
signal quit_requested
signal open_garden
signal open_yard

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
var _mplate: Panel
var _moves_title: Label
var _mdiv: ColorRect
var _combo_pill: Panel
var _edge: UrgencyEdge
var _urg_tw: Tween
var _urgency := 0
var _stat_label: Label
var _score_label: Label
var _combo_label: Label
var _vine: VineBar
var _demo: FingerDemo
var _toast: Label
var _overlay: Control
var mascot: Mascot
var meta: MetaService
var ads: AdGate
var _attempt_id := ""
var _coin_revives := 0   # coin revives used in this attempt (price rises each time)
var _rec_bloom := 0     # progress already credited to missions by earlier failures of this attempt
var _rec_score := 0
const REVIVE_MOVES := 3
var bloom_paths := 0
var _longest_path := 0   # longest applied path / highest combo of this attempt (for badges)
var _max_combo := 0
var _reward: Dictionary = {}
var fx: Fx
var _flash: ColorRect
var _shake := 0.0
var _zoom := 0.0
var _count: Countdown   # 3-2-1 before play (and before a stage clock runs on); null when none is on
var _start_moves := 1
var assist_moves := 0    # free moves after repeated failures (also counted inside booster_moves)
var booster_moves := 0   # extra moves from the start booster; they never count toward the stars
var _shown_score := 0
var _last_moves := -1
var _bar_tw: Tween
var _mission_chip: MissionChip
var _hint_btn: Button
var _bomb_btn: Button
var _portrait: Gardener
var _last_stars := [true, false, false]
var _last_combo := 0
var _hud_seen := false   # the first HUD refresh only sets the start state
var _bomb_uses := 0
var _time_bar: TimeBar
var _last_tick := -1
var _hints_used := 0
var _hint_token := 0   # invalidates the auto-hide timer of an older hint
var challenge := false   # weekly challenge board: own record and rewards, no stage progress (set before start())
var daily := false   # with challenge: today's board instead of the weekly one
var secret := false   # with challenge: a secret board ("나비 길", "달빛 정원", "씨앗 지키기", "꿈의 정원") opened by the garden
var _backdrop: Backdrop
var challenge_best := false   # the finished challenge attempt beat the week's best score


func start(p_level: LevelDef, p_audio: GameAudio, p_meta: MetaService = null) -> void:
	level = p_level
	audio = p_audio
	meta = p_meta
	rng.randomize()
	_attempt_id = "%d-%d" % [level.stage_id, Time.get_ticks_msec()]
	_coin_revives = 0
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
	view.setup(session.board, Vector2(32, BOARD_ORIGIN_Y + _board_dy - 28.0), 656.0)
	fx = Fx.new()
	fx.reduced = meta != null and meta.profile.reduced_effects
	view.reduced = fx.reduced
	var mix := session.objective.type == PuzzleSession.ObjectiveType.MIX
	if not session.board.dark.is_empty():
		var asleep := {}
		for c in session.marks:
			if session.board.is_dark(c):
				asleep[c] = true
		view.show_night(session.board.dark, asleep)
		_backdrop.modulate = Color(0.5, 0.56, 0.86) if not mix else Color(0.74, 0.78, 0.95)   # evening; dusk when half the board has light
	if not session.board.seeds.is_empty():
		view.show_seeds(session.board.seeds)
	if view.night == null or mix:
		view.show_marks(session.marks)
	for layer in [view.night, view.seed_layer, view.mark_layer]:
		if layer != null:
			layer.goal = _vine.position + Vector2(VineBar.MEDAL_R, _vine.size.y * 0.5)
	add_child(fx)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.position = Vector2(-float(_lay["ox"]), 0)
	_flash.size = Vector2(_lay["w"], _lay["h"])
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.z_index = 9
	add_child(_flash)
	_edge = UrgencyEdge.new()
	_edge.position = _flash.position
	_edge.size = _flash.size
	_edge.reduced = fx.reduced
	_edge.z_index = 8
	add_child(_edge)
	session.moves_left += booster_moves
	_start_moves = maxi(1, session.moves_left - booster_moves)
	DisplayServer.screen_set_keep_on(true)   # screen must not dim mid-puzzle
	_refresh_hud()
	audio.play_music("garden")
	_start_tutorial()
	if _demo == null:   # the very first puzzle opens with the finger demo instead
		_start_countdown()


## 3-2-1 over the board. The stage clock waits; a press on the screen starts at once.
func _start_countdown() -> void:
	if _count != null:
		_count.queue_free()
	_count = Countdown.new()
	_count.name = "Countdown"
	_count.reduced = fx.reduced
	_count.size = Vector2(300, 300)
	_count.position = view.cell_center(Vector2i.ZERO).lerp(view.cell_center(Vector2i(session.board.width - 1, session.board.height - 1)), 0.5) - _count.size * 0.5
	_count.z_index = 11
	var c := _count
	c.beat.connect(func(n: int):
		audio.play("bloom" if n == 0 else "tick")
		audio.haptic(30 if n == 0 else 12)
		if n == 0:
			fx.ring(c.position + c.size * 0.5, Color("FFD36B"), 60, 210, 0.45))
	c.finished.connect(func():
		if _count == c:
			_count = null
		c.queue_free())
	c.visible = not _paused
	add_child(c)


func counting() -> bool:
	return _count != null


## First puzzle: a looping finger demo. Later puzzles: a one-time card when a new mechanic appears.
func _start_tutorial() -> void:
	var secret_tip: String = ["butterfly", "moonlight", "seeds", "dream"][SecretGarden.kind_of_stage(level.stage_id)]
	if meta != null and secret and not meta.has_seen(secret_tip):
		_show_tip(secret_tip)
	if meta == null or challenge:
		return
	meta.funnel_start(level.stage_id)
	_show_chapter_banner()
	if Boss.is_boss(level.stage_id) and level.intro == "" and meta.has_seen("basic"):
		mascot.react(Mascot.Mood.WORRIED, Loc.t("보스 정원이에요! 힘내요"), 3.0)
	if assist_moves > 0:
		mascot.react(Mascot.Mood.CHEER, Loc.t("힘내요! 이동 +%d 도와드려요") % assist_moves, 3.5)
	elif booster_moves > 0:
		mascot.react(Mascot.Mood.HAPPY, Loc.t("이동 +%d 적용!") % booster_moves, 3.0)
	if level.stage_id <= 2 and not meta.has_seen("basic"):
		var path := _demo_path()
		if path.size() >= 3:
			var pts: Array[Vector2] = []
			for c in path:
				pts.append(view.cell_center(c))
			_demo = FingerDemo.new()
			add_child(_demo)
			_demo.setup(pts, not fx.reduced)
			mascot.react(Mascot.Mood.HAPPY, Loc.t("같은 색 칸을 3개 이상 이어요!"), 6.0)
		return
	if level.intro != "" and Tips.TIPS.has(level.intro) and not meta.has_seen(level.intro):
		_show_tip(level.intro)
		return
	if session.mission_shape != Shapes.Kind.NONE and not meta.has_seen("mission"):
		_show_tip("mission")
		return
	if level.time_limit > 0 and not meta.has_seen("time"):
		_show_tip("time")
		return
	if level.stage_id >= 4 and not meta.has_seen("combo"):   # first minutes: long paths and combos pay more
		_show_tip("combo")
		return
	var line := Story.line_for(level.stage_id)
	if line != "" and not meta.has_seen(Story.seen_key(level.stage_id)):
		mascot.react(Mascot.Mood.HAPPY, line, 4.5)
		meta.mark_seen(Story.seen_key(level.stage_id))


## One-time banner "Chapter N - name" on the first stage of chapters 2-10. Never blocks input.
func _show_chapter_banner() -> void:
	if not Chapters.is_start(level.stage_id) or meta.has_seen("chapter_%d" % level.stage_id):
		return
	meta.mark_seen("chapter_%d" % level.stage_id)
	var ch := Chapters.of(level.stage_id)
	var b := UIKit.label(Loc.t("제 %d장  %s") % [ch, Loc.t(Chapters.chapter_name(ch))], 38, Palette.INK, HORIZONTAL_ALIGNMENT_CENTER)
	b.position = Vector2(60, 256)
	b.size = Vector2(600, 68)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_color_override("font_outline_color", Palette.PAPER)
	b.add_theme_constant_override("outline_size", 10)
	b.z_index = 8
	b.modulate.a = 0.0
	add_child(b)
	var tw := create_tween()
	tw.tween_property(b, "modulate:a", 1.0, 0.4)
	tw.tween_interval(1.8)
	tw.tween_property(b, "modulate:a", 0.0, 0.6)
	tw.tween_callback(b.queue_free)


func _demo_path() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = level.stage_id * 7919
	var p := GreedyBot.choose_path(session, r, 400)
	if p.size() >= 3 and PathRules.validate_path(session.board, p) == PathRules.Result.VALID:
		return p
	return []


func _end_demo() -> void:
	if _demo != null:
		_demo.queue_free()
		_demo = null
	if meta != null:
		meta.mark_seen("basic")


func _show_tip(id: String) -> void:
	var tip := Tips.tip(id)
	_paused = true
	_dragging = false
	var dismiss := func():
		meta.mark_seen(id)
		_resume()
	var ov := _overlay_base(tip["title"], Palette.INK, 370.0, 580.0, dismiss)
	# A tip card appears by itself right before play, so a tap ANYWHERE (card included) closes it.
	var catcher := Control.new()
	catcher.name = "TipCatcher"
	catcher.size = _overlay.size
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
			dismiss.call())
	_overlay.add_child(catcher)
	var hint := PopupStyle.line(ov, Loc.t("화면을 누르면 닫혀요"), 896, 24, Color(Palette.INK, 0.6))
	hint.size.y = 40
	var sample := TileSample.new()
	sample.position = Vector2(80, 540)
	sample.size = Vector2(560, 140)
	sample.setup(tip["tiles"], 120.0)
	ov.add_child(sample)
	PopupStyle.body(ov, tip["body"], 692, 192, 30, Palette.INK)   # wraps inside the safe column, shrinks to fit


func _show_how_to() -> void:
	var ov := _overlay_base(Loc.t("게임 방법"), Palette.INK, 310.0, 790.0, _on_pause)
	HowToPanel.build(ov, Rect2(118, 480, 484, 548))


func _hud_label(text: String, px: int, col: Color, r: Rect2, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UIKit.label(text, px, col, align)
	l.position = r.position
	l.size = r.size
	add_child(l)
	return l


func _build_ui() -> void:
	_backdrop = Backdrop.new()
	add_child(_backdrop)
	if Chapters.is_fixed(level.stage_id) and not challenge:
		var ctint := ColorRect.new()   # each chapter has its own faint colour wash
		ctint.color = Chapters.tint(Chapters.of(level.stage_id))
		ctint.position = Vector2(-1000, -1000)
		ctint.size = Vector2(Layout.COLUMN_W + 2000, 6000)
		ctint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ctint)
	if Boss.is_boss(level.stage_id) and not challenge:
		var tint := ColorRect.new()   # warmer light on boss stages
		tint.color = Color(1.0, 0.55, 0.25, 0.10)
		tint.position = Vector2(-1000, -1000)
		tint.size = Vector2(Layout.COLUMN_W + 2000, 6000)
		tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tint)
	var hud := HudLayout.rects(_top)
	var band := HudFrame.new()
	band.position = hud["band"].position
	band.size = hud["band"].size
	add_child(band)

	var chap := Chapters.of(level.stage_id) if not challenge else 0
	if chap > 0:   # which chapter this stage belongs to, always visible (home shows the same pill)
		var cchip := UIKit.chip(Loc.t("제 %d장  %s") % [chap, Loc.t(Chapters.chapter_name(chap))], hud["chapter"].size, 22)
		cchip.name = "ChapterChip"
		cchip.position = hud["chapter"].position
		add_child(cchip)

	var stage_text := (Loc.t("오늘의 보드") if daily else Loc.t("이번 주 챌린지")) if challenge else Loc.t("스테이지 %d") % level.stage_id
	if secret:
		stage_text = SecretGarden.title_of(level.stage_id)
	var plaque_w := clampf(UIKit.bold_font().get_string_size(stage_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 56.0, 190.0, hud["stage"].size.x)
	var plaque := Panel.new()   # small wooden plaque, same wood as the popup title boards
	plaque.position = hud["stage"].position
	plaque.size = Vector2(plaque_w, hud["stage"].size.y)
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()   # dark wood + gold edge: the same plate as the moves value and the goal bar
	psb.bg_color = Color("5A3A1E", 0.96)
	psb.set_corner_radius_all(int(plaque.size.y * 0.5))
	psb.set_border_width_all(3)
	psb.border_color = Color("D9B46C")
	psb.shadow_color = Color(0, 0, 0, 0.22)
	psb.shadow_size = 4
	psb.shadow_offset = Vector2(0, 2)
	psb.anti_aliasing = true
	plaque.add_theme_stylebox_override("panel", psb)
	add_child(plaque)
	_stage_label = _hud_label(stage_text, 32, Color("FFF8E6"), Rect2(plaque.position + Vector2(0, -1), plaque.size), HORIZONTAL_ALIGNMENT_CENTER)
	_stage_label.add_theme_color_override("font_outline_color", Color("2E1B0C"))
	_stage_label.add_theme_constant_override("outline_size", 8)
	_stage_label.add_theme_font_override("font", UIKit.bold_font())
	UIKit.fit(_stage_label, Metrics.FONT_SMALL)
	UIKit.center_on_baseline(_stage_label, Rect2(plaque.position, plaque.size))

	_portrait = Gardener.new()
	_portrait.position = HudLayout.PORTRAIT_CENTER + Vector2(0, _top)
	_portrait.scale = Vector2.ONE * HudLayout.PORTRAIT_SCALE
	add_child(_portrait)
	var pause := UIKit.button("", Vector2(84, 84), Palette.PAPER, Palette.INK, 34)
	if ArtLib.has("btn_round"):
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sb := ArtLib.nine("btn_round", 0, 0, 0, 0)
			if st == "pressed":
				sb.modulate_color = Color(0.86, 0.86, 0.86)
			pause.add_theme_stylebox_override(st, sb)
	pause.position = Vector2(620, 1130 + _by)
	Glyph.attach(pause, Glyph.Kind.PAUSE)
	pause.pressed.connect(_on_pause)
	add_child(pause)

	_mplate = Panel.new()   # dark wood plate: the moves number is the most important HUD value
	_mplate.position = hud["moves_plate"].position
	_mplate.size = hud["moves_plate"].size
	_mplate.pivot_offset = _mplate.size * 0.5
	_mplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mplate)
	_style_moves_plate(0)
	_moves_title = _hud_label(Loc.t("남은 이동"), Metrics.FONT_SMALL, Color("FFE2A0"), hud["moves_title"], HORIZONTAL_ALIGNMENT_CENTER)
	_mdiv = ColorRect.new()   # thin rule between the caption and the value
	_mdiv.color = Color("FFE2A0", 0.35)
	_mdiv.size = Vector2(110, 2)
	_mdiv.position = Vector2(hud["moves_plate"].position.x + 25.0, hud["moves_title"].end.y + 2.0)
	_mdiv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mdiv)
	_moves_label = _hud_label("0", 54, Color("FFF8E6"), hud["moves"], HORIZONTAL_ALIGNMENT_CENTER)
	_moves_label.add_theme_color_override("font_outline_color", Color("3A2410"))
	_moves_label.add_theme_constant_override("outline_size", 8)
	_moves_label.add_theme_font_override("font", UIKit.bold_font())
	_moves_title.add_theme_font_override("font", UIKit.bold_font())
	UIKit.center_on_baseline(_moves_label, hud["moves"])
	UIKit.center_on_baseline(_moves_title, hud["moves_title"])
	_vine = VineBar.new()
	_vine.position = hud["vine"].position
	_vine.size = hud["vine"].size
	_vine.reduced = meta != null and meta.profile.reduced_effects
	if session.objective.type == PuzzleSession.ObjectiveType.COLLECT_COLOR:
		_vine.icon_tile = Tile.arrow(session.objective.target_color)
	if session.objective.type in LevelLoader.MARKED:
		_vine.secret_kind = SecretGarden.kind_of_stage(level.stage_id)
	add_child(_vine)
	_score_label = _hud_label(Loc.t("점수 0"), 28, Color("9A5A22"), hud["score"])
	_score_label.add_theme_color_override("font_outline_color", Color("FFF8E6"))
	_score_label.add_theme_constant_override("outline_size", 5)
	_combo_pill = Panel.new()   # orange pill that pops in while a combo is running
	_combo_pill.position = hud["combo"].position
	_combo_pill.size = hud["combo"].size
	_combo_pill.pivot_offset = _combo_pill.size * 0.5
	_combo_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color("E8703A")
	csb.set_corner_radius_all(19)
	csb.set_border_width_all(3)
	csb.border_color = Color("FFF3D6")
	csb.shadow_color = Color(0, 0, 0, 0.2)
	csb.shadow_size = 3
	csb.anti_aliasing = true
	_combo_pill.add_theme_stylebox_override("panel", csb)
	_combo_pill.modulate.a = 0.0
	add_child(_combo_pill)
	_combo_label = _hud_label("", 24, Color("FFF8E6"), hud["combo"], HORIZONTAL_ALIGNMENT_CENTER)
	_combo_label.add_theme_font_override("font", UIKit.bold_font())
	UIKit.center_on_baseline(_combo_label, hud["combo"])
	_combo_label.add_theme_color_override("font_outline_color", Color("7A3210"))
	_combo_label.add_theme_constant_override("outline_size", 5)
	_combo_label.pivot_offset = _combo_label.size * 0.5

	_toast = UIKit.label("", 64, Palette.PAPER)
	_toast.add_theme_color_override("font_outline_color", Palette.INK)
	_toast.add_theme_constant_override("outline_size", 14)
	_toast.position = Vector2(60, 560 + _board_dy)
	_toast.z_index = 10
	_toast.size = Vector2(600, 100)
	_toast.modulate.a = 0.0
	add_child(_toast)

	mascot = Mascot.new()
	mascot.auto_hide = true   # only appears while it has something to say
	mascot.bubble_side_offset = Vector2(62.0, -150.0)   # beside her head, not down by the hint button
	mascot.position = Vector2(125, 1155 + _by)
	mascot.scale = Vector2(1.45, 1.45)
	mascot.z_index = 5
	add_child(mascot)
	mascot.react(Mascot.Mood.HAPPY, Loc.t("이어 볼까요?"), 2.4)
	if session.mission_shape != Shapes.Kind.NONE:
		_mission_chip = MissionChip.new()
		_mission_chip.position = Vector2(430, 1132 + _by)
		_mission_chip.z_index = 4
		add_child(_mission_chip)
		_mission_chip.setup(session.mission_shape, session.mission_target)
	if session.time_limit > 0.0:
		_time_bar = TimeBar.new()
		_time_bar.size = hud["time"].size
		_time_bar.position = hud["time"].position
		_time_bar.z_index = 3
		add_child(_time_bar)
		_time_bar.setup(session.time_limit, meta != null and meta.profile.reduced_effects)
	if meta != null:
		_hint_btn = UIKit.button("", Vector2(118, 84), Palette.PAPER, Palette.INK, 28)
		if ArtLib.has("btn_round"):
			for st in ["normal", "hover", "pressed", "disabled"]:
				var sb := ArtLib.nine("btn_round", 0, 0, 0, 0)
				if st == "pressed":
					sb.modulate_color = Color(0.86, 0.86, 0.86)
				_hint_btn.add_theme_stylebox_override(st, sb)
		_hint_btn.position = Vector2(298, 1130 + _by)
		_hint_btn.z_index = 4
		_hint_btn.pressed.connect(_on_hint)
		add_child(_hint_btn)
		_refresh_hint_button()
		if not challenge and level.stage_id >= MetaService.BOMB_TOOL_FROM_STAGE:
			_bomb_btn = UIKit.button("", Vector2(118, 84), Palette.PAPER, Palette.INK, 26)
			for st in ["normal", "hover", "pressed", "disabled"]:
				var bsb := ArtLib.nine("btn_round", 0, 0, 0, 0) if ArtLib.has("btn_round") else null
				if bsb != null:
					if st == "pressed":
						bsb.modulate_color = Color(0.86, 0.86, 0.86)
					_bomb_btn.add_theme_stylebox_override(st, bsb)
			_bomb_btn.position = Vector2(170, 1130 + _by)
			_bomb_btn.z_index = 4
			_bomb_btn.pressed.connect(_on_bomb)
			add_child(_bomb_btn)
			_refresh_bomb_button()


func _exit_tree() -> void:
	DisplayServer.screen_set_keep_on(false)


func _process(delta: float) -> void:
	if _count != null:
		_count.visible = not _paused and not _ended   # it waits out of sight while a card or menu is open
	if _count != null and not _paused and not _ended:
		_count.advance(minf(delta, 0.1))   # the slow first frame of a screen does not eat the 3
	if _time_bar != null and _count == null and not _paused and not _ended and session.state == PuzzleSession.State.IN_PROGRESS:
		var expired := session.tick(delta)
		_time_bar.set_time(session.time_left)
		var whole := ceili(session.time_left)
		if whole != _last_tick and whole <= TimeLimit.TICK_SECONDS and whole > 0:
			audio.play("warn")
		_last_tick = whole
		_update_urgency()
		if expired:
			_dragging = false
			_path = []
			view.set_path(_path)
			mascot.react(Mascot.Mood.OOPS, Loc.t("시간이 다 됐어요"), 3.0)
			_end(false)
	if _shake > 0.0 or _zoom > 0.0:
		_shake = maxf(0.0, _shake - 70.0 * delta)
		_zoom = maxf(0.0, _zoom - 0.12 * delta)
		var o := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
		var mid := view.cell_center(Vector2i(session.board.width / 2, session.board.height / 2))
		view.scale = Vector2.ONE * (1.0 + _zoom)
		view.position = o - mid * _zoom   # zooms about the middle of the board
		fx.position = o * 0.5
	elif view != null and (view.position != Vector2.ZERO or view.scale != Vector2.ONE):
		view.position = Vector2.ZERO
		view.scale = Vector2.ONE
		fx.position = Vector2.ZERO


func _punch(c: Control, strength := 1.3) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(strength, strength)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash_screen(alpha: float, tint := Color.WHITE) -> void:
	if fx != null and fx.reduced:
		return
	_flash.color = Color(tint, alpha)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.35)


func _refresh_hud() -> void:
	_moves_label.text = str(session.moves_left)
	if _last_moves != -1 and session.moves_left != _last_moves:
		_punch(_moves_label, 1.25)
		if session.moves_left <= 3 and session.moves_left > 0:
			audio.play("warn")
			audio.haptic(20)
	_last_moves = session.moves_left
	var o := session.objective
	var collect := o.type != PuzzleSession.ObjectiveType.SCORE   # something is counted: tiles of a colour or butterflies
	var cur := session.collected if collect else session.score
	var shown := mini(cur, o.target_count)
	var ratio := clampf(float(cur) / maxf(1.0, o.target_count), 0.0, 1.0)
	if collect:
		_vine.caption = "%d / %d" % [shown, o.target_count]
		_vine.flower_color = [ButterflyArt.WINGS[0], MoonArt.PETAL, SeedArt.PETAL, DreamArt.PETALS[0]][_vine.secret_kind] if _vine.secret_kind >= 0 else Palette.tile_color(o.target_color)
	else:
		_vine.caption = "%d / %d" % [shown, o.target_count]
	if collect and session.score != _shown_score:
		var from := _shown_score
		_shown_score = session.score
		var tw := create_tween()
		tw.tween_method(func(v: float): _score_label.text = Loc.t("점수 %d") % int(v), float(from), float(session.score), 0.4)
		_punch(_score_label, 1.15)
	elif not collect:
		var left := maxi(0, o.target_count - cur)
		_score_label.text = Loc.t("%d점 남음") % left if left > 0 else Loc.t("목표 달성!")
	var has_shape := session.mission_shape != Shapes.Kind.NONE
	var star2 := session.mission_count >= session.mission_target if has_shape and session.mission_target > 0 else float(_eff_moves()) / float(maxi(1, _start_moves)) >= 0.25
	var star3 := _eff_moves() >= Stars.need_for_third(_start_moves, level.star_moves)
	_vine.set_stars([true, star2, star3])
	if _hud_seen and ((star2 and not _last_stars[1]) or (star3 and not _last_stars[2])):
		_portrait.cheer()
	_last_stars = [true, star2, star3]
	if _bar_tw != null and _bar_tw.is_valid():
		_bar_tw.kill()
	if ratio > _vine.ratio + 0.001:
		_vine.pulse()
	_bar_tw = create_tween()
	_bar_tw.tween_property(_vine, "ratio", ratio, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var running := session.combo.combo >= 2
	var combo_text := Loc.t("콤보 x%.1f") % Combo.multiplier_for(session.combo.combo) if running else ""
	if combo_text != _combo_label.text and combo_text != "":
		_punch(_combo_pill, 1.0 + minf(0.5, session.combo.combo * 0.1))
		_punch(_combo_label, 1.0 + minf(0.5, session.combo.combo * 0.1))
	_combo_label.text = combo_text
	UIKit.fit(_combo_label, 16)
	UIKit.recenter(_combo_label)
	if _hud_seen and running and session.combo.combo > _last_combo:
		_portrait.cheer(session.combo.combo >= 3)
	_last_combo = session.combo.combo
	_hud_seen = true
	create_tween().tween_property(_combo_pill, "modulate:a", 1.0 if running else 0.0, 0.18)
	_update_urgency()


## Dark wood plate behind the moves number. level 0 = calm, 1 = three moves or fewer, 2 = the last move.
func _style_moves_plate(level_: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = [Color("5A3A1E", 0.94), Color("6E2A18", 0.96), Color("7C1E14", 0.97)][level_]
	sb.set_corner_radius_all(22)
	sb.set_border_width_all(3 if level_ == 0 else 4)
	sb.border_color = [Color("D9B46C"), Color("FF9A6B"), Color("FF5A3C")][level_]
	if level_ > 0:
		sb.shadow_color = Color(1.0, 0.35, 0.2, 0.45)
		sb.shadow_size = 10
	sb.anti_aliasing = true
	_mplate.add_theme_stylebox_override("panel", sb)


## Combines moves left and time left into one urgency level and shows it on the plate, the number and the screen edge.
func _urgency_level() -> int:
	var lv := 0
	if session.moves_left == 1:
		lv = 2
	elif session.moves_left <= 3 and session.moves_left > 0:
		lv = 1
	if session.time_limit > 0.0 and session.state == PuzzleSession.State.IN_PROGRESS:
		if session.time_left <= TimeLimit.TICK_SECONDS and session.time_left > 0.0:
			lv = 2
		elif TimeLimit.is_warning(session.time_left):
			lv = maxi(lv, 1)
	return lv


func _update_urgency() -> void:
	var lv := _urgency_level()
	if lv == _urgency:
		return
	_urgency = lv
	_portrait.urgency = maxi(lv, 0)
	_style_moves_plate(lv)
	_edge.level = lv
	_moves_label.add_theme_color_override("font_color", [Color("FFF8E6"), Color("FFB380"), Color("FF7A55")][lv])
	_moves_title.text = Loc.t("마지막 이동!") if session.moves_left == 1 else Loc.t("남은 이동")
	_moves_title.add_theme_color_override("font_color", Color("FFD0A0") if lv > 0 else Color("FFE2A0"))
	_mdiv.color = Color("FFD0A0", 0.4) if lv > 0 else Color("FFE2A0", 0.35)
	UIKit.fit(_moves_title, Metrics.FONT_MIN_FIT)
	UIKit.recenter(_moves_title)
	if _urg_tw != null and _urg_tw.is_valid():
		_urg_tw.kill()
	_mplate.scale = Vector2.ONE
	if lv > 0 and not fx.reduced:   # the plate breathes; faster on the last move
		_urg_tw = create_tween().set_loops()
		var span := 0.7 if lv == 1 else 0.38
		_urg_tw.tween_property(_mplate, "scale", Vector2(1.06, 1.06), span).set_trans(Tween.TRANS_SINE)
		_urg_tw.tween_property(_mplate, "scale", Vector2.ONE, span).set_trans(Tween.TRANS_SINE)


static func _glyph_word(color_id: int) -> String:
	return [Loc.t("씨앗"), Loc.t("새싹"), Loc.t("잎"), Loc.t("꽃"), Loc.t("열매")][posmod(color_id, 5)]   # same order as the tile items (TileArt._draw_item)


func _input(event: InputEvent) -> void:
	if _paused and not _ended and (_overlay == null or not is_instance_valid(_overlay)):
		# Self-heal: paused with no menu on screen means the flag got stuck (phone report: touch dead until pause > resume).
		Trace.mark("heal stuck pause")
		_paused = false
		audio.duck(false)
	if _paused or _ended or view == null:
		if event is InputEventMouseButton and event.pressed:
			Trace.mark("press ignored paused=%s ended=%s view=%s" % [_paused, _ended, view != null])
		return
	if _count != null and event is InputEventMouseButton and event.pressed:
		_count.skip()   # ready early: this very press already draws
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _dragging:
		_dragging = false   # a release was lost (touch cancelled by a screen change): start clean
		_path = []
		view.set_path(_path)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var c := view.point_to_cell(event.position - position)
			if c.x >= 0 and session.board.is_dark(c):   # no sound of its colour, only the reason
				_show_toast(_reason_text(PathRules.Result.DARK), Palette.WARN, 36)
			elif c.x >= 0 and session.board.get_tile(c).type != Tile.Type.EMPTY:
				Trace.mark("press cell %d,%d" % [c.x, c.y])
				_dragging = true
				_path = [c]
				audio.play_step(0, _path_color())
				audio.haptic(10)
				fx.ring(view.cell_center(c), Color.WHITE, 16, 52, 0.25)
				view.set_path(_path)
		elif _dragging:
			_dragging = false
			_commit()
	elif event is InputEventMouseMotion and _dragging:
		_drag_to(event.position - position)


## Colour id of the path being drawn (first arrow tile), -1 when it has none yet. Drives the per-colour step timbre.
func _path_color() -> int:
	return PathRules.resolve_path_color(session.board, _path)


func _drag_to(pt: Vector2) -> void:
	var c := view.point_to_cell(pt)
	if c.x < 0 or c == _path[-1]:
		return
	var hop := PathRules.resolve_jump_overshoot(session.board, _path, c)
	if _path.size() >= 2 and c == _path[-2]:
		_path.pop_back()  # backtrack cancels the last step
		audio.play_step(_path.size() - 1, _path_color())
	elif not hop.is_empty():   # sliding over the cell between a jump tile and its target: skip that cell
		_path.assign(hop)
		audio.play_step(_path.size() - 1, _path_color())
		audio.haptic(8)
		fx.ring(view.cell_center(c), Color.WHITE, 16, 52, 0.25)
	elif not _path.has(c) and PathRules.is_step_allowed(session.board, _path[-1], c) \
			and PathRules.validate_path(session.board, _path + [c], false) == PathRules.Result.VALID:
		_path.append(c)
		if _path.size() == Combo.BLOOM_LENGTH:
			mascot.react(Mascot.Mood.HAPPY, Loc.t("블룸 간다!"), 1.0)
		audio.play_step(_path.size() - 1, _path_color())
		audio.haptic(8)
		fx.ring(view.cell_center(c), Color.WHITE, 16, 52, 0.25)
	else:
		return
	view.set_path(_path)


func _commit() -> void:
	Trace.mark("commit pre len=%d" % _path.size())
	var path := _path.duplicate()
	_path = []
	view.set_path(_path)
	if path.size() < PathRules.MIN_PATH_LENGTH:
		return  # a tap or too-short drag is silent: no penalty, no noise
	var removed_preview: Array = []
	var ice_cracked: Array = []
	if PathRules.validate_path(session.board, path) == PathRules.Result.VALID:
		var eff := PathRules.resolve_effects(session.board, path)
		removed_preview = eff.removed.keys()
		ice_cracked = eff.ice_cracked.duplicate()
	var path_color := PathRules.resolve_path_color(session.board, path)
	var has_bomb := false
	var has_rainbow := false
	var portals: Array = []
	var rakes: Array = []
	for p in path:
		match session.board.get_tile(p).type:
			Tile.Type.BOMB:
				has_bomb = true
			Tile.Type.RAINBOW:
				has_rainbow = true
			Tile.Type.PORTAL:
				portals.append(p)
			Tile.Type.RAKE:
				rakes.append(p)
	var snap := view.snapshot_removed(removed_preview)
	var r := session.try_apply_path(path)
	if r.applied:
		_end_demo()
	if not r.applied:
		audio.play("reject")
		audio.haptic(25)
		_show_toast(_reason_text(r.validation), Palette.WARN, 44)
		mascot.react(Mascot.Mood.OOPS, Loc.t("앗, 안 이어져요"), 1.4)
		return
	Trace.mark("commit applied")
	_show_secret_goals(r, path)
	_longest_path = maxi(_longest_path, path.size())
	_max_combo = maxi(_max_combo, r.combo)
	var show := Fx.score_tier(r.score_gained)   # the points decide how big the show is (path length and combo are already in them)
	var hold: float = 0.0 if fx.reduced else Fx.TIER_HOLD[show]
	var delays: Array[float] = Cascade.delays(snap.size(), fx.reduced)
	for i in delays.size():
		delays[i] += hold
	view.play_removal(snap, delays)
	var per_tile := Fx.petals_per_tile(snap.size(), show)
	for i in snap.size():
		var g: Dictionary = snap[i]
		var at := view.cell_center(g["cell"])
		var col := Palette.tile_color(g["tile"].color_id)
		_after(delays[i], func():
			fx.burst(at, col, per_tile, 260.0 + 40.0 * show)
			if show >= 1 and i % 2 == 0:
				fx.burst(at, Color("FFE9A8"), 1, 180.0, 3)
			if i < 8:
				audio.play_removal_tone(i, g["tile"].color_id))
	var end_pos := view.cell_center(path[-1])
	var gold := r.combo >= 3 or show >= 2
	_score_show(show, hold, end_pos, Palette.tile_color(maxi(path_color, 0)), gold)
	Trace.mark("commit fx queued")
	_special_effects(has_bomb, has_rainbow, ice_cracked, portals, snap, path_color, rakes)
	if r.tier != Combo.Tier.NONE:
		bloom_paths += 1
	match r.tier:
		Combo.Tier.FULL_BLOOM:
			audio.play("full_bloom")
			audio.play("whoosh")
			_flash_screen(0.5)
			fx.confetti(float(_lay["w"]), 36)
			_show_toast(Loc.t("풀 블룸! +%d") % r.score_gained, _score_color(show), maxi(64, Fx.TIER_TEXT[show]))
			mascot.react(Mascot.Mood.CHEER, Loc.t("대단해요!"), 1.8)
		Combo.Tier.BLOOM:
			audio.play("bloom")
			_flash_screen(0.25)
			_show_toast(Loc.t("블룸! +%d") % r.score_gained, _score_color(show), maxi(56, Fx.TIER_TEXT[show]))
			mascot.react(Mascot.Mood.CHEER, Loc.t("꽃이 피었어요!"), 1.6)
		_:
			audio.play("pop")
			fx.float_text(end_pos - Vector2(0, 40), "+%d" % r.score_gained, _score_color(show), Fx.TIER_TEXT[show])
			mascot.react(Mascot.Mood.HAPPY, Loc.t("좋아요!"), 1.0)
	if not r.trampled.is_empty():   # said last: no praise for stepping on a seed
		mascot.react(Mascot.Mood.OOPS, Loc.t("앗, 씨앗!"), 1.6)
	if r.combo >= 2:
		audio.play_combo(r.combo - 2)
	if r.combo >= 3:
		fx.float_text(end_pos - Vector2(0, 110), Loc.t("콤보 ×%d") % r.combo, Color("FFD36B"), 34 + mini(r.combo, 8) * 3)
	if r.combo >= 5:
		_flash_screen(0.18, Color("FFE9A8"))
	if r.soft_refreshed and r.state == PuzzleSession.State.IN_PROGRESS:
		_show_toast(Loc.t("보드를 섞었어요"), Palette.PAPER, 40)
	if r.mission_done:
		_mission_complete(r)
	_refresh_hud()
	if r.state == PuzzleSession.State.IN_PROGRESS and session.moves_left <= 3:
		mascot.react(Mascot.Mood.WORRIED, Loc.t("이동이 얼마 안 남았어요"), 2.0)
	if r.state != PuzzleSession.State.IN_PROGRESS:
		_end(r.state == PuzzleSession.State.CLEARED)


static func _score_color(show: int) -> Color:
	return [Palette.PAPER, Color("FFF0B8"), Color("FFD86B"), Color("FFC234")][show]


## The part of a move's show that grows with its points: ring, big flower, shake, a short lean-in, lights that carry the points to the score.
func _score_show(show: int, hold: float, at: Vector2, col: Color, gold: bool) -> void:
	audio.haptic(Fx.TIER_HAPTIC[show])
	var ring_col := Color("FFD36B") if gold else Palette.PAPER
	_after(hold, func():
		fx.ring(at, ring_col, 30, 150.0 + 40.0 * show, 0.45)
		if show >= 2:
			fx.bloom(at, col, 120.0 + 90.0 * (show - 2))
			fx.ring(at, col, 20, 110.0 + 60.0 * show, 0.6)
			audio.play("whoosh")
		if show >= 3:
			_flash_screen(0.35, Color("FFE9A8"))
		_shake = maxf(_shake, Fx.TIER_SHAKE[show])
		if not fx.reduced:
			_zoom = maxf(_zoom, Fx.TIER_ZOOM[show])
		var goal := _score_label.global_position - global_position + _score_label.size * _score_label.scale * 0.5
		fx.fly(at, goal, Color("FFD86B"), Fx.TIER_ORBS[show], func():
			if is_instance_valid(_score_label):
				_punch(_score_label, 1.1 + 0.08 * show)))


## Runs `fn` after `delay` seconds (immediately when 0). Skipped if the screen ended or was freed meanwhile.
func _after(delay: float, fn: Callable) -> void:
	if delay <= 0.0:
		fn.call()
		return
	get_tree().create_timer(delay).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			fn.call())


## Extra flair for special tiles in the path: bomb shockwave, rainbow sweep, ice cracks, portal swirls.
## Bonus shape completed: ribbon + petals, score text, and the reward item that now sits on the path's last cell.
func _refresh_bomb_button() -> void:
	if _bomb_btn == null:
		return
	var left := MetaService.BOMB_TOOL_PER_ATTEMPT - _bomb_uses
	_bomb_btn.text = Loc.t("폭탄 %d") % MetaService.BOMB_TOOL_PRICE
	_bomb_btn.add_theme_font_size_override("font_size", UIKit.fit_font(_bomb_btn.text, 26, 96.0, 20))
	_bomb_btn.modulate.a = 1.0 if left > 0 else 0.5


## Bomb tool: pays coins (or a rewarded ad when the coins are short) and puts one bomb tile on a normal tile.
## Moves left that count for the stars: the booster's moves are used up last, so they never help.
func _eff_moves() -> int:
	return maxi(0, session.moves_left - booster_moves)


func _on_bomb() -> void:
	if _paused or _ended or meta == null or view == null or _dragging:
		return
	if _bomb_uses >= MetaService.BOMB_TOOL_PER_ATTEMPT:
		mascot.react(Mascot.Mood.WORRIED, Loc.t("이번 판의 폭탄을 다 썼어요"), 2.0)
		return
	var price := MetaService.BOMB_TOOL_PRICE
	if meta.can_afford(price):
		if meta.spend_coins(price):
			_drop_bomb()
	elif ads != null and ads.can_offer(AdPolicy.Placement.BOMB_TOOL, _attempt_id):
		ads.request(AdPolicy.Placement.BOMB_TOOL, _attempt_id, func(): _drop_bomb(), true, _ad_missed)
	else:
		mascot.react(Mascot.Mood.WORRIED, Loc.t("코인이 %d 필요해요") % price, 2.0)


func _drop_bomb() -> void:
	var cells: Array[Vector2i] = []
	for y in session.board.height:
		for x in session.board.width:
			var c := Vector2i(x, y)
			var t := session.board.get_tile(c)
			if t.type == Tile.Type.ARROW and t.obstacle == Tile.Obstacle.NONE and not _path.has(c) and not session.board.is_dark(c) and not session.board.seeds.has(c):
				cells.append(c)
	if cells.is_empty():
		return
	var pick := cells[rng.randi_range(0, cells.size() - 1)]
	session.board.set_tile(pick, Tile.of(Tile.Type.BOMB))
	_bomb_uses += 1
	view.pop_cell(pick)
	fx.ring(view.cell_center(pick), Color("FF9A3C"), 18, 70, 0.4)
	audio.play("star")
	audio.haptic(20)
	mascot.react(Mascot.Mood.HAPPY, Loc.t("폭탄이 생겼어요!"), 1.8)
	_refresh_bomb_button()


func _refresh_hint_button() -> void:
	if _hint_btn == null or meta == null:
		return
	var n: int = meta.profile.hints
	_hint_btn.text = Loc.t("힌트 %d") % n if n > 0 else Loc.t("힌트 +")


## Secret boards: every layer shows its own part of what the path did (butterflies on it, seeds beside it, flowers it lit).
func _show_secret_goals(r: PuzzleSession.MoveResult, path: Array) -> void:
	if not r.lit.is_empty():
		view.night.light(r.lit, r.visited.filter(func(c: Vector2i) -> bool: return r.lit.has(c)), path)
	if view.seed_layer != null:
		view.seed_layer.apply(r.watered, r.visited.filter(func(c: Vector2i) -> bool: return r.watered.has(c)), r.trampled, path)
	var met := r.visited.filter(func(c: Vector2i) -> bool: return path.has(c))
	if not met.is_empty():
		view.mark_layer.fly_away(met)
		for c in met:
			fx.ring(view.cell_center(c), ButterflyArt.WINGS[ButterflyMarks.kind_of(c)], 18, 90, 0.45)
	if not r.visited.is_empty():
		audio.play("star")
	if not r.trampled.is_empty():
		audio.play("warn")
		audio.haptic(25)
		_show_toast(Loc.t("씨앗을 밟았어요. 처음부터 다시 자라요"), Palette.PAPER, 34)


## Shows one valid path for a few seconds. Costs one hint; an empty stock opens the "get hints" sheet instead.
func _on_hint() -> void:
	if _paused or _ended or meta == null or view == null:
		return
	if _hints_used >= MetaService.HINT_USES_PER_ATTEMPT:
		mascot.react(Mascot.Mood.WORRIED, Loc.t("이번 판의 힌트를 다 썼어요"), 2.0)
		return
	if meta.profile.hints <= 0:
		_show_hint_shop()
		return
	var pending := session.mission_shape if session.mission_count < session.mission_target else Shapes.Kind.NONE
	var path := Hint.find(session.board, pending, session.marks)
	if path.is_empty():
		mascot.react(Mascot.Mood.WORRIED, Loc.t("이을 수 있는 길이 안 보여요"), 2.0)
		return
	meta.use_hint()
	_hints_used += 1
	_refresh_hint_button()
	view.set_hint_path(path)
	audio.play("star")
	var shows_mission := pending != Shapes.Kind.NONE and Shapes.contains(path, pending)
	mascot.react(Mascot.Mood.HAPPY, Loc.t("보너스 모양이에요!") if shows_mission else Loc.t("이 길을 이어 봐요!"), 2.0)
	_hint_token += 1
	var token := _hint_token
	await get_tree().create_timer(3.5).timeout
	if token == _hint_token and view != null:
		view.set_hint_path([] as Array[Vector2i])


func _clear_hint() -> void:
	if view != null and not view.hint_path.is_empty():
		_hint_token += 1
		view.set_hint_path([] as Array[Vector2i])


## Out of hints: watch an ad (+1) or spend coins (+1). Both are optional, the game never needs a hint.
func _show_hint_shop() -> void:
	_paused = true
	audio.duck(true)
	var ad_ok := ads != null and ads.can_offer(AdPolicy.Placement.HINT, _attempt_id)
	var ov := _overlay_base(Loc.t("힌트가 없어요"), Palette.INK, 400.0, 120.0 + (102.0 if ad_ok else 0.0) + 92.0 + 60.0, _resume)
	var y := 520.0
	if ad_ok:
		var ad_btn := UIKit.ad_button(Loc.t("힌트 +1"), Vector2(480, 92), Palette.ACCENT, 34)
		ad_btn.position = Vector2(120, y)
		ad_btn.pressed.connect(func():
			ads.request(AdPolicy.Placement.HINT, _attempt_id, func():
				if meta.grant_hint_from_ad():
					audio.play("star")
				_refresh_hint_button()
				_resume(), true, _ad_missed))
		ov.add_child(ad_btn)
		y += 102.0
	var buy := UIKit.coin_button(Loc.t("힌트 +1"), meta.hint_price(), Vector2(480, 92), Palette.PAPER, 32, meta.can_afford(meta.hint_price()))
	buy.position = Vector2(120, y)
	buy.disabled = not meta.can_buy_hint()
	buy.pressed.connect(func():
		if meta.buy_hint():
			audio.play("star")
		_refresh_hint_button()
		_resume())
	ov.add_child(buy)


func _mission_complete(r: PuzzleSession.MoveResult) -> void:
	if _mission_chip != null:
		_mission_chip.set_progress(session.mission_count)
	if meta != null and meta.on_bonus_mission_done():
		_refresh_hint_button()
		mascot.react(Mascot.Mood.CHEER, Loc.t("힌트 +1 받았어요!"), 2.5)
	audio.play("star")
	audio.haptic(40)
	var rib := ArtLib.tex("mission_ribbon")
	var holder := Control.new()
	holder.z_index = 9
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(560, 135)
	holder.position = Vector2((720.0 - 560.0) * 0.5, 380 + _board_dy)
	holder.pivot_offset = holder.size * 0.5
	holder.scale = Vector2(0.4, 0.4)
	holder.modulate.a = 0.0
	if rib != null:
		var tr := TextureRect.new()
		tr.texture = rib
		tr.size = holder.size
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tr)
	var txt := UIKit.label(Loc.t("보너스 +%d") % r.mission_bonus, 44, Palette.INK)
	txt.size = holder.size
	txt.position = Vector2(0, -4)
	holder.add_child(txt)
	var pet := ArtLib.tex("mission_petals")
	if pet != null and not fx.reduced:
		var pr := TextureRect.new()
		pr.texture = pet
		pr.size = Vector2(420, 365)
		pr.position = Vector2(70, -115)
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_SCALE
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr.pivot_offset = pr.size * 0.5
		pr.scale = Vector2(0.55, 0.55)
		holder.add_child(pr)
		holder.move_child(pr, 0)
		var pt := pr.create_tween().set_parallel(true)
		pt.tween_property(pr, "scale", Vector2(1.0, 1.0), 1.1).set_ease(Tween.EASE_OUT)
		pt.tween_property(pr, "rotation", 0.25, 1.1)
	add_child(holder)
	var tw := holder.create_tween()
	tw.tween_property(holder, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(holder, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.0)
	tw.tween_property(holder, "modulate:a", 0.0, 0.35)
	tw.tween_callback(holder.queue_free)
	if r.mission_reward_cell.x >= 0:
		var at := view.cell_center(r.mission_reward_cell)
		fx.ring(at, Color("FFD36B"), 24, view.cell * 1.6, 0.5)
		fx.burst(at, Color("FFE9A8"), 8, 260.0, 3)
	mascot.react(Mascot.Mood.CHEER, Loc.t("보너스 성공!"), 1.8)


func _special_effects(has_bomb: bool, has_rainbow: bool, ice_cracked: Array, portals: Array, snap: Array, path_color: int, rakes: Array = []) -> void:
	var cell_px: float = view.cell
	for rc: Vector2i in rakes:
		# The rake sweeps its row and column outward from itself.
		for x in session.board.width:
			var at := view.cell_center(Vector2i(x, rc.y))
			_after(0.05 * absi(x - rc.x), func(): fx.burst(at, Color("E8D7A8"), 3, 200.0, 0))
		for y in session.board.height:
			var at2 := view.cell_center(Vector2i(rc.x, y))
			_after(0.05 * absi(y - rc.y), func(): fx.burst(at2, Color("E8D7A8"), 3, 200.0, 0))
		audio.play("sweep")
		_shake = maxf(_shake, 6.0)
	if has_bomb:
		var centre := Vector2.ZERO
		for g in snap:
			centre += view.cell_center(g["cell"])
		centre /= maxf(1.0, float(snap.size()))
		fx.ring(centre, Color("FF9F1C"), 30, cell_px * 2.2, 0.5)
		fx.ring(centre, Color("FFD36B"), 10, cell_px * 1.5, 0.38)
		fx.burst(centre, Color("FF9F1C"), 14, 420.0, 2)
		audio.play("boom")
		audio.haptic(70)
		_shake = maxf(_shake, 10.0)
	if has_rainbow:
		var cols := Palette.TILE_COLORS
		var n := mini(snap.size(), 5)
		for i in n:
			var at := view.cell_center(snap[i]["cell"])
			var col: Color = cols[i % cols.size()]
			_after(0.06 * i, func(): fx.ring(at, col, 20, cell_px * 1.2, 0.4))
		audio.play("sweep")
	for c in ice_cracked:
		fx.burst(view.cell_center(c), Color("BDE6FF"), 6, 300.0, 2)
		fx.ring(view.cell_center(c), Color("BDE6FF"), 16, cell_px * 0.8, 0.3)
		audio.play("crack")
	for c in portals:
		fx.ring(view.cell_center(c), Color("CC79A7"), 14, cell_px * 0.9, 0.4)
		fx.ring(view.cell_center(c), Color("CC79A7"), 8, cell_px * 0.55, 0.3)


static func _reason_text(v: int) -> String:
	match v:
		PathRules.Result.COLOR_MISMATCH:
			return Loc.t("같은 모양, 색만 이어져요")
		PathRules.Result.THORN_BLOCKED:
			return Loc.t("가시는 지나갈 수 없어요")
		PathRules.Result.NOT_CONNECTED:
			return Loc.t("이어진 칸만 연결돼요")
		PathRules.Result.DARK:
			return Loc.t("밝은 칸부터 이어요")
		_:
			return Loc.t("다시 해 보세요")


## The ad closed before the reward point: say so on top of whatever popup is open.
func _ad_missed() -> void:
	var l := UIKit.label(Loc.t("광고를 끝까지 보면 보상을 받아요"), 30, Palette.PAPER)
	l.add_theme_color_override("font_outline_color", Palette.INK)
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(520, 44)
	l.position = Vector2(100, 150.0 + _by)
	l.z_index = 100
	add_child(l)
	UIKit.fit(l, 30)
	get_tree().create_timer(3.0).timeout.connect(l.queue_free)


func _show_toast(text: String, color: Color, size_px: int) -> void:
	_toast.text = text
	_toast.add_theme_font_size_override("font_size", size_px)
	_toast.add_theme_color_override("font_color", color)
	_toast.modulate.a = 1.0
	_toast.pivot_offset = _toast.size * 0.5
	_toast.scale = Vector2(0.5, 0.5)
	var tw := create_tween()
	tw.tween_property(_toast, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.9).set_delay(0.35)


## "Badge earned!" line for the badges unlocked since the last call, or "".
func _badge_text() -> String:
	if meta == null:
		return ""
	var names: Array[String] = []
	for id in meta.pop_new_badges():
		names.append(Loc.t(str(Achievements.entry(id)[1])))
	return Loc.t("배지 획득! %s") % ", ".join(names) if not names.is_empty() else ""


func _end(cleared: bool) -> void:
	_ended = true
	_edge.level = 0   # the warning glow stops as soon as the stage is decided
	_portrait.urgency = 0
	_urgency = -1
	if _urg_tw != null and _urg_tw.is_valid():
		_urg_tw.kill()
	_mplate.scale = Vector2.ONE
	if meta != null and challenge:
		var ex := {"longest_path": _longest_path, "max_combo": _max_combo}
		if secret:
			_reward = meta.on_secret_result(level.stage_id, cleared, ex)
		elif daily:
			challenge_best = meta.on_daily_result(cleared, session.score, _star_count() if cleared else 0, ex)
		else:
			challenge_best = meta.on_challenge_result(cleared, session.score, _star_count() if cleared else 0, ex)
	elif meta != null:
		if cleared:
			_reward = meta.on_stage_cleared(level.stage_id, session.score, bloom_paths, false, {
				"longest_path": _longest_path, "max_combo": _max_combo, "three_stars": _star_count() >= 3, "timed": level.time_limit > 0.0})
		else:
			meta.on_stage_failed(maxi(0, session.score - _rec_score), maxi(0, bloom_paths - _rec_bloom), {"longest_path": _longest_path, "max_combo": _max_combo})
			_rec_score = session.score
			_rec_bloom = bloom_paths
		meta.funnel_end(level.stage_id, cleared)
	if cleared and view.night != null:   # the last flower is awake: the light runs over the whole garden
		view.night.light_all()
		create_tween().tween_property(_backdrop, "modulate", Color.WHITE, 0.0 if fx.reduced else 1.2)
	audio.play("win" if cleared else "lose")
	if cleared and Boss.is_boss(level.stage_id) and not challenge:
		audio.play("full_bloom")
		for i in 3:
			_after(0.45 * i, func(): fx.confetti(float(_lay["w"]), 40))
		_flash_screen(0.4, Color("FFE9A8"))
	var said := Loc.t("해냈어요!") if cleared else Loc.t("다시 해 봐요")
	if challenge and challenge_best:
		said = Loc.t("새 기록!")
	var badge_text := _badge_text()
	if badge_text != "":
		said = badge_text
	elif meta != null and meta.pop_streak_saved():
		said = Loc.t("쉬는 날로 연속 기록을 지켰어요")
	mascot.react(Mascot.Mood.CHEER if cleared else Mascot.Mood.SAD, said, 5.0)
	audio.haptic(50 if cleared else 30)
	await get_tree().create_timer(0.55).timeout
	_show_result(cleared)


## `on_outside` (optional): called when the dimmed area outside the card is tapped. Result popups pass none (a choice is required).
func _overlay_base(title: String, _title_color: Color, card_y: float = 310.0, card_h: float = 880.0, on_outside: Callable = Callable()) -> Control:
	if _overlay != null:
		_overlay.queue_free()
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.z_index = 6   # above mascot (5) and HUD, below effects (8)
	_overlay.position = Vector2(-float(_lay["ox"]), 0)
	_overlay.size = Vector2(_lay["w"], _lay["h"])
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.size = _overlay.size
	_overlay.add_child(dim)
	var content := Control.new()   # 720-wide column, vertically centred
	content.position = Vector2(_lay["ox"], (float(_lay["h"]) - Layout.MIN_H) * 0.5)
	content.size = Vector2(Layout.COLUMN_W, Layout.MIN_H)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE   # else this 720x1280 box eats taps meant for the dim (outside-tap dismiss)
	_overlay.add_child(content)
	var card := SignPanel.new()
	card.position = Vector2(60, card_y)
	card.size = Vector2(600, card_h)
	card.ropes = true
	card.ribbon_y = 40.0
	card.ribbon_h = 100.0
	content.add_child(card)
	PopupStyle.add_title(content, title, 60.0, card_y, 600.0)
	if on_outside.is_valid():
		PopupStyle.dismiss_on_outside(dim, Rect2(card.position + content.position, card.size), on_outside)
	add_child(_overlay)
	return content


func _show_result(cleared: bool) -> void:
	audio.play_music("calm")
	# Decide the rows first so the card is exactly as tall as its content (no empty paper at the bottom).
	var has_reward := cleared and not _reward.is_empty()
	var ad_kind := -1
	if has_reward and ads != null and ads.can_offer(AdPolicy.Placement.DOUBLE_REWARD, _attempt_id):
		ad_kind = AdPolicy.Placement.DOUBLE_REWARD
	elif not cleared and (session.moves_left <= 0 or session.timed_out) and ads != null and ads.can_offer(AdPolicy.Placement.REVIVE_MOVES, _attempt_id):
		ad_kind = AdPolicy.Placement.REVIVE_MOVES
	var garden_cue := meta.garden_cue() if cleared and not challenge and meta != null else ""
	var has_garden := garden_cue != ""
	var coin_price := -1
	if not cleared and (session.moves_left <= 0 or session.timed_out) and meta != null:
		coin_price = meta.revive_price(_coin_revives, level.stage_id if not secret else 25)   # a generated id says nothing about how far the player is
	var btn_rows := 1 + (1 if ad_kind != -1 else 0) + (1 if coin_price > 0 else 0) + (1 if has_garden else 0)
	const BTN_H := 92.0
	const SMALL_H := 84.0
	const TOP_PAD := 168.0      # below the ribbon title
	const BOTTOM_PAD := 64.0
	const STAR_H := 130.0
	const LINE_H := 56.0
	var h := TOP_PAD + (STAR_H + Metrics.GAP_S if cleared else 0.0) + LINE_H
	if session.timed_out:
		h += LINE_H   # "time is up" gets its own row so the score row stays inside the card
	var chapter_bonus: Dictionary = _reward.get("chapter", {}) if has_reward else {}
	if has_reward:
		h += Metrics.GAP_XS + LINE_H
	if not chapter_bonus.is_empty():
		h += LINE_H
	var yard_gift: Dictionary = _reward.get("yard_gift", {}) if has_reward else {}
	if not yard_gift.is_empty():
		h += LINE_H
	var grown: Array = _reward.get("percent", []) if has_reward else []
	if not grown.is_empty():
		h += LINE_H
	h += Metrics.GAP_L + btn_rows * (BTN_H + Metrics.GAP_S) + SMALL_H + BOTTOM_PAD
	# a window onto the player's yard (tap: open it), only when the card still fits the screen with it
	var strip_h := 120.0
	var has_strip := cleared and not challenge and meta != null and h + strip_h + Metrics.GAP_S <= Layout.MIN_H - 40.0
	if has_strip:
		h += strip_h + Metrics.GAP_S
	var card_y := (Layout.MIN_H - h) * 0.5
	var ov := _overlay_base(Loc.t("클리어!") if cleared else Loc.t("아쉬워요"), Palette.GOOD if cleared else Palette.INK, card_y, h)
	var y := card_y + TOP_PAD
	if cleared:
		_reveal_stars(ov, _star_count(), y)
		y += STAR_H + Metrics.GAP_S
	if session.timed_out:
		var up := PopupStyle.line(ov, Loc.t("시간이 다 됐어요"), y, 34, Palette.INK)
		up.size.y = LINE_H
		y += LINE_H
	_stat_label = PopupStyle.line(ov, Loc.t("점수 0"), y, 34, Palette.INK)
	_stat_label.size.y = LINE_H
	y += LINE_H
	var count := create_tween()
	count.tween_interval(0.25)
	count.tween_method(_set_stat, 0.0, float(session.score), 0.8)
	var rw_label: Label = null
	if has_reward:
		y += Metrics.GAP_XS
		rw_label = PopupStyle.line(ov, Loc.t("코인 +%d    씨앗 +%d") % [_reward["coins"], _reward["seeds"]], y, 38, Palette.GOOD)
		rw_label.size.y = LINE_H
		y += LINE_H
		if not chapter_bonus.is_empty():
			var cl := PopupStyle.line(ov, Loc.t("제 %d장 완료!  코인 +%d 씨앗 +%d 힌트 +%d") % [chapter_bonus["chapter"], chapter_bonus["coins"], chapter_bonus["seeds"], chapter_bonus["hints"]], y, 28, Palette.WARN)
			cl.size.y = LINE_H
			y += LINE_H
		if not yard_gift.is_empty():
			var yl := PopupStyle.line(ov, Loc.t("뜰 선물: %s") % Loc.t(str(Yard.item(str(yard_gift["id"]))["name"])) if not bool(yard_gift["owned"]) \
				else Loc.t("뜰 선물: %s  코인 +%d") % [Loc.t(str(Yard.item(str(yard_gift["id"]))["name"])), int(yard_gift["coins"])], y, 28, Palette.WARN)
			yl.size.y = LINE_H
			y += LINE_H
	if not grown.is_empty():
		var gl := PopupStyle.line(ov, Loc.t("정원 완성도 %d%%") % int(grown[1]) + ("  (+%d%%)" % (int(grown[1]) - int(grown[0])) if int(grown[1]) > int(grown[0]) else ""), y, 30, Palette.INK)
		gl.size.y = LINE_H
		y += LINE_H
	if has_strip:
		y += Metrics.GAP_XS
		var strip := YardStrip.new().setup(Yard.layout(meta.yard(), meta.yard_plot()), meta.yard_cozy())
		strip.name = "YardStrip"
		strip.position = Vector2(120, y)
		strip.pressed.connect(func(): open_yard.emit())
		ov.add_child(strip)
		y += strip_h + Metrics.GAP_S - Metrics.GAP_XS
	y += Metrics.GAP_L
	var primary_used := false
	if ad_kind != -1:
		var ad_text := Loc.t("×2 보상")
		if not cleared:
			ad_text = Loc.t("시간 +%d초 이어하기") % int(TimeLimit.REVIVE_SECONDS) if session.timed_out else Loc.t("이동 +%d 이어하기") % REVIVE_MOVES
		var ad_btn := UIKit.ad_button(ad_text, Vector2(480, BTN_H), Palette.ACCENT, 32)
		ad_btn.position = Vector2(120, y)
		ov.add_child(ad_btn)
		y += BTN_H + Metrics.GAP_S
		primary_used = true
		if cleared:
			ad_btn.pressed.connect(func():
				ads.request(AdPolicy.Placement.DOUBLE_REWARD, _attempt_id, func():
					meta.grant_double(_reward)
					_reward = {"coins": int(_reward["coins"]) * 2, "seeds": int(_reward["seeds"]) * 2}
					if rw_label != null:
						rw_label.text = Loc.t("코인 +%d    씨앗 +%d") % [_reward["coins"], _reward["seeds"]]
						UIKit.fit(rw_label, Metrics.FONT_SMALL)
					audio.play("star")
					ad_btn.queue_free(), true, _ad_missed))
		else:
			ad_btn.pressed.connect(func():
				ads.request(AdPolicy.Placement.REVIVE_MOVES, _attempt_id, func():
					_revive(), true, _ad_missed))
	if coin_price > 0:
		var ct := Loc.t("시간 +%d초 이어하기") % int(TimeLimit.REVIVE_SECONDS) if session.timed_out \
			else Loc.t("이동 +%d 이어하기") % REVIVE_MOVES
		var cb := UIKit.coin_button(ct, coin_price, Vector2(480, 68), Palette.PAPER, 26, meta.can_afford(coin_price))
		cb.name = "CoinRevive"
		cb.position = Vector2(120, y)
		cb.disabled = not meta.can_afford(coin_price)
		cb.pressed.connect(func():
			if meta.spend_coins(coin_price):
				_coin_revives += 1
				_revive())
		ov.add_child(cb)
		y += 68.0 + Metrics.GAP_S
	if has_garden:
		var g_text := Loc.t("정원에 심으러 가기")
		if garden_cue == "merge":
			g_text = Loc.t("정원에서 꽃 합치기")
		elif garden_cue == "plant":
			g_text = Loc.t("씨앗 %d개 심으러 가기") % int(meta.profile.seeds)
		var g := UIKit.button(g_text, Vector2(480, BTN_H), Palette.ACCENT if (garden_cue == "first" and not primary_used) else Palette.PAPER)
		g.position = Vector2(120, y)
		g.pressed.connect(func(): open_garden.emit())
		ov.add_child(g)
		if rw_label != null:
			_fly_seeds(ov, rw_label.position + rw_label.size * 0.5, g.position + g.size * 0.5, int(_reward.get("seeds", 0)))
		if garden_cue == "first":
			mascot.react(Mascot.Mood.CHEER, Loc.t("씨앗을 심어 꽃을 피워요!"), 6.0)
		elif garden_cue == "merge":
			mascot.react(Mascot.Mood.CHEER, Loc.t("다 자란 꽃을 합칠 수 있어요!"), 5.0)
		y += BTN_H + Metrics.GAP_S
		if garden_cue == "first":
			primary_used = true
	var main_text := Loc.t("다음 스테이지") if cleared and not challenge else (Loc.t("정원으로") if cleared and secret else Loc.t("다시 도전"))
	var main_btn := UIKit.button(main_text, Vector2(480, BTN_H), Palette.ACCENT if not primary_used else Palette.PAPER)
	main_btn.position = Vector2(120, y)
	main_btn.pressed.connect(func(): finished.emit(cleared, level.stage_id, session.score, session.collected))
	ov.add_child(main_btn)
	y += BTN_H + Metrics.GAP_S
	var half_w := (480.0 - Metrics.GAP_S) * 0.5
	var menu := UIKit.button(Loc.t("메뉴"), Vector2(half_w if cleared and not challenge else 480.0, SMALL_H), Palette.PAPER, Palette.INK, 30)
	menu.position = Vector2(120, y)
	menu.pressed.connect(func(): quit_requested.emit())
	ov.add_child(menu)
	if cleared and not challenge:
		var share := UIKit.button(Loc.t("카드 저장"), Vector2(half_w, SMALL_H), Palette.PAPER, Palette.INK, 28)
		share.position = Vector2(120.0 + half_w + Metrics.GAP_S, y)
		share.pressed.connect(func(): _save_share_card(share))
		ov.add_child(share)


## A few seeds hop from the reward line to the "go plant" button, so the reward visibly points at the garden.
func _fly_seeds(ov: Control, from: Vector2, to: Vector2, count: int) -> void:
	if fx != null and fx.reduced:
		return
	for i in clampi(count, 1, 5):
		var seed_dot := Panel.new()
		seed_dot.size = Vector2(22, 30)
		seed_dot.add_theme_stylebox_override("panel", UIKit.box(Color("8B5A2B"), 11))
		seed_dot.position = from + Vector2(-60.0 + i * 30.0, 0.0) - seed_dot.size * 0.5
		seed_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seed_dot.modulate.a = 0.0
		ov.add_child(seed_dot)
		var tw := create_tween()
		tw.tween_interval(0.9 + i * 0.12)
		tw.tween_property(seed_dot, "modulate:a", 1.0, 0.05)
		tw.tween_property(seed_dot, "position", to - seed_dot.size * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(seed_dot.queue_free)


## Counting score label of the result card; `_finish_result_text` jumps to the final number (used by tests).
func _set_stat(v: float) -> void:
	if _stat_label == null or not is_instance_valid(_stat_label):
		return
	_stat_label.text = Loc.t("점수 %d   남은 이동 %d") % [int(v), session.moves_left]
	UIKit.fit(_stat_label, Metrics.FONT_SMALL)


func _finish_result_text() -> void:
	_set_stat(float(session.score))


## Renders the result card and writes it to Pictures (or the app folder). The Android share sheet needs a plugin.
func _save_share_card(btn: Button) -> void:
	btn.disabled = true
	var img := await ShareCard.render(self, level.stage_id, _star_count(), session.score)
	var path := ""
	if img != null:
		path = ShareCard.save(img, level.stage_id)
	btn.disabled = false
	if path == "":
		mascot.react(Mascot.Mood.OOPS, Loc.t("카드를 저장하지 못했어요"), 2.5)
	else:
		btn.text = Loc.t("저장됨")
		mascot.react(Mascot.Mood.HAPPY, Loc.t("카드를 저장했어요!"), 2.5)
		print("share card saved: ", path)


## Rewarded revive: a few extra moves on the same board, then play continues.
func _revive() -> void:
	if not session.try_revive(REVIVE_MOVES, TimeLimit.REVIVE_SECONDS):
		return
	_ended = false
	_last_moves = -1
	_last_tick = -1
	if _time_bar != null:
		_time_bar.set_time(session.time_left)
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	audio.play_music("garden")
	audio.play("bloom")
	_refresh_hud()
	if _time_bar != null:
		_start_countdown()
	mascot.react(Mascot.Mood.CHEER, Loc.t("이동 +%d! 힘내요") % REVIVE_MOVES if session.time_limit <= 0.0 else Loc.t("시간 +%d초! 힘내요") % int(TimeLimit.REVIVE_SECONDS), 2.5)


## See Stars: clear, bonus shape made, enough moves left (per-stage threshold from the bot calibration).
func _star_count() -> int:
	return Stars.count(_eff_moves(), _start_moves, level.star_moves, session.mission_target if session.mission_shape != Shapes.Kind.NONE else 0, session.mission_count)


func _reveal_stars(ov: Control, earned: int, top_y: float) -> void:
	var stars: Array[Control] = []
	for i in 3:
		var s: Control = UIKit.icon("star_full" if i < earned else "star_empty", 130.0)
		if s == null:
			s = UIKit.label("★", 96, Color("FFC94D") if i < earned else Color(0, 0, 0, 0.18))
		s.position = Vector2(145.0 + i * 150.0, top_y)   # three 130px stars + 20px gaps, centred on x=360
		s.size = Vector2(130, 110)
		s.pivot_offset = s.size * 0.5
		s.scale = Vector2.ZERO
		ov.add_child(s)
		stars.append(s)
	for i in 3:
		await get_tree().create_timer(0.3 + i * 0.32).timeout
		if not is_instance_valid(stars[i]) or _overlay == null:
			return
		var tw := stars[i].create_tween()
		tw.tween_property(stars[i], "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if i < earned:
			audio.play("star")
			audio.play_combo(i * 2)
			audio.haptic(30)
			var c := stars[i].global_position - global_position + stars[i].size * 0.5 + Vector2(float(_lay["ox"]) * 0.0, 0)
			fx.burst(c, Color("FFC94D"), 14, 320.0, 2)
			fx.ring(c, Color("FFC94D"), 24, 110, 0.4)
	if earned == 3:
		fx.confetti(float(_lay["w"]), 60)


func _resume() -> void:
	_paused = false
	if meta != null and fx != null:   # the pause menu can switch reduced effects
		fx.reduced = meta.profile.reduced_effects
		view.reduced = fx.reduced
	_reset_input_state()
	audio.duck(false)
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	if _time_bar != null and _count == null and not _ended and session != null and session.state == PuzzleSession.State.IN_PROGRESS:
		_start_countdown()   # the clock never runs on while the player is still finding their place


## Android back button: pause, or resume when already paused. Returns true when handled.
func handle_back() -> bool:
	if _ended:   # the result card: like its menu button (the moment before it appears just waits)
		if _overlay != null:
			quit_requested.emit()
		return true
	if _paused:
		_resume()
	else:
		_on_pause()
	return true


func _notification(what: int) -> void:
	# Leaving the app mid-puzzle pauses it, so a phone call or home press never costs a move.
	# Coming back always lands on the pause menu: phone report is that touch stays dead after an app switch until
	# pause > resume, so the menu's resume button (which resets the input state) is made part of the return path.
	var leaving := what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT
	var returning := what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_IN
	if not leaving and not returning:
		return
	Trace.mark("notif %s paused=%s ended=%s drag=%s overlay=%s" % [what, _paused, _ended, _dragging, _overlay != null])
	if view == null or _ended:
		return
	_reset_input_state()
	if not _paused:
		_on_pause()


## Drops any half-finished drag and queued input so a lost release cannot leave the touch pipeline stuck.
func _reset_input_state() -> void:
	_dragging = false
	_path = []
	if view != null:
		view.set_path(_path)
	Input.flush_buffered_events()


func _on_pause() -> void:
	if _ended:
		return
	_paused = true
	audio.duck(true)
	_dragging = false
	_path = []
	view.set_path(_path)
	var ov := _overlay_base(Loc.t("일시정지"), Palette.INK, 90.0, 1150.0, _resume)
	var by := SettingsPanel.build(ov, audio, meta, 140.0, 245.0, 440.0, true) + 15.0   # incl. tile depth and reduced effects
	var how := UIKit.button(Loc.t("방법"), Vector2(210, 96), Palette.PAPER, Palette.INK, 30)
	how.position = Vector2(370, by)
	how.pressed.connect(_show_how_to)
	ov.add_child(how)
	var quit := UIKit.button(Loc.t("메뉴로"), Vector2(210, 96), Palette.PAPER, Palette.INK, 32)
	quit.position = Vector2(140, by)
	quit.pressed.connect(func(): quit_requested.emit())
	ov.add_child(quit)
