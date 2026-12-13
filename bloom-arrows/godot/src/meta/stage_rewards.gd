class_name StageRewards
extends RefCounted
## What a cleared stage pays. Early stages give extra seeds so the first flower arrives within 5 stages.

const TUTORIAL_STAGES := 5
const REPLAY_FACTOR := 0.4   # replays of an already cleared stage pay less [추정]


## Returns {coins, seeds}. `double` is the rewarded-ad "x2" (applied by the caller only after the ad finished).
static func for_clear(stage_id: int, score: int, first_clear: bool, double: bool = false) -> Dictionary:
	var coins := 20 + mini(stage_id, 100) * 2 + score / 50 + clampi(stage_id - 100, 0, 300) / 5   # endless stages keep paying a little more (max +60)
	var seeds := 2 if stage_id <= TUTORIAL_STAGES else 1
	if first_clear and EndlessLevels.is_milestone(stage_id):   # every 25th endless stage: milestone bonus
		coins += 150
		seeds += 1
	if not first_clear:
		coins = int(round(coins * REPLAY_FACTOR))
		seeds = 1 if stage_id <= TUTORIAL_STAGES else 0
	if double:
		coins *= 2
		seeds *= 2
	return {"coins": coins, "seeds": seeds}
