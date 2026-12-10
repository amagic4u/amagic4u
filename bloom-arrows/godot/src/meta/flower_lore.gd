class_name FlowerLore
extends RefCounted
## Showcase texts per merge level (1..GardenState.MAX_LEVEL): a flower name, its "꽃말" keyword and a short story.
## All original in-game writing in the spirit of flower language; the names are not real species names.


static func keyword(level: int) -> String:
	match clampi(level, 1, 10):
		1: return Loc.t("감사하는 마음")
		2: return Loc.t("순수한 평화")
		3: return Loc.t("설레는 봄")
		4: return Loc.t("행복한 사랑")
		5: return Loc.t("수줍은 기쁨")
		6: return Loc.t("기다림")
		7: return Loc.t("변치 않는 마음")
		8: return Loc.t("좋은 소식")
		9: return Loc.t("풍요로운 날들")
		_: return Loc.t("꽃길만 걸어요")


static func flower_name(level: int) -> String:
	match clampi(level, 1, 10):
		1: return Loc.t("이슬꽃")
		2: return Loc.t("햇살꽃")
		3: return Loc.t("노을꽃")
		4: return Loc.t("솜사탕꽃")
		5: return Loc.t("비단꽃")
		6: return Loc.t("별빛꽃")
		7: return Loc.t("해맞이꽃")
		8: return Loc.t("달빛꽃")
		9: return Loc.t("아침노을꽃")
		_: return Loc.t("꽃길꽃")


## Three short lines (explicit line breaks, so no mid-word wraps).
static func story(level: int) -> String:
	match clampi(level, 1, 10):
		1: return Loc.t("새벽 이슬을 머금고 처음 핀 꽃\n새싹이가 제일 먼저 인사해요\n오늘의 첫 걸음을 응원해요")
		2: return Loc.t("햇살이 좋은 날에만 활짝 펴요\n정원사가 가장 아끼는 꽃이에요\n보고만 있어도 웃음이 나요")
		3: return Loc.t("해 질 녘 길을 보랏빛으로 물들여요\n하루를 잘 보냈다는 신호래요\n오늘도 수고했어요")
		4: return Loc.t("한 송이 두 송이 모이면\n솜사탕처럼 폭신한 길이 돼요\n걷기만 해도 기분이 달콤해요")
		5: return Loc.t("꽃잎이 비단처럼 부드러워요\n함께 가꾼 시간이 겹겹이 쌓였어요\n정성은 꽃이 제일 먼저 알아봐요")
		6: return Loc.t("밤이 되면 꽃잎 끝이 반짝여요\n별이 내려와 잠시 쉬어 간대요\n소원을 하나 빌어 볼까요?")
		7: return Loc.t("아침마다 해를 향해 고개를 들어요\n흐린 날에도 포기하지 않아요\n그 마음이 길을 밝혀 줘요")
		8: return Loc.t("달이 뜨면 은은하게 빛나요\n조용한 밤 정원을 지켜 주는 꽃이에요\n오늘 밤은 푹 쉬어요")
		9: return Loc.t("새벽 하늘 색을 꼭 닮은 꽃이에요\n이 꽃이 피면 새 하루가 시작돼요\n어떤 길이 기다릴까요?")
		_: return Loc.t("모든 길이 이 꽃으로 이어져요\n걸어온 걸음마다 꽃이 피었어요\n꽃길만 걸어요, 우리 함께")
