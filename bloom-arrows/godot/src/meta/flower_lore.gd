class_name FlowerLore
extends RefCounted
## "꽃말"-style messages for each merge level (1..GardenState.MAX_LEVEL): a short keyword plus one gentle sentence.
## These are original in-game messages in the spirit of flower language, not claims about real species.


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


static func line(level: int) -> String:
	match clampi(level, 1, 10):
		1: return Loc.t("작은 씨앗이 건네는 첫 인사예요")
		2: return Loc.t("바람 잠잠한 아침처럼 마음이 고요해져요")
		3: return Loc.t("길 끝에서 기다리는 봄을 닮았어요")
		4: return Loc.t("함께 가꾼 시간만큼 환하게 피어요")
		5: return Loc.t("조용히 건네는 고마움이 꽃잎에 담겼어요")
		6: return Loc.t("햇살을 따라 고개를 드는 꽃이에요")
		7: return Loc.t("비가 와도 바람이 불어도 그 자리에 있어요")
		8: return Loc.t("오늘 걷는 길 끝에 반가운 일이 기다려요")
		9: return Loc.t("정원 가득 향기가 넘쳐흘러요")
		_: return Loc.t("모든 길이 꽃으로 이어진 정원이에요")
