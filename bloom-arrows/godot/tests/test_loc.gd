extends TestCase
## English support: every Korean UI string used in code has an English entry, format placeholders match,
## the language switch works and is saved, and tests always run in Korean unless a test switches it.

const SAVE := "user://_test_loc.json"


func _clean() -> void:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func after_each() -> void:
	Loc.set_pref("ko")


## All Korean literals passed to Loc.t("...") in src/**.gd plus the tutorial/story/shop tables.
func _used_keys() -> Array:
	var keys := {}
	var re := RegEx.new()
	re.compile("Loc\\.t\\(\"((?:[^\"\\\\]|\\\\.)*)\"\\)")
	var stack := ["res://src"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for d in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + d)
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var text := FileAccess.get_file_as_string(dir + "/" + f)
				for m in re.search_all(text):
					keys[m.get_string(1).c_unescape()] = true
	for it in Cosmetics.ITEMS:
		keys[str(it["name"])] = true
	for it in Yard.ITEMS:
		keys[str(it["name"])] = true
	for sid in Yard.ONLY_ON_SHORT:
		keys[str(Yard.ONLY_ON_SHORT[sid])] = true
		keys[str(Yard.ONLY_ON_HINT[sid])] = true
	for cn in Chapters.NAMES:
		keys[str(cn)] = true
	for sn in YardSky.SEASON_NAMES:
		keys[str(sn)] = true
	for cat in Cosmetics.CATEGORY_NAMES:
		keys[str(Cosmetics.CATEGORY_NAMES[cat])] = true
	for id in Tips.TIPS:
		keys[str(Tips.TIPS[id]["title"])] = true
		keys[str(Tips.TIPS[id]["body"])] = true
	for e in Achievements.LIST:
		keys[str(e[1])] = true
		keys[str(e[2])] = true
	for p in Tips.PAGES:
		keys[str(p["title"])] = true
		keys[str(p["body"])] = true
	for p in Story.INTRO:
		keys[str(p["text"])] = true
	for p in Story.ENDING:
		keys[str(p["text"])] = true
	for l in Story.CHAPTER_LINES:
		keys[str(l)] = true
	for s in Story.STAGE_LINES:
		keys[str(Story.STAGE_LINES[s])] = true
	return keys.keys()


func _placeholders(s: String) -> Array:
	var re := RegEx.new()
	re.compile("%[-+0-9.]*[sdf]")
	var out := []
	for m in re.search_all(s):
		out.append(m.get_string())
	return out


func _translated_codes() -> Array:
	var out := Loc.codes()
	out.erase(Loc.SOURCE)
	return out


func test_every_used_string_has_a_translation_in_every_language() -> void:
	var keys := _used_keys()
	check(keys.size() > 150, "expected to find the UI strings, got %d" % keys.size())
	for code in _translated_codes():
		var tbl := Loc.table(code)
		check(tbl.size() > 0, "no table loaded for " + code)
		for k in keys:
			if k.strip_edges() == "":
				continue
			check(tbl.has(k), "[%s] missing translation: %s" % [code, k.replace("\n", "\\n")])


func test_translations_keep_placeholders_and_line_breaks() -> void:
	var hangul := RegEx.new()
	hangul.compile("[\uac00-\ud7a3]")
	for code in _translated_codes():
		var tbl := Loc.table(code)
		for k in tbl:
			var v: String = tbl[k]
			if code == "en":
				check(hangul.search(v) == null, "English text still has Korean: " + v)
			check(v.strip_edges() != "", "[%s] empty translation: %s" % [code, str(k)])
			eq(_placeholders(k).size(), _placeholders(v).size(), "[%s] placeholder count: %s" % [code, str(k).replace("\n", "\\n")])
			eq(v.count("\n") > 0, k.count("\n") > 0, "[%s] line breaks: %s" % [code, str(k).replace("\n", "\\n")])


func test_no_unused_translation_entries() -> void:
	var used := {}
	for k in _used_keys():
		used[k] = true
	for code in _translated_codes():
		for k in Loc.table(code):
			check(used.has(k), "[%s] unused entry (typo or dead text): %s" % [code, str(k).replace("\n", "\\n")])


func test_default_is_korean_and_switch_works() -> void:
	eq(Loc.t("메뉴로"), "메뉴로")
	Loc.set_pref("en")
	eq(Loc.t("메뉴로"), "Menu")
	eq(Loc.t("번역 없는 문장"), "번역 없는 문장")   # unknown text falls back to the source
	Loc.set_pref("ko")
	eq(Loc.t("메뉴로"), "메뉴로")


func test_auto_follows_device_language() -> void:
	Loc.set_pref("auto", "ko_KR")
	eq(Loc.lang, "ko")
	Loc.set_pref("auto", "ja")
	eq(Loc.lang, "en")
	Loc.set_pref("auto", "en")
	eq(Loc.lang, "en")
	Loc.set_pref("bogus", "fr")
	eq(Loc.pref, "auto")


func test_language_is_saved_and_old_saves_default_to_auto() -> void:
	_clean()
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	eq(m.profile.language, "auto")
	m.profile.language = "en"
	m.save()
	var m2 := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m2.load_or_new()
	eq(m2.profile.language, "en")
	var p := PlayerProfile.from_dict({"coins": 5})   # save from before this field existed
	eq(p.language, "auto")
	p = PlayerProfile.from_dict({"language": "xx"})
	eq(p.language, "auto")
	_clean()


func test_formatted_english_strings_work() -> void:
	Loc.set_pref("en")
	eq(Loc.t("스테이지 %d 시작") % 7, "Play Stage 7")
	eq(Loc.t("%d일\n코인 %d\n씨앗 %d%s") % [3, 20, 2, ""], "Day 3\nCoins 20\nSeeds 2")
	eq(Tips.page(0)["title"], "Connect and pop")
	eq(Story.line_for(4), "The vines at the gate woke up.")
