class_name TimeLimit
extends RefCounted
## Time-limited stages: every 5th stage from FIRST_STAGE. The move limit stays; whichever runs out first ends the attempt.
## All numbers are guesses [추정]: tune with phone playtests (the bot knows nothing about time).

const FIRST_STAGE := 15
const EVERY := 5
const MIN_SECONDS := 60
const MAX_SECONDS := 150
const SECONDS_PER_MOVE := 5
const WARN_SECONDS := 15.0     # below this the clock turns red and pulses
const TICK_SECONDS := 10       # below this it ticks once per second
const REVIVE_SECONDS := 15.0   # rewarded revive after a timeout gives this much time (+ some moves)


## Seconds for a stage, 0 = no limit. `moves` is the level's move count.
static func seconds_for(stage: int, moves: int) -> int:
	if stage < FIRST_STAGE or stage % EVERY != 0:
		return 0
	return clampi(moves * SECONDS_PER_MOVE, MIN_SECONDS, MAX_SECONDS)


static func is_warning(left: float) -> bool:
	return left > 0.0 and left <= WARN_SECONDS


## "m:ss", rounding up so the display never shows 0:00 while time is left.
static func format(left: float) -> String:
	var s := maxi(0, ceili(left))
	return "%d:%02d" % [s / 60, s % 60]
