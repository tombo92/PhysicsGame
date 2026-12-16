extends SceneTree
## Dev helper: how forgiving is a timing level? Replays a plan many times,
## shifting one segment's duration in small steps, and prints which shifts
## still win. The longest winning run is the timing window a player has.
##   godot --headless --path godot -s tools/sweep_timing.gd -- levels/x.json [plan] [segment] [from] [to] [step]
## Without a plan the level's own solution is used; segment defaults to 0,
## the range to -1..+1 s around its duration, step to 0.02 s.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var level := LevelData.load_file("res://" + args[0])
	if not level.is_valid():
		print("INVALID: ", level.errors)
		quit(1)
		return
	var plan: Array = level.solution
	if args.size() > 1 and args[1] != "":
		plan = JSON.parse_string(args[1])
	var seg := int(args[2]) if args.size() > 2 else 0
	var base := float(plan[seg].duration)
	var from := float(args[3]) if args.size() > 3 else base - 1.0
	var to := float(args[4]) if args.size() > 4 else base + 1.0
	var step := float(args[5]) if args.size() > 5 else 0.02
	var line := ""
	var best := 0.0
	var run := 0.0
	var best_from := 0.0
	var d := maxf(0.0, from)
	while d <= to + 1e-9:
		var p := plan.duplicate(true)
		p[seg].duration = d
		var s := LevelSession.new(level)
		var won := s.run_solution(p, 40.0) == LevelSession.State.WON
		line += "#" if won else "."
		if won:
			run += step
			if run > best:
				best = run
				best_from = d - run + step
		else:
			run = 0.0
		d += step
	print("%s segment %d, %.2f..%.2f s:" % [level.id, seg, from, to])
	print(line)
	print("longest window %.2f s starting at %.2f s" % [best, best_from])
	quit()
