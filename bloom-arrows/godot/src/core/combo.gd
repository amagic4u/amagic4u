class_name Combo
extends RefCounted
## Combo grows with paths >= COMBO_MIN_LENGTH; a minimal path resets it. Rejected paths never touch it.

enum Tier { NONE, BLOOM, FULL_BLOOM }

const COMBO_MIN_LENGTH := 4
const BLOOM_LENGTH := 5
const FULL_BLOOM_LENGTH := 8
const MAX_STEPS_FOR_MULTIPLIER := 10

var combo: int = 0


static func tier_for(path_length: int) -> int:
	if path_length >= FULL_BLOOM_LENGTH:
		return Tier.FULL_BLOOM
	if path_length >= BLOOM_LENGTH:
		return Tier.BLOOM
	return Tier.NONE


## 1.0 at combo 0, +0.1 per step, capped at 2.0 [추정].
static func multiplier_for(c: int) -> float:
	return 1.0 + 0.1 * minf(maxf(c, 0), MAX_STEPS_FOR_MULTIPLIER)


## Returns the multiplier to apply to THIS path (after counting it).
func register_success(path_length: int) -> float:
	if path_length >= COMBO_MIN_LENGTH:
		combo += 1
	else:
		combo = 0
	return multiplier_for(combo)


func reset() -> void:
	combo = 0
