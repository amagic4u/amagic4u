extends Control
## App shell: home <-> game <-> garden. Owns MetaService, audio and saving.

const LAST_STAGE := 100
const SAVE_PATH := "user://bloom_save.json"

var audio := GameAudio.new()
var meta: MetaService
var ads: AdGate
var _screen: Control
var _intro: IntroStory


var _loading: LoadingView


var _perf: PerfOverlay


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and PerfOverlay.is_corner(event.position):
		if _perf != null and _perf.register_tap(Time.get_ticks_msec()):
			_perf.toggle()


func _ready() -> void:
	Engine.max_fps = 60   # battery / heat: never render faster than the screen shows
	# device-test diagnostics (breadcrumb log, perf overlay) exist only in debug builds
	Trace.enabled = OS.is_debug_build()
	if Trace.enabled:
		Trace.begin()
		_perf = PerfOverlay.new()
		add_child(_perf)
	_boot()


## Shows the loading screen on the first frame, loads art/music in the background, then builds the app.
func _boot() -> void:
	Loc.set_pref("auto")   # the loading screen shows before the saved language is known
	var lv := LoadingView.new()
	add_child(lv)
	lv.set_progress(0.0, Loc.t("정원을 준비하는 중"))
	await get_tree().process_frame
	await get_tree().process_frame
	var pre := Preloader.new()
	pre.start()
	var shown := 0.0
	var waited := 0.0
	while shown < 0.9 and waited < 20.0:
		var dt := get_process_delta_time()
		waited += dt
		shown = minf(pre.poll() * 0.9, shown + dt * 1.6)   # eases up, so a fast load still shows a moving bar
		lv.set_progress(shown, Loc.t("정원을 준비하는 중"))
		await get_tree().process_frame
	lv.set_progress(0.94, Loc.t("저장 데이터를 불러오는 중"))
	await get_tree().process_frame
	_init_app()
	lv.set_progress(1.0, Loc.t("준비 완료"))
	await get_tree().process_frame
	lv.dismiss()


func _init_app() -> void:
	add_child(audio)
	audio.warm_up.call_deferred()   # build all tones over a few frames so none is synthesized mid-drag
	meta = MetaService.new(SAVE_PATH, func() -> float: return Time.get_unix_time_from_system())
	meta.load_or_new()
	Loc.set_pref(meta.profile.language)
	audio.sound_on = meta.profile.sound_on
	audio.vibration_on = meta.profile.vibration_on
	audio.music_on = meta.profile.music_on
	audio.volume = meta.profile.sfx_volume
	audio.music_volume = meta.profile.music_volume
	audio.vibration_level = meta.profile.vibration_level
	UIKit.press_hook = func(): audio.play("button")
	ads = AdGate.new(meta, _make_ads())
	var offline := meta.apply_offline_reward()
	meta.save()
	_show_home(offline)
	if not meta.has_seen("intro"):
		_show_intro()
	Trace.mark("boot ready")
	_show_crash_report()


## Device-test aid: when the last run ended without a pause/quit mark, show where it stopped.
func _show_crash_report() -> void:
	if not Trace.enabled:
		return
	var tail := Trace.previous_crash_tail()
	if tail == "":
		return
	var ov := Control.new()
	ov.z_index = 90
	ov.size = Vector2(720, 1280)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.size = Vector2(720, 1280)
	ov.add_child(dim)
	var t := UIKit.label(Loc.t("지난 실행이 비정상 종료됐어요.\n마지막 기록(화면을 캡처해 보내 주세요):\n\n") + tail, 22, Palette.PAPER)
	t.position = Vector2(30, 60)
	t.size = Vector2(660, 1000)
	t.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ov.add_child(t)
	var ok := UIKit.button(Loc.t("확인"), Vector2(300, 90), Palette.PAPER, Palette.INK, 32)
	ok.position = Vector2(210, 1120)
	ok.pressed.connect(func(): ov.queue_free())
	ov.add_child(ok)
	add_child(ov)


## Real AdMob on an Android build that carries the plugin; the labelled fake ad everywhere else (editor, tests, desktop).
func _make_ads() -> RewardedAds:
	if AdmobRewardedAds.plugin_present():
		var real := AdmobRewardedAds.new(self)
		real.start()
		return real
	return MockRewardedAds.new(self)


func _show_intro() -> void:
	if _intro != null:
		return
	_intro = IntroStory.new()
	add_child(_intro)
	_intro.start()
	_intro.finished.connect(func():
		meta.mark_seen("intro")
		_intro.queue_free()
		_intro = null)


## Replay from the info page: same cards, never pays the reward.
func _replay_ending() -> void:
	if _intro != null:
		return
	_intro = IntroStory.new()
	_intro.pages = Story.ENDING
	_intro.backdrop_meta = meta
	_intro.last_label = Loc.t("닫기")
	add_child(_intro)
	_intro.start()
	_intro.finished.connect(func():
		_intro.queue_free()
		_intro = null)


## Ending cards after the last stage; pays the one-time reward, then continues with `then`.
func _show_ending(then: Callable) -> void:
	if _intro != null:
		return
	_intro = IntroStory.new()
	_intro.pages = Story.ENDING
	_intro.backdrop_meta = meta
	_intro.last_label = Loc.t("정원 계속 가꾸기")
	add_child(_intro)
	_intro.start()
	_intro.finished.connect(func():
		meta.claim_ending()
		_intro.queue_free()
		_intro = null
		then.call())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _loading != null or meta == null or (ads != null and ads.settling()):
			return
		if _intro != null:
			_intro.handle_back()
			return
		if _screen != null and _screen.has_method("handle_back") and _screen.handle_back():
			return
		Trace.mark("quit")
		get_tree().quit()   # back on the home screen leaves the app
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		Trace.mark("pause")
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		Trace.mark("quit")
	# Save when the app goes to the background or closes (Android may kill it without warning afterwards).
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if meta != null:
			_sync_settings()
			meta.save()


func _sync_settings() -> void:
	meta.profile.sound_on = audio.sound_on
	meta.profile.music_on = audio.music_on
	meta.profile.vibration_on = audio.vibration_on
	meta.profile.sfx_volume = audio.volume
	meta.profile.music_volume = audio.music_volume
	meta.profile.vibration_level = audio.vibration_level


func _swap(node: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = node
	add_child(node)


func _show_home(offline: Dictionary = {}) -> void:
	_sync_settings()
	meta.save()
	var h := HomeScreen.new()
	_swap(h)
	h.ads = ads
	h.start(meta, audio)
	h.play_requested.connect(func(): _start_game(meta.next_stage()))
	h.challenge_requested.connect(func(): _start_challenge())
	h.daily_requested.connect(func(): _start_daily())
	h.garden_requested.connect(_show_garden)
	h.story_requested.connect(_show_intro)
	h.ending_requested.connect(_replay_ending)
	h.language_changed.connect(func(): _show_home())
	if int(offline.get("seeds", 0)) > 0:
		h.mascot.react(Mascot.Mood.CHEER, Loc.t("자는 동안 씨앗 %d개를 모았어요!") % offline["seeds"], 5.0)
		h.offer_offline_double(int(offline["seeds"]))


func _show_garden() -> void:
	await _with_loading(Loc.t("정원을 불러오는 중"), _show_garden_now)


func _show_garden_now() -> void:
	var g := GardenScreen.new()
	_swap(g)
	g.start(meta, audio)
	g.set_boost_handler(
		func():
			if g.growing_slot() < 0:
				return
			ads.request(AdPolicy.Placement.GARDEN_BOOST, "", func():
				meta.boost_after_ad()
				if is_instance_valid(g):
					g.on_boost_done()),
		func() -> Dictionary: return ads.status(AdPolicy.Placement.GARDEN_BOOST))
	g.closed.connect(func(): _show_home())
	g.yard_requested.connect(_show_yard)
	g.secret_requested.connect(_start_secret)


func _show_yard() -> void:
	var y := YardScreen.new()
	_swap(y)
	y.start(meta, audio)
	y.closed.connect(func(): _show_garden())


## Covers a heavy screen build with a loading bar so the app never looks frozen.
func _with_loading(text: String, build: Callable) -> void:
	if _loading != null:
		return
	_loading = LoadingView.new()
	add_child(_loading)
	_loading.set_indeterminate(text)
	await get_tree().process_frame
	await get_tree().process_frame
	build.call()
	await get_tree().process_frame
	var lv := _loading
	_loading = null
	lv.dismiss()


func _start_game(stage_id: int) -> void:
	await _with_loading(Loc.t("스테이지를 불러오는 중"), func(): _start_game_now(stage_id))


## Weekly challenge: this week's fixed board; a finished attempt always offers the same board again.
func _start_challenge() -> void:
	await _with_loading(Loc.t("스테이지를 불러오는 중"), func():
		_start_game_now(meta.challenge_stage(), true))


## Today's fixed board; a finished attempt offers the same board again.
func _start_daily() -> void:
	await _with_loading(Loc.t("스테이지를 불러오는 중"), func():
		_start_game_now(meta.daily_stage(), true, true))


## The secret board of this kind (SecretGarden.Kind) the garden has opened.
func _start_secret(kind: int) -> void:
	await _with_loading(Loc.t("스테이지를 불러오는 중"), func():
		_start_game_now(meta.secret_stage(kind), true, false, true))


func _start_game_now(stage_id: int, challenge := false, daily := false, secret := false) -> void:
	stage_id = maxi(stage_id, 1)   # past LAST_STAGE the stages are generated (EndlessLevels)
	var res := LevelLoader.load_stage(stage_id)
	if not res["ok"]:
		push_error("level %d: %s" % [stage_id, res["error"]])
		_show_home()
		return
	var gs := GameScreen.new()
	_swap(gs)
	gs.ads = ads
	gs.challenge = challenge
	gs.daily = daily
	gs.secret = secret
	if not challenge and not daily:
		gs.booster_moves = meta.take_booster()
		gs.assist_moves = meta.take_assist(stage_id)
		gs.booster_moves += gs.assist_moves
	gs.start(res["level"], audio, meta)
	gs.finished.connect(func(cleared: bool, sid: int, _score: int, _collected: int):
		if cleared and not challenge and sid == LAST_STAGE and not meta.has_seen("ending"):
			_show_ending(func(): _start_game(stage_id + 1))
		elif secret:
			if cleared:
				_show_garden()   # back to the garden: its completion has just grown
			else:
				_start_secret(SecretGarden.kind_of_stage(sid))
		elif daily:
			_start_daily()
		elif challenge:
			_start_challenge()
		else:
			_start_game(stage_id + 1 if cleared else stage_id))
	gs.quit_requested.connect(func(): _show_home())
	gs.open_garden.connect(_show_garden)
	gs.open_yard.connect(_show_yard)
