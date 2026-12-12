class_name Yard
extends RefCounted
## "내 뜰": a decoration space apart from the merge garden. The backdrop is the equipped garden background of the style
## shop (Cosmetics.BG, bought only there); every background keeps its own layout, keyed by its cosmetic id. Items are bought
## with coins, then placed freely. Coziness (sum of item scores) pays a daily visitor gift and one-time milestones.
## All prices, scores and rewards are [추정]; to add content append one row to ITEMS.
## State: {items: [bought ids], layouts: {bg_id: [{id, x, y, rot?, turn?}]}, day, claimed: [milestone ids]}

const MAX_PLACED := 24
const FLOWER_MAX := 3          # copies of each reached flower level
const FLOWER_PREFIX := "flower_"
const GIFT_PER_COZY := 2
const GIFT_CAP := 200
const GIFT_SEED_AT := 30
## Every piece can be tilted on screen (z axis). Pieces lying on the ground turn all the way round; standing pieces and
## flowers are drawn from the side, so they stop at +-STAND_MAX to avoid a fallen-over look. Every piece except flowers can
## also be turned around its vertical axis (shown as a narrower body).
const GROUND := ["fence", "stones", "pond", "bench"]
## Pieces with a front: turning them on the ground (any angle, wraps) shows another side, they never tilt like a picture.
const YAW := ["fence", "bench", "mailbox", "scarecrow", "windmill"]
const ROT_STEP := 15
const STAND_MAX := 45
## Depth: a piece near the top of the yard is far away (small), near the bottom it is close (large). Nothing stands in the
## sky strip above Y_MIN. All numbers are estimates to tune on a phone.
const Y_MIN := 0.18
const FAR_SCALE := 0.62
const NEAR_SCALE := 1.12
## Pieces lying on the ground are foreshortened by this factor once turned, so a rotated pond or fence lies on the ground.
const GROUND_FLAT := {"stones": 0.45, "pond": 0.45}
## Body turn steps: front, three-quarter, side, then the mirrored side views back to a mirrored front.
const TURN_SCALES := [1.0, 0.72, 0.42, -0.42, -0.72, -1.0]

## Saves from before the backgrounds were merged used these plot ids; they map onto the cosmetic background ids.
const LEGACY_PLOTS := {"plot_small": "bg_default", "plot_day": "bg_day", "plot_gold": "bg_gold"}

## id, name, price, max copies, coziness
const ITEMS := [
	{"id": "stones", "name": "징검돌", "price": 60, "max": 6, "cozy": 1},
	{"id": "fence", "name": "울타리", "price": 80, "max": 6, "cozy": 1},
	{"id": "bush", "name": "덤불", "price": 100, "max": 4, "cozy": 2},
	{"id": "bench", "name": "벤치", "price": 200, "max": 2, "cozy": 3},
	{"id": "lantern", "name": "등불", "price": 220, "max": 4, "cozy": 3},
	{"id": "mailbox", "name": "우체통", "price": 250, "max": 1, "cozy": 3},
	{"id": "scarecrow", "name": "허수아비", "price": 400, "max": 1, "cozy": 5},
	{"id": "pond", "name": "연못", "price": 500, "max": 2, "cozy": 6},
	{"id": "tree", "name": "나무", "price": 600, "max": 3, "cozy": 6},
	{"id": "fountain", "name": "분수", "price": 900, "max": 1, "cozy": 10},
	{"id": "windmill", "name": "풍차", "price": 1200, "max": 1, "cozy": 12},
	# seasonal / night pieces
	{"id": "string_lights", "name": "전구 줄", "price": 150, "max": 4, "cozy": 2},
	{"id": "snowman", "name": "눈사람", "price": 350, "max": 2, "cozy": 4},
	{"id": "campfire", "name": "모닥불", "price": 300, "max": 2, "cozy": 5},
	{"id": "maple", "name": "단풍나무", "price": 600, "max": 3, "cozy": 6},
	{"id": "xmas_tree", "name": "크리스마스 트리", "price": 700, "max": 2, "cozy": 8},
]

## Pieces that give off light at night (full view): id -> height of the glow above the base, in picture pixels.
## Sold only while the winter background is equipped (already owned pieces stay usable everywhere).
const WINTER_ONLY := ["snowman", "xmas_tree"]
const WINTER_BG := "bg_winter"


static func sellable(id: String, bg_id: String) -> bool:
	return not WINTER_ONLY.has(id) or bg_id == WINTER_BG


const LIGHT_AT := {"lantern": 86.0, "campfire": 26.0, "string_lights": 52.0, "xmas_tree": 110.0}

## Coziness milestones: id = needed score; one-time rewards.
const MILESTONES := [
	{"id": 10, "coins": 80, "seeds": 1, "hints": 0},
	{"id": 25, "coins": 150, "seeds": 2, "hints": 0},
	{"id": 50, "coins": 300, "seeds": 3, "hints": 1},
	{"id": 80, "coins": 500, "seeds": 4, "hints": 1},
	{"id": 120, "coins": 800, "seeds": 6, "hints": 2},
]


static func fresh() -> Dictionary:
	return {"items": [], "layouts": {}, "day": "", "claimed": []}


## Layout key = a garden background cosmetic id.
static func is_plot(id: String) -> bool:
	return str(Cosmetics.get_item(id).get("cat", "")) == Cosmetics.BG


static func item(id: String) -> Dictionary:
	for it in ITEMS:
		if it["id"] == id:
			return it
	return {}


static func is_flower(id: String) -> bool:
	return id.begins_with(FLOWER_PREFIX) and level_of(id) >= 1


static func level_of(id: String) -> int:
	return int(id.substr(FLOWER_PREFIX.length())) if id.begins_with(FLOWER_PREFIX) else 0


static func flower_id(level: int) -> String:
	return "%s%d" % [FLOWER_PREFIX, level]


## Flowers are free but only for levels the player has reached (best_level).
static func known(id: String) -> bool:
	return not item(id).is_empty() or is_flower(id)


static func max_copies(id: String) -> int:
	return FLOWER_MAX if is_flower(id) else int(item(id).get("max", 0))


static func cozy_of(id: String) -> int:
	return level_of(id) * 2 if is_flower(id) else int(item(id).get("cozy", 0))


static func is_rotatable(id: String) -> bool:
	return is_flower(id) or not item(id).is_empty()


static func is_ground(id: String) -> bool:
	return GROUND.has(id)


static func is_yaw(id: String) -> bool:
	return YAW.has(id)


## Largest tilt in degrees for a piece (180 = free turning).
static func max_rot(id: String) -> int:
	return 180 if is_yaw(id) else STAND_MAX


static func is_turnable(id: String) -> bool:
	return not item(id).is_empty() and not is_yaw(id)


## Snaps any angle to a multiple of ROT_STEP inside -179..180.
static func norm_rot(deg: int) -> int:
	var r := int(round(float(deg) / float(ROT_STEP))) * ROT_STEP
	return posmod(r + 179, 360) - 179


## Snaps to a step and applies the limit of the piece: ground pieces wrap, standing ones are clamped.
static func clamp_rot(id: String, deg: float) -> int:
	if not is_rotatable(id):
		return 0
	if is_yaw(id) or is_ground(id):
		return norm_rot(int(round(deg)))
	var m := max_rot(id)
	return clampi(int(round(deg / float(ROT_STEP))) * ROT_STEP, -m, m)


static func rot_of(e: Dictionary) -> int:
	var id := str(e.get("id", ""))
	return clamp_rot(id, float(int(e.get("rot", 0)))) if is_rotatable(id) else 0


## Turn step 0-5 (legacy saves stored a bool `flip`, which was the mirrored front).
static func turn_of(e: Dictionary) -> int:
	if not is_turnable(str(e.get("id", ""))):
		return 0
	var t := clampi(int(e.get("turn", 5 if bool(e.get("flip", false)) else 0)), 0, TURN_SCALES.size() - 1)
	return t


static func turn_scale(e: Dictionary) -> float:
	return float(TURN_SCALES[turn_of(e)])


## Tilts a rotatable piece by `dir` steps (+1 / -1). False for pieces that cannot tilt.
static func rotate(st: Dictionary, plot_id: String, index: int, dir: int) -> bool:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size() or not is_rotatable(str(l[index]["id"])):
		return false
	var id := str(l[index]["id"])
	l[index]["rot"] = clamp_rot(id, float(int(l[index].get("rot", 0)) + ROT_STEP * dir))
	return true


## Sets the tilt to the nearest step. False for pieces that cannot tilt.
static func set_rot(st: Dictionary, plot_id: String, index: int, deg: float) -> bool:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size() or not is_rotatable(str(l[index]["id"])):
		return false
	l[index]["rot"] = clamp_rot(str(l[index]["id"]), deg)
	return true


## Next body turn step (wraps). False for flowers.
static func turn(st: Dictionary, plot_id: String, index: int) -> bool:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size() or not is_turnable(str(l[index]["id"])):
		return false
	l[index]["turn"] = (turn_of(l[index]) + 1) % TURN_SCALES.size()
	return true


## Angle change (degrees, -180..180) of the line between two fingers.
static func twist_delta(prev_a: Vector2, prev_b: Vector2, a: Vector2, b: Vector2) -> float:
	var d := rad_to_deg((b - a).angle() - (prev_b - prev_a).angle())
	return wrapf(d, -180.0, 180.0)


static func owns_item(st: Dictionary, id: String, best_level: int) -> bool:
	if is_flower(id):
		return level_of(id) <= best_level
	return not item(id).is_empty() and (st["items"] as Array).has(id)


static func layout(st: Dictionary, plot_id: String) -> Array:
	var l: Variant = (st["layouts"] as Dictionary).get(plot_id)
	if typeof(l) != TYPE_ARRAY:
		l = []
		(st["layouts"] as Dictionary)[plot_id] = l
	return l


static func count_placed(st: Dictionary, plot_id: String, id: String) -> int:
	var n := 0
	for e in layout(st, plot_id):
		if e["id"] == id:
			n += 1
	return n


static func can_place(st: Dictionary, plot_id: String, id: String, best_level: int) -> bool:
	return owns_item(st, id, best_level) and layout(st, plot_id).size() < MAX_PLACED \
		and count_placed(st, plot_id, id) < max_copies(id)


## Size factor of a piece standing at vertical position `y` (0 = top of the field, 1 = bottom).
static func depth_scale(y: float) -> float:
	return lerpf(FAR_SCALE, NEAR_SCALE, clampf(y, 0.0, 1.0))


static func clamp_y(y: float) -> float:
	return clampf(y, Y_MIN, 1.0)


## How much a ground piece is squashed vertically at tilt `rot_deg` (1.0 = not at all). Eases in so an unturned piece
## keeps its picture.
static func ground_flat(id: String, rot_deg: float) -> float:
	# the fence is not squashed: it is built post by post along the turned line (see YardArt.fence_posts)
	if not GROUND.has(id) or not GROUND_FLAT.has(id):
		return 1.0
	return lerpf(1.0, float(GROUND_FLAT.get(id, 1.0)), clampf(absf(rot_deg) / 30.0, 0.0, 1.0))


## Adds one copy near the middle (slightly offset per copy so they do not stack). Returns the new index or -1.
static func place(st: Dictionary, plot_id: String, id: String, best_level: int) -> int:
	if not can_place(st, plot_id, id, best_level):
		return -1
	var l := layout(st, plot_id)
	var k := l.size()
	l.append({"id": id, "x": clampf(0.5 + 0.07 * float((k % 5) - 2), 0.05, 0.95), "y": clampf(0.55 + 0.05 * float(k % 4), 0.3, 0.95), "rot": 0, "turn": 0})
	return l.size() - 1


static func move(st: Dictionary, plot_id: String, index: int, x: float, y: float) -> bool:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size():
		return false
	l[index]["x"] = clampf(x, 0.0, 1.0)
	l[index]["y"] = clamp_y(y)
	return true


static func remove(st: Dictionary, plot_id: String, index: int) -> bool:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size():
		return false
	l.remove_at(index)
	return true


## Throws a bought piece away for good: it leaves the owned list and every plot's layout (no refund). Flowers are free, so
## they cannot be discarded.
static func discard(st: Dictionary, id: String) -> bool:
	if is_flower(id) or not (st["items"] as Array).has(id):
		return false
	(st["items"] as Array).erase(id)
	for pid in (st["layouts"] as Dictionary).keys():
		var l: Array = layout(st, str(pid))
		for i in range(l.size() - 1, -1, -1):
			if l[i]["id"] == id:
				l.remove_at(i)
	return true


## Moves the entry to the end of the list (drawn last = in front). Returns its new index.
static func bring_front(st: Dictionary, plot_id: String, index: int) -> int:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size():
		return -1
	var e: Dictionary = l[index]
	l.remove_at(index)
	l.append(e)
	return l.size() - 1


## Coziness of one plot's layout.
static func cozy(st: Dictionary, plot_id: String) -> int:
	var s := 0
	for e in layout(st, plot_id):
		s += cozy_of(e["id"])
	return s


## Coziness of the best plot: milestones follow the player's best layout so switching plots never loses progress.
static func best_cozy(st: Dictionary) -> int:
	var b := 0
	for k in st["layouts"]:
		b = maxi(b, cozy(st, str(k)))
	return b


static func gift_coins(c: int) -> int:
	return mini(c * GIFT_PER_COZY, GIFT_CAP)


static func gift_ready(st: Dictionary, day: String, c: int) -> bool:
	return c > 0 and st["day"] != day


static func milestone_ready(st: Dictionary, m: Dictionary) -> bool:
	return best_cozy(st) >= int(m["id"]) and not (st["claimed"] as Array).has(int(m["id"]))


## Backgrounds an old save had bought through the removed "뜰 바꾸기" shop: they become owned cosmetics so nothing is lost.
static func legacy_owned(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) == TYPE_DICTIONARY and typeof(raw.get("plots")) == TYPE_ARRAY:
		for id in raw["plots"]:
			var bg: String = LEGACY_PLOTS.get(str(id), "")
			if bg != "" and int(Cosmetics.get_item(bg).get("price", 0)) > 0 and not out.has(bg):
				out.append(bg)
	return out


static func sanitize(raw: Variant, best_level: int = 99) -> Dictionary:
	var st := fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return st
	for id in raw.get("items", []) if typeof(raw.get("items")) == TYPE_ARRAY else []:
		var it := item(str(id))
		if not it.is_empty() and not st["items"].has(it["id"]):
			st["items"].append(it["id"])
	var lay: Variant = raw.get("layouts")
	if typeof(lay) == TYPE_DICTIONARY:
		var keys: Array = lay.keys()
		keys.sort_custom(func(a, b) -> bool: return LEGACY_PLOTS.has(str(a)) and not LEGACY_PLOTS.has(str(b)))   # legacy first, new keys win
		for raw_pid in keys:
			var pid := str(LEGACY_PLOTS.get(str(raw_pid), str(raw_pid)))
			if not is_plot(pid) or typeof(lay[raw_pid]) != TYPE_ARRAY:
				continue
			var out: Array = []
			var counts := {}
			for e in lay[raw_pid]:
				if typeof(e) != TYPE_DICTIONARY or out.size() >= MAX_PLACED:
					continue
				var id := str(e.get("id", ""))
				if not known(id) or not owns_item(st, id, best_level) or int(counts.get(id, 0)) >= max_copies(id):
					continue
				counts[id] = int(counts.get(id, 0)) + 1
				out.append({"id": id, "x": clampf(float(e.get("x", 0.5)), 0.0, 1.0), "y": clamp_y(float(e.get("y", 0.5))),
					"rot": rot_of(e), "turn": turn_of(e)})
			st["layouts"][pid] = out
	st["day"] = str(raw.get("day", ""))
	var cl: Variant = raw.get("claimed")
	if typeof(cl) == TYPE_ARRAY:
		for m in MILESTONES:
			if cl.has(m["id"]) or cl.has(float(m["id"])):
				st["claimed"].append(int(m["id"]))
	return st
