extends TestCase
## AdPolicy.status / AdGate.status drive the garden boost button: ready, cooldown countdown, daily cap, hidden.

const GB := AdPolicy.Placement.GARDEN_BOOST
const SAVE := "user://_test_ad_status.json"


func _clock(t: Array) -> Callable:
	return func() -> float: return t[0]


func test_ready_then_cooldown_counts_down_then_ready() -> void:
	var t := [1_800_000_000.0]
	var p := AdPolicy.new(_clock(t))
	check(int(p.status(GB, 10)["state"]) == AdPolicy.Status.READY, "fresh policy is ready")
	p.record_watched(GB)
	var st := p.status(GB, 10)
	check(int(st["state"]) == AdPolicy.Status.COOLDOWN, "cooldown right after a watched ad")
	near(float(st["left"]), 60.0, 0.01, "full cooldown left")
	t[0] += 45.0
	near(float(p.status(GB, 10)["left"]), 15.0, 0.01, "countdown follows the clock")
	t[0] += 15.0
	check(int(p.status(GB, 10)["state"]) == AdPolicy.Status.READY, "ready again once the cooldown is over")


func test_daily_cap_then_next_day() -> void:
	var t := [1_800_000_000.0]
	var p := AdPolicy.new(_clock(t))
	for i in 9:
		p.record_watched(GB)
		t[0] += 61.0
	check(int(p.status(GB, 10)["state"]) == AdPolicy.Status.CAP, "9 watched = capped for today")
	t[0] += 86400.0
	check(int(p.status(GB, 10)["state"]) == AdPolicy.Status.READY, "cap resets with the new day")


func test_hidden_for_tutorial_and_removed_ads() -> void:
	var p := AdPolicy.new(_clock([1_800_000_000.0]))
	check(int(p.status(GB, 2)["state"]) == AdPolicy.Status.HIDDEN, "no ads before the first ad level")
	p.ads_removed = true
	check(int(p.status(GB, 20)["state"]) == AdPolicy.Status.HIDDEN, "no button when ads were removed")


func test_rewound_clock_keeps_cooldown() -> void:
	var t := [1_800_000_000.0]
	var p := AdPolicy.new(_clock(t))
	p.record_watched(GB)
	t[0] -= 5000.0
	var st := p.status(GB, 10)
	check(int(st["state"]) == AdPolicy.Status.COOLDOWN and float(st["left"]) <= 60.0, "a rewound clock cannot skip the cooldown")


func test_can_offer_agrees_with_status() -> void:
	var t := [1_800_000_000.0]
	var p := AdPolicy.new(_clock(t))
	check(bool(p.can_offer(GB, 10)["allowed"]), "ready = offer allowed")
	p.record_watched(GB)
	var r := p.can_offer(GB, 10)
	check(not r["allowed"] and int(r["reason"]) == AdPolicy.Deny.COOLDOWN, "cooldown = denied with COOLDOWN")
	for i in 9:
		t[0] += 61.0
		p.record_watched(GB)
	r = p.can_offer(GB, 10)
	check(not r["allowed"] and int(r["reason"]) == AdPolicy.Deny.DAILY_CAP, "cap = denied with DAILY_CAP")


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.highest_cleared = 10
	m.profile.seeds = 5
	return m


func test_garden_button_follows_the_status() -> void:
	var m := _meta()
	var ads := AdGate.new(m, MockRewardedAds.new(null))
	var gs := GardenScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	gs.start(m, audio)
	gs.set_boost_handler(func(): pass, func() -> Dictionary: return ads.status(GB))
	check(not gs._boost_btn.visible, "no growing flower = no boost button")
	m.profile.garden.plant(0, m.now())
	gs._refresh()
	check(gs._boost_btn.visible and not gs._boost_btn.disabled, "growing flower + ready = enabled button")
	check(gs._boost_btn.text == "" and gs._boost_btn.size == Vector2(GardenScreen.BOOST_W, GardenScreen.BOOST_H), "the boost is a wide pill")
	check(gs._boost_btn.position.x + gs._boost_btn.size.x <= 720.0 - Metrics.EDGE + 0.5 and gs._boost_btn.position.y >= gs._merge_btn.position.y + gs._merge_btn.size.y, "pill sits under the merge button, inside the screen")
	check(gs._boost_face.get_parent() == gs._boost_btn and gs._boost_face.size == gs._boost_btn.size, "the face fills the pill")
	check(gs._boost_btn.tooltip_text.contains("2배") and gs._boost_btn.tooltip_text.contains("10") and gs._boost_face.sub == "10분" and not gs._boost_face.clock, "ready: tooltip says x2 and the minutes, face shows the minutes, got '%s'" % gs._boost_btn.tooltip_text)
	m.ad_policy.record_watched(GB)
	gs._refresh()
	check(gs._boost_btn.visible and gs._boost_btn.disabled, "cooldown = visible but disabled")
	check(gs._boost_face.sub == "1:00" and gs._boost_face.clock, "cooldown shows the countdown in the pill, got '%s'" % gs._boost_face.sub)
	for i in 9:
		m.ad_policy.record_watched(GB)
	m.ad_policy.state["last_watched"][str(GB)] = m.now() - 1000.0
	gs._refresh()
	check(gs._boost_btn.visible and gs._boost_btn.disabled and gs._boost_btn.tooltip_text == "내일 다시" and gs._boost_face.sub == "내일 다시" and not gs._boost_face.clock, "cap = disabled, no clock")
	m.ad_policy.ads_removed = true
	gs._refresh()
	check(not gs._boost_btn.visible, "ads removed = hidden")
	gs.free()
