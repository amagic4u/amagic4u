class_name PlayerProfile
extends RefCounted
## Everything that is saved. from_dict sanitises every field, so a damaged or hand-edited save cannot crash the game.

var coins: int = 0
var seeds: int = 0
var highest_cleared: int = 0
var last_seen_unix: float = 0.0
var sound_on: bool = true
var music_on: bool = true
var vibration_on: bool = true
var sfx_volume: float = 0.8
var music_volume: float = 1.0
var vibration_level: int = 2   # 1 weak, 2 normal, 3 strong
var reduced_effects: bool = false
var tile_style: int = 1               # block look: 0 classic, 1 clay (default)
var tile_depth: int = 1               # 3D look of the tiles: 0 soft, 1 normal (default), 2 strong
var language: String = "auto"   # "auto" (device language) or a code from Loc.LANGS
var garden := GardenState.new()
var missions: Dictionary = {}
var attendance: Dictionary = {"streak": 0, "last_day": ""}
var ads_state: Dictionary = {"day_key": "", "counts": {}, "last_watched": {}}
var ads_removed: bool = false
var first_flower_planted: bool = false
var stats: Dictionary = {"clears": 0, "blooms": 0, "total_score": 0, "longest_path": 0, "max_combo": 0, "bonus_missions": 0, "three_stars": 0, "timed_clears": 0, "merges": 0, "best_streak": 0}
var funnel: Dictionary = StageLog.fresh()      # per-stage starts / clears / fails, ad views, assists (diagnostic)
var economy: Dictionary = EconomyLog.fresh()   # coin income/spend totals (diagnostic)
var badges: Dictionary = {}   # unlocked badge id -> true (Achievements)
var seen_tips: Dictionary = {}   # tutorial card id -> true once shown
var hints: int = 2               # hint items in stock (new players start with a couple) [추정]
## day_key, free (non-ad grants today), bought (coin purchases today), mission_progress (bonus missions toward the next hint)
var hint_state: Dictionary = {"day_key": "", "free": 0, "bought": 0, "mission_progress": 0}
var streak: Dictionary = Streak.fresh()   # consecutive days with a clear
var weekly: Dictionary = {"week_key": "", "items": []}   # WeeklyGoals state
var challenge: Dictionary = WeeklyChallenge.fresh()   # this week's fixed-board challenge
var owned: Array[String] = []         # bought cosmetic ids (the free defaults are implicit)
var equipped: Dictionary = {}         # cosmetic category -> id
var yard: Dictionary = Yard.fresh()   # "내 뜰" decoration space
var daily_board: Dictionary = DailyBoard.fresh()   # today's fixed-board record
var secret: Dictionary = SecretGarden.fresh()   # garden completion record and secret puzzles
var book_claimed: Array = []          # claimed flower-book milestone thresholds (BookRewards)


func to_dict() -> Dictionary:
	return {
		"coins": coins, "seeds": seeds, "highest_cleared": highest_cleared, "last_seen": last_seen_unix,
		"sound_on": sound_on, "music_on": music_on, "vibration_on": vibration_on, "sfx_volume": sfx_volume, "music_volume": music_volume,
		"vibration_level": vibration_level, "reduced_effects": reduced_effects, "tile_depth": tile_depth, "tile_style": tile_style, "language": language,
		"garden": garden.to_dict(), "missions": missions, "attendance": attendance,
		"ads_state": ads_state, "ads_removed": ads_removed, "first_flower": first_flower_planted, "stats": stats, "economy": economy, "funnel": funnel, "seen_tips": seen_tips,
		"hints": hints, "hint_state": hint_state, "owned": owned, "equipped": equipped, "yard": yard, "streak": streak, "weekly": weekly, "challenge": challenge, "badges": badges, "book_claimed": book_claimed, "daily_board": daily_board, "secret": secret,
	}


static func from_dict(d: Dictionary) -> PlayerProfile:
	var p := PlayerProfile.new()
	p.coins = maxi(0, int(d.get("coins", 0)))
	p.seeds = maxi(0, int(d.get("seeds", 0)))
	p.highest_cleared = clampi(int(d.get("highest_cleared", 0)), 0, 100000)
	p.last_seen_unix = maxf(0.0, float(d.get("last_seen", 0.0)))
	p.sound_on = _flag(d.get("sound_on"), true)
	p.music_on = _flag(d.get("music_on"), true)
	p.vibration_on = _flag(d.get("vibration_on"), true)
	p.sfx_volume = clampf(float(d.get("sfx_volume", 0.8)), 0.0, 1.0)
	p.music_volume = clampf(float(d.get("music_volume", 1.0)), 0.0, 1.0)
	p.vibration_level = clampi(int(d.get("vibration_level", 2)), 1, 3)
	p.reduced_effects = _flag(d.get("reduced_effects"), false)
	p.tile_depth = clampi(int(d.get("tile_depth", 1)), 0, 2)
	p.tile_style = clampi(int(d.get("tile_style", 1)), 0, 1)
	p.language = str(d.get("language", "auto")) if Loc.prefs().has(str(d.get("language", "auto"))) else "auto"
	p.garden = GardenState.from_dict(d.get("garden"))
	if typeof(d.get("missions")) == TYPE_DICTIONARY:
		p.missions = d["missions"]
	var att: Variant = d.get("attendance")
	if typeof(att) == TYPE_DICTIONARY:
		p.attendance = {"streak": clampi(int(att.get("streak", 0)), 0, 7), "last_day": str(att.get("last_day", ""))}
	var ads: Variant = d.get("ads_state")
	if typeof(ads) == TYPE_DICTIONARY and typeof(ads.get("counts")) == TYPE_DICTIONARY and typeof(ads.get("last_watched")) == TYPE_DICTIONARY:
		p.ads_state = {"day_key": str(ads.get("day_key", "")), "counts": ads["counts"], "last_watched": ads["last_watched"]}
	p.ads_removed = _flag(d.get("ads_removed"), false)
	p.first_flower_planted = _flag(d.get("first_flower"), false)
	var tips: Variant = d.get("seen_tips")
	if typeof(tips) == TYPE_DICTIONARY:
		for k in tips:
			p.seen_tips[str(k)] = true
	p.hints = clampi(int(d.get("hints", 2)), 0, MetaService.HINT_CAP)
	var hs: Variant = d.get("hint_state")
	if typeof(hs) == TYPE_DICTIONARY:
		p.hint_state = {
			"day_key": str(hs.get("day_key", "")), "free": maxi(0, int(hs.get("free", 0))),
			"bought": maxi(0, int(hs.get("bought", 0))), "mission_progress": clampi(int(hs.get("mission_progress", 0)), 0, 100),
		}
	var bd: Variant = d.get("badges")
	if typeof(bd) == TYPE_DICTIONARY:
		for k in bd:
			if not Achievements.entry(str(k)).is_empty():
				p.badges[str(k)] = true
	p.streak = Streak.sanitize(d.get("streak"))
	p.weekly = WeeklyGoals.sanitize(d.get("weekly"))
	p.challenge = WeeklyChallenge.sanitize(d.get("challenge"))
	p.daily_board = DailyBoard.sanitize(d.get("daily_board"))
	p.secret = SecretGarden.sanitize(d.get("secret"))
	p.book_claimed = BookRewards.sanitize(d.get("book_claimed"))
	var ow: Variant = d.get("owned")
	if typeof(ow) == TYPE_ARRAY:
		for id in ow:
			var item := Cosmetics.get_item(str(id))
			if not item.is_empty() and int(item["price"]) > 0 and not p.owned.has(str(id)):
				p.owned.append(str(id))
	var eq: Variant = d.get("equipped")
	if typeof(eq) == TYPE_DICTIONARY:
		for cat in eq:
			var item := Cosmetics.get_item(str(eq[cat]))
			if not item.is_empty() and item["cat"] == str(cat) and (int(item["price"]) == 0 or p.owned.has(item["id"])):
				p.equipped[str(cat)] = item["id"]
	for bg in Yard.legacy_owned(d.get("yard")):
		if not p.owned.has(bg):
			p.owned.append(bg)
	p.yard = Yard.sanitize(d.get("yard"), p.garden.best_level)
	p.economy = EconomyLog.sanitize(d.get("economy"))
	p.funnel = StageLog.sanitize(d.get("funnel"))
	var st: Variant = d.get("stats")
	if typeof(st) == TYPE_DICTIONARY:
		for k in p.stats:
			p.stats[k] = maxi(0, int(st.get(k, 0)))
	return p


## A true/false setting; anything that is not a boolean or a number (damaged save) falls back.
static func _flag(v: Variant, fallback: bool) -> bool:
	return bool(v) if typeof(v) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] else fallback
