class_name MetaService
extends RefCounted
## Facade for everything outside a puzzle attempt: rewards, garden, missions, attendance, offline reward, saving.
## `now_fn` returns unix seconds (UTC); tests inject a fake clock.

var profile := PlayerProfile.new()
var path: String
var ad_policy: AdPolicy
var last_load_error: String = ""

var _now: Callable


func _init(p_path: String, now_fn: Callable) -> void:
	path = p_path
	_now = now_fn


func now() -> float:
	return float(_now.call())


func today() -> String:
	return Time.get_date_string_from_unix_time(int(now()))


func load_or_new() -> void:
	var r := SaveStore.load_file(path)
	if r["ok"]:
		profile = PlayerProfile.from_dict(r["data"])
	else:
		profile = PlayerProfile.new()
		last_load_error = r["error"]
	ad_policy = AdPolicy.new(_now, profile.ads_state)
	ad_policy.ads_removed = profile.ads_removed
	DailyMissions.ensure_today(profile.missions, today())


func save() -> bool:
	profile.last_seen_unix = now()
	profile.ads_state = ad_policy.state
	return SaveStore.save(path, profile.to_dict())


## Call once per app start. Returns the OfflineReward result and credits the seeds immediately.
## `double` is applied by a later call to claim_offline_double() after the ad finished.
func apply_offline_reward() -> Dictionary:
	var r := OfflineReward.calculate(profile.last_seen_unix, now()) if profile.last_seen_unix > 0.0 else {"elapsed_minutes": 0, "capped": false, "clock_rewound": false, "seeds": 0}
	profile.seeds += int(r["seeds"])
	profile.last_seen_unix = now()
	return r


## Returns {coins, seeds}. Updates progress, missions and saves.
func on_stage_cleared(stage_id: int, score: int, bloom_paths: int, double: bool = false) -> Dictionary:
	var first := stage_id > profile.highest_cleared
	var reward := StageRewards.for_clear(stage_id, score, first, double)
	profile.coins += reward["coins"]
	profile.seeds += reward["seeds"]
	profile.highest_cleared = maxi(profile.highest_cleared, stage_id)
	profile.stats["clears"] += 1
	profile.stats["blooms"] += bloom_paths
	profile.stats["total_score"] += maxi(0, score)
	DailyMissions.ensure_today(profile.missions, today())
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.CLEAR_STAGES, 1)
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.BLOOM_PATHS, bloom_paths)
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.SCORE_TOTAL, maxi(0, score))
	save()
	return reward


func on_stage_failed(score: int, bloom_paths: int) -> void:
	# Progress made in a failed attempt still counts toward daily missions (no punishment).
	DailyMissions.ensure_today(profile.missions, today())
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.BLOOM_PATHS, bloom_paths)
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.SCORE_TOTAL, maxi(0, score))
	save()


## Plants a seed in a slot. The very first flower is instant so the player sees a bloom right away.
func plant(slot: int) -> bool:
	if profile.seeds <= 0 or not profile.garden.is_empty_slot(slot):
		return false
	var instant := not profile.first_flower_planted
	if not profile.garden.plant(slot, now(), instant):
		return false
	profile.seeds -= 1
	profile.first_flower_planted = true
	DailyMissions.ensure_today(profile.missions, today())
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.PLANT_SEEDS, 1)
	save()
	return true


func merge(slots: Array) -> bool:
	var ok := profile.garden.merge(slots, now())
	if ok:
		save()
	return ok


## Only call after the rewarded ad completed.
func boost_after_ad(slot: int) -> bool:
	if not profile.garden.boost(slot, now()):
		return false
	ad_policy.record_watched(AdPolicy.Placement.GARDEN_BOOST)
	save()
	return true


func has_seen(tip_id: String) -> bool:
	return profile.seen_tips.has(tip_id)


func mark_seen(tip_id: String) -> void:
	if not profile.seen_tips.has(tip_id):
		profile.seen_tips[tip_id] = true
		save()


## Rewarded "double reward" after a clear: grants the same coins and seeds a second time. Call only after the ad.
func grant_double(reward: Dictionary) -> void:
	profile.coins += int(reward.get("coins", 0))
	profile.seeds += int(reward.get("seeds", 0))


const DAILY_BOX := {"coins": 40, "seeds": 2}   # [추정] tune with playtests


## Rewarded gift box on the home screen. Call only after the ad.
func claim_daily_box() -> Dictionary:
	profile.coins += DAILY_BOX["coins"]
	profile.seeds += DAILY_BOX["seeds"]
	return DAILY_BOX


## Rewarded "x2" for the seeds earned while away (the first copy was credited at start-up). Call only after the ad.
func grant_offline_double(seeds: int) -> void:
	profile.seeds += maxi(0, seeds)


func claim_mission(index: int) -> Dictionary:
	DailyMissions.ensure_today(profile.missions, today())
	var r := DailyMissions.claim(profile.missions, index)
	if r["ok"]:
		profile.coins += r["coins"]
		profile.seeds += r["seeds"]
		save()
	return r


func claim_attendance() -> Dictionary:
	var r := Attendance.claim(profile.attendance, today())
	if r["ok"]:
		profile.coins += r["coins"]
		profile.seeds += r["seeds"]
		save()
	return r


## Tutorial: after the first clear a player with seeds and an empty garden is guided to the garden.
func should_prompt_garden() -> bool:
	return profile.seeds > 0 and profile.garden.flower_count() == 0 and profile.highest_cleared >= 1


func next_stage() -> int:
	return profile.highest_cleared + 1
