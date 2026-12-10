extends Control
## App shell: home <-> game <-> garden. Owns MetaService, audio and saving.

const LAST_STAGE := 40
const SAVE_PATH := "user://bloom_save.json"

var audio := GameAudio.new()
var meta: MetaService
var ads: AdGate
var _screen: Control
var _intro: IntroStory


func _ready() -> void:
	add_child(audio)
	meta = MetaService.new(SAVE_PATH, func() -> float: return Time.get_unix_time_from_system())
	meta.load_or_new()
	audio.sound_on = meta.profile.sound_on
	audio.vibration_on = meta.profile.vibration_on
	audio.music_on = meta.profile.music_on
	audio.volume = meta.profile.sfx_volume
	audio.music_volume = meta.profile.music_volume
	audio.vibration_level = meta.profile.vibration_level
	UIKit.press_hook = func(): audio.play("button")
	ads = AdGate.new(meta, MockRewardedAds.new(self))   # development provider; swap for the SDK provider at release
	var offline := meta.apply_offline_reward()
	meta.save()
	_show_home(offline)
	if not meta.has_seen("intro"):
		_show_intro()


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


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _intro != null:
			_intro.handle_back()
			return
		if _screen != null and _screen.has_method("handle_back") and _screen.handle_back():
			return
		get_tree().quit()   # back on the home screen leaves the app
		return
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
	h.garden_requested.connect(_show_garden)
	h.story_requested.connect(_show_intro)
	if int(offline.get("seeds", 0)) > 0:
		h.mascot.react(Mascot.Mood.CHEER, "자는 동안 씨앗 %d개를 모았어요!" % offline["seeds"], 5.0)
		h.offer_offline_double(int(offline["seeds"]))


func _show_garden() -> void:
	var g := GardenScreen.new()
	_swap(g)
	g.start(meta, audio)
	g.set_boost_handler(
		func():
			var slot := g.growing_slot()
			if slot < 0:
				return
			ads.request(AdPolicy.Placement.GARDEN_BOOST, "", func():
				meta.boost_after_ad(slot)
				g.on_boost_done()),
		func() -> bool: return ads.can_offer(AdPolicy.Placement.GARDEN_BOOST))
	g.closed.connect(func(): _show_home())


func _start_game(stage_id: int) -> void:
	stage_id = clampi(stage_id, 1, LAST_STAGE)
	var res := LevelLoader.load_stage(stage_id)
	if not res["ok"]:
		push_error("level %d: %s" % [stage_id, res["error"]])
		_show_home()
		return
	var gs := GameScreen.new()
	_swap(gs)
	gs.ads = ads
	gs.start(res["level"], audio, meta)
	gs.finished.connect(func(cleared: bool, _id: int, _score: int, _collected: int):
		_start_game(stage_id + 1 if cleared else stage_id))
	gs.quit_requested.connect(func(): _show_home())
	gs.open_garden.connect(_show_garden)
