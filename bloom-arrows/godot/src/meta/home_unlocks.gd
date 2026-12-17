class_name HomeUnlocks
extends RefCounted
## The first minutes show only what a new player needs: the start card and the garden (their first seed comes after
## stage 1). Missions, attendance and the weekly challenge open as stages are cleared; a locked button stays visible
## but dimmed and says when it opens, so it works as a goal.

const NEEDS := {"garden": 1, "attendance": 2, "missions": 3, "challenge": 8}


static func need(key: String) -> int:
	return int(NEEDS.get(key, 0))


static func is_open(key: String, cleared: int) -> bool:
	return cleared >= need(key)
