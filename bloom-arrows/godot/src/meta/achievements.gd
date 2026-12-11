class_name Achievements
extends RefCounted
## 20 badges. Each is "a counter reached a target"; the counters live in PlayerProfile.stats (and the garden / streak).
## Unlocking is idempotent: `check()` only reports badges that are not yet in `unlocked`.

# id, name, description, stat, target, coins, hints   (all numbers [추정])
const LIST := [
	["first_clear", "첫 걸음", "스테이지를 처음 클리어해요", "clears", 1, 30, 0],
	["clears_25", "꾸준한 손", "스테이지를 25번 클리어해요", "clears", 25, 80, 0],
	["clears_100", "정원 지킴이", "스테이지를 100번 클리어해요", "clears", 100, 250, 1],
	["long_8", "긴 길", "한 번에 8칸 이상 이어요", "longest_path", 8, 60, 0],
	["long_12", "끝없는 길", "한 번에 12칸 이상 이어요", "longest_path", 12, 150, 1],
	["combo_5", "콤보 시작", "콤보를 5번 이어요", "max_combo", 5, 60, 0],
	["combo_10", "콤보 달인", "콤보를 10번 이어요", "max_combo", 10, 200, 1],
	["blooms_100", "꽃 피우기", "5칸 이상 경로를 100번 만들어요", "blooms", 100, 100, 0],
	["blooms_500", "꽃밭 가득", "5칸 이상 경로를 500번 만들어요", "blooms", 500, 250, 0],
	["bonus_5", "미션 도전", "보너스 미션을 5번 달성해요", "bonus_missions", 5, 70, 0],
	["bonus_25", "미션 달인", "보너스 미션을 25번 달성해요", "bonus_missions", 25, 200, 0],
	["stars3_5", "별 모으기", "별 3개를 5번 받아요", "three_stars", 5, 80, 0],
	["stars3_30", "별 수집가", "별 3개를 30번 받아요", "three_stars", 30, 250, 1],
	["timed_5", "시간 사냥꾼", "시간 제한 판을 5번 클리어해요", "timed_clears", 5, 100, 0],
	["merges_5", "합치기 시작", "꽃을 5번 합쳐요", "merges", 5, 60, 0],
	["merges_30", "합치기 달인", "꽃을 30번 합쳐요", "merges", 30, 200, 0],
	["flower_5", "자라는 꽃", "꽃 Lv5를 만들어요", "flower_level", 5, 120, 0],
	["flower_10", "최고의 꽃", "꽃 Lv10을 만들어요", "flower_level", 10, 300, 1],
	["streak_7", "일주일 연속", "7일 연속으로 클리어해요", "best_streak", 7, 150, 0],
	["score_20000", "고득점", "점수를 모두 합쳐 20000점을 넘겨요", "total_score", 20000, 120, 0],
]

const STAT_KEYS := ["clears", "blooms", "total_score", "longest_path", "max_combo", "bonus_missions", "three_stars", "timed_clears", "merges", "best_streak"]


static func count() -> int:
	return LIST.size()


static func entry(id: String) -> Array:
	for e in LIST:
		if e[0] == id:
			return e
	return []


## Current value of the counter behind a badge.
static func stat_value(profile: PlayerProfile, stat: String) -> int:
	if stat == "flower_level":
		return profile.garden.best_level
	return int(profile.stats.get(stat, 0))


static func progress(profile: PlayerProfile, e: Array) -> int:
	return mini(stat_value(profile, e[3]), int(e[4]))


## Ids reached by `profile` that are not unlocked yet (does not modify the profile).
static func newly_reached(profile: PlayerProfile) -> Array[String]:
	var out: Array[String] = []
	for e in LIST:
		if not profile.badges.has(e[0]) and stat_value(profile, e[3]) >= int(e[4]):
			out.append(e[0])
	return out


static func unlocked_count(profile: PlayerProfile) -> int:
	return profile.badges.size()
