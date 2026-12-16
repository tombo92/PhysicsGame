extends SceneTree
## Dev helper for swing levels: plays a simple pumping policy and prints it
## as a solution plan. Pushes sideways in the direction the cup is moving
## (resonance) until the swing is `amp` degrees wide, coasts until the cup
## passes `release` degrees moving in direction `dir` (+1 right, -1 left),
## then pushes up to hop out.
##   godot --headless --path godot -s tools/pump_policy.gd -- levels/x.json amp release dir [cup]
## With `brake` instead of amp it brakes a spring cup instead: pushes
## against the cup's motion, scaled by `release` (gain), until it is still.
##   godot --headless --path godot -s tools/pump_policy.gd -- levels/x.json brake gain

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var level := LevelData.load_file("res://" + a[0])
	var brake := a[1] == "brake"
	var amp := deg_to_rad(float(a[1])) if not brake else 0.0
	var rel := deg_to_rad(float(a[2])) if not brake else float(a[2])
	var dir := float(a[3]) if a.size() > 3 else 1.0
	var ci := int(a[4]) if a.size() > 4 else 0
	var s := LevelSession.new(level)
	var w := s.waves()
	var plan: Array = []
	var phase := "pump"
	var t_release := 0.0
	for i in int(60.0 / s.DT):
		if s.state != LevelSession.State.PLAYING:
			break
		var push := Vector2.ZERO
		var cup: Dictionary = w.cups[ci]
		if w.bob_cup < 0:
			phase = "fly"
		if brake:
			phase = "brake"
		match phase:
			"brake":
				var v: float = cup.vel.dot(cup.axis)
				push = (-cup.axis * clampf(v * rel, -1.0, 1.0)).snapped(Vector2(0.25, 0.25))
			"pump":
				push = Vector2(signf(cup.omega) if absf(cup.omega) > 1e-3 else 1.0, 0)
				if w.cup_amplitude(ci) >= amp:
					phase = "wait"
					push = Vector2.ZERO
			"wait":
				if (cup.theta - rel) * dir >= 0.0 and signf(cup.omega) == dir:
					phase = "hop"
					t_release = s.elapsed
			"hop":
				push = Vector2(0, 1)
		var arr := [snappedf(push.x, 0.01), snappedf(push.y, 0.01)]
		if plan.is_empty() or plan[-1].push != arr:
			plan.append({"push": arr, "duration": 0.0})
		plan[-1].duration += s.DT
		s.set_push(push)
		s._step()
	for p in plan:
		p.duration = snappedf(p.duration, 0.01)
	print("%s %s t=%.2f release_at=%.2f" % [LevelSession.State.keys()[s.state], s.fail_reason, s.elapsed, t_release])
	print(JSON.stringify(plan))
	quit()
