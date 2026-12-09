class_name GameAudio
extends Node
## Plays Synth sounds with a small voice pool (no stacking storms) and handles haptics.
## Sound plays only after a user touch, which satisfies mobile autoplay policies.

const VOICES := 6

var sound_on := true
var vibration_on := true
var volume := 0.8
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_play := {}


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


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
