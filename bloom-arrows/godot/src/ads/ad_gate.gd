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


## Button state for `placement` (AdPolicy.Status): the provider must also be ready before a READY button is shown.
func status(placement: int) -> Dictionary:
	var st: Dictionary = meta.ad_policy.status(placement, meta.profile.highest_cleared)
	if int(st["state"]) == AdPolicy.Status.READY and (provider == null or not provider.is_ready(placement)):
		return {"state": AdPolicy.Status.HIDDEN, "left": 0.0}
	return st


## Shows the ad. `on_reward` runs only if the player earned it. `record` is false when the reward code records it itself.
func request(placement: int, attempt_id: String, on_reward: Callable, record: bool = true, on_fail: Callable = Callable()) -> void:
	if not can_offer(placement, attempt_id):
		return
	provider.show_ad(placement, func(rewarded: bool) -> void:
		if not rewarded:
			if on_fail.is_valid():
				on_fail.call()
			return
		meta.record_ad_view(placement)
		if record:
			meta.ad_policy.record_watched(placement, attempt_id)
		on_reward.call()
		meta.save())
