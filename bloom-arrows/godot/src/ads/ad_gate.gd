class_name AdGate
extends RefCounted
## One place that decides "may we offer an ad here?" (AdPolicy limits + provider ready) and
## "an ad was watched" (reward callback + policy bookkeeping). Screens never touch AdPolicy or the provider directly.

var meta: MetaService
var provider: RewardedAds


func _init(p_meta: MetaService, p_provider: RewardedAds) -> void:
	meta = p_meta
	provider = p_provider


func can_offer(placement: int, attempt_id: String = "") -> bool:
	if provider == null or not provider.is_ready(placement):
		return false
	return bool(meta.ad_policy.can_offer(placement, meta.profile.highest_cleared, attempt_id)["allowed"])


## True while the back key has to wait for an ad (see RewardedAds.is_settling).
func settling() -> bool:
	return provider != null and provider.is_settling()


## Button state for `placement` (AdPolicy.Status): the provider must also be ready before a READY button is shown.
func status(placement: int) -> Dictionary:
	var st: Dictionary = meta.ad_policy.status(placement, meta.profile.highest_cleared)
	if int(st["state"]) == AdPolicy.Status.READY and (provider == null or not provider.is_ready(placement)):
		return {"state": AdPolicy.Status.HIDDEN, "left": 0.0}
	return st


## Who a callback belongs to, noted while that screen is certainly alive. A lambda keeps a bare pointer to its screen: once
## the screen is freed even `is_valid()` reads freed memory, so the id is the only safe thing to ask afterwards.
static func owner_of(cb: Callable) -> int:
	return cb.get_object_id() if not cb.is_null() else 0


static func owner_alive(id: int) -> bool:
	return id == 0 or is_instance_id_valid(id)


## Shows the ad. `on_reward` runs only if the player earned it. `record` is false when the reward code records it itself.
func request(placement: int, attempt_id: String, on_reward: Callable, record: bool = true, on_fail: Callable = Callable()) -> void:
	if not can_offer(placement, attempt_id):
		return
	var reward_owner := owner_of(on_reward)
	var fail_owner := owner_of(on_fail)
	provider.show_ad(placement, func(rewarded: bool) -> void:
		if not rewarded:
			if not on_fail.is_null() and owner_alive(fail_owner):
				on_fail.call()
			return
		meta.record_ad_view(placement)
		if record:
			meta.ad_policy.record_watched(placement, attempt_id)
		if owner_alive(reward_owner):   # the screen that asked may be gone
			on_reward.call()
		meta.save())
