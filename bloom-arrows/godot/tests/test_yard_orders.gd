extends TestCase
## Yard orders: judged from the current layout, three open at a time, reward taken once.

const SAVE := "user://_test_yard_orders.json"
const PLOT := "bg_default"


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return 1_800_000_000.0)
	m.load_or_new()
	m.profile.coins = 5000
	m.profile.garden.best_level = 6
	return m


func _put(m: MetaService, id: String, x: float, y: float) -> void:
	if not (m.profile.yard["items"] as Array).has(id) and not Yard.is_flower(id):
		m.profile.yard["items"].append(id)
	var i := m.yard_place(id)
	check(i >= 0, "placed %s" % id)
	m.yard_move(i, x, y)


func test_ladder_is_sane() -> void:
	var ids := {}
	for o in Yard.ORDERS:
		check(not ids.has(int(o["id"])), "unique id %d" % int(o["id"]))
		ids[int(o["id"])] = true
		check(int(o["n"]) >= 1 and int(o["coins"]) > 0, "positive numbers %d" % int(o["id"]))
		for k in ["a", "b"]:
			if o.has(k):
				check(not Yard.item(str(o[k])).is_empty(), "%s is a yard item" % o[k])
		check(Yard.order_text(o) != "", "has a sentence %d" % int(o["id"]))
	eq(Yard.active_orders(Yard.fresh()).size(), Yard.ORDERS_OPEN, "three are open at the start")


func test_place_and_flowers_and_kinds() -> void:
	var m := _meta()
	var st := m.profile.yard
	eq(Yard.order_progress(st, PLOT, Yard.order_def(1)), Vector2i(0, 3), "nothing placed")
	_put(m, "stones", 0.3, 0.5)
	_put(m, "stones", 0.4, 0.5)
	_put(m, "fence", 0.5, 0.5)
	check(Yard.order_done(st, PLOT, Yard.order_def(1)), "three pieces")
	eq(Yard.order_progress(st, PLOT, Yard.order_def(3)), Vector2i(2, 2), "two stones")
	eq(Yard.order_progress(st, PLOT, Yard.order_def(5)), Vector2i(2, 4), "two kinds so far")
	_put(m, "flower_1", 0.6, 0.6)
	eq(Yard.order_progress(st, PLOT, Yard.order_def(2)), Vector2i(1, 2), "one flower")
	eq(Yard.order_progress(st, PLOT, Yard.order_def(5)), Vector2i(2, 4), "flowers are not kinds")


func test_other_plots_do_not_count() -> void:
	var m := _meta()
	_put(m, "stones", 0.3, 0.5)
	eq(Yard.order_progress(m.profile.yard, "bg_day", Yard.order_def(1)).x, 0, "another background shows nothing")


func test_near_needs_both_close() -> void:
	var m := _meta()
	_put(m, "bench", 0.3, 0.5)
	_put(m, "lantern", 0.7, 0.5)
	check(not Yard.order_done(m.profile.yard, PLOT, Yard.order_def(13)), "far apart")
	m.yard_move(1, 0.4, 0.55)
	check(Yard.order_done(m.profile.yard, PLOT, Yard.order_def(13)), "next to each other")
	m.yard_move(1, 0.3 + Yard.NEAR_X + 0.05, 0.5)
	check(not Yard.order_done(m.profile.yard, PLOT, Yard.order_def(13)), "just outside the reach")


func test_missing_piece_is_named() -> void:
	var st := Yard.fresh()
	eq(Yard.order_missing(st, Yard.order_def(6), 0), "bench", "no bench yet")
	st["items"].append("bench")
	eq(Yard.order_missing(st, Yard.order_def(6), 0), "", "owned")
	eq(Yard.order_missing(st, Yard.order_def(7), 0), "tree", "the first missing one of a pair")


func test_claim_once_and_in_order() -> void:
	var m := _meta()
	var coins := m.profile.coins
	check(not m.yard_claim_order(1)["ok"], "not finished")
	_put(m, "stones", 0.3, 0.5)
	_put(m, "stones", 0.4, 0.5)
	_put(m, "fence", 0.5, 0.5)
	var r := m.yard_claim_order(1)
	check(r["ok"], "finished and open")
	eq(m.profile.coins, coins + int(Yard.order_def(1)["coins"]), "coins paid")
	check(not m.yard_claim_order(1)["ok"], "never twice")
	check(not m.yard_claim_order(5)["ok"], "a later order is not open yet")
	var ids: Array = []
	for o in Yard.active_orders(m.profile.yard):
		ids.append(int(o["id"]))
	eq(ids, [2, 3, 4], "the next one slides in")


func test_hints_respect_the_cap() -> void:
	var m := _meta()
	m.profile.hints = MetaService.HINT_CAP
	m.profile.yard["orders"] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]
	m.profile.garden.best_level = 6
	for id in ["stones", "tree", "pond", "bench", "lantern", "fountain", "scarecrow", "mailbox"]:
		m.profile.yard["items"].append(id)
	for id in ["stones", "tree", "pond", "bench", "lantern", "fountain", "scarecrow", "mailbox", "tree", "lantern", "bush", "windmill"]:
		if not (m.profile.yard["items"] as Array).has(id):
			m.profile.yard["items"].append(id)
		m.yard_place(id)
	var r := m.yard_claim_order(14)
	if r["ok"]:
		eq(r["hints"], 0, "the hint stock is full")
		eq(m.profile.hints, MetaService.HINT_CAP, "stock stays at the cap")


func test_sanitize_keeps_valid_orders() -> void:
	var st := Yard.sanitize({"orders": [1, 2, 2, 0, 99, "x"]})
	eq(st["orders"], [1, 2], "valid unique ids only")
	eq(Yard.sanitize({})["orders"], [], "old saves start empty")


func test_all_taken_means_no_open_order() -> void:
	var st := Yard.fresh()
	for o in Yard.ORDERS:
		st["orders"].append(int(o["id"]))
	eq(Yard.active_orders(st).size(), 0, "the ladder is finished")


func test_daily_is_stable_for_the_day_and_new_the_next() -> void:
	var m := _meta()
	m.profile.yard["items"].append("bench")
	var d1 := Yard.ensure_daily(m.profile.yard, "2026-12-18", PLOT, 6).duplicate()
	var d1b := Yard.ensure_daily(m.profile.yard, "2026-12-18", PLOT, 6)
	eq(d1b, d1, "kept for the whole day")
	var d2 := Yard.ensure_daily(m.profile.yard, "2026-12-19", PLOT, 6)
	eq(d2["day"], "2026-12-19", "a new day makes a new one")
	eq(d2["claimed"], false, "not taken yet")


func test_daily_can_always_be_done_and_pays_once() -> void:
	var m := _meta()
	var dl := m.yard_daily()
	check(not bool(dl["claimed"]), "not claimed")
	check(not m.yard_claim_daily()["ok"], "not finished yet")
	# satisfy it: place pieces until it is done (bounded)
	var guard := 0
	while not bool(m.yard_daily()["done"]) and guard < 40:
		guard += 1
		var o: Dictionary = m.yard_daily()["order"]
		var id := str(o.get("a", ""))
		if int(o["kind"]) == Yard.Order.HAVE and id != "":
			m.yard_place(id)
		else:
			m.yard_place(Yard.flower_id(1 + guard % 6))
	check(bool(m.yard_daily()["done"]), "it can be finished")
	var coins := m.profile.coins
	check(m.yard_claim_daily()["ok"], "taken")
	eq(m.profile.coins, coins + Yard.DAILY_COINS, "coins paid")
	check(not m.yard_claim_daily()["ok"], "once a day")


func test_daily_sanitize() -> void:
	var good := Yard.sanitize({"daily": {"day": "x", "kind": 4, "a": "", "n": 20, "claimed": true}})
	eq(good["daily"]["n"], 20, "kept")
	eq(Yard.sanitize({"daily": {"kind": 99, "n": 1}})["daily"], {}, "bad kind dropped")
	eq(Yard.sanitize({"daily": {"kind": 2, "a": "nonsense", "n": 1}})["daily"], {}, "unknown piece dropped")
	eq(Yard.sanitize({})["daily"], {}, "old saves start empty")
