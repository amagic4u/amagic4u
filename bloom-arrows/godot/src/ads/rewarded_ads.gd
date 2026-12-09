class_name RewardedAds
extends RefCounted
## Rewarded-ad provider interface. The game only talks to this class, so the real ad SDK (AdMob plugin) is a drop-in
## subclass: override is_ready() and show_ad(). This base class means "no ads available": no ad button is ever shown.

## True when an ad for this placement is loaded and can be shown right now.
func is_ready(_placement: int) -> bool:
	return false


## Shows an ad. `on_done.call(rewarded: bool)` must be called exactly once: true only if the player earned the reward.
func show_ad(_placement: int, on_done: Callable) -> void:
	on_done.call(false)
