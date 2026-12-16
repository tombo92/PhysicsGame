extends SceneTree
## Dev helper: random search for a short level solution. Tries `tries`
## random plans of up to `segments` {push, duration} steps (pushes are full
## strength in one of 16 directions, or a pause) and prints the first
## winning plan that uses the least fuel. Good for levels where Bob mostly
## coasts (launches, bounces, orbits), where the autopilot's waypoint
## steering wastes fuel.
##   godot --headless --path godot -s tools/search_solution.gd -- levels/x.json [segments] [tries] [seed]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var level := LevelData.load_file("res://" + args[0])
	var segments := int(args[1]) if args.size() > 1 else 3
	var tries := int(args[2]) if args.size() > 2 else 4000
	seed(int(args[3]) if args.size() > 3 else 1)
	var best: Array = []
	var best_fuel := INF
	for t in tries:
		var plan: Array = []
		var fuel := 0.0
		for i in randi_range(1, segments):
			var push := [0.0, 0.0]
			if randf() < 0.65 or i == 0:
				var ang := TAU * randi_range(0, 15) / 16.0
				push = [snappedf(cos(ang), 0.01), snappedf(sin(ang), 0.01)]
			var dur := snappedf(randf_range(0.05, 3.0) if push != [0.0, 0.0] else randf_range(0.1, 6.0), 0.05)
			if push != [0.0, 0.0]:
				fuel += dur
			plan.append({"push": push, "duration": dur})
		if fuel >= best_fuel:
			continue
		var s := LevelSession.new(level)
		if s.run_solution(plan, 40.0) == LevelSession.State.WON:
			best = plan
			best_fuel = fuel
			print("win fuel=%.2f t=%.2f %s" % [fuel, s.elapsed, JSON.stringify(plan)])
	if best.is_empty():
		print("no win in %d tries" % tries)
	quit()
