extends SceneTree
## Prints one line per bot game: progress toward the objective after every move (the target is out of reach, 8 extra moves), so that any number of moves and
## any target can be judged afterwards by tools/tune_balance.py. The bot does not look at the target or at the moves left.
## Usage (4 processes): godot --headless --path godot -s tools/trace_balance.gd -- <part 0-3> <from> <to> <seeds>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for stage in range(int(a[1]), int(a[2])):
		if stage % 4 != int(a[0]): continue
		var lv: LevelDef = LevelLoader.load_stage(stage)["level"]
		print("ST %d moves %d target %d type %d stars %d time %d" % [stage, lv.moves, lv.objective.target_count, lv.objective.type, lv.star_moves, lv.time_limit])
		var real := lv.objective.target_count
		lv.objective.target_count = 1000000
		var m := lv.moves
		lv.moves = m + 8
		for i in int(a[3]):
			if a.size() > 4: break   # a 5th argument: only what the stages ask for
			var rng := RandomNumberGenerator.new()
			rng.seed = stage * 1000 + i
			var s := lv.new_session(rng)
			var t := PackedInt32Array()
			while s.state == PuzzleSession.State.IN_PROGRESS and s.moves_left > 0:
				var p := GreedyBot.choose_path(s, rng, 250)
				if p.is_empty(): break
				s.try_apply_path(p)
				t.append(s.score if lv.objective.type == PuzzleSession.ObjectiveType.SCORE else s.collected)
				if t[-1] > real * 2: break
			print("T ", " ".join(Array(t).map(func(x): return str(x))))
	print("DONE")
	quit()
