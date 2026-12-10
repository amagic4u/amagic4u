class_name Story
extends RefCounted
## Story text in one place: 3-panel intro (first launch) and one-line gardener remarks on a few stages.
## Stage lines must avoid stages that already show a tutorial (1-2) or a mechanic card (level.intro != "").

## mood = Mascot.Mood value (SAD 5, HAPPY 1, CHEER 2).
const INTRO := [
	{"text": "오래된 정원이\n시들어 버렸어요.", "mood": 5},
	{"text": "정원사가 화살표 길에서\n꽃씨를 찾았어요!", "mood": 1},
	{"text": "같은 색을 이어\n정원을 되살려 주세요.", "mood": 2},
]

const STAGE_LINES := {
	4: "정원 입구의 덩굴이 깨어났어요.",
	9: "벌써 초록이 돌아오고 있어요.",
	13: "나비가 한 마리 다녀갔어요!",
	18: "시든 울타리 옆에도 새싹이 나요.",
	24: "정원 한가운데서 샘물 소리가 들려요.",
	30: "꽃향기가 바람을 타고 퍼져요.",
	36: "거의 다 왔어요. 정원이 환하게 웃어요.",
	40: "마지막 꽃을 피울 시간이에요!",
}


static func line_for(stage_id: int) -> String:
	return str(STAGE_LINES.get(stage_id, ""))


static func seen_key(stage_id: int) -> String:
	return "story_%d" % stage_id
