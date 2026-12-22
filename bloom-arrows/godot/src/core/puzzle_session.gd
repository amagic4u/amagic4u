class_name PuzzleSession
extends RefCounted
## Pure game-rule session: board + objective + moves + combo. The scene layer only renders it.

enum ObjectiveType { COLLECT_COLOR, SCORE, VISIT, LIGHT, GROW, MIX }   # VISIT: a path must pass every marked cell; LIGHT: every marked cell must be lit (Board.dark); GROW: every seed must bloom (Board.seeds); MIX: all three
enum State { IN_PROGRESS, CLEARED, FAILED }

const SCORE_PER_TILE := 10
const MISSION_BONUS := SCORE_PER_TILE * 5   # flat, no combo multiplier [추정]

signal move_resolved(result: MoveResult)


class Objective:
	extends RefCounted
	var type: int = ObjectiveType.COLLECT_COLOR
	var target_color: int = 0
	var target_count: int = 0

	static func make(p_type: int, p_color: int, p_count: int) -> Objective:
		var o := Objective.new()
		o.type = p_type
		o.target_color = p_color
		o.target_count = p_count
		return o


class MoveResult:
	extends RefCounted
	var applied: bool = false  # false => soft fail: no move consumed, combo untouched
	var validation: int = PathRules.Result.EMPTY
	var removed_count: int = 0
	var score_gained: int = 0
	var combo: int = 0
	var tier: int = Combo.Tier.NONE
	var ice_cracked: int = 0
	var soft_refreshed: bool = false
	var state: int = State.IN_PROGRESS
	var removed_cells: Array[Vector2i] = []
	var visited: Array[Vector2i] = []   # marked cells this path passed (VISIT) or lit (LIGHT), seeds that bloomed (GROW)
	var lit: Array[Vector2i] = []       # dark cells this path lit (LIGHT)
	var watered: Dictionary = {}        # seed cell -> its growth after this path (GROW)
	var trampled: Array[Vector2i] = []  # seeds that lost their growth (GROW)
	var mission_done: bool = false   # a bonus shape was completed by this move
	var mission_reward_cell := Vector2i(-1, -1)
	var mission_reward_type: int = Tile.Type.EMPTY
	var mission_bonus: int = 0


var board: Board
var objective: Objective
var moves_left: int
var time_limit: float = 0.0   # seconds, 0 = no time limit
var time_left: float = 0.0
var timed_out := false
var score: int = 0
var collected: int = 0
var state: int = State.IN_PROGRESS
var combo := Combo.new()
var mission_shape: int = Shapes.Kind.NONE   # optional bonus goal: never needed to clear
var mission_target: int = 0
var mission_count: int = 0
var marks: Dictionary = {}   # Vector2i -> true: cells still to visit (VISIT) or to light (LIGHT)

var _spawn: SpawnConfig
var _rng: RandomNumberGenerator


func _init(p_board: Board, p_objective: Objective, p_moves: int, p_spawn: SpawnConfig, p_rng: RandomNumberGenerator) -> void:
	assert(p_moves > 0, "moves must be > 0")
	board = p_board
	objective = p_objective
	moves_left = p_moves
	_spawn = p_spawn
	_rng = p_rng


func try_apply_path(path: Array) -> MoveResult:
	var result := MoveResult.new()
	result.state = state
	result.combo = combo.combo
	if state != State.IN_PROGRESS:
		return _emit(result)

	result.validation = PathRules.validate_path(board, path)
	if result.validation != PathRules.Result.VALID:
		return _emit(result)  # soft fail: nothing changes

	var fx := PathRules.resolve_effects(board, path)

	var collected_now := 0
	for p: Vector2i in fx.removed:
		var t := board.get_tile(p)
		if t.type == Tile.Type.ARROW and objective.type == ObjectiveType.COLLECT_COLOR and t.color_id == objective.target_color:
			collected_now += 1
		result.removed_cells.append(p)

	for p in fx.ice_cracked:
		var t := board.get_tile(p)
		t.durability -= 1
		if t.durability <= 0:
			t.obstacle = Tile.Obstacle.NONE
			t.durability = 0
	for p in fx.rotate_targets:
		var t := board.get_tile(p)
		t.dir = (t.dir + 1) % 4
	for p in fx.color_change_targets:
		var t := board.get_tile(p)
		t.color_id = (t.color_id + 1) % _spawn.color_count
	for p: Vector2i in fx.removed:
		board.set_tile(p, _refill(p))  # in-place refill, never obstacles/portals

	var bonus := 0
	if mission_shape != Shapes.Kind.NONE and mission_count < mission_target and Shapes.contains(path, mission_shape):
		mission_count += 1
		bonus = MISSION_BONUS
		result.mission_done = true
		result.mission_bonus = bonus
		var last: Vector2i = path[path.size() - 1]
		if fx.removed.has(last):   # an ice cell that only cracked keeps its tile, so no reward lands there
			result.mission_reward_cell = last
			result.mission_reward_type = Shapes.reward_tile_type(mission_shape)
			board.set_tile(last, Tile.of(result.mission_reward_type))

	if _has(ObjectiveType.VISIT):
		for p: Vector2i in path:
			if marks.erase(p):
				result.visited.append(p)
	if _has(ObjectiveType.LIGHT):
		result.lit = Moonlight.lit_by(board, path)
		for p in result.lit:
			board.dark.erase(p)
			if marks.erase(p):
				result.visited.append(p)
		for p in result.lit:
			_settle_color(p)
	if _has(ObjectiveType.GROW):
		result.trampled = SeedCare.trampled(board, path)
		for p in result.trampled:
			board.seeds[p] = 0
		var drops := SeedCare.drops(board, path)
		for p: Vector2i in drops:
			var g := mini(SeedCare.GROWN, int(board.seeds[p]) + int(drops[p]))
			result.watered[p] = g
			board.seeds[p] = g
			if g >= SeedCare.GROWN:
				board.seeds.erase(p)
				result.visited.append(p)
	collected_now += result.visited.size()

	var mult := combo.register_success(path.size())
	var gained := int(round(fx.removed.size() * SCORE_PER_TILE * mult))
	gained += bonus
	score += gained
	collected += collected_now
	moves_left -= 1

	result.applied = true
	result.removed_count = fx.removed.size()
	result.score_gained = gained
	result.combo = combo.combo
	result.tier = Combo.tier_for(path.size())
	result.ice_cracked = fx.ice_cracked.size()

	var met := collected >= objective.target_count if objective.type != ObjectiveType.SCORE else score >= objective.target_count
	if met:
		state = State.CLEARED
	elif moves_left <= 0:
		state = State.FAILED
	else:
		var outcome := Availability.check_and_soft_refresh(board, _rng)
		result.soft_refreshed = outcome != Availability.Outcome.HAD_MOVE
		if outcome == Availability.Outcome.REFRESHED_NO_MOVE:
			state = State.FAILED  # deadlock after the single refresh
	result.state = state
	return _emit(result)


## True when the rule of this goal type is in play here.
func _has(type: int) -> bool:
	return objective.type == type or objective.type == ObjectiveType.MIX


const MARK_HELP := 0.5   # share of the new tiles beside a cell to visit that take its colour [추정]


## A new tile for cell `p`. Beside a cell that still has to be visited it often takes that cell's colour, so clearing the
## tiles around the last butterfly is a plan and not a matter of luck.
func _refill(p: Vector2i) -> Tile:
	if _has(ObjectiveType.VISIT) and not marks.is_empty():
		for d in PathRules.DIRS4:
			if marks.has(p + d) and not board.is_dark(p + d) and board.get_tile(p + d).type == Tile.Type.ARROW and _rng.randf() < MARK_HELP:
				return Tile.arrow(board.get_tile(p + d).color_id)
	var t := _spawn.spawn(_rng)
	if board.seeds.has(p) and t.type != Tile.Type.ARROW:   # nothing worth stepping on lies under a seed
		t = Tile.arrow(_rng.randi_range(0, _spawn.color_count - 1))
	elif _has(ObjectiveType.GROW) and t.type == Tile.Type.ARROW and not board.seeds.has(p) and _rng.randf() < SEED_HELP:
		t.color_id = _seedside_color(p, t.color_id)
	if _has(ObjectiveType.LIGHT) and t.type == Tile.Type.ARROW and _rng.randf() < LIGHT_HELP:
		t.color_id = _lit_neighbour_color(p, t.color_id)
	return t


const LIGHT_HELP := 0.5   # "달빛 정원": share of new tiles and of newly lit cells that take a lit neighbour's colour [추정]


## A cell that has just been lit: its colour was hidden until now, so it may settle to fit the tiles around it. This keeps
## the edge of the light passable, and most moves make it grow.
func _settle_color(p: Vector2i) -> void:
	var t := board.get_tile(p)
	if t.type == Tile.Type.ARROW and _rng.randf() < LIGHT_HELP:
		t.color_id = _lit_neighbour_color(p, t.color_id)


func _lit_neighbour_color(p: Vector2i, fallback: int) -> int:
	var cols: Array[int] = []
	for d in PathRules.DIRS4:
		var q := p + d
		if board.in_bounds(q) and not board.is_dark(q) and board.get_tile(q).type == Tile.Type.ARROW:
			cols.append(board.get_tile(q).color_id)
	return cols[_rng.randi_range(0, cols.size() - 1)] if not cols.is_empty() else fallback


const SEED_HELP := 0.5   # "씨앗 지키기": share of new tiles that take the colour of a neighbour lying right beside a seed [추정]


func _seedside_color(p: Vector2i, fallback: int) -> int:
	var cols: Array[int] = []
	for q in SeedCare.beside_seeds(board, p):
		if board.get_tile(q).type == Tile.Type.ARROW:
			cols.append(board.get_tile(q).color_id)
	return cols[_rng.randi_range(0, cols.size() - 1)] if not cols.is_empty() else fallback


## Starts the clock of a time-limited level (call once after construction).
func set_time_limit(seconds: float) -> void:
	time_limit = maxf(0.0, seconds)
	time_left = time_limit


## Advances the clock. The caller must not call it while paused or ended. Returns true on the tick that fails the attempt.
func tick(delta: float) -> bool:
	if time_limit <= 0.0 or state != State.IN_PROGRESS:
		return false
	time_left = maxf(0.0, time_left - maxf(0.0, delta))
	if time_left > 0.0:
		return false
	state = State.FAILED
	timed_out = true
	return true


## Rewarded-ad revive: only valid after FAILED caused by running out of moves or time.
## After a timeout it also restores `extra_seconds` (and the extra moves are added on top of what is left).
func try_revive(extra_moves: int, extra_seconds: float = 0.0) -> bool:
	if state != State.FAILED or extra_moves <= 0:
		return false
	if timed_out:
		time_left = maxf(1.0, extra_seconds)
		moves_left += extra_moves
		timed_out = false
	elif moves_left > 0:
		return false
	else:
		moves_left = extra_moves
	state = State.IN_PROGRESS
	return true


func _emit(r: MoveResult) -> MoveResult:
	move_resolved.emit(r)
	return r
