class_name AdmobRewardedAds
extends RewardedAds
## Real rewarded ads through the Poing Studios AdMob plugin (Android only).
## One preloaded ad is kept ready; after it is shown (or fails to show) the next one loads with a growing delay.
## `on_done(rewarded)` is called exactly once per show_ad(): true only if the reward callback fired before the ad closed.

const RETRY_DELAYS := [5.0, 15.0, 45.0, 120.0]   # seconds, last value repeats

var host: Node                         # needs a SceneTree for retry timers (Main)
var unit_id := AdConfig.rewarded_unit()
## Test seam: returns an object with load(unit_id, request, callback); default is the plugin's RewardedAdLoader.
var loader_factory: Callable = func() -> Object: return RewardedAdLoader.new()
var request_factory: Callable = func() -> Object: return AdRequest.new()

var _ad: Object = null
var _loading := false
var _showing := false
var _failures := 0
var _ready_to_load := false            # true once consent + SDK init are done


func _init(p_host: Node = null) -> void:
	host = p_host


## True when the native plugin is present (a real Android build with Gradle + the AdMob plugin).
static func plugin_present() -> bool:
	return Engine.has_singleton("PoingGodotAdMob")


## Consent (UMP) first, then SDK init, then the first ad load. Safe to call once at start-up.
func start() -> void:
	if not plugin_present():
		return
	var params := ConsentRequestParameters.new()
	UserMessagingPlatform.consent_information.update(params, _after_consent_info, func(_e): _init_sdk())


func _after_consent_info() -> void:
	var info := UserMessagingPlatform.consent_information
	if info.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED and info.get_is_consent_form_available():
		UserMessagingPlatform.load_consent_form(
			func(form): form.show(func(_e): _init_sdk()),
			func(_e): _init_sdk())
	else:
		_init_sdk()


func _init_sdk() -> void:
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_status): begin_loading()
	MobileAds.initialize(listener)


## Marks the SDK ready and loads the first ad. Public so tests can skip consent/init.
func begin_loading() -> void:
	_ready_to_load = true
	_load()


func is_ready(_placement: int) -> bool:
	return _ad != null and not _showing


func show_ad(_placement: int, on_done: Callable) -> void:
	if _ad == null or _showing:
		on_done.call(false)
		return
	var ad := _ad
	_ad = null
	_showing = true
	var state := {"rewarded": false, "done": false}
	var finish := func() -> void:
		if state["done"]:
			return
		state["done"] = true
		_showing = false
		_load()
		on_done.call(state["rewarded"])
	ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = finish
	ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_err) -> void:
		state["rewarded"] = false
		finish.call()
	var listener := OnUserEarnedRewardListener.new()
	listener.on_user_earned_reward = func(_item) -> void: state["rewarded"] = true
	ad.show(listener)


func _load() -> void:
	if not _ready_to_load or _loading or _ad != null:
		return
	_loading = true
	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_loaded = func(ad) -> void:
		_loading = false
		_failures = 0
		_ad = ad
	cb.on_ad_failed_to_load = func(_err) -> void:
		_loading = false
		_failures += 1
		_retry_later()
	var loader: Object = loader_factory.call()
	loader.load(unit_id, request_factory.call(), cb)


func _retry_later() -> void:
	var delay: float = RETRY_DELAYS[mini(_failures - 1, RETRY_DELAYS.size() - 1)]
	if host == null or not host.is_inside_tree():
		return
	host.get_tree().create_timer(delay).timeout.connect(_load)
