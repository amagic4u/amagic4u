class_name Chapters
extends RefCounted
## The 100 fixed stages are grouped into 10 chapters of 10 stages. A chapter has a name, a light tint on the
## play field and a one-time bonus for the first clear of its last (boss) stage. Pure data, no scene access.

const SIZE := 10
const COUNT := 10
const NAMES := ["새싹 마당", "덩굴 길", "샘물 정원", "향기 언덕", "벌들의 꽃밭", "연못가", "새들의 숲", "바람 언덕", "별빛 정원", "꽃길 끝"]
const TINTS := [
	Color("8FD18A"), Color("6FBF73"), Color("7EC8E3"), Color("F2A7C3"), Color("FFD166"),
	Color("6EB5D6"), Color("A3D977"), Color("B8C6E8"), Color("9B8CD9"), Color("FFB38A"),
]
const TINT_ALPHA := 0.07


static func is_fixed(stage_id: int) -> bool:
	return stage_id >= 1 and stage_id <= COUNT * SIZE


## 1..COUNT for stages 1..100; 0 for anything else (endless stages use EndlessLevels chapters).
static func of(stage_id: int) -> int:
	return (stage_id - 1) / SIZE + 1 if is_fixed(stage_id) else 0


static func is_start(stage_id: int) -> bool:
	return is_fixed(stage_id) and stage_id > 1 and (stage_id - 1) % SIZE == 0


static func is_end(stage_id: int) -> bool:
	return is_fixed(stage_id) and stage_id % SIZE == 0


static func chapter_name(chapter: int) -> String:
	return str(NAMES[clampi(chapter, 1, COUNT) - 1])


static func tint(chapter: int) -> Color:
	var c: Color = TINTS[clampi(chapter, 1, COUNT) - 1]
	return Color(c.r, c.g, c.b, TINT_ALPHA)


## One-time bonus for the first clear of a chapter's last stage. {} when the stage is not a chapter end.
## [추정] values: coins grow with the chapter, extra seeds on chapters 5 and 10, a hint on even chapters.
static func bonus(stage_id: int) -> Dictionary:
	if not is_end(stage_id):
		return {}
	var ch := of(stage_id)
	return {"chapter": ch, "coins": 100 + 40 * ch, "seeds": 1 + (2 if ch % 5 == 0 else 0), "hints": 1 if ch % 2 == 0 else 0}
