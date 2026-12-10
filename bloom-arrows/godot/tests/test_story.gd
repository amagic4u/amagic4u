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
