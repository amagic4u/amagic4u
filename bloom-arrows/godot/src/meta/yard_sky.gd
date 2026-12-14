class_name YardSky
extends RefCounted
## Season / time-of-day rules for the yard's full view. Pure functions: the device clock picks the defaults,
## the player can cycle them by hand (see YardScreen). No weather data is used, it is only a seasonal mood.

enum Season { SPRING, SUMMER, AUTUMN, WINTER }
enum Phase { DAY, DUSK, NIGHT }

const SEASON_NAMES := ["봄", "여름", "가을", "겨울"]
const MAX_FALL := 60
const MAX_BUTTERFLY := 6
const MAX_FIREFLY := 24
const MAX_BIRD := 3


static func season_of(month: int) -> int:
	if month == 12 or month <= 2:
		return Season.WINTER
	if month <= 5:
		return Season.SPRING
	if month <= 8:
		return Season.SUMMER
	return Season.AUTUMN


## 6-16 day, 17-18 dusk, 5 dawn (looks like dusk), everything else night.
static func phase_of(hour: int) -> int:
	if hour >= 6 and hour < 17:
		return Phase.DAY
	if hour >= 17 and hour < 19:
		return Phase.DUSK
	if hour == 5:
		return Phase.DUSK
	return Phase.NIGHT


## The season the painted background itself shows. The default garden is green (spring); each bought background
## names its own season, and the night one is a summer night.
static func season_for_plot(plot_id: String) -> int:
	match plot_id:
		"bg_day": return Season.SUMMER
		"bg_night": return Season.SUMMER
		"bg_gold", "bg_autumn": return Season.AUTUMN
		"bg_winter": return Season.WINTER
	return Season.SPRING   # bg_default, bg_spring


## The painted night background is always night when opened; the others follow the clock.
static func phase_for_plot(plot_id: String, clock_phase: int) -> int:
	return Phase.NIGHT if plot_id == "bg_night" else clock_phase


## Where the drawn moon hangs (share of width, share of height): in the open sky of each backdrop, high up and clear of the
## trees and the arch, so it never sits in front of the scenery. (The night backdrop paints its own moon.)
static func moon_pos(plot_id: String) -> Vector2:
	match plot_id:
		"bg_spring": return Vector2(0.6, 0.03)
		"bg_autumn": return Vector2(0.66, 0.028)
		"bg_winter": return Vector2(0.62, 0.03)
		"bg_default": return Vector2(0.6, 0.075)
	return Vector2(0.5, 0.03)   # bg_day, bg_gold


## Whether the moon shows at night depends on the backdrop: it is shown where the sky is open and the night one paints its
## own; the leafy default and the sunset-coloured gold / autumn skies have no moon.
const MOON_BACKDROPS := ["bg_night", "bg_spring", "bg_winter"]   # bg_day is painted with a sun-lit sky from the upper left: a moon there fights its light


static func moon_shown(plot_id: String) -> bool:
	return MOON_BACKDROPS.has(plot_id)


## Light sources painted into a backdrop (share of width, share of height). At night they glow like the lanterns of the yard.
const BACKDROP_LIGHTS := {"bg_night": [Vector2(0.59, 0.188), Vector2(0.926, 0.188)]}   # the two lanterns on the arch


## The open patch of sky of each backdrop (share of the screen: x0, y0, width, height), where stars may twinkle. Stars are
## only drawn there, never over the trees, the arch or the fence.
static func sky_rect(plot_id: String) -> Rect2:
	match plot_id:
		"bg_default", "bg_gold", "bg_autumn": return Rect2()   # leaves or a sunset sky: no stars
		"bg_spring": return Rect2(0.45, 0.01, 0.5, 0.1)
		"bg_winter": return Rect2(0.3, 0.01, 0.65, 0.09)
		"bg_night": return Rect2(0.3, 0.01, 0.65, 0.09)
	return Rect2(0.2, 0.01, 0.75, 0.09)   # bg_day


static func season_name(season: int) -> String:
	return SEASON_NAMES[clampi(season, 0, 3)]


## How many of each thing to show. `reduced` (screen effects reduced) shows a third of everything, standing still.
static func counts(season: int, phase: int, reduced: bool) -> Dictionary:
	var fall := 0
	var butterfly := 0
	var firefly := 0
	var bird := 0
	var night := phase == Phase.NIGHT
	match season:
		Season.SPRING:
			fall = 8 if night else 14
			butterfly = 0 if night else (1 if phase == Phase.DUSK else 3)
			firefly = 10 if night else 0
			bird = 0 if night else 3
		Season.SUMMER:
			fall = 40 if phase == Phase.DAY else 0   # the rainy season (jangma) streaks, see rain_phase()
			butterfly = 0 if night else (2 if phase == Phase.DUSK else 4)
			firefly = 14 if night else 0
			bird = 0 if night else 3
		Season.AUTUMN:
			fall = 8 if night else 14
			butterfly = 0 if night else (1 if phase == Phase.DUSK else 2)   # red dragonflies in autumn
			firefly = 0   # no fireflies in autumn
			bird = 0 if night else 3
		_:
			fall = 30
			bird = 0 if night else (1 if phase == Phase.DUSK else 2)
	var out := {"fall": mini(fall, MAX_FALL), "butterfly": mini(butterfly, MAX_BUTTERFLY), "firefly": mini(firefly, MAX_FIREFLY), "bird": mini(bird, MAX_BIRD)}
	if reduced:
		for k in out:
			out[k] = int(out[k]) / 3
	return out


const MAX_STARS := 80
const WEATHER_CYCLE := 90.0


## Summer daytime weather loop (seconds): mostly clear, one short shower (about 10 s), then a faint rainbow while the sky
## dries, then clear again. Returns {"rain": 0-1, "bow": 0-1}.
static func rain_phase(t: float) -> Dictionary:
	var c := fposmod(t, WEATHER_CYCLE)
	var rain := 0.0
	var bow := 0.0
	if c < 40.0:
		pass
	elif c < 42.0:
		rain = (c - 40.0) / 2.0
	elif c < 48.0:
		rain = 1.0
	elif c < 50.0:
		rain = (50.0 - c) / 2.0
	elif c < 54.0:
		bow = (c - 50.0) / 4.0
	elif c < 78.0:
		bow = 1.0
	elif c < 84.0:
		bow = (84.0 - c) / 6.0
	return {"rain": rain, "bow": bow}


## How many stars the night sky shows: the cold winter air is the clearest, the humid summer night the haziest.
static func star_count(season: int) -> int:
	match season:
		Season.WINTER: return MAX_STARS
		Season.AUTUMN: return 56
		Season.SPRING: return 40
	return 28


## Brightness multiplier of the stars (0-1).
static func star_gain(season: int) -> float:
	match season:
		Season.WINTER: return 1.0
		Season.AUTUMN: return 0.85
		Season.SPRING: return 0.75
	return 0.6


## Colour wash laid over the whole scene.
static func tint(season: int, phase: int) -> Color:
	match phase:
		Phase.NIGHT:
			return Color(0.08, 0.12, 0.34, 0.54) if season == Season.WINTER else Color(0.06, 0.1, 0.3, 0.5)
		Phase.DUSK:
			return Color(1.0, 0.68, 0.52, 0.10)   # a faint rosy glow: the old orange wash turned the greens yellowish
	match season:
		Season.AUTUMN:
			return Color(1.0, 0.72, 0.45, 0.06)
		Season.WINTER:
			return Color(0.75, 0.88, 1.0, 0.14)
	return Color(1, 1, 1, 0.0)
