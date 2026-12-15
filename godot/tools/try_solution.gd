extends SceneTree
## Dev helper: replay a level's solution (or one given on the command line)
## and print where Bob ends up.
##   godot --headless --path godot -s tools/try_solution.gd -- levels/x.json '[{"push":[1,0],"duration":1}]'

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var level := LevelData.load_file("res://" + args[0])
	if not level.is_valid():
		print("INVALID: ", level.errors)
		quit(1)
		return
	var sol: Array = level.solution
	if args.size() > 1:
		sol = JSON.parse_string(args[1])
	var s := LevelSession.new(level)
	var trace := []
	var st := s.run_solution(sol, 40.0)
	print("%s state=%s reason=%s t=%.2f pos=%s vel=%s fuel=%.2f" % [level.id, LevelSession.State.keys()[st], s.fail_reason, s.elapsed, s.bob.position, s.bob.velocity, s.fuel_left])
	quit()
