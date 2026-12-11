extends TestCase
## Flower-book completion milestones.

const SAVE := "user://_test_bookrewards.json"


func _garden(best: int, variants: int) -> GardenState:
	var g := GardenState.new()
	g.best_level = best
	for i in variants:
		g.variants_seen[str(i + 2)] = true
	return g


func test_total_and_collected() -> void:
	eq(BookRewards.total(), 19)
	eq(BookRewards.collected(_garden(3, 2)), 5)


func test_claimable_order_and_once_only() -> void:
	var g := _garden(3, 2)   # 5 collected
	eq(BookRewards.claimable(g, []), 0)
	eq(BookRewards.claimable(g, [5]), -1)
	var g2 := _garden(10, 9)   # all 19: lowest unclaimed first
	eq(BookRewards.claimable(g2, [5]), 1)
	eq(BookRewards.claimable(g2, [5, 10, 15, 19]), -1)
	eq(BookRewards.next_index(g), 1)
	eq(BookRewards.next_index(g2), -1)


func test_sanitize_drops_unknown_and_duplicates() -> void:
	eq(BookRewards.sanitize([5, 5, 7, "10", 19]), [5, 10, 19])
	eq(BookRewards.sanitize("x"), [])


func test_claim_book_pays_once_and_persists() -> void:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.garden.best_level = 6
	m.profile.garden.variants_seen = {"2": true, "3": true, "4": true, "5": true}   # 10 collected
	var c0 := m.profile.coins
	var r := m.claim_book()
	check(r["ok"])
	eq(r["at"], 5)
	check(m.profile.coins >= c0 + 100, "milestone coins paid")
	var r2 := m.claim_book()
	check(r2["ok"])
	eq(r2["at"], 10)
	check(not m.claim_book()["ok"])
	var back := PlayerProfile.from_dict(m.profile.to_dict())
	eq(back.book_claimed, [5, 10])
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
