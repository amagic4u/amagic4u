extends SceneTree
## Prints {"stage": moves_left_needed_for_the_third_star} as JSON: the 85th percentile of the moves the greedy bot has
## left when it clears the stage (a human should do better than the bot [추정]). Feed it to tools/patch_star_moves.py.
## Usage: godot --headless --path godot -s tools/calibrate_stars.gd

const SEEDS := 24
const BUDGET := 300


func _init() -> void:
	var out := {}
	for stage in range(1, 101):
		var lv: LevelDef = LevelLoader.load_stage(stage)["level"]
		var left: Array = []
		for i in SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = stage * 1000 + i
			var s := lv.new_session(rng)
			var ok := true
			while s.state == PuzzleSession.State.IN_PROGRESS:
				var p := GreedyBot.choose_path(s, rng, BUDGET)
				if p.is_empty():
					ok = false
					break
				s.try_apply_path(p)
			if ok and s.state == PuzzleSession.State.CLEARED:
				left.append(s.moves_left)
		left.sort()
		var need := maxi(1, ceili(lv.moves * 0.25))   # too few clears to measure: a quarter of the moves
		if left.size() >= 5:
			need = maxi(1, left[int(float(left.size() - 1) * 0.85)])
		out[str(stage)] = mini(need, lv.moves - 1)
	print("STARS_JSON ", JSON.stringify(out))
	quit()
