class_name OfflineReward
extends RefCounted
## Local replacement for the server-side offline reward: 720 min cap, clock rewind => 0.

const CAP_MINUTES := 720
const MIN_MINUTES := 5
const SEEDS_PER_HOUR := 2  # [추정]


## Times are unix seconds (UTC). Returns {elapsed_minutes, capped, clock_rewound, seeds}.
static func calculate(last_logout_unix: float, now_unix: float) -> Dictionary:
	if now_unix < last_logout_unix:
		return {"elapsed_minutes": 0, "capped": false, "clock_rewound": true, "seeds": 0}
	var raw := (now_unix - last_logout_unix) / 60.0
	var capped := raw > CAP_MINUTES
	var minutes := int(minf(raw, CAP_MINUTES))
	if minutes < MIN_MINUTES:
		return {"elapsed_minutes": minutes, "capped": false, "clock_rewound": false, "seeds": 0}
	return {"elapsed_minutes": minutes, "capped": capped, "clock_rewound": false, "seeds": minutes * SEEDS_PER_HOUR / 60}
