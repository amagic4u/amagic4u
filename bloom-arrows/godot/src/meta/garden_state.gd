class_name GardenState
extends RefCounted
## 3x4 flower bed. A planted seed grows for GROW_SECONDS, then can be merged (3 equal -> next level).

const SLOTS := 12
const MAX_LEVEL := 10
const TRIPLE_UNTIL := 3               # levels 1-3 need three equal flowers to merge, higher levels need two [추정]
const GROW_SECONDS := 300.0           # [추정] 5 min; the first flower of a new player skips this
const BOOST_BUFF_SECONDS := 600.0     # one rewarded ad: flowers grow twice as fast for this long [추정]
const BOOST_CAP_SECONDS := 1800.0     # the buff can be stacked up to this much remaining time [추정]
const BOOST_SPEED := 2.0
const VARIANT_BASE := 0.08            # chance of a variant flower per merge, before the pity bonus [추정]
const VARIANT_STEP := 0.04            # added for every merge since the last variant [추정]
const VARIANT_CAP := 0.6

var best_level := 1                   # highest flower level ever reached (flower book)
var buff_start := 0.0                 # growth buff window; the growth clock runs BOOST_SPEED x inside it
var buff_until := 0.0
var buff_bonus := 0.0                 # extra growth seconds earned by buffs that already ended
var pity := 0                         # merges since the last variant flower
var variants_seen := {}               # str(level) -> true: variants in the flower book
var last_variant := 0                 # result of the latest merge: 1 = it produced a variant
var last_variant_new := false         # ... and that variant was new to the book
var rng := RandomNumberGenerator.new()

## slots[i] is null (empty) or {level: int, ready_at: float, variant: int}. ready_at is on the growth clock (see gnow).
var slots: Array = []


func _init() -> void:
	rng.randomize()
	slots.resize(SLOTS)
	for i in SLOTS:
		slots[i] = null


func is_empty_slot(i: int) -> bool:
	return i >= 0 and i < SLOTS and slots[i] == null


func first_empty() -> int:
	for i in SLOTS:
		if slots[i] == null:
			return i
	return -1


func plant(i: int, now: float, instant: bool = false) -> bool:
	if not is_empty_slot(i):
		return false
	var g := gnow(now)
	slots[i] = {"level": 1, "ready_at": g if instant else g + GROW_SECONDS, "variant": 0}
	return true


const WATER_SECONDS := 60.0   # one watering per flower shortens its growth by this much [추정]; optional, never required


## Waters a growing flower once. Returns true if it helped.
func water(i: int, now: float) -> bool:
	if i < 0 or i >= SLOTS or slots[i] == null or is_mature(i, now) or bool(slots[i].get("watered", false)):
		return false
	slots[i]["ready_at"] = float(slots[i]["ready_at"]) - WATER_SECONDS
	slots[i]["watered"] = true
	return true


## Growth clock: real time plus the extra growth the buff has given so far.
func gnow(now: float) -> float:
	return now + buff_bonus + maxf(0.0, minf(now, buff_until) - buff_start)


func buff_left(now: float) -> float:
	return maxf(0.0, buff_until - now)


## Starts or extends the growth buff (rewarded ad). Stacks up to BOOST_CAP_SECONDS of remaining time.
func activate_buff(now: float) -> void:
	if buff_left(now) > 0.0:
		buff_until = minf(buff_until + BOOST_BUFF_SECONDS, now + BOOST_CAP_SECONDS)
	else:
		buff_bonus += maxf(0.0, buff_until - buff_start)
		buff_start = now
		buff_until = now + BOOST_BUFF_SECONDS


func is_mature(i: int, now: float) -> bool:
	return i >= 0 and i < SLOTS and slots[i] != null and gnow(now) >= float(slots[i]["ready_at"])


## Growth seconds still missing (normal speed); the growth bar uses this.
func work_left(i: int, now: float) -> float:
	if slots[i] == null:
		return 0.0
	return maxf(0.0, float(slots[i]["ready_at"]) - gnow(now))


## Real seconds until the flower is ready, counting the buff's speed-up.
func remaining(i: int, now: float) -> float:
	var r := work_left(i, now)
	var b := buff_left(now)
	if b <= 0.0 or r <= 0.0:
		return r
	if r <= BOOST_SPEED * b:
		return r / BOOST_SPEED
	return b + (r - BOOST_SPEED * b)


## Chance that the next merge yields a variant.
func variant_chance() -> float:
	return minf(VARIANT_CAP, VARIANT_BASE + VARIANT_STEP * float(pity))


## Rarity 1-5 stars: grows with the level; a variant is two stars rarer.
static func rarity(level: int, variant: int) -> int:
	return mini(5, (clampi(level, 1, MAX_LEVEL) + 1) / 2 + (2 if variant > 0 else 0))


## Difficulty 1-5 stars: how many seeds and merges the flower takes.
static func difficulty(level: int) -> int:
	return (clampi(level, 1, MAX_LEVEL) + 1) / 2


## Equal flowers needed to merge a flower of `level` into the next one.
static func merge_need(level: int) -> int:
	return 3 if level <= TRIPLE_UNTIL else 2


## Level-1 flowers (seeds) one flower of `level` is worth.
static func seed_cost(level: int) -> int:
	var c := 1
	for l in range(1, level):
		c *= merge_need(l)
	return c


## Merges merge_need(level) mature flowers of the same level (< MAX_LEVEL) into the first listed slot.
func merge(idx: Array, now: float, roll: float = -1.0) -> bool:
	if idx.is_empty() or typeof(idx[0]) != TYPE_INT or idx[0] < 0 or idx[0] >= SLOTS or slots[idx[0]] == null:
		return false
	var level: int = slots[idx[0]]["level"]
	if idx.size() != merge_need(level):
		return false
	var seen := {}
	for i in idx:
		if typeof(i) != TYPE_INT or i < 0 or i >= SLOTS or seen.has(i) or not is_mature(i, now):
			return false
		seen[i] = true
		if int(slots[i]["level"]) != level:
			return false
	if level >= MAX_LEVEL:
		return false
	for i in idx:
		slots[i] = null
	var r := rng.randf() if roll < 0.0 else roll
	var variant := 1 if r < variant_chance() else 0
	last_variant = variant
	last_variant_new = false
	if variant > 0:
		pity = 0
		last_variant_new = not variants_seen.has(str(level + 1))
		variants_seen[str(level + 1)] = true
	else:
		pity += 1
	slots[idx[0]] = {"level": level + 1, "ready_at": gnow(now), "variant": variant}
	best_level = maxi(best_level, level + 1)
	return true


## Finds a mergeable group, or [] if none (used for tutorial hints and the merge button).
func find_merge(now: float) -> Array:
	var by_level := {}
	for i in SLOTS:
		if is_mature(i, now) and int(slots[i]["level"]) < MAX_LEVEL:
			var lv: int = slots[i]["level"]
			if not by_level.has(lv):
				by_level[lv] = []
			by_level[lv].append(i)
	for lv in by_level:
		by_level[lv].sort_custom(func(a, b): return int(slots[a]["variant"]) < int(slots[b]["variant"]) or (int(slots[a]["variant"]) == int(slots[b]["variant"]) and a < b))   # keep variants out of automatic merges
		if by_level[lv].size() >= merge_need(lv):
			return by_level[lv].slice(0, merge_need(lv))
	return []


func flower_count() -> int:
	var n := 0
	for s in slots:
		if s != null:
			n += 1
	return n


## Garden score: seed value of every flower, so a merge never lowers the total.
func bloom_score() -> int:
	var total := 0
	for s in slots:
		if s != null:
			total += seed_cost(int(s["level"]))
	return total


func to_dict() -> Dictionary:
	return {"slots": slots.duplicate(true), "best_level": best_level, "buff_start": buff_start, "buff_until": buff_until,
			"buff_bonus": buff_bonus, "pity": pity, "variants_seen": variants_seen.duplicate()}


static func from_dict(d: Variant) -> GardenState:
	var g := GardenState.new()
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("slots")) != TYPE_ARRAY:
		return g
	var arr: Array = d["slots"]
	for i in mini(arr.size(), SLOTS):
		var s: Variant = arr[i]
		if typeof(s) == TYPE_DICTIONARY and s.has("level") and s.has("ready_at"):
			var lv := clampi(int(s["level"]), 1, MAX_LEVEL)
			g.slots[i] = {"level": lv, "ready_at": float(s["ready_at"]), "variant": 1 if (lv >= 2 and int(s.get("variant", 0)) > 0) else 0, "watered": bool(s.get("watered", false)) and lv == 1}
			g.best_level = maxi(g.best_level, int(g.slots[i]["level"]))
	g.best_level = clampi(maxi(g.best_level, int(d.get("best_level", 1))), 1, MAX_LEVEL)
	g.buff_start = maxf(0.0, float(d.get("buff_start", 0.0)))
	g.buff_until = maxf(g.buff_start, float(d.get("buff_until", 0.0)))
	g.buff_bonus = maxf(0.0, float(d.get("buff_bonus", 0.0)))
	g.pity = clampi(int(d.get("pity", 0)), 0, 1000)
	var vs: Variant = d.get("variants_seen")
	if typeof(vs) == TYPE_DICTIONARY:
		for k in vs:
			var lvk := int(str(k))
			if lvk >= 2 and lvk <= MAX_LEVEL:
				g.variants_seen[str(lvk)] = true
	return g
