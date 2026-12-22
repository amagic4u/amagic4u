class_name Tips
extends RefCounted
## All tutorial text in one place. Wording follows src/core/path_rules.gd and combo.gd; update both together.
## Sample tiles use compact specs: {"t": "arrow"|"bomb"|"rainbow"|"jump"|"portal"|"color_change"|"rake", "c": colour 0-4, "ob": "ice"|"thorn"}.

const APP_NAME := "꽃길 정원"
const INFO_VERSION := "0.1.0"
const PRIVACY_URL := "https://leeeshub-droid.github.io/bloom-arrows-privacy/"   # empty would show "준비 중"

## Introduced by the level `intro` field (tools/gen_levels.gd). Key = intro value.
const TIPS := {
	"basic": {
		"title": "이렇게 해요",
		"body": "같은 색, 같은 모양 칸을 3칸 이상 이어 보세요.\n위, 아래, 왼쪽, 오른쪽으로 붙은 칸만 이을 수 있어요.\n손가락을 떼면 이은 칸이 사라져요. 되돌아가면 한 칸이 취소돼요.",
		"tiles": [{"t": "arrow", "c": 0}, {"t": "arrow", "c": 0}, {"t": "arrow", "c": 0}],
	},
	"bomb": {
		"title": "폭탄",
		"body": "폭탄을 이으면 주변 8칸도 함께 터져요.\n폭탄은 어떤 색과도 이을 수 있어요.",
		"tiles": [{"t": "bomb"}],
	},
	"ice": {
		"title": "얼음",
		"body": "얼음 칸은 한 번 터지면 금만 가요.\n한 번 더 터지면 사라져요.",
		"tiles": [{"t": "arrow", "c": 1, "ob": "ice"}],
	},
	"rainbow": {
		"title": "무지개",
		"body": "이은 길과 같은 색 칸이 보드 전체에서 한꺼번에 사라져요.\n무지개는 어떤 색과도 이을 수 있어요.",
		"tiles": [{"t": "rainbow"}],
	},
	"score": {
		"title": "점수 목표",
		"body": "이번에는 점수가 목표예요.\n길게 이을수록, 콤보가 쌓일수록 점수가 커져요.",
		"tiles": [{"t": "arrow", "c": 3}, {"t": "arrow", "c": 3}, {"t": "arrow", "c": 3}, {"t": "arrow", "c": 3}, {"t": "arrow", "c": 3}],
	},
	"jump": {
		"title": "점프",
		"body": "점프 칸에서 원하는 방향으로 쭉 밀면\n한 칸을 건너뛰어 두 칸 앞 칸에 이어져요.",
		"tiles": [{"t": "jump"}],
	},
	"portal": {
		"title": "우물",
		"body": "어떤 색과도 이어지고, 지나가면\n주변 얼음이 한 단계 녹아요.",
		"tiles": [{"t": "portal", "c": 0}, {"t": "portal", "c": 0}],
	},
	"thorn": {
		"title": "가시",
		"body": "가시 칸은 지나갈 수 없어요.\n옆에서 폭탄이나 무지개가 터지면 없앨 수 있어요.",
		"tiles": [{"t": "arrow", "c": 2, "ob": "thorn"}],
	},
	"mission": {
		"title": "보너스 미션",
		"body": "아래 표시된 모양이 길에 들어 있으면 보너스예요!\n직선 5칸은 갈퀴, L자 5칸은 폭탄,\n네모 4칸은 무지개가 생겨요.\n더 길게 이어도 괜찮아요.\n못 해도 클리어할 수 있어요.",
		"tiles": [{"t": "rake"}, {"t": "bomb"}, {"t": "rainbow"}],
	},
	"combo": {
		"title": "길게 이어 보세요",
		"body": "길게 이을수록 점수가 커져요.\n5칸 이상이면 블룸!\n연달아 이으면 콤보가 쌓여요.",
		"tiles": [{"t": "arrow", "c": 0}, {"t": "arrow", "c": 0}, {"t": "arrow", "c": 0}],
	},
	"time": {
		"title": "시간 제한 판",
		"body": "이 판은 시간도 정해져 있어요.\n위의 막대가 줄어들어요.\n이동이나 시간이 먼저 끝나면 실패예요.",
		"tiles": [{"t": "arrow", "c": 3}],
	},
	"butterfly": {
		"title": "나비 길",
		"body": "나비가 앉은 칸을 모두 지나가요.\n나비를 넣어 3칸 이상 이으세요.\n막히면 나비 옆 칸부터 지우세요.\n새 칸은 나비 칸과 같은 색이 많아요.",
		"tiles": [{"t": "arrow", "c": 0}, {"t": "arrow", "c": 0, "bf": true}, {"t": "arrow", "c": 0}],
	},
	"moonlight": {
		"title": "달빛 정원",
		"body": "이은 칸과 바로 옆 칸이 밝아져요.\n어두운 칸은 아직 이을 수 없어요.\n잠든 달맞이꽃 쪽으로 빛을 넓히세요.\n꽃이 모두 피면 클리어예요.",
		"tiles": [{"t": "arrow", "c": 1}, {"t": "arrow", "c": 1}, {"t": "arrow", "c": 1, "night": true}],
	},
	"seeds": {
		"title": "씨앗 지키기",
		"body": "씨앗 바로 옆 칸을 이으면 자라요.\n여러 칸으로 감싸면 더 빨리 자라요.\n씨앗 칸을 이으면 처음부터 다시 자라요.\n씨앗이 모두 꽃이 되면 클리어예요.",
		"tiles": [{"t": "arrow", "c": 1}, {"t": "arrow", "c": 1}, {"t": "arrow", "c": 0, "seed": true}],
	},
	"dream": {
		"title": "꿈의 정원",
		"body": "나비는 지나가고, 씨앗은 옆을 이어요.\n빛을 넓혀 달맞이꽃을 깨우세요.\n한 길로 여러 목표를 이룰 수 있어요.\n셋을 모두 끝내면 클리어예요.",
		"tiles": [{"t": "arrow", "c": 0, "bf": true}, {"t": "arrow", "c": 1, "seed": true}, {"t": "arrow", "c": 1, "night": true}],
	},
	"rake": {
		"title": "갈퀴",
		"body": "갈퀴를 이으면 가로줄과 세로줄이 모두 사라져요.\n줄 위의 다른 특별한 칸은 터지지 않고 사라지기만 해요.",
		"tiles": [{"t": "rake"}],
	},
	"color_change": {
		"title": "색 변환",
		"body": "색 변환 칸을 이으면\n위, 아래, 왼쪽, 오른쪽의 일반 칸이\n다음 색으로 바뀌어요.",
		"tiles": [{"t": "color_change"}],
	},
}

## Pages of the "게임 방법" screen: {title, body, tiles}. The last page is the info page (built separately).
const PAGES := [
	{"title": "이어서 터뜨려요", "body": "같은 색, 같은 모양 칸을 3칸 이상 이어요.\n붙은 칸만 이을 수 있고,\n손가락을 떼면 사라져요.\n되돌아가면 한 칸이 취소돼요.",
		"tiles": [{"t": "arrow", "c": 0}, {"t": "arrow", "c": 0}, {"t": "arrow", "c": 0}]},
	{"title": "블룸과 콤보", "body": "5칸 이상은 블룸, 8칸 이상은 풀 블룸!\n4칸 이상을 계속 이으면 콤보가 쌓여\n점수 배율이 올라가요.\n3칸만 이으면 콤보가 끊겨요.",
		"tiles": [{"t": "arrow", "c": 3}, {"t": "arrow", "c": 3}, {"t": "arrow", "c": 3}, {"t": "arrow", "c": 3}, {"t": "arrow", "c": 3}]},
	{"title": "특별한 칸", "body": "폭탄은 주변을 터뜨리고, 무지개는 같은 색을 모두 지워요.\n갈퀴는 가로줄과 세로줄을 쓸어요.\n점프는 한 칸 건너뛰고, 우물은 지나가면 주변 얼음을 녹여요.\n얼음은 두 번, 가시는 지나갈 수 없어요.",
		"tiles": [{"t": "bomb"}, {"t": "rainbow"}, {"t": "rake"}, {"t": "jump"}, {"t": "portal", "c": 0}]},
	{"title": "별 받기", "body": "클리어하면 별 1개!\n보너스 모양을 만들면 별 1개 더.\n이동을 넉넉히 남기면 마지막 별이에요.\n판마다 필요한 남은 이동 수가 달라요.",
		"tiles": []},
	{"title": "시간 제한 판", "body": "시작 버튼에 시계 표시가 있는 판은\n제한 시간 안에 끝내야 해요.\n15판부터 5판마다 나와요.\n시간이 다 되면 실패예요.",
		"tiles": [{"t": "clock"}]},
	{"title": "정원 가꾸기", "body": "클리어하면 씨앗을 받아요.\n정원에서 빈 화단을 눌러 심으면 5분 뒤 자라요.\n같은 꽃 3개를 합치면 더 큰 꽃이 돼요.",
		"tiles": []},
	{"title": "광고는 선택이에요", "body": "광고는 TV 표시가 있는 버튼을 눌렀을 때만 나와요.\n보지 않아도 게임은 끝까지 할 수 있어요.\n끝까지 보면 보상을 받아요.",
		"tiles": []},
]


static func tip(id: String) -> Dictionary:
	return localized(TIPS.get(id, {}))


## Copy of a {title, body, tiles} entry with title/body translated for the current language.
static func localized(entry: Dictionary) -> Dictionary:
	if entry.is_empty():
		return entry
	var d := entry.duplicate()
	d["title"] = Loc.t(str(entry.get("title", "")))
	d["body"] = Loc.t(str(entry.get("body", "")))
	return d


static func page(i: int) -> Dictionary:
	return localized(PAGES[i])


static func make_tile(spec: Dictionary) -> Tile:
	var t: Tile
	match str(spec.get("t", "arrow")):
		"rake":
			t = Tile.of(Tile.Type.RAKE)
		"bomb":
			t = Tile.of(Tile.Type.BOMB)
		"rainbow":
			t = Tile.of(Tile.Type.RAINBOW)
		"jump":
			t = Tile.of(Tile.Type.JUMP)
		"color_change":
			t = Tile.of(Tile.Type.COLOR_CHANGE)
		"portal":
			t = Tile.portal(int(spec.get("c", 0)))
		_:
			t = Tile.arrow(int(spec.get("c", 0)))
	match str(spec.get("ob", "")):
		"ice":
			t.obstacle = Tile.Obstacle.ICE
			t.durability = 1
		"thorn":
			t.obstacle = Tile.Obstacle.THORN
	return t
