class_name LevelLoader
extends RefCounted
## Parses level JSON. Out-of-range / duplicate / unknown values are corrected with a warning;
## only width/height/moves <= 0 (or a non-object root) is a hard failure.

const TYPE_NAMES := {"arrow": Tile.Type.ARROW, "bomb": Tile.Type.BOMB, "rainbow": Tile.Type.RAINBOW, "rotate": Tile.Type.ROTATE,
	"jump": Tile.Type.JUMP, "color_change": Tile.Type.COLOR_CHANGE, "portal": Tile.Type.PORTAL, "empty": Tile.Type.EMPTY, "rake": Tile.Type.RAKE}
const DIR_NAMES := {"up": Tile.Dir.UP, "right": Tile.Dir.RIGHT, "down": Tile.Dir.DOWN, "left": Tile.Dir.LEFT}
const OBSTACLE_NAMES := {"none": Tile.Obstacle.NONE, "ice": Tile.Obstacle.ICE, "thorn": Tile.Obstacle.THORN}
const OBJECTIVE_NAMES := {"collect_color": PuzzleSession.ObjectiveType.COLLECT_COLOR, "score": PuzzleSession.ObjectiveType.SCORE,
	"visit": PuzzleSession.ObjectiveType.VISIT, "light": PuzzleSession.ObjectiveType.LIGHT, "grow": PuzzleSession.ObjectiveType.GROW,
	"mix": PuzzleSession.ObjectiveType.MIX}
const MARKED := [PuzzleSession.ObjectiveType.VISIT, PuzzleSession.ObjectiveType.LIGHT, PuzzleSession.ObjectiveType.GROW, PuzzleSession.ObjectiveType.MIX]   # goals counted in marked cells
const MAX_SIZE := 12
const MAX_COLORS := 6


static func load_stage(stage_id: int) -> Dictionary:
	if ButterflyLevels.is_stage(stage_id):
		return ButterflyLevels.make(ButterflyLevels.number(stage_id))
	if MoonlightLevels.is_stage(stage_id):
		return MoonlightLevels.make(MoonlightLevels.number(stage_id))
	if SeedLevels.is_stage(stage_id):
		return SeedLevels.make(SeedLevels.number(stage_id))
	if DreamLevels.is_stage(stage_id):
		return DreamLevels.make(DreamLevels.number(stage_id))
	if EndlessLevels.is_endless(stage_id):
		return EndlessLevels.make(stage_id)
	return load_file("res://data/levels/level_%03d.json" % stage_id)


static func load_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return _fail("cannot open %s" % path)
	return parse(JSON.parse_string(f.get_as_text()))


## Returns {ok: bool, level: LevelDef, warnings: Array[String], error: String}
static func parse(data: Variant) -> Dictionary:
	var warnings: Array[String] = []
	if typeof(data) != TYPE_DICTIONARY:
		return _fail("root must be an object")
	var d: Dictionary = data
	var lv := LevelDef.new()
	lv.stage_id = _int(d.get("stage_id"), 0)
	lv.width = _int(d.get("width"), 0)
	lv.height = _int(d.get("height"), 0)
	lv.moves = _int(d.get("moves"), 0)
	if lv.width <= 0 or lv.height <= 0 or lv.moves <= 0:
		return _fail("width/height/moves must be > 0")
	if lv.width > MAX_SIZE or lv.height > MAX_SIZE:
		warnings.append("board size clamped to %d" % MAX_SIZE)
		lv.width = mini(lv.width, MAX_SIZE)
		lv.height = mini(lv.height, MAX_SIZE)
	lv.colors = clampi(_int(d.get("colors"), 4), 1, MAX_COLORS)
	lv.time_limit = clampi(_int(d.get("time_limit"), 0), 0, 600)
	lv.star_moves = clampi(_int(d.get("star_moves"), 0), 0, 60)
	lv.intro = str(d.get("intro", ""))
	lv.meta = d.get("meta", {}) if typeof(d.get("meta")) == TYPE_DICTIONARY else {}

	var sp: Dictionary = d.get("spawn", {}) if typeof(d.get("spawn")) == TYPE_DICTIONARY else {}
	lv.spawn.color_count = lv.colors
	lv.spawn.bomb_permille = clampi(_int(sp.get("bomb"), 0), 0, 1000)
	lv.spawn.rainbow_permille = clampi(_int(sp.get("rainbow"), 0), 0, 1000)
	lv.spawn.jump_permille = clampi(_int(sp.get("jump"), 0), 0, 1000)
	lv.spawn.rotate_permille = clampi(_int(sp.get("rotate"), 0), 0, 1000)
	lv.spawn.color_change_permille = clampi(_int(sp.get("color_change"), 0), 0, 1000)

	var ob: Dictionary = d.get("objective", {}) if typeof(d.get("objective")) == TYPE_DICTIONARY else {}
	lv.objective.type = _enum(OBJECTIVE_NAMES, ob.get("type"), PuzzleSession.ObjectiveType.COLLECT_COLOR, "objective.type", warnings)
	lv.objective.target_color = clampi(_int(ob.get("color"), 0), 0, lv.colors - 1)
	lv.objective.target_count = _int(ob.get("count"), 0)
	if lv.objective.target_count <= 0 and not lv.objective.type in MARKED:
		warnings.append("objective.count <= 0, defaulted to 10")
		lv.objective.target_count = 10

	var ms: Dictionary = d.get("mission", {}) if typeof(d.get("mission")) == TYPE_DICTIONARY else {}
	if not ms.is_empty():
		lv.mission_shape = Shapes.kind_from_name(str(ms.get("shape", "")))
		lv.mission_count = clampi(_int(ms.get("count"), 1), 1, 5)
		if lv.mission_shape == Shapes.Kind.NONE:
			warnings.append("unknown mission shape '%s', mission ignored" % str(ms.get("shape", "")))
			lv.mission_count = 0

	var seen := {}
	var raw_tiles: Variant = d.get("tiles", [])
	if typeof(raw_tiles) != TYPE_ARRAY:
		warnings.append("tiles is not an array, ignored")
		raw_tiles = []
	for e in raw_tiles:
		if typeof(e) != TYPE_DICTIONARY:
			warnings.append("tile entry is not an object, skipped")
			continue
		var x := _int(e.get("x"), -1)
		var y := _int(e.get("y"), -1)
		if x < 0 or y < 0 or x >= lv.width or y >= lv.height:
			warnings.append("tile (%d,%d) out of range, skipped" % [x, y])
			continue
		var key := Vector2i(x, y)
		if seen.has(key):
			warnings.append("duplicate tile (%d,%d), skipped" % [x, y])
			continue
		seen[key] = true
		var type: int = _enum(TYPE_NAMES, e.get("type", "arrow"), Tile.Type.ARROW, "tile.type", warnings)
		var color := _int(e.get("color"), 0)
		if color < 0 or color >= lv.colors:
			warnings.append("tile (%d,%d) color %d clamped" % [x, y, color])
			color = clampi(color, 0, lv.colors - 1)
		var obstacle: int = _enum(OBSTACLE_NAMES, e.get("obstacle", "none"), Tile.Obstacle.NONE, "tile.obstacle", warnings)
		var durability := _int(e.get("durability"), 0)
		if obstacle == Tile.Obstacle.ICE and type != Tile.Type.ARROW:
			warnings.append("ice on non-arrow tile (%d,%d) removed" % [x, y])
			obstacle = Tile.Obstacle.NONE
		if obstacle == Tile.Obstacle.THORN and type != Tile.Type.ARROW:
			warnings.append("thorn on non-arrow tile (%d,%d) removed" % [x, y])
			obstacle = Tile.Obstacle.NONE
		if obstacle == Tile.Obstacle.ICE and durability <= 0:
			durability = 1
		if obstacle != Tile.Obstacle.ICE:
			durability = 0
		lv.tiles.append({"x": x, "y": y, "type": type, "color": color,
			"dir": _enum(DIR_NAMES, e.get("dir", "up"), Tile.Dir.UP, "tile.dir", warnings),
			"obstacle": obstacle, "durability": durability, "portal_pair": _int(e.get("portal_pair"), 0)})

	_fix_portals(lv, warnings)
	var mix := lv.objective.type == PuzzleSession.ObjectiveType.MIX
	if mix or lv.objective.type == PuzzleSession.ObjectiveType.LIGHT:
		lv.lit = _read_cells(lv, d.get("lit"), [], warnings)
		if lv.lit.is_empty():
			return _fail("a light level needs a lit cell to start from")
	if lv.objective.type in MARKED:
		lv.marks = _read_cells(lv, d.get("marks"), [] as Array[Vector2i] if mix else lv.lit, warnings)
		if lv.marks.is_empty():
			return _fail("this level needs at least one reachable mark")
		if mix:
			lv.seeds = _read_cells(lv, d.get("seeds"), lv.marks, warnings)
			lv.seeds.assign(lv.seeds.filter(func(c: Vector2i) -> bool: return lv.lit.has(c)))
			var bright := lv.marks.filter(func(c: Vector2i) -> bool: return lv.lit.has(c)).size()
			if lv.seeds.is_empty() or bright == 0 or bright == lv.marks.size():
				return _fail("a mix level needs a butterfly and a seed in the light and a moonflower in the dark")
		lv.objective.target_count = lv.marks.size() + lv.seeds.size()
	return {"ok": true, "level": lv, "warnings": warnings, "error": ""}


## A list of [x, y] cells: only those a path can enter (a normal or special tile without a thorn), each once, none of `skip`.
static func _read_cells(lv: LevelDef, raw: Variant, skip: Array[Vector2i], warnings: Array[String]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var ok := {}
	for t in lv.tiles:
		if t["type"] != Tile.Type.EMPTY and t["obstacle"] != Tile.Obstacle.THORN:
			ok[Vector2i(t["x"], t["y"])] = true
	for e in (raw if typeof(raw) == TYPE_ARRAY else []):
		var c := Vector2i(_int(e[0], -1), _int(e[1], -1)) if typeof(e) == TYPE_ARRAY and e.size() == 2 else Vector2i(-1, -1)
		if ok.has(c) and not out.has(c) and not skip.has(c):
			out.append(c)
		else:
			warnings.append("cell %s skipped" % str(e))
	return out


## A portal pair must have exactly two members; otherwise those portals are removed.
static func _fix_portals(lv: LevelDef, warnings: Array[String]) -> void:
	var counts := {}
	for t in lv.tiles:
		if t["type"] == Tile.Type.PORTAL:
			counts[t["portal_pair"]] = int(counts.get(t["portal_pair"], 0)) + 1
	for t in lv.tiles:
		if t["type"] == Tile.Type.PORTAL and counts[t["portal_pair"]] != 2:
			warnings.append("portal pair %d has %d members, removed" % [t["portal_pair"], counts[t["portal_pair"]]])
			t["type"] = Tile.Type.EMPTY


static func _int(v: Variant, default: int) -> int:
	if typeof(v) == TYPE_INT:
		return v
	if typeof(v) == TYPE_FLOAT:
		return int(v)
	return default


static func _enum(table: Dictionary, v: Variant, default: int, what: String, warnings: Array[String]) -> int:
	var key := str(v).to_lower()
	if table.has(key):
		return table[key]
	warnings.append("unknown %s '%s', defaulted" % [what, str(v)])
	return default


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "level": null, "warnings": [] as Array[String], "error": msg}
