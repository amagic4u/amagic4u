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


## Shows the ad. `on_reward` runs only if the player earned it. `record` is false when the reward code records it itself.
func request(placement: int, attempt_id: String, on_reward: Callable, record: bool = true) -> void:
	if not can_offer(placement, attempt_id):
		return
	provider.show_ad(placement, func(rewarded: bool) -> void:
		if not rewarded:
			return
		if record:
			meta.ad_policy.record_watched(placement, attempt_id)
		on_reward.call()
		meta.save())
