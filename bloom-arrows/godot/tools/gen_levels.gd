extends SceneTree
## Generates data/levels/level_NNN.json and tunes `moves` with GreedyBot so a heuristic player wins at a target rate.
## Usage: godot --headless --path godot -s tools/gen_levels.gd -- [first_stage] [last_stage] [bot_seeds]
## Bot win-rate targets are [추정]; real tuning must use playtest data.

const LEVEL_COUNT := 100
const MISSION_FIRST_STAGE := 7


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 1
	var last := int(args[1]) if args.size() > 1 else LEVEL_COUNT
	var seeds := int(args[2]) if args.size() > 2 else 10
	for stage in range(first, last + 1):
		_generate(stage, seeds)
	quit(0)


## Optional bonus goal: shape cycles line, L, square; two completions are asked from stage 30.
static func mission_for(stage: int) -> Dictionary:
	if stage < MISSION_FIRST_STAGE:
		return {}
	return {"shape": ["line", "l", "square"][(stage - MISSION_FIRST_STAGE) % 3], "count": 1 if stage < 30 else 2}


static func spec(stage: int) -> Dictionary:
	var s := {"width": 6, "height": 6 if stage < 16 else 7, "colors": 3 if stage <= 2 else (4 if stage < 25 else 5),
		"intro": "", "bombs": 0, "rainbows": 0, "jumps": 0, "ice": 0, "ice_durability": 1, "thorns": 0, "portal_pairs": 0,
		"spawn": {}, "objective": "collect_color" if stage % 3 != 2 or stage < 11 else "score"}
	if stage >= 6:
		s["bombs"] = 2 if stage < 12 else 1
		s["spawn"]["bomb"] = 25
	if stage >= 8:
		s["ice"] = 3 + mini((stage - 8) / 3, 4)
		s["ice_durability"] = 1 if stage < 18 else 2
	if stage >= 10:
		s["rainbows"] = 1
		s["spawn"]["rainbow"] = 15
	if stage >= 14:
		s["jumps"] = 2 if stage < 60 else 3
	if stage >= 17:
		s["portal_pairs"] = 1 if stage < 30 else 2
	if stage >= 20:
		s["thorns"] = 2 + mini((stage - 20) / 5, 3 if stage < 60 else 4)
	if stage >= 22:
		s["spawn"]["color_change"] = 20
	if stage > 40 and stage % 10 == 0:
		s["objective"] = "score"   # boss stages: a score race
	var intro := {6: "bomb", 8: "ice", 10: "rainbow", 11: "score", 14: "jump", 17: "portal", 20: "thorn", 22: "color_change"}
	s["intro"] = intro.get(stage, "")
	s["target_win"] = clampf(0.9 - (stage - 1) * 0.0075, 0.6, 0.9) - (0.15 if stage % 5 == 0 else 0.0)
	return s


func _generate(stage: int, seeds: int) -> void:
	var sp := spec(stage)
	var rng := RandomNumberGenerator.new()
	rng.seed = stage * 7919 + 13
	var w: int = sp["width"]
	var h: int = sp["height"]
	var colors: int = sp["colors"]
	var tiles: Array = []
	for attempt in 50:
		tiles = _fill(rng, sp)
		var d := _to_dict(stage, sp, tiles, 20, 10, -1.0)
		var parsed := LevelLoader.parse(d)
		if parsed["ok"] and Availability.has_any_valid_path(parsed["level"].build_board()):
			break

	var objective_color := rng.randi_range(0, colors - 1)
	var count: int
	if sp["objective"] == "collect_color":
		count = mini(8 + int(stage * 0.45), 20)
	else:
		count = 300 + stage * 25
	var d := _to_dict(stage, sp, tiles, 20, count, -1.0)
	d["objective"]["color"] = objective_color
	var parsed := LevelLoader.parse(d)
	assert(parsed["ok"], "generated level must parse: %s" % parsed["error"])
	var lv: LevelDef = parsed["level"]

	var chosen_moves := 30
	var chosen_rate := 0.0
	while true:
		for m in range(8, 31, 2):
			lv.moves = m
			var rate := GreedyBot.win_rate(lv, seeds, stage * 1000)
			chosen_moves = m
			chosen_rate = rate
			if rate >= sp["target_win"]:
				break
		# Even 30 moves is not enough for the heuristic bot: make the goal smaller instead of the level endless.
		if chosen_rate >= sp["target_win"] - 0.1 or lv.objective.target_count <= 6:
			break
		# Collect goals shrink by 2; score goals are in the thousands, so they shrink by 5% (stage 62+ would otherwise loop for minutes).
		lv.objective.target_count -= 2 if sp["objective"] == "collect_color" or stage <= 61 else maxi(25, lv.objective.target_count / 20)
		d["objective"]["count"] = lv.objective.target_count
	d["objective"]["count"] = lv.objective.target_count
	d["moves"] = chosen_moves
	var mission := mission_for(stage)
	if not mission.is_empty():
		d["mission"] = mission   # added after tuning: the bot ignores missions, so moves stay as tuned
	d["meta"] = {"bot_win_rate": snappedf(chosen_rate, 0.01), "bot_seeds": seeds, "target_win": snappedf(sp["target_win"], 0.01)}
	var path := ProjectSettings.globalize_path("res://data/levels/level_%03d.json" % stage)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t") + "\n")
	f.close()
	print("stage %02d %dx%d colors=%d %s moves=%d bot=%.2f (target %.2f)%s" % [stage, w, h, colors, sp["objective"], chosen_moves, chosen_rate, sp["target_win"], "  intro=" + sp["intro"] if sp["intro"] != "" else ""])


func _fill(rng: RandomNumberGenerator, sp: Dictionary) -> Array:
	var w: int = sp["width"]
	var h: int = sp["height"]
	var grid := {}
	for y in h:
		for x in w:
			grid[Vector2i(x, y)] = {"x": x, "y": y, "type": "arrow", "color": rng.randi_range(0, sp["colors"] - 1),
				"dir": ["up", "right", "down", "left"][rng.randi_range(0, 3)], "obstacle": "none", "durability": 0, "portal_pair": 0}
	var free: Array = grid.keys()
	for i in range(free.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = free[i]
		free[i] = free[j]
		free[j] = tmp
	var take := func() -> Vector2i: return free.pop_back()
	for i in sp["bombs"]:
		grid[take.call()]["type"] = "bomb"
	for i in sp["rainbows"]:
		grid[take.call()]["type"] = "rainbow"
	for i in sp["jumps"]:
		grid[take.call()]["type"] = "jump"
	for i in sp["portal_pairs"]:
		for k in 2:
			var c: Vector2i = take.call()
			grid[c]["type"] = "portal"
			grid[c]["portal_pair"] = i + 1
	for i in sp["ice"]:
		var c: Vector2i = take.call()
		grid[c]["obstacle"] = "ice"
		grid[c]["durability"] = sp["ice_durability"]
	for i in sp["thorns"]:
		grid[take.call()]["obstacle"] = "thorn"
	var out: Array = []
	for y in h:
		for x in w:
			out.append(grid[Vector2i(x, y)])
	return out


func _to_dict(stage: int, sp: Dictionary, tiles: Array, moves: int, count: int, _unused: float) -> Dictionary:
	return {"stage_id": stage, "width": sp["width"], "height": sp["height"], "moves": moves, "colors": sp["colors"],
		"intro": sp["intro"], "spawn": sp["spawn"].duplicate(),
		"objective": {"type": sp["objective"], "color": 0, "count": count}, "tiles": tiles}
