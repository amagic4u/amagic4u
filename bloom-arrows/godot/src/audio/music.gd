class_name Music
extends RefCounted
## Original BGM loops composed and synthesised in code (no audio files, no third-party licences).
## Tracks: "garden" (in-game, brisk and bright) and "calm" (menus/results, slow and soft).

const RATE := 16000
static var _cache: Dictionary = {}
static var _mutex := Mutex.new()
static var _rng := RandomNumberGenerator.new()
const PENT := [0, 2, 4, 7, 9]

# name -> {bpm, roots(MIDI per bar), minor(bool per bar), melody(8 slots per bar, pentatonic degree or -1), melody_base, pad_vol, mel_vol}
const TRACKS := {
	"garden": {
		"bpm": 104.0,
		"roots": [50, 47, 43, 45, 50, 47, 43, 45],
		"minor": [false, true, false, false, false, true, false, false],
		"melody": [[2, -1, 1, 0, 1, -1, 2, -1], [3, -1, 2, 1, 2, -1, 0, -1], [4, -1, 3, 2, 3, -1, 2, -1], [2, -1, 3, 2, 1, -1, 0, -1],
			[2, -1, 1, 0, 1, -1, 2, 3], [4, -1, 3, 2, 3, -1, 4, -1], [5, -1, 4, 3, 4, -1, 2, -1], [3, -1, 2, 1, 0, -1, -1, -1]],
		"melody_base": 69, "pad_vol": 0.10, "mel_vol": 0.22, "bass_vol": 0.20, "tick": true,
	},
	"calm": {
		"bpm": 72.0,
		"roots": [47, 43, 50, 45, 47, 43, 50, 45],
		"minor": [true, false, false, false, true, false, false, false],
		"melody": [[4, -1, -1, -1, 2, -1, -1, -1], [3, -1, -1, -1, 1, -1, -1, -1], [2, -1, -1, 3, 4, -1, -1, -1], [2, -1, -1, -1, 0, -1, -1, -1],
			[4, -1, -1, -1, 3, -1, 2, -1], [3, -1, -1, -1, 1, -1, -1, -1], [2, -1, 3, -1, 4, -1, -1, -1], [5, -1, -1, -1, -1, -1, -1, -1]],
		"melody_base": 71, "pad_vol": 0.16, "mel_vol": 0.16, "bass_vol": 0.14, "tick": false,
	},
}


# Imported/licensed-by-user music files. Loop points come from tools/prepare_music.py.
const FILE_TRACKS := {
	# Pre-decoded WAV (imported as QOA) with sample-exact loop points: no Ogg seek/decode at the loop restart.
	"marbles": {"path": "res://assets/audio/bgm_marbles.wav", "loop_offset": 10.385, "length_frames": 1126453},
	"sunbeams": {"path": "res://assets/audio/bgm_sunbeams.wav", "loop_offset": 2.5, "length_frames": 1874250},   # 96 BPM, 16-bar loop
	"trellis": {"path": "res://assets/audio/bgm_trellis.wav", "loop_offset": 17.376, "length_frames": 2074953},   # 97 BPM, 7-bar intro + 12-bar loop
}
# Per-track playback gain (linear) so every track sits at about -21 LUFS in game; SFX stay on top.
const TRACK_GAIN := {"marbles": 0.71, "sunbeams": 0.71, "trellis": 0.71, "garden": 0.51, "calm": 0.40}


## "garden" (in-game) prefers the imported file when it is present, otherwise falls back to the synth track.
static func resolve(name: String) -> String:
	if name == "garden" and ResourceLoader.exists(FILE_TRACKS["marbles"]["path"]):
		return "marbles"
	if name == "calm" and ResourceLoader.exists(FILE_TRACKS["trellis"]["path"]):
		return "trellis"   # home, garden and result screens
	if name == "calm" and ResourceLoader.exists(FILE_TRACKS["sunbeams"]["path"]):
		return "sunbeams"
	return name


static func gain_for(name: String) -> float:
	return TRACK_GAIN.get(name, 0.5)


static func get_stream(name: String) -> AudioStream:
	if FILE_TRACKS.has(name):
		var s := load(FILE_TRACKS[name]["path"]) as AudioStreamWAV
		if s != null:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = roundi(float(FILE_TRACKS[name]["loop_offset"]) * float(s.mix_rate))
			s.loop_end = int(FILE_TRACKS[name]["length_frames"])
			return s
		return get_track("garden")
	return get_track(name)


static func get_track(name: String) -> AudioStreamWAV:
	_mutex.lock()
	var have: bool = _cache.has(name)
	_mutex.unlock()
	if not have:
		var w := _render(TRACKS[name])
		_mutex.lock()
		_cache[name] = w
		_mutex.unlock()
	_mutex.lock()
	var out: AudioStreamWAV = _cache[name]
	_mutex.unlock()
	return out


static func is_ready(name: String) -> bool:
	if FILE_TRACKS.has(name):
		return true
	_mutex.lock()
	var r: bool = _cache.has(name)
	_mutex.unlock()
	return r


static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


static func _add(buf: PackedFloat32Array, start: float, dur: float, freq: float, vol: float, kind: String) -> void:
	var n := buf.size()
	var s0 := int(start * RATE)
	var cnt := int(dur * RATE)
	for i in cnt:
		var t := float(i) / RATE
		var v := 0.0
		var env := 0.0
		match kind:
			"pluck":
				v = sin(TAU * freq * t) + 0.28 * sin(TAU * freq * 2.0 * t) + 0.1 * sin(TAU * freq * 3.0 * t)
				env = minf(1.0, t / 0.006) * exp(-t * 4.5)
			"pad":
				v = sin(TAU * freq * t) + 0.5 * sin(TAU * freq * 1.004 * t)
				env = smoothstep(0.0, 0.25, t) * smoothstep(dur, dur - 0.35, t)
			"bass":
				v = sin(TAU * freq * t) + 0.2 * sin(TAU * freq * 2.0 * t)
				env = minf(1.0, t / 0.01) * exp(-t * 2.2)
			_:
				v = _rng.randf() * 2.0 - 1.0
				env = exp(-t * 70.0)
		buf[(s0 + i) % n] += v * env * vol


static func _render(tr: Dictionary) -> AudioStreamWAV:
	_rng.seed = 7
	var beat := 60.0 / float(tr["bpm"])
	var bars := 8
	var total := beat * 4.0 * bars
	var n := int(total * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var roots: Array = tr["roots"]
	var minor: Array = tr["minor"]
	var mel: Array = tr["melody"]
	for b in bars:
		var t0 := b * beat * 4.0
		var root: int = roots[b]
		var third := 3 if minor[b] else 4
		_add(buf, t0, beat * 4.0, _hz(root), tr["bass_vol"], "bass")
		_add(buf, t0 + beat * 2.0, beat * 2.0, _hz(root + 7), tr["bass_vol"] * 0.6, "bass")
		for off in [12, 12 + third, 12 + 7]:
			_add(buf, t0, beat * 4.0, _hz(root + off), tr["pad_vol"], "pad")
		for k in 8:
			var d: int = mel[b][k]
			if d >= 0:
				var semis: int = PENT[d % 5] + 12 * (d / 5)
				_add(buf, t0 + k * beat * 0.5, beat * 1.2, _hz(float(tr["melody_base"] + semis)), tr["mel_vol"], "pluck")
			if tr["tick"] and k % 2 == 1:
				_add(buf, t0 + k * beat * 0.5, 0.05, 0.0, 0.035, "tick")
	var peak := 0.001
	for i in n:
		peak = maxf(peak, absf(buf[i]))
	var data := PackedByteArray()
	data.resize(n * 2)
	var gain := 0.8 / peak
	for i in n:
		var s := int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w
