extends TestCase
## Chapter gifts: a finished chapter hands one decoration to the yard, once.

const SAVE := "user://_test_yard_gifts.json"


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	return m


func test_gift_items_are_real_and_not_seasonal() -> void:
	eq(Yard.CHAPTER_GIFTS.size(), Chapters.COUNT, "one gift per chapter")
	for id in Yard.CHAPTER_GIFTS:
		check(not Yard.item(str(id)).is_empty(), "%s is a yard item" % id)
		check(not Yard.ONLY_ON.has(str(id)), "%s is not seasonal" % id)
	eq(Yard.gift_item(0), "", "no chapter 0")
	eq(Yard.gift_item(11), "", "no chapter 11")


func test_claim_once_and_refund_when_owned() -> void:
	var st := Yard.fresh()
	var g := Yard.claim_chapter_gift(st, 1)
	eq(g["id"], "fence", "chapter 1 gives the fence")
	eq(g["owned"], false, "new item")
	check((st["items"] as Array).has("fence"), "it is in the yard's owned list")
	check(Yard.claim_chapter_gift(st, 1).is_empty(), "never twice")
	var st2 := Yard.fresh()
	st2["items"].append("bush")
	var r := Yard.claim_chapter_gift(st2, 2)
	eq(r["owned"], true, "already bought")
	eq(r["coins"], int(round(float(Yard.item("bush")["price"]) * Yard.GIFT_REFUND)), "half the price back")


func test_sanitize_keeps_valid_gifts_only() -> void:
	var st := Yard.sanitize({"gifts": [1, 3, 3, 0, 11, "x"]})
	eq(st["gifts"], [1, 3], "valid, unique chapters only")
	eq(Yard.sanitize({})["gifts"], [], "old saves start empty")


func test_first_clear_of_a_chapter_end_gives_the_gift() -> void:
	var m := _meta()
	var r9 := m.on_stage_cleared(9, 100, 0)
	check(not r9.has("yard_gift"), "stage 9 is not a chapter end")
	var r10 := m.on_stage_cleared(10, 100, 0)
	check(r10.has("yard_gift"), "stage 10 ends chapter 1")
	eq(r10["yard_gift"]["id"], "fence", "the fence")
	var again := m.on_stage_cleared(10, 100, 0)
	check(not again.has("yard_gift"), "a replay gives nothing")


func test_collect_gifts_for_chapters_already_finished() -> void:
	var m := _meta()
	m.profile.highest_cleared = 35
	var got := m.yard_collect_gifts()
	eq(got.size(), 3, "chapters 1-3 are finished")
	eq(m.yard_collect_gifts().size(), 0, "handed over once")
	for id in ["fence", "bush", "bench"]:
		check(Yard.owns_item(m.profile.yard, id, 0), "%s is owned" % id)
