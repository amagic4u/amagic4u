extends TestCase
## Story text: intro panels are complete; stage lines never collide with tutorial/mechanic cards.


func test_intro_has_three_complete_panels() -> void:
	eq(Story.INTRO.size(), 3)
	for p in Story.INTRO:
		check(str(p["text"]) != "", "intro text")
		check(int(p["mood"]) >= 0 and int(p["mood"]) <= 5, "intro mood")
		check(str(p["text"]).length() <= 30, "intro text short")


func test_stage_lines_avoid_tutorial_stages() -> void:
	for s in Story.STAGE_LINES:
		check(int(s) >= 3 and int(s) <= 100, "stage %s in range" % s)
		check(Story.line_for(int(s)).length() <= 24, "line %s short" % s)
		var res := LevelLoader.load_stage(int(s))
		if res.has("level"):
			eq(res["level"].intro, "", "stage %s must not show a mechanic card" % s)


func test_line_for_unknown_stage_is_empty() -> void:
	eq(Story.line_for(5), "")
	eq(Story.seen_key(4), "story_4")


func test_ending_panels_and_reward_text_match() -> void:
	check(Story.ENDING.size() >= 3)
	for p in Story.ENDING:
		check(str(p["text"]) != "" and str(p["text"]).length() <= 30, "ending text")
		check(int(p["mood"]) >= 0 and int(p["mood"]) <= 5)
	var last := str(Story.ENDING[Story.ENDING.size() - 1]["text"])
	check(last.contains(str(Story.ENDING_COINS)) and last.contains(str(Story.ENDING_SEEDS)), "reward numbers in text")


func test_claim_ending_pays_once() -> void:
	var path := "user://_test_ending.json"
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var m := MetaService.new(path, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	var c0 := m.profile.coins
	check(m.claim_ending()["ok"])
	eq(m.profile.coins, c0 + Story.ENDING_COINS)
	check(not m.claim_ending()["ok"])
	eq(m.profile.coins, c0 + Story.ENDING_COINS)
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
