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
	_coin_mark = profile.coins
	TileArt.depth = profile.tile_depth
	TileArt.style = profile.tile_style
	EffectsPref.reduced = profile.reduced_effects
	ad_policy = AdPolicy.new(_now, profile.ads_state)
	ad_policy.ads_removed = profile.ads_removed
	DailyMissions.ensure_today(profile.missions, today())
	WeeklyGoals.ensure_week(profile.weekly, today())
	WeeklyChallenge.ensure(profile.challenge, today())
	DailyBoard.ensure(profile.daily_board, today())


var _coin_mark := 0   # coin balance at the last save; the difference is the income or spending since then


func save() -> bool:
	EconomyLog.track(profile.economy, profile.coins - _coin_mark, today())
	_coin_mark = profile.coins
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
## `extra` (optional): {longest_path, max_combo, three_stars: bool, timed: bool} from the finished attempt, for badges.
func on_stage_cleared(stage_id: int, score: int, bloom_paths: int, double: bool = false, extra: Dictionary = {}) -> Dictionary:
	var first := stage_id > profile.highest_cleared
	var reward := StageRewards.for_clear(stage_id, score, first, double)
	profile.coins += reward["coins"]
	profile.seeds += reward["seeds"]
	profile.highest_cleared = maxi(profile.highest_cleared, stage_id)
	if first:   # chapter bonus: first clear of the chapter's last stage only (kept out of the x2 ad reward)
		var cb := Chapters.bonus(stage_id)
		if not cb.is_empty():
			profile.coins += int(cb["coins"])
			profile.seeds += int(cb["seeds"])
			profile.hints = mini(HINT_CAP, profile.hints + int(cb["hints"]))
			reward["chapter"] = cb
			var yg := Yard.claim_chapter_gift(profile.yard, int(cb["chapter"]))   # the chapter also gives a decoration for the yard
			if not yg.is_empty():
				profile.coins += int(yg["coins"])
				reward["yard_gift"] = yg
	profile.stats["clears"] += 1
	profile.stats["blooms"] += bloom_paths
	profile.stats["total_score"] += maxi(0, score)
	DailyMissions.ensure_today(profile.missions, today())
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.CLEAR_STAGES, 1)
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.BLOOM_PATHS, bloom_paths)
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.SCORE_TOTAL, maxi(0, score))
	if Streak.record_clear(profile.streak, today()):
		_streak_saved = true
	profile.stats["best_streak"] = maxi(int(profile.stats["best_streak"]), int(profile.streak["count"]))
	profile.stats["longest_path"] = maxi(int(profile.stats["longest_path"]), int(extra.get("longest_path", 0)))
	profile.stats["max_combo"] = maxi(int(profile.stats["max_combo"]), int(extra.get("max_combo", 0)))
	profile.stats["three_stars"] += 1 if extra.get("three_stars", false) == true else 0
	profile.stats["timed_clears"] += 1 if extra.get("timed", false) == true else 0
	unlock_badges()
	WeeklyGoals.ensure_week(profile.weekly, today())
	WeeklyGoals.add_progress(profile.weekly, WeeklyGoals.Kind.CLEARS, 1)
	WeeklyGoals.add_progress(profile.weekly, WeeklyGoals.Kind.BLOOMS, bloom_paths)
	save()
	return reward


func on_stage_failed(score: int, bloom_paths: int, extra: Dictionary = {}) -> void:
	# Progress made in a failed attempt still counts toward daily missions (no punishment).
	DailyMissions.ensure_today(profile.missions, today())
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.BLOOM_PATHS, bloom_paths)
	DailyMissions.add_progress(profile.missions, DailyMissions.Kind.SCORE_TOTAL, maxi(0, score))
	WeeklyGoals.ensure_week(profile.weekly, today())
	WeeklyGoals.add_progress(profile.weekly, WeeklyGoals.Kind.BLOOMS, bloom_paths)
	profile.stats["longest_path"] = maxi(int(profile.stats["longest_path"]), int(extra.get("longest_path", 0)))
	profile.stats["max_combo"] = maxi(int(profile.stats["max_combo"]), int(extra.get("max_combo", 0)))
	unlock_badges()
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


func water(slot: int) -> bool:
	if not profile.garden.water(slot, now()):
		return false
	save()
	return true


const BOOK_COINS_PER_LEVEL := 50      # one-time coins for the first flower of each new level [추정]
var last_book_reward := {"level": 0, "coins": 0}   # set by merge(): the new flower-book entry, if any


const VARIANT_COINS_PER_LEVEL := 80   # one-time coins for the first variant of each level [추정]
var last_variant := {"level": 0, "new": false, "coins": 0}   # set by merge(): the variant it produced, if any


func merge(slots: Array) -> bool:
	var before := profile.garden.best_level
	var ok := profile.garden.merge(slots, now())
	last_book_reward = {"level": 0, "coins": 0}
	last_variant = {"level": 0, "new": false, "coins": 0}
	if ok:
		profile.stats["merges"] += 1
		var g := profile.garden
		var res_level := int(g.slots[slots[0]]["level"])
		if g.last_variant > 0:
			var vc := VARIANT_COINS_PER_LEVEL * res_level if g.last_variant_new else 0
			profile.coins += vc
			last_variant = {"level": res_level, "new": g.last_variant_new, "coins": vc}
		var after := profile.garden.best_level
		if after > before:
			var coins := 0
			for l in range(before + 1, after + 1):
				coins += BOOK_COINS_PER_LEVEL * l
			profile.coins += coins
			last_book_reward = {"level": after, "coins": coins}
		unlock_badges()
		save()
	return ok


## Flower-book completion milestone. Returns {ok, coins, seeds, hint, at} (hint = hints actually granted).
func claim_book() -> Dictionary:
	var i := BookRewards.claimable(profile.garden, profile.book_claimed)
	if i < 0:
		return {"ok": false, "coins": 0, "seeds": 0, "hint": 0, "at": 0}
	var m: Array = BookRewards.MILESTONES[i]
	profile.book_claimed.append(int(m[0]))
	profile.coins += int(m[1])
	profile.seeds += int(m[2])
	var granted := 0
	for k in int(m[3]):
		if grant_hint("book"):
			granted += 1
	unlock_badges()
	save()
	return {"ok": true, "coins": int(m[1]), "seeds": int(m[2]), "hint": granted, "at": int(m[0])}


## Starts / extends the 2x growth buff. Only call after the rewarded ad completed.
func boost_after_ad() -> bool:
	profile.garden.activate_buff(now())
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
	var kind := -1
	var items: Array = profile.missions.get("items", [])
	if index >= 0 and index < items.size():
		kind = int(items[index]["kind"])
	var r := DailyMissions.claim(profile.missions, index)
	if r["ok"]:
		profile.coins += r["coins"]
		profile.seeds += r["seeds"]
		r["hint"] = 1 if (kind in HINT_MISSION_KINDS and grant_hint("daily")) else 0
		r["buff"] = kind in BUFF_MISSION_KINDS
		if r["buff"]:
			profile.garden.activate_buff(now())
		save()
	return r


# --- Badges ---------------------------------------------------------------------------------------------------------
var _new_badges: Array[String] = []
var _streak_saved := false


## Unlocks every badge whose counter is reached, pays the reward and queues it for the UI (see pop_new_badges).
func unlock_badges() -> void:
	for id in Achievements.newly_reached(profile):
		var e := Achievements.entry(id)
		profile.badges[id] = true
		profile.coins += int(e[5])
		for i in int(e[6]):
			grant_hint("badge")
		_new_badges.append(id)


## True once after a clear that a rest day kept the streak alive (the caller announces it).
func pop_streak_saved() -> bool:
	var v := _streak_saved
	_streak_saved = false
	return v


## Badge ids unlocked since the last call (the caller announces them), oldest first.
func pop_new_badges() -> Array[String]:
	var out := _new_badges.duplicate()
	_new_badges.clear()
	return out


## Weekly challenge state for today (rolls the week over first).
func challenge_state() -> Dictionary:
	WeeklyChallenge.ensure(profile.challenge, today())
	return profile.challenge


func challenge_stage() -> int:
	return WeeklyChallenge.stage_for(challenge_state()["week_key"])


## Result of one challenge attempt. Touches only the challenge record and play-record badge stats, never stage progress.
## Returns true when the score is a new best.
func on_challenge_result(cleared: bool, score: int, stars: int, extra: Dictionary = {}) -> bool:
	var improved := WeeklyChallenge.record(challenge_state(), cleared, score, stars)
	profile.stats["longest_path"] = maxi(int(profile.stats["longest_path"]), int(extra.get("longest_path", 0)))
	profile.stats["max_combo"] = maxi(int(profile.stats["max_combo"]), int(extra.get("max_combo", 0)))
	unlock_badges()
	save()
	return improved


## Claims one star tier. Returns WeeklyChallenge.claim()'s dictionary plus "hint" (hints actually granted).
func claim_challenge(tier: int) -> Dictionary:
	var r := WeeklyChallenge.claim(challenge_state(), tier)
	if r["ok"]:
		profile.coins += r["coins"]
		profile.seeds += r["seeds"]
		var granted := 0
		for i in int(r["hints"]):
			if grant_hint("challenge"):
				granted += 1
		r["hint"] = granted
		save()
	return r


## Today's fixed board state (rolls the day over first).
func daily_state() -> Dictionary:
	DailyBoard.ensure(profile.daily_board, today())
	return profile.daily_board


func daily_stage() -> int:
	return DailyBoard.stage_for(daily_state()["day_key"])


## Result of one daily-board attempt. Same isolation as on_challenge_result. Returns true on a new best score.
func on_daily_result(cleared: bool, score: int, stars: int, extra: Dictionary = {}) -> bool:
	var improved := DailyBoard.record(daily_state(), cleared, score, stars)
	profile.stats["longest_path"] = maxi(int(profile.stats["longest_path"]), int(extra.get("longest_path", 0)))
	profile.stats["max_combo"] = maxi(int(profile.stats["max_combo"]), int(extra.get("max_combo", 0)))
	unlock_badges()
	save()
	return improved


func claim_daily_board() -> Dictionary:
	var r := DailyBoard.claim(daily_state())
	if r["ok"]:
		profile.coins += r["coins"]
		profile.seeds += r["seeds"]
		var granted := 0
		for i in int(r["hints"]):
			if grant_hint("daily_board"):
				granted += 1
		r["hint"] = granted
		save()
	return r


# --- Garden completion and secret puzzles ("나비 길", "달빛 정원") ------------------------------------------------------------------
## The highest garden completion reached (0-100). It never drops, so an opened puzzle stays open.
func garden_percent() -> int:
	profile.secret["best"] = maxi(int(profile.secret["best"]), GardenProgress.percent(profile.garden, profile.yard))
	return int(profile.secret["best"])


## {percent, number, need, open, tomorrow (cleared for today), reward {coins, seeds, gift}} of the current board of a kind.
func secret_status(kind: int = SecretGarden.Kind.BUTTERFLY) -> Dictionary:
	var pc := garden_percent()
	var n := SecretGarden.number(profile.secret, kind)
	var need := SecretGarden.need(n, kind)
	var open := SecretGarden.is_open(profile.secret, today(), kind)
	return {"percent": pc, "number": n, "need": need, "open": open, "tomorrow": not open and pc >= need, "reward": SecretGarden.reward(n, kind)}


## What the garden button shows: {percent, open (any puzzle), kind (the one to play, or the next to open), need (its percentage)}.
func secret_summary() -> Dictionary:
	var kind := secret_pick()
	var st := secret_status(kind)
	return {"percent": st["percent"], "open": st["open"], "kind": kind, "need": st["need"]}


## The puzzle to show first: a new one, then any open one, then the one that opens next.
func secret_pick() -> int:
	var next := SecretGarden.Kind.BUTTERFLY
	var next_need := 101
	var open := -1
	for kind in SecretGarden.KINDS:
		var st := secret_status(kind)
		if secret_news(kind):
			return kind
		if st["open"] and open < 0:
			open = kind
		if not st["open"] and not st["tomorrow"] and int(st["need"]) < next_need:
			next = kind
			next_need = int(st["need"])
	return open if open >= 0 else next


func secret_stage(kind: int = SecretGarden.Kind.BUTTERFLY) -> int:
	return SecretGarden.stage_id(SecretGarden.number(profile.secret, kind), kind)


## An open board the player has not looked at yet (shows the dot once, no nagging afterwards). -1 = of any kind.
func secret_news(kind: int = -1) -> bool:
	if kind < 0:
		return SecretGarden.KINDS.any(func(k: int) -> bool: return secret_news(k))
	var s := secret_status(kind)
	return bool(s["open"]) and int(SecretGarden.track(profile.secret, kind)["seen"]) < int(s["number"])


func secret_seen(kind: int = SecretGarden.Kind.BUTTERFLY) -> void:
	if secret_news(kind):
		SecretGarden.track(profile.secret, kind)["seen"] = SecretGarden.number(profile.secret, kind)
		save()


## Result of one secret board. Stage progress is never touched. Returns the reward of a first clear ({} otherwise):
## {coins, seeds, percent: [before, after], yard_gift?: {id, coins, owned}}, ready for the result card and grant_double().
func on_secret_result(stage_id: int, cleared: bool, extra: Dictionary = {}) -> Dictionary:
	profile.stats["longest_path"] = maxi(int(profile.stats["longest_path"]), int(extra.get("longest_path", 0)))
	profile.stats["max_combo"] = maxi(int(profile.stats["max_combo"]), int(extra.get("max_combo", 0)))
	var out := {}
	var before := garden_percent()
	var kind := SecretGarden.kind_of_stage(stage_id)
	if cleared and stage_id == secret_stage(kind):
		var r := SecretGarden.clear(profile.secret, today(), kind)
		if not r.is_empty():
			profile.coins += int(r["coins"])
			profile.seeds += int(r["seeds"])
			out = {"coins": int(r["coins"]), "seeds": int(r["seeds"])}
			var gift := str(r["gift"])
			if gift != "":
				if not (profile.yard["items"] as Array).has(gift):
					profile.yard["items"].append(gift)
				out["yard_gift"] = {"id": gift, "coins": 0, "owned": false}
			out["percent"] = [before, garden_percent()]
	unlock_badges()
	save()
	return out


func claim_weekly(index: int) -> Dictionary:
	WeeklyGoals.ensure_week(profile.weekly, today())
	var r := WeeklyGoals.claim(profile.weekly, index)
	if r["ok"]:
		profile.coins += r["coins"]
		profile.seeds += r["seeds"]
		save()
	return r


## Streak milestone reward (coins, seeds, maybe hints). Returns Streak.claim()'s dictionary plus "hint" granted count.
func claim_streak() -> Dictionary:
	var r := Streak.claim(profile.streak, today())
	if r["ok"]:
		profile.coins += r["coins"]
		profile.seeds += r["seeds"]
		var granted := 0
		for i in int(r["hints"]):
			if grant_hint("streak"):
				granted += 1
		r["hint"] = granted
		save()
	return r


func claim_attendance() -> Dictionary:
	var r := Attendance.claim(profile.attendance, today())
	if r["ok"]:
		profile.coins += r["coins"]
		profile.seeds += r["seeds"]
		r["hint"] = 1 if (int(r["day"]) in HINT_ATTENDANCE_DAYS and grant_hint("attendance")) else 0
		r["buff"] = int(r["day"]) in BUFF_ATTENDANCE_DAYS
		if r["buff"]:
			profile.garden.activate_buff(now())
		save()
	return r


# --- Hint items -------------------------------------------------------------------------------------------------
# Free sources (bonus missions, daily missions, attendance) share one daily cap so hints stay a help, not a currency.
# Rewarded ads are limited by AdPolicy (Placement.HINT), coin purchases by HINT_BUY_PER_DAY.   All numbers [추정].
const HINT_CAP := 9
const HINT_FREE_PER_DAY := 3
const HINT_PRICES := [300, 450, 600]   # 1st, 2nd, 3rd purchase of the day
const HINT_PRICE := 300               # the first price (kept for texts that name one number)
const HINT_BUY_PER_DAY := 3
const HINT_USES_PER_ATTEMPT := 3
const HINT_MISSIONS_PER_REWARD := 3
const HINT_MISSION_KINDS := [DailyMissions.Kind.CLEAR_STAGES, DailyMissions.Kind.SCORE_TOTAL]
const HINT_ATTENDANCE_DAYS := [3, 7]
# Free growth buff (10 min of x2, same as one rewarded ad) from these check-in days and the plant-seeds mission [추정]
const BUFF_ATTENDANCE_DAYS := [2, 5]
const BUFF_MISSION_KINDS := [DailyMissions.Kind.PLANT_SEEDS]


func _roll_hint_day() -> void:
	var st: Dictionary = profile.hint_state
	if st["day_key"] != today():
		st["day_key"] = today()
		st["free"] = 0
		st["bought"] = 0


## Free grant (reason: "mission" | "daily" | "attendance"). False when the daily free cap or the stock cap is reached.
func grant_hint(_reason: String) -> bool:
	_roll_hint_day()
	if profile.hints >= HINT_CAP or int(profile.hint_state["free"]) >= HINT_FREE_PER_DAY:
		return false
	profile.hints += 1
	profile.hint_state["free"] += 1
	return true


## Rewarded ad finished: +1 (the ad limits live in AdPolicy; only the stock cap applies here).
func grant_hint_from_ad() -> bool:
	if profile.hints >= HINT_CAP:
		return false
	profile.hints += 1
	return true


## Every HINT_MISSIONS_PER_REWARD completed bonus missions give one hint. Returns true when this call granted one.
func on_bonus_mission_done() -> bool:
	WeeklyGoals.ensure_week(profile.weekly, today())
	WeeklyGoals.add_progress(profile.weekly, WeeklyGoals.Kind.BONUS_MISSIONS, 1)
	profile.stats["bonus_missions"] += 1
	unlock_badges()
	_roll_hint_day()
	profile.hint_state["mission_progress"] += 1
	if int(profile.hint_state["mission_progress"]) < HINT_MISSIONS_PER_REWARD:
		return false
	if not grant_hint("mission"):
		profile.hint_state["mission_progress"] = HINT_MISSIONS_PER_REWARD - 1   # keep the progress, try again next time
		return false
	profile.hint_state["mission_progress"] = 0
	return true


## Price of the next hint today (rises with each purchase).
func hint_price() -> int:
	_roll_hint_day()
	return int(HINT_PRICES[clampi(int(profile.hint_state["bought"]), 0, HINT_PRICES.size() - 1)])


func can_buy_hint() -> bool:
	_roll_hint_day()
	return profile.hints < HINT_CAP and profile.coins >= hint_price() and int(profile.hint_state["bought"]) < HINT_BUY_PER_DAY


func buy_hint() -> bool:
	if not can_buy_hint():
		return false
	profile.coins -= hint_price()
	profile.hints += 1
	profile.hint_state["bought"] += 1
	save()
	return true


# --- Coin sinks ---------------------------------------------------------------------------------------------------
# Coin revive on the fail/timeout card: each use within one attempt costs more.   All prices [추정].
const BOMB_TOOL_PRICE := 350      # in-game tool: drops one bomb tile on the board [추정]
const BOMB_TOOL_PER_ATTEMPT := 2
const BOMB_TOOL_FROM_STAGE := 10
const REVIVE_USES_MAX := 3
const REVIVE_BASE := 200
const REVIVE_PER_STAGE := 4


## Price of the next coin revive after `uses` earlier ones in this attempt; -1 when the limit is reached.
## The base grows with the stage (200 + 4 per stage up to stage 100), each further use costs one more base.
func revive_price(uses: int, stage_id: int = 25) -> int:
	if uses < 0 or uses >= REVIVE_USES_MAX:
		return -1
	return (REVIVE_BASE + REVIVE_PER_STAGE * clampi(stage_id, 0, 100)) * (uses + 1)


# --- Funnel record and struggle assist ---------------------------------------------------------------------------
func funnel_start(stage_id: int) -> void:
	StageLog.record_start(profile.funnel, stage_id)
	save()


func funnel_end(stage_id: int, cleared: bool) -> void:
	if cleared:
		StageLog.record_clear(profile.funnel, stage_id)
	else:
		StageLog.record_fail(profile.funnel, stage_id)
	save()


func record_ad_view(placement: int) -> void:
	StageLog.record_ad(profile.funnel, placement)


## Free extra moves after several failed attempts in a row on this stage (0 = none). Consumes the assist.
func take_assist(stage_id: int) -> int:
	if not StageLog.assist_ready(profile.funnel, stage_id, today()):
		return 0
	var m := StageLog.use_assist(profile.funnel, today())
	save()
	return m


# --- Start booster (home chip): +3 moves for the coming stage, paid when the stage starts, or free after a rewarded ad ---
const BOOSTER_MOVES := 3
const BOOSTER_PRICE := 250
const BOOSTER_FROM_STAGE := 10
var booster_armed := false
var _booster_free := false


func booster_available(stage_id: int) -> bool:
	return stage_id >= BOOSTER_FROM_STAGE


## Arms the booster for the next stage. Paid boosters need the coins now (they are taken at the start); `free` = ad reward.
func arm_booster(free: bool = false) -> bool:
	if not free and not can_afford(BOOSTER_PRICE):
		return false
	booster_armed = true
	_booster_free = free
	return true


func disarm_booster() -> void:
	booster_armed = false
	_booster_free = false


## Called when a normal stage starts: returns the extra moves (0 when not armed or the coins are gone) and charges for them.
func take_booster() -> int:
	if not booster_armed:
		return 0
	var free := _booster_free
	disarm_booster()
	if not free and not spend_coins(BOOSTER_PRICE):
		return 0
	return BOOSTER_MOVES


func can_afford(price: int) -> bool:
	return price > 0 and profile.coins >= price


## Takes `price` coins. False (and nothing changes) when there are not enough.
func spend_coins(price: int) -> bool:
	if not can_afford(price):
		return false
	profile.coins -= price
	save()
	return true


# --- Yard ("내 뜰") ------------------------------------------------------------------------------------------------
func yard() -> Dictionary:
	return profile.yard


## Layout key = the equipped garden background (bought and chosen in the style shop).
func yard_plot() -> String:
	return equipped_id(Cosmetics.BG)


## Owned garden backgrounds (the free default first): the only ones the yard can switch to.
func yard_owned_plots() -> Array:
	var out: Array = []
	for it in Cosmetics.ITEMS:
		if it["cat"] == Cosmetics.BG and is_owned(it["id"]):
			out.append(it["id"])
	return out


func yard_set_plot(id: String) -> bool:
	return Yard.is_plot(id) and equip(id)


func yard_buy_item(id: String) -> bool:
	var it := Yard.item(id)
	if it.is_empty() or Yard.owns_item(profile.yard, id, profile.garden.best_level) or not Yard.sellable(id, equipped_id(Cosmetics.BG)) or not spend_coins(int(it["price"])):
		return false
	profile.yard["items"].append(id)
	save()
	return true


## Buys the next yard expansion (+10 places). False when everything is bought or the coins are short.
func yard_expand() -> bool:
	var price := Yard.next_expand_price(profile.yard)
	if price < 0 or not spend_coins(price):
		return false
	profile.yard["slots"] = Yard.expansions(profile.yard) + 1
	save()
	return true


## Places one copy on the current plot. Returns its index or -1.
func yard_place(id: String) -> int:
	var i := Yard.place(profile.yard, yard_plot(), id, profile.garden.best_level)
	if i >= 0:
		save()
	return i


func yard_move(index: int, x: float, y: float) -> bool:
	var ok := Yard.move(profile.yard, yard_plot(), index, x, y)
	if ok:
		save()
	return ok


func yard_rotate(index: int, dir: int, save_now: bool = true) -> bool:
	var ok := Yard.rotate(profile.yard, yard_plot(), index, dir)
	if ok and save_now:
		save()
	return ok


func yard_set_rot(index: int, deg: float) -> bool:
	var ok := Yard.set_rot(profile.yard, yard_plot(), index, deg)
	if ok:
		save()
	return ok


func yard_resize(index: int, dir: int, save_now: bool = true) -> bool:
	var ok := Yard.resize(profile.yard, yard_plot(), index, dir)
	if ok and save_now:
		save()
	return ok


func yard_set_size(index: int, v: float) -> bool:
	var ok := Yard.set_size(profile.yard, yard_plot(), index, v)
	if ok:
		save()
	return ok


func yard_remove(index: int) -> bool:
	var ok := Yard.remove(profile.yard, yard_plot(), index)
	if ok:
		save()
	return ok


func yard_discard(id: String) -> bool:
	var ok := Yard.discard(profile.yard, id)
	if ok:
		save()
	return ok


## Gifts of chapters already finished that were never handed over (an old save, or a chapter cleared before this existed).
## Returns [{id, coins, owned, chapter}] of what was given now.
func yard_collect_gifts() -> Array:
	var out: Array = []
	for ch in range(1, mini(profile.highest_cleared / Chapters.SIZE, Yard.CHAPTER_GIFTS.size()) + 1):
		var g := Yard.claim_chapter_gift(profile.yard, ch)
		if not g.is_empty():
			profile.coins += int(g["coins"])
			g["chapter"] = ch
			out.append(g)
	if not out.is_empty():
		save()
	return out


## The open orders with their state on the current plot: [{order, have, need, done, missing}].
func yard_orders() -> Array:
	var out: Array = []
	for o in Yard.active_orders(profile.yard):
		var p := Yard.order_progress(profile.yard, yard_plot(), o)
		out.append({"order": o, "have": p.x, "need": p.y, "done": p.x >= p.y, "missing": Yard.order_missing(profile.yard, o, profile.garden.best_level)})
	return out


## Today's extra order: {order, have, need, done, claimed}.
func yard_daily() -> Dictionary:
	var d := Yard.ensure_daily(profile.yard, today(), yard_plot(), profile.garden.best_level)
	var o := Yard.daily_as_order(d)
	var p := Yard.order_progress(profile.yard, yard_plot(), o)
	return {"order": o, "have": p.x, "need": p.y, "done": p.x >= p.y, "claimed": bool(d["claimed"])}


func yard_claim_daily() -> Dictionary:
	yard_daily()
	var r := Yard.claim_daily(profile.yard, yard_plot())
	if r.is_empty():
		return {"ok": false, "coins": 0, "seeds": 0}
	profile.coins += int(r["coins"])
	profile.seeds += int(r["seeds"])
	save()
	return {"ok": true, "coins": int(r["coins"]), "seeds": int(r["seeds"])}


func yard_orders_ready() -> bool:
	var dl := yard_daily()
	if bool(dl["done"]) and not bool(dl["claimed"]):
		return true
	for r in yard_orders():
		if bool(r["done"]):
			return true
	return false


## {ok, coins, seeds, hints} (hints: how many were really added, the stock is capped).
func yard_claim_order(id: int) -> Dictionary:
	var r := Yard.claim_order(profile.yard, yard_plot(), id)
	if r.is_empty():
		return {"ok": false, "coins": 0, "seeds": 0, "hints": 0}
	profile.coins += int(r["coins"])
	profile.seeds += int(r["seeds"])
	var h := mini(int(r["hints"]), HINT_CAP - profile.hints)
	profile.hints += maxi(0, h)
	save()
	return {"ok": true, "coins": int(r["coins"]), "seeds": int(r["seeds"]), "hints": maxi(0, h)}


func yard_cozy() -> int:
	return Yard.cozy(profile.yard, yard_plot())


func yard_gift_ready() -> bool:
	return Yard.gift_ready(profile.yard, today(), yard_cozy())


## Daily visitor gift: coins from the current plot's coziness, plus a seed at high coziness. {ok, coins, seeds}
func yard_claim_gift() -> Dictionary:
	if not yard_gift_ready():
		return {"ok": false, "coins": 0, "seeds": 0}
	var c := yard_cozy()
	var coins := Yard.gift_coins(c)
	var seeds := 1 if c >= Yard.GIFT_SEED_AT else 0
	profile.coins += coins
	profile.seeds += seeds
	profile.yard["day"] = today()
	save()
	return {"ok": true, "coins": coins, "seeds": seeds}


func yard_claim_milestone(mid: int) -> Dictionary:
	for m in Yard.MILESTONES:
		if int(m["id"]) == mid and Yard.milestone_ready(profile.yard, m):
			profile.coins += int(m["coins"])
			profile.seeds += int(m["seeds"])
			var granted := 0
			for i in int(m["hints"]):
				if grant_hint("yard"):
					granted += 1
			profile.yard["claimed"].append(mid)
			save()
			return {"ok": true, "coins": int(m["coins"]), "seeds": int(m["seeds"]), "hint": granted}
	return {"ok": false, "coins": 0, "seeds": 0, "hint": 0}


# --- Cosmetics ----------------------------------------------------------------------------------------------------
func is_owned(id: String) -> bool:
	var it := Cosmetics.get_item(id)
	return not it.is_empty() and (int(it["price"]) == 0 or profile.owned.has(id))


## Id of the equipped item of a category (the free default when nothing was chosen).
func equipped_id(cat: String) -> String:
	var id := str(profile.equipped.get(cat, ""))
	return id if is_owned(id) else Cosmetics.default_id(cat)


func equipped_value(cat: String) -> String:
	return str(Cosmetics.get_item(equipped_id(cat)).get("value", ""))


## Buys a cosmetic (coins are taken, it is NOT equipped automatically). False when unknown, owned or too expensive.
func buy_cosmetic(id: String) -> bool:
	var it := Cosmetics.get_item(id)
	if it.is_empty() or is_owned(id) or not spend_coins(int(it["price"])):
		return false
	profile.owned.append(id)
	save()
	return true


func equip(id: String) -> bool:
	if not is_owned(id):
		return false
	profile.equipped[Cosmetics.get_item(id)["cat"]] = id
	save()
	return true


## Spends one hint. False when none are left.
func use_hint() -> bool:
	if profile.hints <= 0:
		return false
	profile.hints -= 1
	save()
	return true


## Tutorial: after the first clear a player with seeds and an empty garden is guided to the garden.
func should_prompt_garden() -> bool:
	return profile.seeds > 0 and profile.garden.flower_count() == 0 and profile.highest_cleared >= 1


## What is waiting in the garden after a clear: "first" (first flower), "merge" (a mergeable group is ripe),
## "plant" (a seed and a free bed) or "" (nothing to do).
func garden_cue() -> String:
	if should_prompt_garden():
		return "first"
	if not profile.garden.find_merge(now()).is_empty():
		return "merge"
	if profile.seeds > 0 and profile.garden.first_empty() >= 0:
		return "plant"
	return ""


## One-time reward for finishing stage 100. Returns {ok, coins, seeds}.
func claim_ending() -> Dictionary:
	if has_seen("ending"):
		return {"ok": false, "coins": 0, "seeds": 0}
	profile.coins += Story.ENDING_COINS
	profile.seeds += Story.ENDING_SEEDS
	profile.seen_tips["ending"] = true
	save()
	return {"ok": true, "coins": Story.ENDING_COINS, "seeds": Story.ENDING_SEEDS}


func next_stage() -> int:
	return profile.highest_cleared + 1
