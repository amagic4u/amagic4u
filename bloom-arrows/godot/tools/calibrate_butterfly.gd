extends SceneTree
## Prints the greedy bot's win rate and spare moves on the "나비 길" boards, to tune ButterflyLevels.moves_for.
## Usage: godot --headless --path godot -s tools/calibrate_butterfly.gd [-- 1 2 3]

const SEEDS := 24


func _init() -> void:
	var args := OS.get_cmdline_user_args()   # optional: only these boards (run a few processes side by side)
	for n in (Array(args).map(func(a): return int(a)) if not args.is_empty() else [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 20, 30]):
		var lv: LevelDef = LevelLoader.load_stage(ButterflyLevels.stage_id(n))["level"]
		var wins := 0
		var left: Array = []
		for i in SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = n * 1000 + i
			var s := lv.new_session(rng)
			if GreedyBot.play(s, rng):
				wins += 1
				left.append(s.moves_left)
		left.sort()
		print("board %d: marks %d colors %d moves %d win %.2f median left %s" % [n, lv.marks.size(), lv.colors, lv.moves, float(wins) / SEEDS, str(left[left.size() / 2]) if left.size() > 0 else "-"])
	quit()
