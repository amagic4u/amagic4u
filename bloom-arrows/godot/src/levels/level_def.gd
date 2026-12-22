class_name LevelDef
extends RefCounted
## Validated, normalised level. Build a fresh Board/Session from it for every attempt.

var stage_id: int = 0
var width: int = 0
var height: int = 0
var moves: int = 0
var colors: int = 4
var intro: String = ""  # mechanic introduced by this level ("" = none)
var spawn := SpawnConfig.new()
var objective := PuzzleSession.Objective.new()
var tiles: Array[Dictionary] = []  # normalised: {x,y,type,color,dir,obstacle,durability,portal_pair}
var meta: Dictionary = {}
var mission_shape: int = Shapes.Kind.NONE   # optional bonus goal (see Shapes)
var mission_count: int = 0
var time_limit: int = 0   # seconds, 0 = no time limit
var marks: Array[Vector2i] = []   # cells to visit (VISIT), to light (LIGHT) or seeds (GROW); MIX: butterflies in the light, moonflowers in the dark
var lit: Array[Vector2i] = []     # LIGHT: cells that have light from the start; all others are dark
var seeds: Array[Vector2i] = []   # MIX: the seeds (a GROW level keeps them in marks)
var star_moves: int = 0   # moves left needed for the third star (0 = half of the moves); calibrated by tools/calibrate_stars.gd


func build_board() -> Board:
	var b := Board.new(width, height)
	for d in tiles:
		var t := Tile.of(d["type"])
		t.color_id = d["color"]
		t.dir = d["dir"]
		t.obstacle = d["obstacle"]
		t.durability = d["durability"]
		t.portal_pair = d["portal_pair"]
		b.set_tile(Vector2i(d["x"], d["y"]), t)
		if not lit.is_empty() and t.type != Tile.Type.EMPTY and not lit.has(Vector2i(d["x"], d["y"])):
			b.dark[Vector2i(d["x"], d["y"])] = true
	for c in (marks if objective.type == PuzzleSession.ObjectiveType.GROW else seeds):
		b.seeds[c] = 0
	return b


func new_session(rng: RandomNumberGenerator) -> PuzzleSession:
	var o := PuzzleSession.Objective.make(objective.type, objective.target_color, objective.target_count)
	var s := PuzzleSession.new(build_board(), o, moves, spawn, rng)
	s.mission_shape = mission_shape
	s.mission_target = mission_count
	if objective.type != PuzzleSession.ObjectiveType.GROW:   # seeds live on the board, with their growth
		for c in marks:
			s.marks[c] = true
	s.set_time_limit(time_limit)
	return s
