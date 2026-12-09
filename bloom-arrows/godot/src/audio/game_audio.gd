class_name GameAudio
extends Node
## Plays Synth sounds with a small voice pool (no stacking storms) and handles haptics.
## Sound plays only after a user touch, which satisfies mobile autoplay policies.

const VOICES := 6

var sound_on := true
var vibration_on := true
var volume := 0.8
var music_on := true
var music_volume := 1.0
var _music: AudioStreamPlayer
var _music_name := ""
var _ducked := false
var _tasks: Array[int] = []
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_play := {}


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play_music(requested: String) -> void:
	var name := Music.resolve(requested)
	_music_name = requested
	if _music == null:
		_music = AudioStreamPlayer.new()
		add_child(_music)
	if not music_on:
		_music.stop()
		return
	if not Music.is_ready(name):
		# Render on a worker thread (takes seconds on phones); start playing once finished.
		_tasks.append(WorkerThreadPool.add_task(func():
			Music.get_track(name)
			if is_instance_valid(self):
				_on_track_ready.call_deferred(name)))
		return
	var stream := Music.get_stream(name)
	if _music.stream != stream or not _music.playing:
		_music.stop()
		_music.stream = stream
		_music.play()
	_apply_music_volume()


## Never let the engine shut down while a render thread is still running (caused heap corruption at exit).
func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


func _on_track_ready(name: String) -> void:
	if name == _music_name:
		play_music(name)


func set_music_on(on: bool) -> void:
	music_on = on
	if _music_name != "":
		play_music(_music_name)


func duck(on: bool) -> void:
	_ducked = on
	_apply_music_volume()


func _apply_music_volume() -> void:
	if _music != null:
		_music.volume_db = linear_to_db(music_volume * Music.gain_for(Music.resolve(_music_name)) * (0.4 if _ducked else 1.0))


func play(name: String) -> void:
	_play_stream(Synth.get_sfx(name), name)


func play_step(index: int) -> void:
	_play_stream(Synth.step(index), "step")


func _play_stream(s: AudioStream, key: String) -> void:
	if not sound_on:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(key, -1000)) < 30:  # de-duplicate same sound within 30 ms
		return
	_last_play[key] = now
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = s
	p.volume_db = linear_to_db(volume)
	p.play()


func haptic(ms: int = 15) -> void:
	if vibration_on and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
