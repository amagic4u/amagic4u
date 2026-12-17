extends TestCase
## New players see a calm home: missions, attendance and the weekly challenge open as stages are cleared.


func _home(cleared: int) -> HomeScreen:
	var m := MetaService.new("user://_test_home_unlocks.json", func() -> float: return 1000.0)
	m.load_or_new()
	m.profile.highest_cleared = cleared
	var hs := HomeScreen.new()
	TestCase.tree.root.add_child(hs)
	var audio := GameAudio.new()
	TestCase.tree.root.add_child(audio)
	hs.start(m, audio)
	return hs


func test_thresholds_are_ordered_and_open_at_the_limit() -> void:
	check(HomeUnlocks.need("garden") < HomeUnlocks.need("attendance") and HomeUnlocks.need("attendance") < HomeUnlocks.need("missions") and HomeUnlocks.need("missions") < HomeUnlocks.need("challenge"), "they open one after another")
	check(not HomeUnlocks.is_open("missions", HomeUnlocks.need("missions") - 1) and HomeUnlocks.is_open("missions", HomeUnlocks.need("missions")), "opens exactly at the limit")
	check(HomeUnlocks.is_open("unknown", 0), "anything unlisted is open")


func test_new_player_sees_locked_buttons_that_explain_themselves() -> void:
	var hs := _home(0)
	var missions: Button = hs._badges["missions"].get_parent()
	check(missions.modulate.a < 1.0, "the locked tab is dimmed")
	check(not hs._badges["attendance"].visible, "a locked tab shows no reward dot")
	check(hs._challenge_btn.modulate.a < 1.0 and hs._challenge_btn.text.contains(str(HomeUnlocks.need("challenge"))), "the locked challenge says when it opens")
	hs._on_tab("missions")
	check(hs._overlay == null, "a locked tab opens nothing")
	hs.free()


func test_veteran_has_everything_open() -> void:
	var hs := _home(60)
	for key in ["garden", "missions", "attendance"]:
		check((hs._badges[key].get_parent() as Button).modulate.a >= 0.99, "%s open" % key)
	check(hs._challenge_btn.modulate.a >= 0.99, "challenge open")
	hs.free()
