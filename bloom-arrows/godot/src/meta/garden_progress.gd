class_name GardenProgress
extends RefCounted
## "정원 완성도": one number (0-100) read from what the player already has. Nothing extra is counted or saved here; the best
## value reached is kept by SecretGarden, so putting a piece away never closes a puzzle again. Weights are [추정].

const COZY_FULL := 120       # the last coziness milestone
const SECRET_WEIGHT := 15


## [{id, name, have, need, weight}] in the order the panel lists them.
static func rows(g: GardenState, yard: Dictionary) -> Array:
	var shop := 0
	var shop_all := 0
	var secret := 0
	var secret_all := 0
	for it in Yard.ITEMS:
		var own := 1 if (yard["items"] as Array).has(it["id"]) else 0
		if Yard.is_secret(str(it["id"])):
			secret += own
			secret_all += 1
		else:
			shop += own
			shop_all += 1
	return [
		{"id": "flowers", "name": Loc.t("꽃 단계"), "have": clampi(g.best_level, 0, GardenState.MAX_LEVEL), "need": GardenState.MAX_LEVEL, "weight": 30},
		{"id": "variants", "name": Loc.t("변종 꽃"), "have": mini(g.variants_seen.size(), GardenState.MAX_LEVEL - 1), "need": GardenState.MAX_LEVEL - 1, "weight": 10},
		{"id": "items", "name": Loc.t("뜰 장식"), "have": shop, "need": shop_all, "weight": 30},
		{"id": "cozy", "name": Loc.t("뜰 아늑함"), "have": mini(Yard.best_cozy(yard), COZY_FULL), "need": COZY_FULL, "weight": 15},
		{"id": "secret", "name": Loc.t("비밀 장식"), "have": secret, "need": secret_all, "weight": SECRET_WEIGHT},
	]


static func percent(g: GardenState, yard: Dictionary) -> int:
	var s := 0.0
	for r in rows(g, yard):
		s += float(r["weight"]) * float(r["have"]) / float(maxi(1, int(r["need"])))
	return clampi(int(floor(s + 0.0001)), 0, 100)
