extends TestCase
## Chapters for the 100 fixed stages: grouping, one-time bonus and its MetaService wiring.

const SAVE := "user://_test_chapters.json"


func _cleanup() -> void:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_grouping_and_edges() -> void:
	eq(Chapters.of(1), 1)
	eq(Chapters.of(10), 1)
	eq(Chapters.of(11), 2)
	eq(Chapters.of(100), 10)
	eq(Chapters.of(101), 0, "endless stages have their own chapters")
	eq(Chapters.of(0), 0)
	check(Chapters.is_start(11) and Chapters.is_start(91))
	check(not Chapters.is_start(1), "stage 1 is the tutorial, no banner")
	check(not Chapters.is_start(101))
	check(Chapters.is_end(10) and Chapters.is_end(100))
	check(not Chapters.is_end(110))


func test_names_tints_and_bonus_table() -> void:
	eq(Chapters.NAMES.size(), Chapters.COUNT)
	eq(Chapters.TINTS.size(), Chapters.COUNT)
	for ch in range(1, Chapters.COUNT + 1):
		check(Chapters.chapter_name(ch) != "")
		near(Chapters.tint(ch).a, Chapters.TINT_ALPHA, 0.001)
	eq(Chapters.bonus(7), {}, "only chapter ends pay")
	var b5 := Chapters.bonus(50)
	eq(b5["chapter"], 5)
	eq(b5["seeds"], 3)
	eq(b5["hints"], 0)
	eq(Chapters.bonus(20)["hints"], 1)
	var prev := 0
	for ch in range(1, Chapters.COUNT + 1):
		var c: int = Chapters.bonus(ch * 10)["coins"]
		check(c > prev, "coins rise with the chapter")
		prev = c


func test_bonus_paid_once_and_not_doubled() -> void:
	_cleanup()
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	var coins0 := m.profile.coins
	var r := m.on_stage_cleared(10, 500, 1)
	check(r.has("chapter"))
	var expect: int = Chapters.bonus(10)["coins"]
	check(m.profile.coins - coins0 >= int(r["coins"]) + expect, "stage reward plus chapter bonus (badges may add more)")
	var again := m.on_stage_cleared(10, 500, 1)
	check(not again.has("chapter"), "replays pay no chapter bonus")
	var plain := m.on_stage_cleared(11, 500, 1)
	check(not plain.has("chapter"))
	_cleanup()


func test_hint_bonus_respects_cap() -> void:
	_cleanup()
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.profile.hints = MetaService.HINT_CAP
	m.on_stage_cleared(20, 500, 1)
	eq(m.profile.hints, MetaService.HINT_CAP)
	_cleanup()
