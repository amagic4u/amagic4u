class_name ArtLib
extends RefCounted
## Optional illustrated art. Every drawing site asks ArtLib first and falls back to the code-drawn graphics
## when an image is missing, so the game looks complete with any subset of the files in res://assets/art/.

const DIR := "res://assets/art/"

## Tests set this to force the code-drawn fallback.
static var disabled := false
static var _cache: Dictionary = {}


static func tex(name: String) -> Texture2D:
	if disabled:
		return null
	if _cache.has(name):
		return _cache[name]
	var path := DIR + name + ".png"
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[name] = t
	return t


## Registers a texture already loaded elsewhere (Preloader) so tex() skips the disk.
static func prime(name: String, t: Texture2D) -> void:
	if not disabled:
		_cache[name] = t


## Whether the picture is in the game, without loading it.
static func ships(name: String) -> bool:
	return not disabled and (_cache.get(name) != null or ResourceLoader.exists(DIR + name + ".png"))


static func has(name: String) -> bool:
	return tex(name) != null


## 9-slice style box for a texture (margins in texture pixels), or null when the image is missing.
static func nine(name: String, left: int, top: int, right: int, bottom: int) -> StyleBoxTexture:
	var t := tex(name)
	if t == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = left
	sb.texture_margin_top = top
	sb.texture_margin_right = right
	sb.texture_margin_bottom = bottom
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb


static func clear_cache() -> void:
	_cache.clear()
