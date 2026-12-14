extends TestCase
## Save store, garden, daily missions, attendance, rewards and the MetaService flow.

const T0 := 1_800_000_000.0  # fixed fake "now"
const SAVE := "user://_test_save.json"


func _clock(holder: Array) -> Callable:
	return func() -> float: return holder[0]


func _cleanup() -> void:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


# ---- SaveStore ----
func test_save_roundtrip_and_tamper_detection() -> void:
	var data := {"coins": 5, "nested": {"a": [1, 2, 3]}}
	var r := SaveStore.decode(SaveStore.encode(data))
	check(r["ok"], "roundtrip ok")
	eq(int(r["data"]["coins"]), 5)
	var tampered := SaveStore.encode(data).replace("\"coins\":5", "\"coins\":9999")
	check(not SaveStore.decode(tampered)["ok"], "tampered save must be rejected")
	check(not SaveStore.decode("not json")["ok"])
	check(not SaveStore.decode("{\"v\":1}")["ok"])


func test_save_from_newer_version_rejected() -> void:
	var d := {"coins": 1}
	var text := JSON.stringify({"v": SaveStore.CURRENT_VERSION + 1, "sum": SaveStore.checksum(d), "data": d})
	check(not SaveStore.decode(text)["ok"], "newer version must not be silently loaded")


func test_save_backup_fallback() -> void:
	_cleanup()
	check(SaveStore.save(SAVE, {"coins": 1}))
	check(SaveStore.save(SAVE, {"coins": 2}))  # first good file becomes .bak
	var f := FileAccess.open(SAVE, FileAccess.WRITE)  # corrupt the main file
	f.store_string("garbage")
	f.close()
	var r := SaveStore.load_file(SAVE)
	check(r["ok"], "falls back to backup")
	check(r["from_backup"])
	eq(int(r["data"]["coins"]), 1)
	_cleanup()


# ---- Garden ----
func test_garden_plant_grow_boost() -> void:
	var g := GardenState.new()
	check(g.plant(0, T0))
	check(not g.plant(0, T0), "slot already used")
	check(not g.is_mature(0, T0))
	near(g.remaining(0, T0), GardenState.GROW_SECONDS)
	g.activate_buff(T0)
	near(g.remaining(0, T0), GardenState.GROW_SECONDS / GardenState.BOOST_SPEED)
	check(g.is_mature(0, T0 + GardenState.GROW_SECONDS))
	check(not g.plant(99, T0), "out of range")


func test_garden_merge_rules() -> void:
	var g := GardenState.new()
	for i in 4:
		g.plant(i, T0, true)
	check(not g.merge([0, 1], T0), "needs 3")
	check(not g.merge([0, 0, 1], T0), "duplicate slot")
	check(g.merge([0, 1, 2], T0))
	eq(g.slots[0]["level"], 2)
	check(g.slots[1] == null and g.slots[2] == null)
	eq(g.flower_count(), 2)
	var g2 := GardenState.new()
	g2.plant(0, T0, true)
	g2.plant(1, T0, true)
	g2.plant(2, T0 + 1000.0)  # still growing at T0
	check(not g2.merge([0, 1, 2], T0), "all three must be mature")
	check(g2.find_merge(T0).is_empty())


func test_garden_max_level_and_score() -> void:
	var g := GardenState.new()
	for i in 3:
		g.slots[i] = {"level": GardenState.MAX_LEVEL, "ready_at": T0}
	check(not g.merge([0, 1, 2], T0), "max level cannot merge further")
	var h := GardenState.new()
	for i in 3:
		h.plant(i, T0, true)
	var before := h.bloom_score()
	h.merge([0, 1, 2], T0)
	check(h.bloom_score() >= before, "merge never lowers the garden score")


func test_merge_need_and_seed_cost() -> void:
	eq(GardenState.merge_need(1), 3)
	eq(GardenState.merge_need(3), 3)
	eq(GardenState.merge_need(4), 2)
	eq(GardenState.seed_cost(1), 1)
	eq(GardenState.seed_cost(2), 3)
	eq(GardenState.seed_cost(4), 27)
	eq(GardenState.seed_cost(5), 54)
	eq(GardenState.seed_cost(GardenState.MAX_LEVEL), 1728)


func test_two_flower_merge_from_level_four() -> void:
	var g := GardenState.new()
	g.slots[0] = {"level": 4, "ready_at": T0}
	g.slots[1] = {"level": 4, "ready_at": T0}
	check(g.merge([0, 1], T0), "two level-4 flowers merge")
	eq(g.slots[0]["level"], 5)
	eq(g.best_level, 5)
	var h := GardenState.new()
	h.slots[0] = {"level": 2, "ready_at": T0}
	h.slots[1] = {"level": 2, "ready_at": T0}
	check(not h.merge([0, 1], T0), "level 2 still needs three")


func test_best_level_roundtrip_and_old_save() -> void:
	var g := GardenState.new()
	g.slots[0] = {"level": 3, "ready_at": T0}
	g.best_level = 7
	eq(GardenState.from_dict(g.to_dict()).best_level, 7)
	var old := GardenState.from_dict({"slots": [{"level": 4, "ready_at": 1}]})
	eq(old.best_level, 4)


func test_book_reward_once_per_new_level() -> void:
	var path := "user://_test_book.json"
	for e in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + e):
			DirAccess.remove_absolute(path + e)
	var m := MetaService.new(path, func() -> float: return T0)
	m.load_or_new()
	var g: GardenState = m.profile.garden
	g.slots[0] = {"level": 4, "ready_at": T0}
	g.slots[1] = {"level": 4, "ready_at": T0}
	g.best_level = 4
	g.rng.seed = 4   # first roll 0.9+: no variant, so only the book reward is paid
	m.profile.badges = {"flower_5": true, "flower_10": true, "merges_5": true}   # keep badge coins out of this check
	var coins := m.profile.coins
	check(m.merge([0, 1]))
	eq(m.last_book_reward["level"], 5)
	eq(m.profile.coins, coins + MetaService.BOOK_COINS_PER_LEVEL * 5)
	g.slots[2] = {"level": 4, "ready_at": T0}
	g.slots[3] = {"level": 4, "ready_at": T0}
	coins = m.profile.coins
	check(m.merge([2, 3]))
	eq(m.last_book_reward["level"], 0)
	eq(m.profile.coins, coins)
	for e in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + e):
			DirAccess.remove_absolute(path + e)


func test_garden_from_dict_sanitises() -> void:
	var g := GardenState.from_dict({"slots": [{"level": 99, "ready_at": 5}, "junk", null, {"level": -3, "ready_at": 1}]})
	eq(g.slots[0]["level"], GardenState.MAX_LEVEL)
	check(g.slots[1] == null)
	eq(g.slots[3]["level"], 1)
	eq(GardenState.from_dict("nonsense").flower_count(), 0)


# ---- Missions ----
func test_missions_deterministic_per_day() -> void:
	var a := {}
	var b := {}
	DailyMissions.ensure_today(a, "2026-12-09")
	DailyMissions.ensure_today(b, "2026-12-09")
	eq(a["items"], b["items"])
	eq(a["items"].size(), DailyMissions.COUNT)
	var kinds := {}
	for it in a["items"]:
		kinds[it["kind"]] = true
	eq(kinds.size(), DailyMissions.COUNT, "three different kinds")


func test_missions_progress_claim_once() -> void:
	var s := {}
	DailyMissions.ensure_today(s, "2026-12-09")
	var kind: int = s["items"][0]["kind"]
	check(not DailyMissions.claim(s, 0)["ok"], "incomplete cannot be claimed")
	DailyMissions.add_progress(s, kind, 100000)
	eq(s["items"][0]["progress"], s["items"][0]["target"], "progress is capped at target")
	check(DailyMissions.claim(s, 0)["ok"])
	check(not DailyMissions.claim(s, 0)["ok"], "no double claim")
	check(not DailyMissions.claim(s, 7)["ok"], "bad index")


func test_missions_roll_over_new_day() -> void:
	var s := {}
	DailyMissions.ensure_today(s, "2026-12-09")
	DailyMissions.add_progress(s, s["items"][0]["kind"], 1)
	DailyMissions.ensure_today(s, "2026-12-10")
	eq(s["day_key"], "2026-12-10")
	eq(s["items"][0]["progress"], 0)


# ---- Attendance ----
func test_attendance_streak_and_reset() -> void:
	var s := {"streak": 0, "last_day": ""}
	eq(Attendance.claim(s, "2026-12-01")["day"], 1)
	check(not Attendance.claim(s, "2026-12-01")["ok"], "once per day")
	eq(Attendance.claim(s, "2026-12-02")["day"], 2)
	eq(Attendance.claim(s, "2026-12-03")["day"], 3)
	eq(Attendance.claim(s, "2026-12-05")["day"], 1, "a missed day restarts the streak")
	var t := {"streak": 0, "last_day": ""}
	for d in 7:
		Attendance.claim(t, "2026-12-%02d" % (10 + d))
	eq(t["streak"], 7)
	eq(Attendance.claim(t, "2026-12-17")["day"], 1, "cycle restarts after day 7")


func test_attendance_clock_rewind_grants_nothing() -> void:
	var s := {"streak": 3, "last_day": "2026-12-10"}
	check(not Attendance.claim(s, "2026-12-05")["ok"])
	eq(s["streak"], 3)


# ---- Rewards ----
func test_stage_rewards() -> void:
	var first := StageRewards.for_clear(1, 300, true)
	eq(first["seeds"], 2, "tutorial stages give 2 seeds")
	var replay := StageRewards.for_clear(1, 300, false)
	check(replay["coins"] < first["coins"] and replay["seeds"] < first["seeds"], "replay pays less")
	eq(StageRewards.for_clear(20, 0, false)["seeds"], 0)
	var dbl := StageRewards.for_clear(10, 100, true, true)
	var single := StageRewards.for_clear(10, 100, true)
	eq(dbl["coins"], single["coins"] * 2)


# ---- MetaService ----
func test_first_flower_within_five_stages() -> void:
	_cleanup()
	var clock := [T0]
	var m := MetaService.new(SAVE, _clock(clock))
	m.load_or_new()
	check(not m.should_prompt_garden(), "nothing to plant before the first clear")
	m.on_stage_cleared(1, 300, 0)
	check(m.should_prompt_garden(), "after stage 1 the player is guided to the garden")
	check(m.plant(m.profile.garden.first_empty()))
	check(m.profile.garden.is_mature(0, m.now()), "first flower blooms instantly")
	check(m.profile.garden.flower_count() == 1)
	_cleanup()


func test_service_persists_across_restart() -> void:
	_cleanup()
	var clock := [T0]
	var m := MetaService.new(SAVE, _clock(clock))
	m.load_or_new()
	m.on_stage_cleared(1, 400, 2)
	m.plant(3)
	var coins := m.profile.coins
	var m2 := MetaService.new(SAVE, _clock(clock))
	m2.load_or_new()
	eq(m2.profile.coins, coins)
	eq(m2.profile.highest_cleared, 1)
	check(m2.profile.garden.slots[3] != null)
	eq(m2.next_stage(), 2)
	_cleanup()


func test_service_corrupt_save_starts_fresh() -> void:
	_cleanup()
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	var m := MetaService.new(SAVE, _clock([T0]))
	m.load_or_new()
	eq(m.profile.coins, 0)
	check(m.last_load_error != "")
	_cleanup()


func test_offline_reward_and_clock_rewind() -> void:
	_cleanup()
	var clock := [T0]
	var m := MetaService.new(SAVE, _clock(clock))
	m.load_or_new()
	m.on_stage_cleared(1, 100, 0)  # saves last_seen = T0
	clock[0] = T0 + 6.0 * 3600.0
	var seeds_before := m.profile.seeds
	var r := m.apply_offline_reward()
	eq(m.profile.seeds, seeds_before + 12, "6 h x 2 seeds/h")
	eq(r["seeds"], 12)
	clock[0] = T0 - 100000.0
	m.profile.last_seen_unix = T0
	check(m.apply_offline_reward()["clock_rewound"], "rewound clock is detected")
	_cleanup()


func test_plant_requires_seed_and_free_slot() -> void:
	_cleanup()
	var m := MetaService.new(SAVE, _clock([T0]))
	m.load_or_new()
	check(not m.plant(0), "no seed")
	m.profile.seeds = 1
	check(m.plant(0))
	m.profile.seeds = 1
	check(not m.plant(0), "occupied slot keeps the seed")
	eq(m.profile.seeds, 1)
	_cleanup()


func test_profile_sanitises_bad_values() -> void:
	var p := PlayerProfile.from_dict({"coins": -50, "seeds": -1, "highest_cleared": 99999999, "attendance": {"streak": 99, "last_day": 5}, "stats": {"clears": -4}})
	eq(p.coins, 0)
	eq(p.seeds, 0)
	check(p.highest_cleared <= 100000)
	eq(p.attendance["streak"], 7)
	eq(p.stats["clears"], 0)


func test_profile_audio_settings_sanitised() -> void:
	var p := PlayerProfile.from_dict({"sfx_volume": 9.0, "music_volume": -3, "vibration_level": 99, "reduced_effects": "x"})
	eq(p.sfx_volume, 1.0)
	eq(p.music_volume, 0.0)
	eq(p.vibration_level, 3)
	var q := PlayerProfile.from_dict(p.to_dict())
	eq(q.vibration_level, 3)
	eq(PlayerProfile.from_dict({}).vibration_level, 2)


func test_tile_depth_defaults_and_roundtrip() -> void:
	check(PlayerProfile.new().tile_depth == 1, "default is the middle look")
	var p := PlayerProfile.new()
	p.tile_depth = 2
	check(PlayerProfile.from_dict(p.to_dict()).tile_depth == 2, "saved and loaded")
	check(PlayerProfile.from_dict({"tile_depth": 9}).tile_depth == 2, "clamped high")
	check(PlayerProfile.from_dict({}).tile_depth == 1, "old saves get the default")


func test_tile_style_defaults_and_roundtrip() -> void:
	check(PlayerProfile.new().tile_style == 1, "clay is the default look")
	var p := PlayerProfile.new()
	p.tile_style = 0
	check(PlayerProfile.from_dict(p.to_dict()).tile_style == 0, "classic saved and loaded")
	check(PlayerProfile.from_dict({"tile_style": 7}).tile_style == 1, "clamped")
	check(PlayerProfile.from_dict({}).tile_style == 1, "old saves get clay")
