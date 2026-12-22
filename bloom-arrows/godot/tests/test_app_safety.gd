extends TestCase
## Things that must never go wrong whatever the player does: the save survives a damaged file and a full disk, the back key
## never closes the app from inside a screen, and an ad that ends after its screen is gone does no harm.

const P := "user://test_safety.json"


func _clean() -> void:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(P + ext) or DirAccess.open("user://").is_link(P + ext):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(P + ext))


func _break(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"v\":1,\"sum\":\"00\",\"data\":{\"coi")
	f.close()


func test_a_damaged_save_never_replaces_the_good_backup() -> void:
	_clean()
	check(SaveStore.save(P, {"coins": 1}) and SaveStore.save(P, {"coins": 2}), "two saves")
	_break(P)
	eq(int(SaveStore.load_file(P)["data"].get("coins", -1)), 1, "the backup is used")
	check(SaveStore.save(P, {"coins": 3}), "saving goes on")
	_break(P)
	var r := SaveStore.load_file(P)
	check(r["ok"], "the backup is still a good save after the next save")
	_clean()


func test_a_full_disk_keeps_the_old_save() -> void:
	_clean()
	check(SaveStore.save(P, {"coins": 7}), "first save")
	var d := DirAccess.open("user://")
	if OS.get_name() != "Linux" or d.create_link("/dev/full", ProjectSettings.globalize_path(P + ".tmp")) != OK:
		return   # only Linux has a device that is always full
	check(not SaveStore.save(P, {"coins": 8}), "a write that did not reach the disk is reported")
	check(SaveStore.load_file(P)["ok"] and int(SaveStore.load_file(P)["data"]["coins"]) == 7, "the old save is untouched")
	_clean()


func test_a_finished_temporary_file_is_used_when_nothing_else_is_left() -> void:
	_clean()
	SaveStore.save(P, {"coins": 5})
	DirAccess.rename_absolute(P, P + ".tmp")   # the phone died between writing and renaming
	var r := SaveStore.load_file(P)
	check(r["ok"] and int(r["data"]["coins"]) == 5, "the temporary file is read")
	_clean()


func _meta() -> MetaService:
	_clean()
	var m := MetaService.new(P, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.highest_cleared = 20
	return m


func test_back_in_the_yard_goes_to_the_garden() -> void:
	var ys := YardScreen.new()
	TestCase.tree.root.add_child(ys)
	var audio := GameAudio.new()
	audio.sound_on = false
	TestCase.tree.root.add_child(audio)
	ys.start(_meta(), audio)
	var closed := []
	ys.closed.connect(func(): closed.append(1))
	check(ys.handle_back(), "back is handled, so the app stays open")
	eq(closed.size(), 1, "and the yard closes")
	ys.free()
	audio.free()
	_clean()


func test_back_on_the_result_card_goes_to_the_menu() -> void:
	var gs := GameScreen.new()
	TestCase.tree.root.add_child(gs)
	var audio := GameAudio.new()
	audio.sound_on = false
	TestCase.tree.root.add_child(audio)
	gs.start(LevelLoader.load_stage(3)["level"], audio, _meta())
	var quits := []
	gs.quit_requested.connect(func(): quits.append(1))
	gs._ended = true
	check(gs.handle_back() and quits.is_empty(), "before the card shows, back waits")
	gs._show_result(false)
	check(gs.handle_back(), "back is handled, so the app stays open")
	eq(quits.size(), 1, "and it works like the menu button")
	gs.free()
	audio.free()
	_clean()


func test_an_ad_that_outlives_its_screen_is_harmless() -> void:
	var m := _meta()
	var held := []
	var ads := AdGate.new(m, _HeldAds.new(held))
	var screen := _Screen.new()
	screen.ask(ads)
	eq(held.size(), 1, "the ad is on")
	screen.free()
	var reuse := []   # new screens take over the freed memory: the callback must not even be asked whether it is valid
	for i in 200:
		reuse.append(_Screen.new())
	held[0].call(true)
	for n in reuse:
		check(n.got == 0, "nobody else gets the reward")
		n.free()
	check(not ads.can_offer(AdPolicy.Placement.DAILY_BOX), "the view is counted even though the screen is gone")
	_clean()


func test_back_waits_while_an_ad_settles() -> void:
	var host := Control.new()
	TestCase.tree.root.add_child(host)
	var mock := MockRewardedAds.new(host, 3)
	var ads := AdGate.new(_meta(), mock)
	check(not ads.settling(), "no ad, back works")
	mock.show_ad(0, func(_ok): pass)
	check(ads.settling(), "the test ad is open: back is ignored")
	var close := host.find_children("*", "Button", true, false)[0] as Button
	close.pressed.emit()
	check(not ads.settling(), "closed: back works again")
	host.free()
	_clean()


func test_the_owner_is_checked_by_id() -> void:
	var a := _Screen.new()
	var alive := AdGate.owner_of(func(): a.got += 1)
	check(AdGate.owner_alive(alive), "a callback of a living object")
	check(AdGate.owner_alive(AdGate.owner_of(Callable())) , "an empty callback has no owner to lose")
	var id := AdGate.owner_of(a.ask)
	check(AdGate.owner_alive(id), "alive")
	a.free()
	check(not AdGate.owner_alive(id), "freed")


class _Screen extends Node:
	var got := 0
	func ask(ads: AdGate) -> void:
		ads.request(AdPolicy.Placement.DAILY_BOX, "", func(): got += 1)


class _HeldAds extends RewardedAds:
	var held: Array
	func _init(p: Array) -> void:
		held = p
	func is_ready(_p: int) -> bool:
		return true
	func show_ad(_p: int, on_done: Callable) -> void:
		held.append(on_done)
