class_name GardenState
extends RefCounted
## 3x4 flower bed. A planted seed grows for GROW_SECONDS, then can be merged (3 equal -> next level).

const SLOTS := 12
const MAX_LEVEL := 10
const TRIPLE_UNTIL := 3               # levels 1-3 need three equal flowers to merge, higher levels need two [추정]
const GROW_SECONDS := 300.0           # [추정] 5 min; the first flower of a new player skips this
const BOOST_SECONDS := 180.0          # ad boost removes this much waiting [추정]

var best_level := 1                   # highest flower level ever reached (flower book)

## slots[i] is null (empty) or {level: int, ready_at: float}
var slots: Array = []


func _init() -> void:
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
	slots[i] = {"level": 1, "ready_at": now if instant else now + GROW_SECONDS}
	return true


func is_mature(i: int, now: float) -> bool:
	return i >= 0 and i < SLOTS and slots[i] != null and now >= float(slots[i]["ready_at"])


func remaining(i: int, now: float) -> float:
	if slots[i] == null:
		return 0.0
	return maxf(0.0, float(slots[i]["ready_at"]) - now)


func boost(i: int, now: float) -> bool:
	if i < 0 or i >= SLOTS or slots[i] == null or is_mature(i, now):
		return false
	slots[i]["ready_at"] = maxf(now, float(slots[i]["ready_at"]) - BOOST_SECONDS)
	return true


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
func merge(idx: Array, now: float) -> bool:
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
	slots[idx[0]] = {"level": level + 1, "ready_at": now}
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
	return {"slots": slots.duplicate(true), "best_level": best_level}


static func from_dict(d: Variant) -> GardenState:
	var g := GardenState.new()
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("slots")) != TYPE_ARRAY:
		return g
	var arr: Array = d["slots"]
	for i in mini(arr.size(), SLOTS):
		var s: Variant = arr[i]
		if typeof(s) == TYPE_DICTIONARY and s.has("level") and s.has("ready_at"):
			g.slots[i] = {"level": clampi(int(s["level"]), 1, MAX_LEVEL), "ready_at": float(s["ready_at"])}
			g.best_level = maxi(g.best_level, int(g.slots[i]["level"]))
	g.best_level = clampi(maxi(g.best_level, int(d.get("best_level", 1))), 1, MAX_LEVEL)
	return g
