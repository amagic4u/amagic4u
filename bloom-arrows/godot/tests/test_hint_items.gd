extends TestCase
## Hint inventory: stock cap, shared free daily cap, mission counter, coin purchase limits, save compatibility.

var _t := 1_800_000_000.0


func _meta() -> MetaService:
	var m := MetaService.new("user://_test_hint.json", func() -> float: return _t)
	m.load_or_new()
	m.profile = PlayerProfile.new()
	return m


func test_default_stock_and_use() -> void:
	var m := _meta()
	eq(m.profile.hints, 2)
	check(m.use_hint() and m.use_hint(), "two uses")
	check(not m.use_hint(), "empty stock refuses")
	eq(m.profile.hints, 0)


func test_free_grants_share_daily_cap() -> void:
	var m := _meta()
	for i in MetaService.HINT_FREE_PER_DAY:
		check(m.grant_hint("daily"), "free grant %d" % i)
	check(not m.grant_hint("attendance"), "cap reached")
	_t += 86400.0
	check(m.grant_hint("daily"), "next day resets the cap")


func test_stock_cap() -> void:
	var m := _meta()
	m.profile.hints = MetaService.HINT_CAP
	check(not m.grant_hint("daily"), "no free grant at the cap")
	check(not m.grant_hint_from_ad(), "no ad grant at the cap")
	check(not m.can_buy_hint(), "no purchase at the cap")


func test_every_third_bonus_mission_grants_one() -> void:
	var m := _meta()
	check(not m.on_bonus_mission_done(), "1st")
	check(not m.on_bonus_mission_done(), "2nd")
	check(m.on_bonus_mission_done(), "3rd grants")
	eq(m.profile.hints, 3)
	eq(int(m.profile.hint_state["mission_progress"]), 0)


func test_mission_progress_kept_when_daily_cap_is_full() -> void:
	var m := _meta()
	for i in MetaService.HINT_FREE_PER_DAY:
		m.grant_hint("daily")
	for i in 3:
		m.on_bonus_mission_done()
	eq(m.profile.hints, 2 + MetaService.HINT_FREE_PER_DAY, "nothing extra today")
	_t += 86400.0
	check(m.on_bonus_mission_done(), "progress was kept: next mission pays out tomorrow")


func test_coin_purchase_limits() -> void:
	var m := _meta()
	check(not m.buy_hint(), "no coins")
	m.profile.coins = 3000
	var spent := 0
	for i in MetaService.HINT_BUY_PER_DAY:
		eq(m.hint_price(), MetaService.HINT_PRICES[i], "price of purchase %d" % i)
		check(m.buy_hint(), "buy %d" % i)
		spent += MetaService.HINT_PRICES[i]
	check(not m.buy_hint(), "daily purchase limit")
	eq(m.profile.coins, 3000 - spent)
	check(MetaService.HINT_PRICES[0] < MetaService.HINT_PRICES[1] and MetaService.HINT_PRICES[1] < MetaService.HINT_PRICES[2], "each hint of the day costs more")


func test_old_save_without_hint_fields() -> void:
	var p := PlayerProfile.from_dict({"coins": 5})
	eq(p.hints, 2)
	eq(int(p.hint_state["free"]), 0)
	var p2 := PlayerProfile.from_dict(p.to_dict())
	eq(p2.hints, 2)
	var bad := PlayerProfile.from_dict({"hints": 999, "hint_state": {"free": -4}})
	eq(bad.hints, MetaService.HINT_CAP)
	eq(int(bad.hint_state["free"]), 0)
