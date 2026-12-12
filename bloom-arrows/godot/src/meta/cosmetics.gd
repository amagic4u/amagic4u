class_name Cosmetics
extends RefCounted
## Coin shop catalogue ("꾸미기"): colour/backdrop/effect choices for the garden screen. No new art: tints and existing
## backdrops only. Every category has a free default (price 0) that is always owned. All prices [추정].

const BG := "bg"
const PLANK := "plank"
const BED := "bed"
const FX := "fx"
const CATEGORIES := [BG, PLANK, BED, FX]

## id, category, name (Korean source key), price, value (meaning depends on the category)
const ITEMS := [
	{"id": "bg_default", "cat": BG, "name": "기본 정원", "price": 0, "value": ""},
	{"id": "bg_day", "cat": BG, "name": "맑은 낮", "price": 600, "value": "showcase_bg_day"},
	{"id": "bg_gold", "cat": BG, "name": "황금빛 노을", "price": 800, "value": "showcase_bg_gold"},
	{"id": "bg_spring", "cat": BG, "name": "벚꽃 봄", "price": 700, "value": "showcase_bg_spring"},
	{"id": "bg_autumn", "cat": BG, "name": "단풍 가을", "price": 700, "value": "showcase_bg_autumn"},
	{"id": "bg_winter", "cat": BG, "name": "눈 내린 겨울", "price": 800, "value": "showcase_bg_winter"},
	{"id": "bg_night", "cat": BG, "name": "달빛 밤", "price": 900, "value": "showcase_bg_night"},
	{"id": "plank_wood", "cat": PLANK, "name": "나무 판자", "price": 0, "value": "9C6A3C|5A3A1E"},
	{"id": "plank_moss", "cat": PLANK, "name": "이끼 판자", "price": 300, "value": "6E8F4E|3F5A2C"},
	{"id": "plank_navy", "cat": PLANK, "name": "남색 판자", "price": 300, "value": "4C6A9C|2A3E63"},
	{"id": "plank_sakura", "cat": PLANK, "name": "벚꽃 판자", "price": 300, "value": "E39AB3|A85A78"},
	{"id": "bed_wood", "cat": BED, "name": "나무 화단", "price": 0, "value": "FFFFFF"},
	{"id": "bed_moss", "cat": BED, "name": "이끼 화단", "price": 400, "value": "A6DC8C"},
	{"id": "bed_sakura", "cat": BED, "name": "벚꽃 화단", "price": 400, "value": "FFB0CA"},
	{"id": "bed_moon", "cat": BED, "name": "달빛 화단", "price": 400, "value": "A8B8FF"},
	{"id": "fx_none", "cat": FX, "name": "효과 없음", "price": 0, "value": ""},
	{"id": "fx_petals", "cat": FX, "name": "꽃잎 날림", "price": 700, "value": "petals"},
	{"id": "fx_fireflies", "cat": FX, "name": "반딧불", "price": 900, "value": "fireflies"},
]

const CATEGORY_NAMES := {BG: "정원 배경", PLANK: "제목 판자", BED: "화단 색", FX: "정원 효과"}


static func get_item(id: String) -> Dictionary:
	for it in ITEMS:
		if it["id"] == id:
			return it
	return {}


static func items_in(cat: String) -> Array:
	var out: Array = []
	for it in ITEMS:
		if it["cat"] == cat:
			out.append(it)
	return out


## The free first item of a category.
static func default_id(cat: String) -> String:
	for it in ITEMS:
		if it["cat"] == cat and int(it["price"]) == 0:
			return it["id"]
	return ""


## "RRGGBB|RRGGBB" -> [fill, edge]
static func plank_colors(value: String) -> Array:
	var p := value.split("|")
	return [Color(p[0]), Color(p[1])]
