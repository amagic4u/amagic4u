extends TestCase
## Tutorial content: every level intro has a card, how-to pages are complete, seen flags persist, demo path is valid.

const SAVE := "user://_test_tips.json"


func _clean() -> void:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_every_level_intro_has_a_card() -> void:
	var seen := {}
	for s in range(1, 41):
		var res := LevelLoader.load_stage(s)
		if not res.has("level"):
			continue
		var intro: String = res["level"].intro
		if intro != "":
			seen[intro] = true
			check(Tips.TIPS.has(intro), "stage %d intro '%s' has no tip" % [s, intro])
	check(seen.size() >= 6, "levels should introduce several mechanics")


func test_cards_and_pages_are_complete() -> void:
	for id in Tips.TIPS:
		var t: Dictionary = Tips.TIPS[id]
		check(str(t["title"]) != "" and str(t["body"]) != "", id)
		for spec in t["tiles"]:
			check(Tips.make_tile(spec) != null, id + " tile")
	eq(HowToPanel.page_count(), Tips.PAGES.size() + 1)
	for i in HowToPanel.page_count():
		var p := HowToPanel.page(i)
		check(str(p["title"]) != "" and str(p["body"]) != "", "page %d" % i)


func test_seen_tips_persist() -> void:
	_clean()
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	check(not m.has_seen("bomb"))
	m.mark_seen("bomb")
	check(m.has_seen("bomb"))
	var m2 := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m2.load_or_new()
	check(m2.has_seen("bomb"), "saved across restarts")
	check(not m2.has_seen("ice"))
	var old := PlayerProfile.from_dict({"coins": 5})   # save written before tips existed
	check(old.seen_tips.is_empty())
	_clean()


func test_first_puzzle_demo_path_is_valid() -> void:
	for stage in [1, 2]:
		var lv: LevelDef = LevelLoader.load_stage(stage)["level"]
		var session := lv.new_session(RandomNumberGenerator.new())
		var r := RandomNumberGenerator.new()
		r.seed = stage * 7919
		var p := GreedyBot.choose_path(session, r, 400)
		check(p.size() >= 3, "stage %d has a demo path" % stage)
		eq(PathRules.validate_path(session.board, p), PathRules.Result.VALID)
