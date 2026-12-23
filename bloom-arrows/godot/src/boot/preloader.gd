class_name Preloader
extends RefCounted
## Loads every illustration and music file on background threads so the first screen never stalls.
## Poll once per frame: poll() returns 0..1 progress. Failed files are skipped (ArtLib falls back to code graphics).

const AUDIO := ["res://assets/audio/bgm_trellis.wav", "res://assets/audio/bgm_marbles.wav"]

## Keeps loaded resources alive for the whole run.
static var held: Array = []

var _paths: Array[String] = []
var _done := {}


## Pictures that are not loaded at the start: big backdrops and the yard atlases come on demand, the older gardener pictures only stand in when a
## newer one is missing.
static func _later(n: String) -> bool:
	for p in ["showcase_bg", "y3d_", "turn_", "rig_front_", "rig_back_"]:
		if n.begins_with(p):
			return true
	return n.begins_with("gs_") and n != "gs_0.png"


## Art PNGs (editor lists .png, exported builds list .png.import) plus the BGM files that exist.
static func asset_paths() -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	var d := DirAccess.open(ArtLib.DIR)
	if d != null:
		var files := d.get_files()
		files.sort()
		for f in files:
			var n := f.trim_suffix(".import").trim_suffix(".remap")
			if n.ends_with(".png") and not _later(n) and not seen.has(n):
				seen[n] = true
				out.append(ArtLib.DIR + n)
	for p in AUDIO:
		if ResourceLoader.exists(p):
			out.append(p)
	return out


func start() -> void:
	_paths = asset_paths()
	_done.clear()
	for p in _paths:
		ResourceLoader.load_threaded_request(p)


func total() -> int:
	return _paths.size()


func is_done() -> bool:
	return _done.size() >= _paths.size()


func poll() -> float:
	if _paths.is_empty():
		return 1.0
	var sum := 0.0
	var prog: Array = []
	for p in _paths:
		if _done.has(p):
			sum += 1.0
			continue
		var st := ResourceLoader.load_threaded_get_status(p, prog)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			sum += float(prog[0]) if prog.size() > 0 else 0.0
			continue
		_done[p] = true
		sum += 1.0
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(p)
			held.append(res)
			if p.begins_with(ArtLib.DIR) and res is Texture2D:
				ArtLib.prime(p.get_file().get_basename(), res)
	return sum / float(_paths.size())
