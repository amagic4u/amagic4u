extends Control
## Temporary shell: plays stages in order. Progress is saved by the meta layer (step 5).

const LAST_STAGE := 40

var audio := GameAudio.new()
var stage_id := 1
var _screen: GameScreen


func _ready() -> void:
	add_child(audio)
	_load_stage(stage_id)


func _load_stage(id: int) -> void:
	if _screen != null:
		_screen.queue_free()
	var res := LevelLoader.load_stage(id)
	if not res["ok"]:
		push_error("level %d: %s" % [id, res["error"]])
		return
	_screen = GameScreen.new()
	add_child(_screen)
	_screen.start(res["level"], audio)
	_screen.finished.connect(_on_finished)
	_screen.quit_requested.connect(func(): _load_stage(stage_id))


func _on_finished(cleared: bool, _id: int, _score: int, _collected: int) -> void:
	if cleared:
		stage_id = mini(stage_id + 1, LAST_STAGE)
	_load_stage(stage_id)
