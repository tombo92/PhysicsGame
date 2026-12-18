extends TestCase
## The 3D kernel (Sim3D) and the four levels of "Another Direction"
## (docs/design/3d-entry.md, designs in project files bob-3d-chapter/).


func _level(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://levels3d/%s.json" % name))


func _sim(name: String) -> Sim3D:
	return Sim3D.from_level(_level(name))


func _hold(s: Sim3D, stick: Vector2, seconds: float) -> void:
	for i in int(round(seconds / Sim3D.DT)):
		s.step(stick)


func test_every_3d_level_is_won_by_its_solution_and_not_by_waiting() -> void:
	for f in DirAccess.get_files_at("res://levels3d"):
		if not f.ends_with(".json"):
			continue
		var d := _level(f.get_basename())
		check(int(d.get("dimensions", 0)) == 3, "%s: dimensions 3" % f)
		var s := Sim3D.from_level(d)
		check(s.run(d.solution) == Sim3D.State.WON, "%s: solution wins (ended at %s)" % [f, s.pos])
		var idle := Sim3D.from_level(d)
		check(idle.run([], 30.0) != Sim3D.State.WON, "%s: waiting does not win" % f)


func test_replay_is_exact() -> void:
	var d := _level("deep_02_two_views")
	var a := Sim3D.from_level(d)
	var b := Sim3D.from_level(d)
	a.run(d.solution, 0.0)
	b.run(d.solution, 0.0)
	check(a.pos == b.pos and a.time == b.time, "same trace, same place")


func test_walk_speed_and_a_hop_that_clears_one_unit_only() -> void:
	var s := _sim("deep_01_sideways_into_depth")
	_hold(s, Vector2(1, 0), 0.5)
	near(s.vel.x, Sim3D.WALK_SPEED, 1e-4, "walks at full speed after a short ramp")
	var top := 0.0
	var h := _sim("deep_01_sideways_into_depth")
	for i in 60:
		h.step(Vector2(0, 1) if i < 2 else Vector2.ZERO)
		top = maxf(top, h.pos.y)
	check(top > 0.9 and top < 1.3, "a hop lifts his feet about one unit (%.2f)" % top)


func test_deep_01_the_wall_cannot_be_hopped_and_the_gate_turns_the_view() -> void:
	var s := _sim("deep_01_sideways_into_depth")
	s.run([{"stick": [1, 1], "duration": 4.0}], 0.0)
	check(s.pos.x < 8.0 - Sim3D.RADIUS + 0.01, "hopping right never gets past the wall")
	check(s.view_name() == "lane", "still in the lane")
	s.run([{"stick": [-1, 0], "duration": 2.0}], 0.0)
	check(s.view_name() == "floor", "back through the gate: floor view")
	check(s.map_stick(Vector2(0, 1)).is_equal_approx(Vector3(0, 0, -1)), "stick up now walks away")


func test_deep_02_diagonal_is_the_short_way() -> void:
	var d := _level("deep_02_two_views")
	var diag := Sim3D.from_level(d)
	diag.run(d.solution, 10.0)
	var right := Sim3D.from_level(d)
	right.run([{"stick": [1, 0], "duration": 12.0}], 0.0)
	check(diag.state == Sim3D.State.WON, "up-right wins (%s)" % diag.pos)
	# Plain right slides along the fence: it gets there, but only with the
	# 0.8 component of the push (the fence takes the rest).
	check(right.state != Sim3D.State.WON or right.time > diag.time * 1.15,
		"the diagonal is clearly faster (%.1f s vs %.1f s)" % [diag.time, right.time])


func test_deep_03_floor_bar_is_harmless_head_bar_blocks() -> void:
	var front := _sim("deep_03_shadows_lie")
	front.run([{"stick": [0, -1], "duration": 0.45}, {"stick": [1, 0], "duration": 2.0}], 0.0)
	check(front.pos.x > 6.0 and front.state == Sim3D.State.PLAYING, "front bridge: over the floor bar")
	var back := _sim("deep_03_shadows_lie")
	back.run([{"stick": [0, 1], "duration": 0.5}, {"stick": [1, 0], "duration": 3.0}], 0.0)
	check(back.pos.x < 4.5 and back.bumped >= 0.0, "back bridge: the bar at head height stops him")
	var off := _sim("deep_03_shadows_lie")
	off.run([{"stick": [1, 0], "duration": 1.5}], 3.0)
	check(off.state == Sim3D.State.LOST, "walking off between the bridges falls into the pit")


func test_corkscrew_is_a_helix_and_only_one_stop_hits_the_ring() -> void:
	var d := _level("deep_04_corkscrew")
	var s := Sim3D.from_level(d)
	s.fire()
	var v0 := s.vel.length()
	_hold(s, Vector2.ZERO, PI)  # one period: 2 pi / (q B) = pi s
	near(s.vel.length(), v0, 1e-4, "a magnetic field never changes the speed")
	near(s.pos.y, 4.0, 0.02, "after one turn back at the same height")
	near(s.pos.z, 4.0, 0.02, "and depth")
	near(s.pos.x, 1.0 + 0.9 * PI, 0.02, "moved one pitch along B")
	var wins := []
	for k in 5:
		var t := Sim3D.from_level(d)
		t.stop = k
		t.fire()
		if t.run([], 12.0) == Sim3D.State.WON:
			wins.append(k)
	check(wins == [2], "only stop 3 meets the ring after two turns (%s)" % [wins])
	var idle := Sim3D.from_level(d)
	check(idle.run([], 20.0) == Sim3D.State.PLAYING and idle.in_launcher, "doing nothing keeps him in the launcher")
