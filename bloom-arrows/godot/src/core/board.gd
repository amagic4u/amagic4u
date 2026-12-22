class_name Board
extends RefCounted

var width: int
var height: int
var _cells: Array = []
var dark: Dictionary = {}   # Vector2i -> true: cells without light ("달빛 정원"); they cannot be linked and nothing reaches them

var seeds: Dictionary = {}  # Vector2i -> growth 0 .. SeedCare.GROWN - 1: seeds to water from the side ("씨앗 지키기")


func _init(p_width: int, p_height: int) -> void:
	assert(p_width > 0 and p_height > 0, "Board size must be > 0")
	width = p_width
	height = p_height
	_cells.resize(width * height)
	for i in _cells.size():
		_cells[i] = Tile.of(Tile.Type.EMPTY)


func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


func is_dark(p: Vector2i) -> bool:
	return dark.has(p)


func get_tile(p: Vector2i) -> Tile:
	assert(in_bounds(p), "out of bounds: %s" % p)
	return _cells[p.y * width + p.x]


func set_tile(p: Vector2i, t: Tile) -> void:
	assert(in_bounds(p), "out of bounds: %s" % p)
	assert(t != null)
	_cells[p.y * width + p.x] = t


## Same pair-id portal on the opposite side, or null.
func find_portal_partner(p: Vector2i) -> Variant:
	var t := get_tile(p)
	if t.type != Tile.Type.PORTAL:
		return null
	for y in height:
		for x in width:
			var q := Vector2i(x, y)
			if q == p:
				continue
			var o: Tile = _cells[y * width + x]
			if o.type == Tile.Type.PORTAL and o.portal_pair == t.portal_pair:
				return q
	return null
