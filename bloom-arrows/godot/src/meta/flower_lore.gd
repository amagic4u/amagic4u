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


## Variant flowers (found by luck when merging): one per level from 2 up, each in a different tint of the base flower.
static func variant_name(level: int) -> String:
	match clampi(level, 2, 10):
		2: return Loc.t("주홍 햇살꽃")
		3: return Loc.t("푸른 노을꽃")
		4: return Loc.t("자줏 솜사탕꽃")
		5: return Loc.t("자줏 비단꽃")
		6: return Loc.t("푸른 별빛꽃")
		7: return Loc.t("주홍 해맞이꽃")
		8: return Loc.t("푸른 달빛꽃")
		9: return Loc.t("자줏 아침노을꽃")
		_: return Loc.t("자줏 꽃길꽃")


static func variant_keyword(level: int) -> String:
	match clampi(level, 2, 10):
		2: return Loc.t("따뜻한 용기")
		3: return Loc.t("맑은 약속")
		4: return Loc.t("깊은 사랑")
		5: return Loc.t("숨겨둔 설렘")
		6: return Loc.t("소원의 약속")
		7: return Loc.t("뜨거운 응원")
		8: return Loc.t("고요한 위로")
		9: return Loc.t("새로운 시작")
		_: return Loc.t("나만의 꽃길")


static func variant_story(level: int) -> String:
	match clampi(level, 2, 10):
		2: return Loc.t("같은 햇살 아래 다르게 물든 꽃\n수줍게 붉어진 얼굴이 사랑스러워요\n만나면 하루가 따뜻해져요")
		3: return Loc.t("노을 대신 푸른 저녁을 닮은 꽃\n조용히 피어 마음을 가라앉혀요\n오늘 밤은 푹 잘 수 있어요")
		4: return Loc.t("폭신함 속에 짙은 향을 숨겨요\n흔히 볼 수 없는 빛깔이에요\n만난 것만으로 행운이에요")
		5: return Loc.t("비단 결 속에 자줏빛이 스며들었어요\n오래 가꾼 사람에게만 보여요\n정성이 만든 선물이에요")
		6: return Loc.t("푸른 별빛이 꽃잎에 내려앉았어요\n밤하늘 같은 빛이 길을 밝혀요\n소원을 하나 빌어 봐요")
		7: return Loc.t("해보다 먼저 일어난 붉은 꽃이에요\n뜨거운 응원을 한가득 품었어요\n힘내라고 고개를 끄덕여요")
		8: return Loc.t("달빛이 스며든 푸른 꽃이에요\n밤에 더 환하게 빛나요\n고요한 위로가 필요할 때 와요")
		9: return Loc.t("아침 하늘이 자줏빛인 날 피어요\n새로운 하루의 첫 장이에요\n오늘은 뭐든 할 수 있어요")
		_: return Loc.t("꽃길 끝에서 만나는 단 한 송이예요\n모든 정성이 모여 자줏빛이 되었어요\n당신만의 꽃길이에요")


static func rarity_label(stars: int) -> String:
	match clampi(stars, 1, 5):
		1: return Loc.t("흔함")
		2: return Loc.t("평범")
		3: return Loc.t("희귀")
		4: return Loc.t("매우 희귀")
		_: return Loc.t("전설")
