extends TestCase
## 2x growth buff (growth clock) and variant flowers (luck + pity on merges), plus their save round-trip.

const T0 := 1_800_000_000.0
const SAVE := "user://_test_variants.json"


func _meta() -> MetaService:
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ext):
			DirAccess.remove_absolute(SAVE + ext)
	var m := MetaService.new(SAVE, func() -> float: return T0)
	m.load_or_new()
	return m


func test_buff_doubles_growth_speed() -> void:
	var g := GardenState.new()
	g.plant(0, T0)
	g.activate_buff(T0)
	near(g.remaining(0, T0 + 100.0), 50.0, 0.01, "100 s of buff = 200 s of growth, 100 left = 50 s")
	check(not g.is_mature(0, T0 + 149.0))
	check(g.is_mature(0, T0 + 150.0), "300 s of growth done in 150 s")


func test_buff_that_starts_midway_and_runs_out() -> void:
	var g := GardenState.new()
	g.plant(0, T0)
	g.activate_buff(T0 + 250.0)   # 50 s of growth missing, buff lasts 600 s
	near(g.remaining(0, T0 + 250.0), 25.0, 0.01)
	g.plant(1, T0 + 250.0)        # a new flower planted inside the buff also grows 2x
	near(g.remaining(1, T0 + 250.0), GardenState.GROW_SECONDS / 2.0, 0.01)
	# after the buff ended the clock goes back to normal speed
	var later := T0 + 250.0 + GardenState.BOOST_BUFF_SECONDS + 100.0
	near(g.gnow(later) - later, GardenState.BOOST_BUFF_SECONDS, 0.01, "the buff gave exactly its duration as extra growth")
	g.plant(2, later)
	near(g.remaining(2, later), GardenState.GROW_SECONDS, 0.01, "no buff left: normal speed")


func test_buff_stacks_up_to_the_cap() -> void:
	var g := GardenState.new()
	for i in 6:
		g.activate_buff(T0)
	near(g.buff_left(T0), GardenState.BOOST_CAP_SECONDS, 0.01)
	g.activate_buff(T0 + GardenState.BOOST_CAP_SECONDS + 5.0)   # expired: a fresh buff
	near(g.buff_left(T0 + GardenState.BOOST_CAP_SECONDS + 5.0), GardenState.BOOST_BUFF_SECONDS, 0.01)
	near(g.buff_bonus, GardenState.BOOST_CAP_SECONDS, 0.01, "the first buff's extra growth is kept")


func test_variant_roll_and_pity() -> void:
	var g := GardenState.new()
	near(g.variant_chance(), GardenState.VARIANT_BASE, 0.0001)
	for i in 3:
		g.plant(i, T0, true)
	check(g.merge([0, 1, 2], T0, 0.99), "merge")
	eq(g.last_variant, 0)
	eq(g.pity, 1)
	near(g.variant_chance(), GardenState.VARIANT_BASE + GardenState.VARIANT_STEP, 0.0001)
	g.slots[0] = {"level": 1, "ready_at": T0, "variant": 0}
	g.slots[1] = {"level": 1, "ready_at": T0, "variant": 0}
	g.slots[2] = {"level": 1, "ready_at": T0, "variant": 0}
	check(g.merge([0, 1, 2], T0, 0.0), "second merge with a sure roll")
	eq(g.last_variant, 1)
	check(g.last_variant_new, "first variant of that level")
	eq(g.pity, 0, "pity resets after a variant")
	eq(int(g.slots[0]["variant"]), 1)
	check(g.variants_seen.has("2"))
	for i in range(1, 3):
		g.slots[i] = {"level": 1, "ready_at": T0, "variant": 0}
	check(g.merge([0, 1, 2], T0, 0.0) == false, "a level 2 flower plus two seeds is not a valid group")


func test_chance_is_capped() -> void:
	var g := GardenState.new()
	g.pity = 500
	near(g.variant_chance(), GardenState.VARIANT_CAP, 0.0001)


func test_find_merge_keeps_variants_out_of_automatic_groups() -> void:
	var g := GardenState.new()
	for i in 4:
		g.plant(i, T0, true)
	g.slots[0]["level"] = 2
	g.slots[0]["variant"] = 1
	for i in range(1, 4):
		g.slots[i]["level"] = 2
		g.slots[i]["variant"] = 0
	for i in range(4, 6):
		g.plant(i, T0, true)
	g.slots[4]["level"] = 4
	g.slots[5]["level"] = 4
	var grp := g.find_merge(T0)
	# levels 2 need three: three plain ones exist, the variant at slot 0 must stay out of the group
	check(not grp.has(0), "variant is not auto-merged: %s" % str(grp))
	eq(grp.size(), 3)


func test_save_round_trip_and_old_saves() -> void:
	var g := GardenState.new()
	g.plant(0, T0, true)
	g.slots[0]["level"] = 3
	g.slots[0]["variant"] = 1
	g.pity = 4
	g.variants_seen["3"] = true
	g.activate_buff(T0)
	var back := GardenState.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	eq(int(back.slots[0]["variant"]), 1)
	eq(back.pity, 4)
	check(back.variants_seen.has("3"))
	near(back.buff_until, g.buff_until, 0.001)
	var old := GardenState.from_dict({"slots": [{"level": 2, "ready_at": T0}], "best_level": 2})
	eq(int(old.slots[0]["variant"]), 0, "old saves have no variants")
	var bad := GardenState.from_dict({"slots": [{"level": 1, "ready_at": T0, "variant": 1}], "variants_seen": {"1": true, "99": true}})
	eq(int(bad.slots[0]["variant"]), 0, "level 1 has no variant")
	check(bad.variants_seen.is_empty(), "seen keys outside 2..10 are dropped")


func test_rarity_and_difficulty_ranges() -> void:
	for lv in range(1, GardenState.MAX_LEVEL + 1):
		for v in [0, 1]:
			var r := GardenState.rarity(lv, v)
			check(r >= 1 and r <= 5, "rarity %d in range" % lv)
		check(GardenState.rarity(lv, 1) >= GardenState.rarity(lv, 0), "variant is at least as rare")
		var d := GardenState.difficulty(lv)
		check(d >= 1 and d <= 5, "difficulty %d in range" % lv)
	check(GardenState.difficulty(10) > GardenState.difficulty(1))
	eq(FlowerLore.rarity_label(5), Loc.t("전설"))


## Seeds the garden's rng so the next merge does (or does not) roll a variant.
func _rig(g: GardenState, want_variant: bool) -> void:
	var s := 1
	while true:
		var probe := RandomNumberGenerator.new()
		probe.seed = s
		var r := probe.randf()
		if (r < g.variant_chance() - 0.01) == want_variant and (want_variant or r > g.variant_chance() + 0.01):
			g.rng.seed = s
			return
		s += 1


func test_meta_pays_the_first_variant_once() -> void:
	var m := _meta()
	var g := m.profile.garden
	for i in 3:
		g.slots[i] = {"level": 1, "ready_at": T0 - 1.0, "variant": 0}
	g.pity = 1000
	_rig(g, true)
	var coins := m.profile.coins
	check(m.merge([0, 1, 2]))
	eq(int(m.last_variant["level"]), 2)
	check(bool(m.last_variant["new"]))
	eq(m.profile.coins - coins - int(m.last_book_reward["coins"]), MetaService.VARIANT_COINS_PER_LEVEL * 2)
	for i in range(1, 4):
		g.slots[i] = {"level": 1, "ready_at": T0 - 1.0, "variant": 0}
	g.slots[0] = {"level": 1, "ready_at": T0 - 1.0, "variant": 0}
	g.pity = 1000
	_rig(g, true)
	coins = m.profile.coins
	check(m.merge([0, 1, 2]))
	check(not bool(m.last_variant["new"]), "second time is not new")
	eq(m.profile.coins, coins, "no coins for a repeat")


func test_showcase_variant_toggle() -> void:
	var m := _meta()
	m.profile.garden.best_level = 5
	var lay := {"ox": 0.0, "w": 720.0, "h": 1280.0, "top": 0.0, "bottom": 0.0}
	var sc := GardenShowcase.new()
	sc.setup(m, lay, 3)
	check(sc._var_btn.disabled, "variant not found yet: locked")
	sc._toggle_variant()
	eq(sc.variant, 0)
	m.profile.garden.variants_seen["3"] = true
	sc._refresh()
	check(not sc._var_btn.disabled)
	sc._toggle_variant()
	eq(sc.variant, 1)
	eq(sc._name_label.text, FlowerLore.variant_name(3))
	sc._go(-1)   # level 2: its variant is not found, so the view falls back to the plain flower
	eq(sc.variant, 0)
	sc.level = 1
	sc._refresh()
	check(sc._var_btn.visible and sc._var_btn.disabled, "level 1 has no variant: greyed button, not an empty corner")
	sc.free()


func test_free_buff_from_check_in_and_plant_mission() -> void:
	var m := _meta()
	m.profile.attendance = {"streak": 1, "last_day": Time.get_date_string_from_unix_time(int(T0) - 86400)}
	var r := m.claim_attendance()   # streak day 2
	check(r["ok"] and bool(r["buff"]), "day 2 grants the growth buff")
	near(m.profile.garden.buff_left(T0), GardenState.BOOST_BUFF_SECONDS, 0.01)
