class_name MockRewardedAds
extends RewardedAds
## Development stand-in for the real ad SDK: shows a clearly labelled fake ad screen with a countdown.
## Closing it early gives NO reward, finishing it does. Replace with the SDK provider for release builds.

var host: Control            # node that receives the overlay (Main)
var seconds := 3             # fake ad length; tests use 0 for an instant result
var available := true
var _open := false


func _init(p_host: Control = null, p_seconds: int = 3) -> void:
	host = p_host
	seconds = p_seconds


func is_ready(_placement: int) -> bool:
	return available


func is_settling() -> bool:
	return _open


func show_ad(_placement: int, on_done: Callable) -> void:
	if host == null or seconds <= 0:
		on_done.call(host == null or seconds <= 0)
		return
	var layer := Control.new()
	layer.z_index = 100
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var card := VBoxContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-260, -150)
	card.custom_minimum_size = Vector2(520, 300)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 18)
	layer.add_child(card)
	var title := UIKit.label(Loc.t("테스트 광고"), 44, Palette.PAPER)
	title.custom_minimum_size = Vector2(520, 70)
	card.add_child(title)
	var note := UIKit.label(Loc.t("실제 출시 빌드에서는 광고 SDK 화면으로 바뀝니다"), 24, Color(1, 1, 1, 0.7))
	note.custom_minimum_size = Vector2(520, 40)
	card.add_child(note)
	var count := UIKit.label(str(seconds), 80, Palette.PAPER)
	count.custom_minimum_size = Vector2(520, 110)
	card.add_child(count)
	var close := UIKit.button(Loc.t("닫기 (보상 없음)"), Vector2(360, 84), Palette.PAPER, Palette.INK, 28)
	close.custom_minimum_size = Vector2(360, 84)
	card.add_child(close)
	host.add_child(layer)
	_open = true
	layer.tree_exited.connect(func(): _open = false)
	var state := {"left": seconds, "done": false}
	var finish := func(ok: bool) -> void:
		if state["done"]:
			return
		state["done"] = true
		_open = false
		layer.queue_free()
		on_done.call(ok)
	close.pressed.connect(func(): finish.call(state["left"] <= 0))
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.one_shot = false
	layer.add_child(timer)
	timer.timeout.connect(func() -> void:
		if state["done"]:
			return
		state["left"] -= 1
		count.text = str(maxi(state["left"], 0))
		if state["left"] <= 0:
			timer.stop()
			title.text = Loc.t("보상 준비 완료")
			close.text = Loc.t("보상 받기"))
	timer.start()
