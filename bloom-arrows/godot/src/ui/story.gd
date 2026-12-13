class_name Story
extends RefCounted
## Story text in one place: 3-panel intro (first launch) and one-line gardener remarks on a few stages.
## Stage lines must avoid stages that already show a tutorial (1-2) or a mechanic card (level.intro != "").

## mood = Mascot.Mood value (SAD 5, HAPPY 1, CHEER 2).
const INTRO := [
	{"text": "오래된 정원이\n시들어 버렸어요.", "mood": 5},
	{"text": "정원사가 꽃길에서\n꽃씨를 찾았어요!", "mood": 1},
	{"text": "같은 색을 이어\n정원을 되살려 주세요.", "mood": 2},
]

## Shown once after clearing the last stage (100). Same shape as INTRO.
const ENDING := [
	{"text": "시들었던 정원에\n꽃이 가득 피었어요.", "mood": 2},
	{"text": "나비와 벌, 새들도\n모두 돌아왔어요.", "mood": 1},
	{"text": "고마워요, 정원사님!\n꽃길은 계속 이어져요.", "mood": 2},
	{"text": "선물로 코인 500개와\n씨앗 5개를 드려요!", "mood": 1},   # keep in step with ENDING_COINS / ENDING_SEEDS
]
const ENDING_COINS := 500   # [추정]
const ENDING_SEEDS := 5

const STAGE_LINES := {
	4: "정원 입구의 덩굴이 깨어났어요.",
	9: "벌써 초록이 돌아오고 있어요.",
	13: "나비가 한 마리 다녀갔어요!",
	18: "시든 울타리 옆에도 새싹이 나요.",
	24: "정원 한가운데서 샘물 소리가 들려요.",
	30: "꽃향기가 바람을 타고 퍼져요.",
	36: "거의 다 왔어요. 정원이 환하게 웃어요.",
	40: "마지막 꽃을 피울 시간이에요!",
	45: "벌들이 꽃밭을 찾아왔어요.",
	50: "정원이 절반쯤 깨어났어요!",
	55: "연못에 하늘이 비치기 시작해요.",
	60: "새들이 노래하며 돌아왔어요.",
	70: "꽃길이 저 멀리까지 이어져요.",
	80: "정원 가득 꽃향기가 번져요.",
	90: "이제 정말 거의 다 왔어요!",
	100: "정원이 활짝 피었어요. 고마워요, 정원사님!",
}


## Lines for the first stage of each endless chapter (cycled).
const CHAPTER_LINES := [
	"새 장이 열렸어요. 정원은 끝없이 자라요!",
	"바람이 바뀌었어요. 새 꽃을 기다려요.",
	"햇살이 좋아요. 오늘도 꽃길을 이어요!",
	"정원이 더 넓어졌어요. 같이 가꿔요.",
	"꽃씨가 또 도착했어요. 힘내요!",
	"끝없는 꽃길, 다음 장으로 가요.",
]


static func line_for(stage_id: int) -> String:
	if EndlessLevels.is_chapter_start(stage_id):
		return Loc.t(str(CHAPTER_LINES[(EndlessLevels.chapter(stage_id) - 1) % CHAPTER_LINES.size()]))
	return Loc.t(str(STAGE_LINES.get(stage_id, "")))


static func seen_key(stage_id: int) -> String:
	return "story_%d" % stage_id
