class_name BloomFx
extends RefCounted
## Timing and shapes of the garden's bloom effects (merge, planting, ripening). Pure functions so they can be tested;
## the garden screen owns the animation state and draws it. All numbers are feel values [estimate], tune on a phone.

const SUCK := 0.25        # merged flowers fly into the result slot
const BLOOM := 0.5        # the result flower pops open
const MERGE_TOTAL := SUCK + BLOOM
const PLANT_TOTAL := 0.4
const MATURE_TOTAL := 0.4
const POP_TOTAL := 0.25   # reduced effects: only a scale pop
const MIN_PETALS := 8
const MAX_PETALS := 24
const GOLD_LEVEL := 6


## Flower scale over a normalized time 0..1: starts small, overshoots, settles at 1.
static func scale_at(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	if k < 0.6:
		return lerpf(0.4, 1.15, 1.0 - pow(1.0 - k / 0.6, 2.0))
	return lerpf(1.15, 1.0, (k - 0.6) / 0.4)


## Sprout pop: 0 -> 1.1 -> 1.0.
static func plant_scale(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	if k < 0.6:
		return lerpf(0.0, 1.1, 1.0 - pow(1.0 - k / 0.6, 2.0))
	return lerpf(1.1, 1.0, (k - 0.6) / 0.4)


## A merged flower's position while it flies to the result slot (eased in) and how big it still is.
static func suck_pos(from: Vector2, to: Vector2, k: float) -> Vector2:
	var e := clampf(k, 0.0, 1.0)
	return from.lerp(to, e * e)


static func suck_scale(k: float) -> float:
	return clampf(1.0 - k * 0.75, 0.25, 1.0)


## Petals thrown by the bloom: more for higher levels, within the particle budget.
static func burst_count(level: int) -> int:
	return clampi(MIN_PETALS + (level - 1) * 2, MIN_PETALS, MAX_PETALS)


## Gold ring and sparkles: a high level, a variant or a new flower-book entry.
static func is_gold(level: int, variant: int, new_book: bool) -> bool:
	return level >= GOLD_LEVEL or variant > 0 or new_book


static func petal_color(level: int) -> Color:
	return FlowerArt.PETAL_COLORS[(clampi(level, 1, 10) - 1) % FlowerArt.PETAL_COLORS.size()]


## Duration of an animation kind in seconds (reduced effects shorten everything to a scale pop).
static func duration(kind: String, reduced: bool) -> float:
	if reduced:
		return POP_TOTAL
	match kind:
		"bloom":
			return BLOOM
		"plant":
			return PLANT_TOTAL
		_:
			return MATURE_TOTAL


## The size multiplier of a slot's flower at animation time `t` (seconds). Negative t = still waiting for the flowers to arrive.
static func slot_scale(kind: String, t: float, reduced: bool) -> float:
	if t < 0.0:
		return 0.0
	var k := t / duration(kind, reduced)
	if reduced:
		return scale_at(k)
	match kind:
		"bloom":
			return scale_at(k)
		"plant":
			return plant_scale(k)
		_:
			return 1.0
