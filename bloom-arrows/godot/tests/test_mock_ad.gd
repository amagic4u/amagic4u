extends TestCase
## Mock ad: countdown reaches 0 (no recursive-lambda freeze), reward only when finished.


func _run(close_after_ticks: int) -> Array:
	var host := Control.new()
	TestCase.tree.root.add_child(host)
	var ads := MockRewardedAds.new(host, 3)
	var result := []
	ads.show_ad(0, func(ok: bool) -> void: result.append(ok))
	var layer: Node = host.get_child(0)
	var timer: Timer = null
	var close: Button = null
	for n in layer.find_children("*", "Timer", true, false):
		timer = n
	for n in layer.find_children("*", "Button", true, false):
		close = n
	for i in close_after_ticks:
		timer.timeout.emit()
	var text := close.text
	close.pressed.emit()
	host.queue_free()
	return [result.duplicate(), text]


func test_full_countdown_rewards() -> void:
	var r := _run(3)
	check(r[0] == [true], "finished ad gives reward")
	check(r[1] == "보상 받기", "button switches to claim label")


func test_early_close_no_reward() -> void:
	var r := _run(2)
	check(r[0] == [false], "early close gives no reward")
	check(r[1] != "보상 받기", "label still says no reward")
