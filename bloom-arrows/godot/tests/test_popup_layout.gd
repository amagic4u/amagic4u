extends TestCase
## Popup content must stay in the safe column (inside the vine frame) and the showcase must respect reached levels.


func _meta(best: int) -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://_test_popup.json" + ext):
			DirAccess.remove_absolute("user://_test_popup.json" + ext)
	var m := MetaService.new("user://_test_popup.json", func() -> float: return 1000.0)
	m.load_or_new()
	m.profile.garden.best_level = best
	return m


func test_safe_column_inside_card() -> void:
	check(PopupStyle.INNER_X > PopupStyle.CARD_X + 50.0, "left margin clears the vines")
	check(PopupStyle.INNER_X + PopupStyle.INNER_W < PopupStyle.CARD_X + PopupStyle.CARD_W - 50.0, "right margin clears the vines")
	check(PopupStyle.SMALL_MIN >= 24 and PopupStyle.BODY_MIN >= 26)


func test_book_cells_inside_safe_column_and_disjoint() -> void:
	var book := FlowerBook.new()
	book.setup(_meta(3), 1560.0, Layout.of(TestCase.tree.root))
	TestCase.tree.root.add_child(book)
	for lv in range(1, GardenState.MAX_LEVEL + 1):
		var r := book.cell_rect(lv)
		check(r.position.x >= PopupStyle.INNER_X - 0.5 and r.end.x <= PopupStyle.INNER_X + PopupStyle.INNER_W + 0.5, "cell %d inside column" % lv)
		for k in range(lv + 1, GardenState.MAX_LEVEL + 1):
			check(not r.intersects(book.cell_rect(k)), "cells %d/%d disjoint" % [lv, k])
	book.free()


func test_showcase_only_opens_reached_levels() -> void:
	var m := _meta(4)
	var book := FlowerBook.new()
	book.setup(m, 1560.0, Layout.of(TestCase.tree.root))
	TestCase.tree.root.add_child(book)
	book._tap(9)
	check(book._showcase == null, "unreached level does not open")
	book._tap(4)
	check(book._showcase != null and book._showcase.level == 4, "reached level opens")
	book._showcase._go(1)
	eq(book._showcase.level, 4)   # cannot go past the best level
	book._showcase._go(-9)
	eq(book._showcase.level, 1)
	check(book.back(), "back closes the showcase first")
	book.free()
