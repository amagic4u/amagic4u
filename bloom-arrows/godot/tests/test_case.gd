class_name TestCase
extends RefCounted
## Minimal assertion base class (no external test framework dependency).

## Set by run_tests.gd so tests that need real nodes can reach the scene tree.
static var tree: SceneTree

var failures: Array[String] = []
var current: String = ""


## Override to undo global state a test may have changed (called by run_tests.gd after every test method).
func after_each() -> void:
	pass


## The pixels of a picture (the big ones are stored compressed on the graphics chip's terms).
static func pixels(t: Texture2D) -> Image:
	var img := t.get_image()
	if img.is_compressed():
		img = img.duplicate()   # without a graphics chip get_image() hands out the texture's own copy
		img.decompress()
	return img


func check(cond: bool, msg: String = "") -> void:
	if not cond:
		failures.append("%s: check failed %s" % [current, msg])


func eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s: expected <%s> got <%s> %s" % [current, str(expected), str(actual), msg])


func near(actual: float, expected: float, eps: float = 1e-9, msg: String = "") -> void:
	if absf(actual - expected) > eps:
		failures.append("%s: expected ~%s got %s %s" % [current, str(expected), str(actual), msg])


static func v(x: int, y: int) -> Vector2i:
	return Vector2i(x, y)
