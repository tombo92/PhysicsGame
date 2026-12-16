extends SceneTree
## Dev helper: fly Bob through waypoints with a simple velocity controller
## and print the pushes as a level "solution" (plus the fuel it used), so
## level designers can prove a layout is winnable.
##   godot --headless --path godot -s tools/autopilot.gd -- levels/x.json '[[x,y],...]' [speed]

const SEGMENT := 0.25

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var level := LevelData.load_file("res://" + args[0])
	var waypoints: Array = JSON.parse_string(args[1])
	var speed := float(args[2]) if args.size() > 2 else 3.0
	level.fuel = -1.0
	level.time_limit = 0.0
	var s := LevelSession.new(level)
	var segs: Array = []
	var used := 0.0
	var wi := 0
	var steps_per_seg := int(round(SEGMENT / LevelSession.DT))
	while s.state == LevelSession.State.PLAYING and s.elapsed < 90.0 and wi < waypoints.size():
		var wp := Vector2(waypoints[wi][0], waypoints[wi][1])
		var to := wp - s.bob.position
		if to.length() < 0.6 and wi < waypoints.size() - 1:
			wi += 1
			continue
		var final := wi == waypoints.size() - 1
		var want := to.normalized() * minf(speed, to.length() * (0.6 if final else 1.5))
		var field := s.kernel.world.field_at(s.bob.position) * s.bob.mass
		var need := ((want - s.bob.velocity) * 2.0 * s.bob.mass - field) / level.push_force
		var push := need.limit_length(1.0)
		push = Vector2(snappedf(push.x, 0.05), snappedf(push.y, 0.05))
		if push.length() < 0.1:
			push = Vector2.ZERO
		s.set_push(push)
		for i in steps_per_seg:
			if s.state != LevelSession.State.PLAYING:
				break
			s._step()
		used += push.length() * SEGMENT
		if not segs.is_empty() and segs[-1].push == [push.x, push.y]:
			segs[-1].duration += SEGMENT
		else:
			segs.append({"push": [push.x, push.y], "duration": SEGMENT})
	print("state=%s reason=%s t=%.2f fuel_used=%.2f pos=%s" % [LevelSession.State.keys()[s.state], s.fail_reason,
			s.elapsed, used, s.bob.position])
	print(JSON.stringify(segs))
	quit()
