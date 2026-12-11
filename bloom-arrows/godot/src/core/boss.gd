class_name Boss
extends RefCounted
## Every 10th stage is a boss stage: a short intro line, a warmer tint, and a longer celebration on a clear.

static func is_boss(stage_id: int) -> bool:
	return stage_id > 0 and stage_id % 10 == 0
