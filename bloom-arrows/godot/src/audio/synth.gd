class_name Synth
extends RefCounted
## Generates all sound effects in code (no audio files, no licences). 16-bit mono PCM.

const RATE := 22050
static var _cache: Dictionary = {}


static func tone(freq: float, dur: float, vol: float = 0.5, wave: String = "sine", slide: float = 0.0) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var f := freq * (1.0 + slide * t)
		phase += f / RATE
		var ph := fposmod(phase, 1.0)
		var v := 0.0
		match wave:
			"tri":
				v = 4.0 * absf(ph - 0.5) - 1.0
			"square":
				v = 1.0 if ph < 0.5 else -1.0
				v *= 0.5
			_:
				v = sin(TAU * ph)
		var env := minf(1.0, float(i) / (RATE * 0.004)) * pow(1.0 - t, 1.6)
		var s := int(clampf(v * env * vol, -1.0, 1.0) * 32767.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


static func _mix(parts: Array) -> AudioStreamWAV:
	# parts: [[start_sec, AudioStreamWAV]]
	var total := 0
	for p in parts:
		total = maxi(total, int(RATE * p[0]) + p[1].data.size() / 2)
	var acc := PackedFloat32Array()
	acc.resize(total)
	for p in parts:
		var off := int(RATE * p[0])
		var d: PackedByteArray = p[1].data
		for i in d.size() / 2:
			var s := d[i * 2] | (d[i * 2 + 1] << 8)
			if s >= 32768:
				s -= 65536
			acc[off + i] += s / 32768.0
	var out := PackedByteArray()
	out.resize(total * 2)
	for i in total:
		var s := int(clampf(acc[i], -1.0, 1.0) * 32767.0)
		out[i * 2] = s & 0xFF
		out[i * 2 + 1] = (s >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = out
	return w


## D-major-compatible pentatonic step sound (A4 base: A B C# E F#) to sit with the BGM, rises with path length (index 0..).
static func step(i: int) -> AudioStreamWAV:
	var k := clampi(i, 0, 11)
	var key := "step%d" % k
	if not _cache.has(key):
		var scale := [0, 2, 4, 7, 9]
		var semis: int = scale[k % 5] + 12 * (k / 5)
		_cache[key] = tone(440.0 * pow(2.0, semis / 12.0), 0.11, 0.45, "tri")
	return _cache[key]


## Step sound with a colour-specific timbre (extra cue for colour-blind players). color < 0 gives the plain step.
static func step_c(i: int, color: int) -> AudioStreamWAV:
	if color < 0:
		return step(i)
	var k := clampi(i, 0, 11)
	var c := posmod(color, 5)
	var key := "step%dc%d" % [k, c]
	if not _cache.has(key):
		var scale := [0, 2, 4, 7, 9]
		var semis: int = scale[k % 5] + 12 * (k / 5)
		var f := 440.0 * pow(2.0, semis / 12.0)
		var s: AudioStreamWAV
		match c:
			0:
				s = tone(f, 0.11, 0.45, "tri")
			1:
				s = tone(f, 0.12, 0.5, "sine")
			2:
				s = tone(f, 0.10, 0.32, "square")
			3:
				s = _mix([[0.0, tone(f, 0.14, 0.34, "sine")], [0.0, tone(f * 2.0, 0.10, 0.2, "sine")]])
			_:
				s = tone(f, 0.12, 0.42, "tri", 0.12)
		_cache[key] = s
	return _cache[key]


const WARM_SFX := ["pop", "bloom", "full_bloom", "reject", "button", "tick", "whoosh", "warn", "boom", "sweep", "crack", "star", "win", "lose"]
static var _warm_i := 0


## Number of sounds the warm-up builds: 5 colours x 12 steps x (step + removal tone) is capped by step_c's index clamp, plus effects.
static func warm_total() -> int:
	return 5 * 12 + WARM_SFX.size()


static func warm_done() -> bool:
	return _warm_i >= warm_total()


## Builds the next sound of the warm-up list (cached afterwards); returns false when everything is already built.
static func warm_next() -> bool:
	if warm_done():
		return false
	var i := _warm_i
	_warm_i += 1
	if i < 60:
		step_c(i % 12, i / 12)
	else:
		get_sfx(WARM_SFX[i - 60])
	return true


static func warm_reset() -> void:
	_warm_i = 0


## Low-passed noise burst (for boom / crack / sweep). Deterministic so the cache is stable.
static func noise(dur: float, vol: float, smooth: float = 0.5, decay: float = 2.0) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731
	var prev := 0.0
	for i in n:
		var t := float(i) / n
		prev = prev * smooth + rng.randf_range(-1.0, 1.0) * (1.0 - smooth)
		var env := minf(1.0, float(i) / (RATE * 0.003)) * pow(1.0 - t, decay)
		var s := int(clampf(prev * env * vol * 2.0, -1.0, 1.0) * 32767.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


## Combo chime: climbs the pentatonic scale one octave above the path steps, capped so it never gets shrill.
static func combo_chime(level: int) -> AudioStreamWAV:
	var k := clampi(level, 0, 9)
	var key := "combo%d" % k
	if not _cache.has(key):
		var scale := [0, 2, 4, 7, 9]
		var semis: int = scale[k % 5] + 12 * (k / 5) + 12
		var notes := [[0.0, tone(440.0 * pow(2.0, semis / 12.0), 0.22, 0.4, "sine")],
			[0.06, tone(440.0 * pow(2.0, (semis + 7) / 12.0), 0.25, 0.3, "sine")]]
		if k >= 6:   # combo 8+: a third voice makes it a chord
			notes.append([0.12, tone(440.0 * pow(2.0, (semis + 12) / 12.0), 0.3, 0.26, "sine")])
		_cache[key] = _mix(notes)
	return _cache[key]


static func get_sfx(name: String) -> AudioStreamWAV:
	if _cache.has(name):
		return _cache[name]
	var s: AudioStreamWAV
	match name:
		"pop":
			s = tone(587.33, 0.14, 0.5, "sine", 0.8)
		"bloom":
			s = _mix([[0.0, tone(587.33, 0.25, 0.4)], [0.07, tone(739.99, 0.25, 0.4)], [0.14, tone(880.0, 0.35, 0.4)]])
		"full_bloom":
			s = _mix([[0.0, tone(587.33, 0.3, 0.35)], [0.07, tone(739.99, 0.3, 0.35)], [0.14, tone(880.0, 0.3, 0.35)], [0.21, tone(1174.66, 0.5, 0.4)]])
		"reject":
			s = tone(180.0, 0.12, 0.35, "square", -0.25)
		"button":
			s = tone(660.0, 0.06, 0.35, "tri")
		"win":
			s = _mix([[0.0, tone(587.33, 0.25, 0.4)], [0.12, tone(739.99, 0.25, 0.4)], [0.24, tone(880.0, 0.25, 0.4)], [0.36, tone(1174.66, 0.6, 0.45)]])
		"star":
			s = _mix([[0.0, tone(880.0, 0.35, 0.4)], [0.05, tone(1318.51, 0.4, 0.35)], [0.1, tone(1760.0, 0.5, 0.3)]])
		"tick":
			s = tone(1046.5, 0.03, 0.3, "sine")
		"whoosh":
			s = tone(300.0, 0.18, 0.25, "sine", 1.2)
		"warn":
			s = _mix([[0.0, tone(329.63, 0.09, 0.35, "tri")], [0.12, tone(329.63, 0.09, 0.35, "tri")]])
		"lose":
			s = _mix([[0.0, tone(440.0, 0.3, 0.35, "tri")], [0.18, tone(369.99, 0.5, 0.35, "tri")]])
		"boom":
			s = _mix([[0.0, tone(110.0, 0.35, 0.55, "sine", -0.6)], [0.0, noise(0.30, 0.5, 0.8, 2.4)]])
		"sweep":
			s = _mix([[0.0, tone(520.0, 0.34, 0.28, "sine", 1.6)], [0.05, tone(780.0, 0.3, 0.22, "tri", 1.2)],
				[0.1, tone(1040.0, 0.3, 0.18, "sine", 0.8)]])
		"crack":
			s = _mix([[0.0, noise(0.07, 0.45, 0.15, 3.0)], [0.02, tone(1568.0, 0.09, 0.22, "tri", -0.5)]])
		_:
			s = tone(440.0, 0.05)
	_cache[name] = s
	return s
