class_name Yard
extends RefCounted
## "내 뜰": a decoration space apart from the merge garden. The backdrop is the equipped garden background of the style
## shop (Cosmetics.BG, bought only there); every background keeps its own layout, keyed by its cosmetic id. Items are bought
## with coins, then placed freely. Coziness (sum of item scores) pays a daily visitor gift and one-time milestones.
## All prices, scores and rewards are [추정]; to add content append one row to ITEMS.
## State: {items: [bought ids], layouts: {bg_id: [{id, x, y, rot?}]}, day, claimed: [milestone ids]}

const MAX_PLACED := 40          # free limit of pieces on one plot
const EXPAND_STEP := 10         # each expansion adds this many places
const EXPAND_PRICES := [800, 1600, 2400, 3200]   # coins, one per step [추정]: a coin sink that never runs out of use
const FLOWER_MAX := 3          # copies of each reached flower level
const FLOWER_PREFIX := "flower_"
const GIFT_PER_COZY := 2
const GIFT_CAP := 200
const GIFT_SEED_AT := 30
## Every piece, flowers included, is a real 3D model (see Yard3D): turning it shows another side, it never tilts like a
## picture, and it turns freely (-179..180 in ROT_STEP degrees).
const ROT_STEP := 15
const STAND_MAX := 45   # a flat flower painting leans at most this far
## Depth: a piece near the top of the yard is far away (small), near the bottom it is close (large). Nothing stands in the
## sky strip above Y_MIN. All numbers are estimates to tune on a phone.
const Y_MIN := 0.18
const Y_MAX := 0.96   # feet stay a little above the bottom edge so shadows and bases are never cut off
const FAR_SCALE := 0.62
const NEAR_SCALE := 1.12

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
	# only from the secret puzzles (SecretGarden.GIFTS): price 0 = not for sale
	{"id": "butterfly_house", "name": "나비집", "price": 0, "max": 2, "cozy": 8},
	{"id": "butterfly_lamp", "name": "나비 등불", "price": 0, "max": 2, "cozy": 10},
	{"id": "flower_arch", "name": "꽃 아치", "price": 0, "max": 1, "cozy": 14},
	{"id": "moon_rabbit", "name": "달토끼", "price": 0, "max": 2, "cozy": 8},
	{"id": "primrose_bed", "name": "달맞이꽃 화단", "price": 0, "max": 2, "cozy": 10},
	{"id": "moon_swing", "name": "초승달 그네", "price": 0, "max": 1, "cozy": 14},
	{"id": "sprout_cart", "name": "새싹 수레", "price": 0, "max": 2, "cozy": 8},
	{"id": "sunflower_pot", "name": "해바라기 화분", "price": 0, "max": 2, "cozy": 10},
	{"id": "glass_house", "name": "유리 온실", "price": 0, "max": 1, "cozy": 14},
	{"id": "pinwheels", "name": "꿈 바람개비", "price": 0, "max": 2, "cozy": 8},
	{"id": "rainbow_bridge", "name": "무지개 다리", "price": 0, "max": 2, "cozy": 10},
	{"id": "carousel", "name": "꽃 회전목마", "price": 0, "max": 1, "cozy": 14},
]

## Seasonal pieces may only be bought and placed on the matching backgrounds (owned ones stay in storage elsewhere).
const WINTER_BG := "bg_winter"
const ONLY_ON := {
	"snowman": ["bg_winter"], "xmas_tree": ["bg_winter"],
	"maple": ["bg_autumn", "bg_gold"],
}
const ONLY_ON_SHORT := {"snowman": "겨울 전용", "xmas_tree": "겨울 전용", "maple": "가을 전용"}
const ONLY_ON_HINT := {
	"snowman": "겨울 정원에서만 놓을 수 있어요", "xmas_tree": "겨울 정원에서만 놓을 수 있어요",
	"maple": "가을 정원에서만 놓을 수 있어요",
}


## False for a seasonal piece on a background of another season.
static func allowed_on(id: String, bg_id: String) -> bool:
	return not ONLY_ON.has(id) or (ONLY_ON[id] as Array).has(bg_id)


## A decoration only a secret puzzle gives.
static func is_secret(id: String) -> bool:
	return SecretGarden.source_of(id).y > 0


static func sellable(id: String, bg_id: String) -> bool:
	return allowed_on(id, bg_id) and not is_secret(id)


## Pieces that give off light at night (full view): id -> height of the glow above the base, in picture pixels.
const LIGHT_AT := {"lantern": 86.0, "campfire": 26.0, "string_lights": 52.0, "xmas_tree": 110.0, "butterfly_lamp": 104.0, "primrose_bed": 34.0, "moon_swing": 80.0, "glass_house": 60.0, "carousel": 80.0}

## Coziness milestones: id = needed score; one-time rewards.
const MILESTONES := [
	{"id": 10, "coins": 80, "seeds": 1, "hints": 0},
	{"id": 25, "coins": 150, "seeds": 2, "hints": 0},
	{"id": 50, "coins": 300, "seeds": 3, "hints": 1},
	{"id": 80, "coins": 500, "seeds": 4, "hints": 1},
	{"id": 120, "coins": 800, "seeds": 6, "hints": 2},
]


## Free decoration for finishing a chapter (the first clear of stage 10, 20, ... 100): index = chapter - 1. [추정] order by price.
const CHAPTER_GIFTS := ["fence", "bush", "bench", "lantern", "mailbox", "scarecrow", "pond", "tree", "fountain", "windmill"]
const GIFT_REFUND := 0.5   # a gift the player already bought pays this share of its price in coins instead


static func fresh() -> Dictionary:
	return {"items": [], "layouts": {}, "day": "", "claimed": [], "slots": 0, "gifts": [], "orders": [], "daily": {}}


## The decoration chapter `chapter` (1-10) gives, "" for any other number.
static func gift_item(chapter: int) -> String:
	return str(CHAPTER_GIFTS[chapter - 1]) if chapter >= 1 and chapter <= CHAPTER_GIFTS.size() else ""


## Hands over the gift of `chapter` once: a new item for the owned list, or coins when it is already owned. Safe to call again
## (returns {}). {id, coins (0 for a new item), owned (it was already there)}
static func claim_chapter_gift(st: Dictionary, chapter: int) -> Dictionary:
	var id := gift_item(chapter)
	if id == "" or (st["gifts"] as Array).has(chapter):
		return {}
	(st["gifts"] as Array).append(chapter)
	if (st["items"] as Array).has(id):
		return {"id": id, "coins": int(round(float(item(id)["price"]) * GIFT_REFUND)), "owned": true}
	(st["items"] as Array).append(id)
	return {"id": id, "coins": 0, "owned": false}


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


## Every bought item is a 3D model turned about its vertical axis. A flower turns the same way only when its painted
## turntable exists (see YardArt.flower_turns); otherwise it is the flat painting and leans up to STAND_MAX degrees.
static func is_yaw(id: String) -> bool:
	if is_flower(id):
		return YardArt.flower_turns(level_of(id))
	return not item(id).is_empty()


## Largest turn in degrees for a piece (180 = free turning).
static func max_rot(id: String) -> int:
	return 180 if is_yaw(id) else (STAND_MAX if is_flower(id) else 0)


## One turn button press in degrees: a painted flower only has a picture every 45 degrees, so a 15 degree step would
## look like nothing happened on two presses out of three.
static func step_of(id: String) -> int:
	return 45 if is_flower(id) and is_yaw(id) else ROT_STEP


## Snaps any angle to a multiple of `step` inside -179..180.
static func norm_rot(deg: int, step: int = ROT_STEP) -> int:
	var r := int(round(float(deg) / float(step))) * step
	return posmod(r + 179, 360) - 179


## Snaps to a step: turning pieces wrap around, a flat flower is clamped. Unknown ids stay at 0.
static func clamp_rot(id: String, deg: float) -> int:
	if not is_rotatable(id):
		return 0
	if is_yaw(id):
		return norm_rot(int(round(deg)), step_of(id))
	var m := max_rot(id)
	return clampi(int(round(deg / float(ROT_STEP))) * ROT_STEP, -m, m)


const SIZE_MIN := 0.6
const SIZE_MAX := 1.6
const SIZE_STEP := 0.1


static func clamp_size(v: float) -> float:
	return clampf(snappedf(v, 0.05), SIZE_MIN, SIZE_MAX)


## Size factor of a placed piece (1.0 = normal; old saves have none).
static func size_of_piece(e: Dictionary) -> float:
	return clamp_size(float(e.get("size", 1.0)))


## Makes a piece one step bigger (dir +1) or smaller (-1). False at the limit or for a bad index.
static func resize(st: Dictionary, plot_id: String, index: int, dir: int) -> bool:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size():
		return false
	var now := size_of_piece(l[index])
	var nxt := clamp_size(now + SIZE_STEP * float(dir))
	if is_equal_approx(nxt, now):
		return false
	l[index]["size"] = nxt
	return true


static func set_size(st: Dictionary, plot_id: String, index: int, v: float) -> bool:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size():
		return false
	l[index]["size"] = clamp_size(v)
	return true


static func rot_of(e: Dictionary) -> int:
	var id := str(e.get("id", ""))
	return clamp_rot(id, float(int(e.get("rot", 0)))) if is_rotatable(id) else 0


## Tilts a rotatable piece by `dir` steps (+1 / -1). False for pieces that cannot tilt.
static func rotate(st: Dictionary, plot_id: String, index: int, dir: int) -> bool:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size() or not is_rotatable(str(l[index]["id"])):
		return false
	var id := str(l[index]["id"])
	l[index]["rot"] = clamp_rot(id, float(int(l[index].get("rot", 0)) + step_of(id) * dir))
	return true


## Sets the tilt to the nearest step. False for pieces that cannot tilt.
static func set_rot(st: Dictionary, plot_id: String, index: int, deg: float) -> bool:
	var l := layout(st, plot_id)
	if index < 0 or index >= l.size() or not is_rotatable(str(l[index]["id"])):
		return false
	l[index]["rot"] = clamp_rot(str(l[index]["id"]), deg)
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


## How many expansions were bought (0..EXPAND_PRICES.size()).
static func expansions(st: Dictionary) -> int:
	return clampi(int(st.get("slots", 0)), 0, EXPAND_PRICES.size())


## Pieces allowed on one plot: the free limit plus the bought expansions.
static func max_placed(st: Dictionary) -> int:
	return MAX_PLACED + EXPAND_STEP * expansions(st)


## Price of the next expansion, or -1 when all are bought.
static func next_expand_price(st: Dictionary) -> int:
	var n := expansions(st)
	return -1 if n >= EXPAND_PRICES.size() else int(EXPAND_PRICES[n])


static func can_place(st: Dictionary, plot_id: String, id: String, best_level: int) -> bool:
	return owns_item(st, id, best_level) and allowed_on(id, plot_id) and layout(st, plot_id).size() < max_placed(st) \
		and count_placed(st, plot_id, id) < max_copies(id)


## Size factor of a piece standing at vertical position `y` (0 = top of the field, 1 = bottom).
static func depth_scale(y: float) -> float:
	return lerpf(FAR_SCALE, NEAR_SCALE, clampf(y, 0.0, 1.0))


static func clamp_y(y: float) -> float:
	return clampf(y, Y_MIN, Y_MAX)


## The emptiest spot of the field: the grid point farthest from every placed piece (ties go nearest the middle), so a new
## piece never lands on a crowded corner where it is hard to pick. An empty field gives the middle.
const FOOT_DEFAULT := 0.07
const FOOT := {
	"stones": 0.04, "string_lights": 0.05, "lantern": 0.05, "mailbox": 0.05, "snowman": 0.06,
	"bench": 0.10, "fence": 0.10, "bush": 0.08, "scarecrow": 0.07, "campfire": 0.06,
	"pond": 0.13, "fountain": 0.13, "windmill": 0.13, "tree": 0.12, "maple": 0.12, "xmas_tree": 0.11,
	"butterfly_house": 0.06, "butterfly_lamp": 0.06, "flower_arch": 0.12,
	"moon_rabbit": 0.07, "primrose_bed": 0.1, "moon_swing": 0.12,
	"sprout_cart": 0.1, "sunflower_pot": 0.08, "glass_house": 0.13,
	"pinwheels": 0.08, "rainbow_bridge": 0.13, "carousel": 0.13,
}


## Half-width a piece takes on the field (x fraction), from its kind, its size and how near the viewer it stands.
static func footprint(id: String, size: float, y: float) -> float:
	var base: float = 0.04 if is_flower(id) else float(FOOT.get(id, FOOT_DEFAULT))
	return base * size * depth_scale(y)


static func free_spot(l: Array, new_id: String = "") -> Vector2:
	var best := Vector2(0.5, 0.6)
	if l.is_empty():
		return best
	var best_d := -1.0
	for iy in 12:
		var y := 0.34 + 0.05 * float(iy)
		for ix in 17:
			var x := 0.1 + 0.05 * float(ix)
			var d := 1.0e9
			for e in l:
				var gap := Vector2(float(e["x"]) - x, (float(e["y"]) - y) * 1.2).length()
				gap -= footprint(str(e["id"]), float(e.get("size", 1.0)), float(e["y"]))
				d = minf(d, gap)
			if new_id != "":
				d -= footprint(new_id, 1.0, y)
			d -= 0.02 * Vector2(x - 0.5, y - 0.6).length()
			if d > best_d:
				best_d = d
				best = Vector2(x, y)
	return best


## Adds one copy on the emptiest spot. Returns the new index or -1.
static func place(st: Dictionary, plot_id: String, id: String, best_level: int) -> int:
	if not can_place(st, plot_id, id, best_level):
		return -1
	var l := layout(st, plot_id)
	var sp := free_spot(l, id)
	l.append({"id": id, "x": sp.x, "y": clamp_y(sp.y), "rot": 0, "size": 1.0})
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
## they cannot be discarded; neither can a piece from a secret puzzle, which could never be had again.
static func discard(st: Dictionary, id: String) -> bool:
	if is_flower(id) or is_secret(id) or not (st["items"] as Array).has(id):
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
	st["slots"] = clampi(int(raw.get("slots", 0)), 0, EXPAND_PRICES.size())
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
				if typeof(e) != TYPE_DICTIONARY or out.size() >= max_placed(st):
					continue
				var id := str(e.get("id", ""))
				if not known(id) or not owns_item(st, id, best_level) or int(counts.get(id, 0)) >= max_copies(id) or not allowed_on(id, pid):
					continue
				counts[id] = int(counts.get(id, 0)) + 1
				out.append({"id": id, "x": clampf(float(e.get("x", 0.5)), 0.0, 1.0), "y": clamp_y(float(e.get("y", 0.5))),
					"rot": rot_of(e), "size": size_of_piece(e)})
			st["layouts"][pid] = out
	st["day"] = str(raw.get("day", ""))
	var gf: Variant = raw.get("gifts")
	if typeof(gf) == TYPE_ARRAY:
		for g in gf:
			var n := int(g)
			if n >= 1 and n <= CHAPTER_GIFTS.size() and not st["gifts"].has(n):
				st["gifts"].append(n)
	var od: Variant = raw.get("orders")
	if typeof(od) == TYPE_ARRAY:
		for o in od:
			var oid := int(o)
			if oid >= 1 and oid <= ORDERS.size() and not st["orders"].has(oid):
				st["orders"].append(oid)
	var dl: Variant = raw.get("daily")
	if typeof(dl) == TYPE_DICTIONARY:
		var k := int(dl.get("kind", -1))
		var a := str(dl.get("a", ""))
		if k >= 0 and k <= Order.NEAR and int(dl.get("n", 0)) >= 1 and (a == "" or not item(a).is_empty()):
			st["daily"] = {"day": str(dl.get("day", "")), "kind": k, "a": a, "n": mini(int(dl["n"]), MAX_PLACED), "claimed": bool(dl.get("claimed", false))}
	var cl: Variant = raw.get("claimed")
	if typeof(cl) == TYPE_ARRAY:
		for m in MILESTONES:
			if cl.has(m["id"]) or cl.has(float(m["id"])):
				st["claimed"].append(int(m["id"]))
	return st


# --- orders ("의뢰") -----------------------------------------------------------------------------------------------------
## A visitor asks for something about the yard; it is done as soon as the CURRENT plot's layout shows it (nothing is counted
## over time), and the reward is taken once. A fixed ladder, easy first; three are open at a time. All numbers are [추정].
enum Order { PLACE, FLOWERS, HAVE, KINDS, COZY, NEAR }
const ORDERS_OPEN := 3
const NEAR_X := 0.22   # two pieces count as "next to each other" inside this share of the yard's width ...
const NEAR_Y := 0.12   # ... and of its height
const ORDERS := [
	{"id": 1, "kind": Order.PLACE, "n": 3, "coins": 60},
	{"id": 2, "kind": Order.FLOWERS, "n": 2, "coins": 60, "seeds": 1},
	{"id": 3, "kind": Order.HAVE, "a": "stones", "n": 2, "coins": 80},
	{"id": 4, "kind": Order.COZY, "n": 10, "coins": 100, "seeds": 1},
	{"id": 5, "kind": Order.KINDS, "n": 4, "coins": 120},
	{"id": 6, "kind": Order.HAVE, "a": "bench", "n": 1, "coins": 150},
	{"id": 7, "kind": Order.NEAR, "a": "tree", "b": "pond", "n": 1, "coins": 200, "seeds": 1},
	{"id": 8, "kind": Order.HAVE, "a": "lantern", "n": 2, "coins": 160},
	{"id": 9, "kind": Order.COZY, "n": 30, "coins": 250, "seeds": 2},
	{"id": 10, "kind": Order.FLOWERS, "n": 6, "coins": 250, "seeds": 1},
	{"id": 11, "kind": Order.HAVE, "a": "tree", "n": 2, "coins": 250},
	{"id": 12, "kind": Order.KINDS, "n": 8, "coins": 300},
	{"id": 13, "kind": Order.NEAR, "a": "bench", "b": "lantern", "n": 1, "coins": 200},
	{"id": 14, "kind": Order.COZY, "n": 60, "coins": 400, "seeds": 3, "hints": 1},
	{"id": 15, "kind": Order.HAVE, "a": "windmill", "n": 1, "coins": 500, "seeds": 2},
]


static func order_def(id: int) -> Dictionary:
	for o in ORDERS:
		if int(o["id"]) == id:
			return o
	return {}


## The open orders: the first ORDERS_OPEN of the ladder that were not taken yet.
static func active_orders(st: Dictionary) -> Array:
	var out: Array = []
	for o in ORDERS:
		if not (st["orders"] as Array).has(int(o["id"])):
			out.append(o)
			if out.size() >= ORDERS_OPEN:
				break
	return out


static func _near(layout_: Array, a: String, b: String) -> bool:
	for e in layout_:
		if str(e["id"]) != a:
			continue
		for f in layout_:
			if str(f["id"]) == b and f != e and absf(float(e["x"]) - float(f["x"])) <= NEAR_X and absf(float(e["y"]) - float(f["y"])) <= NEAR_Y:
				return true
	return false


## (what the plot shows now, what the order wants), both capped at the wish.
static func order_progress(st: Dictionary, plot_id: String, o: Dictionary) -> Vector2i:
	var lay := layout(st, plot_id)
	var want := int(o["n"])
	var have := 0
	match int(o["kind"]):
		Order.PLACE:
			have = lay.size()
		Order.FLOWERS:
			for e in lay:
				have += 1 if is_flower(str(e["id"])) else 0
		Order.HAVE:
			have = count_placed(st, plot_id, str(o["a"]))
		Order.KINDS:
			var seen := {}
			for e in lay:
				if not is_flower(str(e["id"])):
					seen[str(e["id"])] = true
			have = seen.size()
		Order.COZY:
			have = cozy(st, plot_id)
		Order.NEAR:
			have = 1 if _near(lay, str(o["a"]), str(o["b"])) else 0
	return Vector2i(mini(have, want), want)


static func order_done(st: Dictionary, plot_id: String, o: Dictionary) -> bool:
	var p := order_progress(st, plot_id, o)
	return p.x >= p.y


## The piece an order needs that the player does not own yet ("" when nothing is missing).
static func order_missing(st: Dictionary, o: Dictionary, best_level: int) -> String:
	for key in ["a", "b"]:
		var id := str(o.get(key, ""))
		if id != "" and not owns_item(st, id, best_level):
			return id
	return ""


static func order_text(o: Dictionary) -> String:
	var n := int(o["n"])
	match int(o["kind"]):
		Order.PLACE:
			return Loc.t("장식 %d개 놓기") % n
		Order.FLOWERS:
			return Loc.t("꽃 %d송이 놓기") % n
		Order.HAVE:
			return Loc.t("%s %d개 놓기") % [Loc.t(str(item(str(o["a"]))["name"])), n]
		Order.KINDS:
			return Loc.t("서로 다른 장식 %d종 놓기") % n
		Order.COZY:
			return Loc.t("아늑함 %d 만들기") % n
		Order.NEAR:
			return Loc.t("%s 옆에 %s 놓기") % [Loc.t(str(item(str(o["a"]))["name"])), Loc.t(str(item(str(o["b"]))["name"]))]
	return ""


## Takes the reward of an open, finished order once. {} when it is not open, not finished or already taken.
static func claim_order(st: Dictionary, plot_id: String, id: int) -> Dictionary:
	for o in active_orders(st):
		if int(o["id"]) == id:
			if not order_done(st, plot_id, o):
				return {}
			(st["orders"] as Array).append(id)
			return {"id": id, "coins": int(o.get("coins", 0)), "seeds": int(o.get("seeds", 0)), "hints": int(o.get("hints", 0))}
	return {}


# --- the daily order ---------------------------------------------------------------------------------------------------
## One extra request per day, made up once from what the player owns and how the yard looks that morning (so it can always be
## done), then kept for the rest of the day. {day, kind, a, n, claimed}
const DAILY_COINS := 70
const DAILY_SEEDS := 1


static func daily_as_order(d: Dictionary) -> Dictionary:
	return {"id": 100, "kind": int(d["kind"]), "a": str(d["a"]), "n": int(d["n"]), "coins": DAILY_COINS, "seeds": DAILY_SEEDS}


## Makes today's order when there is none for `day` yet. Returns the stored state.
static func ensure_daily(st: Dictionary, day: String, plot_id: String, best_level: int) -> Dictionary:
	var cur: Dictionary = st["daily"]
	if cur.get("day", "") == day:
		return cur
	var rng := RandomNumberGenerator.new()
	rng.seed = day.hash()
	var options: Array = []
	if best_level >= 1:
		options.append({"kind": Order.FLOWERS, "a": "", "n": rng.randi_range(2, mini(4, 3 * best_level))})
	var owned: Array = []
	for id in st["items"]:
		if int(item(str(id)).get("max", 0)) >= 1 and allowed_on(str(id), plot_id):
			owned.append(str(id))
	if not owned.is_empty():
		var pick: String = owned[rng.randi_range(0, owned.size() - 1)]
		options.append({"kind": Order.HAVE, "a": pick, "n": mini(2, max_copies(pick))})
	options.append({"kind": Order.COZY, "a": "", "n": cozy(st, plot_id) + 10})
	options.append({"kind": Order.PLACE, "a": "", "n": mini(layout(st, plot_id).size() + 3, max_placed(st))})
	var o: Dictionary = options[rng.randi_range(0, options.size() - 1)]
	st["daily"] = {"day": day, "kind": int(o["kind"]), "a": str(o["a"]), "n": int(o["n"]), "claimed": false}
	return st["daily"]


## Takes the reward of today's order once (done and not taken). {} otherwise.
static func claim_daily(st: Dictionary, plot_id: String) -> Dictionary:
	var d: Dictionary = st["daily"]
	if d.is_empty() or bool(d["claimed"]):
		return {}
	var o := daily_as_order(d)
	if not order_done(st, plot_id, o):
		return {}
	d["claimed"] = true
	return {"coins": DAILY_COINS, "seeds": DAILY_SEEDS}
