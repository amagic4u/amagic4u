class_name GardenState
extends RefCounted
## 3x4 flower bed. A planted seed grows for GROW_SECONDS, then can be merged (3 equal -> next level).

const SLOTS := 12
const MAX_LEVEL := 5
const GROW_SECONDS := 300.0           # [추정] 5 min; the first flower of a new player skips this
const BOOST_SECONDS := 180.0          # ad boost removes this much waiting [추정]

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


## Merges exactly three mature flowers of the same level (< MAX_LEVEL) into the first listed slot.
func merge(idx: Array, now: float) -> bool:
	if idx.size() != 3:
		return false
	var seen := {}
	var level := -1
	for i in idx:
		if typeof(i) != TYPE_INT or i < 0 or i >= SLOTS or seen.has(i) or not is_mature(i, now):
			return false
		seen[i] = true
		var lv: int = slots[i]["level"]
		if level == -1:
			level = lv
		elif lv != level:
			return false
	if level >= MAX_LEVEL:
		return false
	for i in idx:
		slots[i] = null
	slots[idx[0]] = {"level": level + 1, "ready_at": now}
	return true


## Finds a mergeable triple, or [] if none (used for tutorial hints and the merge button).
func find_merge(now: float) -> Array:
	var by_level := {}
	for i in SLOTS:
		if is_mature(i, now) and int(slots[i]["level"]) < MAX_LEVEL:
			var lv: int = slots[i]["level"]
			if not by_level.has(lv):
				by_level[lv] = []
			by_level[lv].append(i)
	for lv in by_level:
		if by_level[lv].size() >= 3:
			return by_level[lv].slice(0, 3)
	return []


func flower_count() -> int:
	var n := 0
	for s in slots:
		if s != null:
			n += 1
	return n


## Garden score: 3^(level-1) per flower, so a merge never lowers the total.
func bloom_score() -> int:
	var total := 0
	for s in slots:
		if s != null:
			total += int(pow(3.0, int(s["level"]) - 1))
	return total


func to_dict() -> Dictionary:
	return {"slots": slots.duplicate(true)}


static func from_dict(d: Variant) -> GardenState:
	var g := GardenState.new()
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("slots")) != TYPE_ARRAY:
		return g
	var arr: Array = d["slots"]
	for i in mini(arr.size(), SLOTS):
		var s: Variant = arr[i]
		if typeof(s) == TYPE_DICTIONARY and s.has("level") and s.has("ready_at"):
			g.slots[i] = {"level": clampi(int(s["level"]), 1, MAX_LEVEL), "ready_at": float(s["ready_at"])}
	return g
