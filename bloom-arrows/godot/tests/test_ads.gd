extends TestCase
## Ad gate: opt-in rules, reward only when earned, no ad when the provider is not ready, reward grants.

const T0 := 1_800_000_000.0
const SAVE := "user://_test_ads.json"


class FakeAds:
	extends RewardedAds
	var ready := true
	var earn := true
	var shown := 0

	func is_ready(_p: int) -> bool:
		return ready

	func show_ad(_p: int, on_done: Callable) -> void:
		shown += 1
		on_done.call(earn)


func _meta(level_cleared: int) -> MetaService:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var m := MetaService.new(SAVE, func() -> float: return T0)
	m.load_or_new()
	m.profile.highest_cleared = level_cleared
	return m


func test_base_provider_offers_nothing() -> void:
	var g := AdGate.new(_meta(20), RewardedAds.new())
	check(not g.can_offer(AdPolicy.Placement.DOUBLE_REWARD, "a"), "base provider has no ads")


func test_no_offer_in_first_levels() -> void:
	var g := AdGate.new(_meta(2), FakeAds.new())
	check(not g.can_offer(AdPolicy.Placement.DOUBLE_REWARD, "a"), "tutorial levels get no ads")


func test_reward_only_when_earned() -> void:
	var m := _meta(20)
	var p := FakeAds.new()
	var g := AdGate.new(m, p)
	var got := [0]
	p.earn = false
	g.request(AdPolicy.Placement.DOUBLE_REWARD, "a", func(): got[0] += 1)
	eq(got[0], 0, "no reward when the ad was not completed")
	check(g.can_offer(AdPolicy.Placement.DOUBLE_REWARD, "a"), "a skipped ad does not use the attempt")
	p.earn = true
	g.request(AdPolicy.Placement.DOUBLE_REWARD, "a", func(): got[0] += 1)
	eq(got[0], 1)
	check(not g.can_offer(AdPolicy.Placement.DOUBLE_REWARD, "a"), "once per attempt")
	check(g.can_offer(AdPolicy.Placement.DOUBLE_REWARD, "b"), "new attempt may offer again")


func test_request_ignored_when_not_allowed() -> void:
	var p := FakeAds.new()
	p.ready = false
	var g := AdGate.new(_meta(20), p)
	g.request(AdPolicy.Placement.DAILY_BOX, "", func(): check(false, "must not run"))
	eq(p.shown, 0)


func test_grants() -> void:
	var m := _meta(20)
	var c := m.profile.coins
	var s := m.profile.seeds
	m.grant_double({"coins": 30, "seeds": 2})
	eq(m.profile.coins, c + 30)
	eq(m.profile.seeds, s + 2)
	m.claim_daily_box()
	eq(m.profile.coins, c + 30 + MetaService.DAILY_BOX["coins"])
	m.grant_offline_double(3)
	eq(m.profile.seeds, s + 2 + MetaService.DAILY_BOX["seeds"] + 3)
	m.grant_offline_double(-5)
	eq(m.profile.seeds, s + 2 + MetaService.DAILY_BOX["seeds"] + 3, "negative values are ignored")


func test_daily_box_cap() -> void:
	var m := _meta(20)
	var p := FakeAds.new()
	var g := AdGate.new(m, p)
	g.request(AdPolicy.Placement.DAILY_BOX, "", func(): pass)
	check(not g.can_offer(AdPolicy.Placement.DAILY_BOX), "cooldown after one box")


func test_on_fail_only_when_not_rewarded() -> void:
	var p := FakeAds.new()
	var g := AdGate.new(_meta(20), p)
	var rewarded := []
	var failed := []
	p.earn = false
	g.request(AdPolicy.Placement.HINT, "a", func(): rewarded.append(1), true, func(): failed.append(1))
	eq([rewarded.size(), failed.size()], [0, 1], "closed early -> on_fail only")
	p.earn = true
	g.request(AdPolicy.Placement.HINT, "b", func(): rewarded.append(1), true, func(): failed.append(1))
	eq([rewarded.size(), failed.size()], [1, 1], "earned -> reward only")


func test_gift_basket_shows_what_the_box_gave() -> void:
	var m := MetaService.new("user://_test_gift.json", func() -> float: return 1000.0)
	m.load_or_new()
	var hs := HomeScreen.new()
	TestCase.tree.root.add_child(hs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	hs.start(m, audio)
	hs._show_gift(MetaService.DAILY_BOX)
	check(hs._overlay == null, "no popup card around the basket")
	var fx: Control = hs.find_child("GiftFx", true, false)
	check(fx != null and fx.find_child("GiftBasket", true, false) != null, "the basket is on the home screen")
	eq(fx.mouse_filter, Control.MOUSE_FILTER_IGNORE, "it never blocks a tap")
	var icons := 0
	for c in fx.get_children():
		if c is TextureRect:
			icons += 1
	eq(icons, 2, "coin and seed drop into the basket")
	check(Rect2(0, 0, 720, 1600).encloses(Rect2(fx.position, fx.size)), "the basket stays on screen")
	hs._show_gift(MetaService.DAILY_BOX)
	var count := 0
	for c in hs.get_children():
		if c is Control and c.find_child("GiftBasket", false, false) != null and not c.is_queued_for_deletion():
			count += 1
	eq(count, 1, "a second gift replaces the first one")
	hs._end_gift()
	eq(hs._gift, null, "it goes away on its own")
	hs.free()
	audio.free()
