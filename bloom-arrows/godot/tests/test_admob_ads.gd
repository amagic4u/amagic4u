extends TestCase
## AdmobRewardedAds logic with fake plugin objects (the native plugin only exists on a Gradle Android build).


class FakeFsc:
	var on_ad_dismissed_full_screen_content: Callable = func(): pass
	var on_ad_failed_to_show_full_screen_content: Callable = func(_e): pass


class FakeAd:
	var full_screen_content_callback := FakeFsc.new()
	var earn := true
	var fail_show := false
	var hold := false   # ad stays on screen until dismiss() is called
	var _listener = null
	func dismiss() -> void:
		if earn:
			_listener.on_user_earned_reward.call(null)
		full_screen_content_callback.on_ad_dismissed_full_screen_content.call()
	func show(listener) -> void:
		_listener = listener
		if hold:
			return
		if fail_show:
			full_screen_content_callback.on_ad_failed_to_show_full_screen_content.call(null)
			return
		if earn:
			listener.on_user_earned_reward.call(null)
		full_screen_content_callback.on_ad_dismissed_full_screen_content.call()


class FakeLoader:
	var ok := true
	var loads := 0
	var ad: FakeAd
	func load(_unit, _req, cb) -> void:
		loads += 1
		if ok:
			cb.on_ad_loaded.call(ad)
		else:
			cb.on_ad_failed_to_load.call(null)


func _make(loader: FakeLoader) -> AdmobRewardedAds:
	var a := AdmobRewardedAds.new(null)
	a.loader_factory = func() -> Object: return loader
	a.request_factory = func() -> Object: return RefCounted.new()
	return a


func test_not_ready_before_loading_and_after_failure() -> void:
	var l := FakeLoader.new()
	l.ok = false
	var a := _make(l)
	check(not a.is_ready(0), "nothing loaded yet")
	a.begin_loading()
	eq(l.loads, 1)
	check(not a.is_ready(0), "failed load is not ready")
	var got := []
	a.show_ad(0, func(ok): got.append(ok))
	eq(got, [false], "show without an ad reports no reward, once")


func test_reward_is_paid_once_and_next_ad_loads() -> void:
	var l := FakeLoader.new()
	l.ad = FakeAd.new()
	var a := _make(l)
	a.begin_loading()
	check(a.is_ready(0), "ready after a successful load")
	var got := []
	l.ad = FakeAd.new()   # the ad that will be loaded next
	a.show_ad(0, func(ok): got.append(ok))
	eq(got, [true])
	eq(l.loads, 2, "next ad is requested after the first closes")
	check(a.is_ready(0), "second ad is ready")


func test_closing_without_reward_and_show_failure() -> void:
	var l := FakeLoader.new()
	l.ad = FakeAd.new()
	l.ad.earn = false
	var a := _make(l)
	a.begin_loading()
	var got := []
	l.ad = FakeAd.new()
	l.ad.fail_show = true
	a.show_ad(0, func(ok): got.append(ok))
	eq(got, [false], "closed early gives no reward")
	a.show_ad(0, func(ok): got.append(ok))
	eq(got, [false, false], "failed show gives no reward and calls back once")


func test_double_show_cannot_double_pay() -> void:
	var l := FakeLoader.new()
	l.ad = FakeAd.new()
	l.ad.hold = true
	var a := _make(l)
	a.begin_loading()
	var got := []
	a.show_ad(0, func(ok): got.append(ok))
	check(not a.is_ready(0), "not ready while an ad is on screen")
	a.show_ad(0, func(ok): got.append(ok))
	eq(got, [false], "second tap during the ad is refused")
	l.ad.dismiss()
	eq(got.count(true), 1, "exactly one payout")


func test_unit_id_is_always_the_sample_in_debug_or_when_unset() -> void:
	eq(AdConfig.rewarded_unit(true), AdConfig.TEST_REWARDED_UNIT)
	eq(AdConfig.rewarded_unit(false) == AdConfig.TEST_REWARDED_UNIT, AdConfig.REWARDED_UNIT == "")
	check(AdConfig.is_test(true))


func test_plugin_absent_in_headless_tests() -> void:
	check(not AdmobRewardedAds.plugin_present())


func test_ad_is_kept_alive_while_showing() -> void:
	var l := FakeLoader.new()
	var ad := FakeAd.new()
	ad.hold = true
	l.ad = ad
	var a := _make(l)
	a.begin_loading()
	l.ad = null
	var ref: WeakRef = weakref(ad)
	ad = null
	var got := []
	a.show_ad(0, func(ok): got.append(ok))
	check(ref.get_ref() != null, "provider holds the ad until it closes")
	ref.get_ref().dismiss()
	eq(got, [true])


func test_dismiss_before_reward_still_pays() -> void:
	var l := FakeLoader.new()
	var ad := FakeAd.new()
	ad.hold = true
	l.ad = ad
	var a := _make(l)
	a.delay_runner = func(_sec, _cb): pass   # the grace timer never fires in this synchronous test
	a.begin_loading()
	var got := []
	a.show_ad(0, func(ok): got.append(ok))
	ad.full_screen_content_callback.on_ad_dismissed_full_screen_content.call()   # dismiss first ...
	eq(got, [], "decision waits for a late reward signal")
	check(not a.is_ready(0), "still locked during the grace period")
	ad._listener.on_user_earned_reward.call(null)                                  # ... reward arrives after
	eq(got, [true], "late reward still pays, once")


func test_the_screen_stays_open_until_the_reward_is_settled() -> void:
	var host := Control.new()
	TestCase.tree.root.add_child(host)
	var l := FakeLoader.new()
	l.ad = FakeAd.new()
	l.ad.hold = true
	l.ad.earn = false
	var a := _make(l)
	a.host = host
	var waits := []
	a.delay_runner = func(_s: float, cb: Callable): waits.append(cb)
	a.begin_loading()
	var got := []
	a.show_ad(0, func(ok): got.append(ok))
	check(not a.is_settling(), "while the ad is up Android itself takes the back key")
	l.ad.dismiss()
	check(a.is_settling(), "settling")
	check(host.get_child_count() == 1, "closed, reward still open: back and taps wait")
	waits[-1].call()
	check(not a.is_settling() and got == [false], "settled")
	host.free()
