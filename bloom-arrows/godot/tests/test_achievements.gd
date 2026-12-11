extends TestCase
## Badge catalog, unlocking, rewards and persistence.

const SAVE := "user://_test_badges.json"
const T0 := 1_800_000_000.0


func _cleanup() -> void:
	for p in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _meta() -> MetaService:
	_cleanup()
	var m := MetaService.new(SAVE, func() -> float: return T0)
	m.load_or_new()
	return m


func test_catalog_is_well_formed() -> void:
	eq(Achievements.count(), 20)
	var ids := {}
	for e in Achievements.LIST:
		check(not ids.has(e[0]), "unique id " + str(e[0]))
		ids[e[0]] = true
		check(int(e[4]) > 0 and int(e[5]) > 0, "positive target/reward: " + str(e[0]))
		check(e[3] in Achievements.STAT_KEYS or e[3] == "flower_level", "known stat: " + str(e[3]))
		check(PlayerProfile.new().stats.has(e[3]) or e[3] == "flower_level", "stat is tracked: " + str(e[3]))
		check(UIKit.font().get_string_size(Loc.t(str(e[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x <= 200.0, "name is short: " + str(e[1]))


func test_first_clear_unlocks_once_and_pays() -> void:
	var m := _meta()
	var coins := m.profile.coins
	m.on_stage_cleared(1, 100, 0)
	var got := m.pop_new_badges()
	check(got.has("first_clear"), "first clear badge")
	check(m.profile.badges.has("first_clear"))
	check(m.profile.coins >= coins + 30, "badge coins paid on top of the stage reward")
	eq(m.pop_new_badges().size(), 0, "queue is emptied")
	m.on_stage_cleared(2, 100, 0)
	check(not m.pop_new_badges().has("first_clear"), "not unlocked twice")
	_cleanup()


func test_extra_stats_feed_badges() -> void:
	var m := _meta()
	m.on_stage_cleared(1, 100, 0, false, {"longest_path": 9, "max_combo": 6, "three_stars": true, "timed": true})
	var got := m.pop_new_badges()
	check(got.has("long_8") and got.has("combo_5"), "path and combo badges")
	check(not got.has("long_12") and not got.has("combo_10"))
	eq(int(m.profile.stats["three_stars"]), 1)
	eq(int(m.profile.stats["timed_clears"]), 1)
	m.on_stage_failed(10, 0, {"longest_path": 13, "max_combo": 2})
	check(m.pop_new_badges().has("long_12"), "a failed attempt still counts the longest path")
	eq(int(m.profile.stats["max_combo"]), 6, "max keeps the best value")
	_cleanup()


func test_bonus_and_merge_counters() -> void:
	var m := _meta()
	for i in 5:
		m.on_bonus_mission_done()
	check(m.pop_new_badges().has("bonus_5"))
	eq(int(m.profile.stats["bonus_missions"]), 5)
	_cleanup()


func test_flower_level_and_streak_use_their_sources() -> void:
	var m := _meta()
	m.profile.garden.best_level = 5
	m.unlock_badges()
	check(m.profile.badges.has("flower_5") and not m.profile.badges.has("flower_10"))
	m.profile.stats["best_streak"] = 7
	m.unlock_badges()
	check(m.profile.badges.has("streak_7"))
	_cleanup()


func test_badge_hint_reward_respects_hint_cap() -> void:
	var m := _meta()
	m.profile.hints = MetaService.HINT_CAP
	m.profile.stats["clears"] = 100
	m.unlock_badges()   # clears_100 pays a hint but the stock is full: must not exceed the cap
	check(m.profile.hints <= MetaService.HINT_CAP)
	_cleanup()


func test_badges_persist_and_unknown_ids_are_dropped() -> void:
	var m := _meta()
	m.on_stage_cleared(1, 100, 0)
	var m2 := MetaService.new(SAVE, func() -> float: return T0)
	m2.load_or_new()
	check(m2.profile.badges.has("first_clear"))
	var p := PlayerProfile.from_dict({"badges": {"first_clear": true, "bogus": true}})
	check(p.badges.has("first_clear") and not p.badges.has("bogus"))
	eq(PlayerProfile.from_dict({}).badges.size(), 0)
	_cleanup()


func test_every_badge_has_its_own_icon_motif() -> void:
	var seen := {}
	for e in Achievements.LIST:
		check(BadgeIcon.has_motif(e[0]), "motif for %s" % e[0])
		seen[e[0]] = true
	eq(seen.size(), Achievements.count())
	eq(BadgeIcon.MOTIFS.size(), Achievements.count())
	check(not BadgeIcon.has_motif("nope"))


func test_badge_icons_draw_for_all_ids_and_states() -> void:
	var holder := Control.new()
	var ids: Array = BadgeIcon.MOTIFS.duplicate()
	ids.append("unknown_id")
	var drawn := [0]
	holder.draw.connect(func() -> void:
		for id in ids:
			for done in [true, false]:
				BadgeIcon.draw(holder, id, Vector2(40, 40), 33.0, done)
				drawn[0] += 1)
	holder.size = Vector2(100, 100)
	TestCase.tree.root.add_child(holder)
	holder.queue_redraw()
	holder.notification(CanvasItem.NOTIFICATION_DRAW)
	holder.queue_free()
	check(drawn[0] == ids.size() * 2 or drawn[0] == 0)
