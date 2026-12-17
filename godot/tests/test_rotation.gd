extends TestCase
## Rotation (RotationModule): a rolling Bob is slower than a sliding one, a
## tucked Bob on a tower spins faster, a wheel only turns when the torque
## beats its friction, and the three stored solutions win.


func _by_id() -> Dictionary:
	var d := {}
	for l in LevelCatalog.load_all():
		d[l.id] = l
	return d


func _flat(grips: Array) -> LevelData:
	return LevelData.from_dict({"id": "rot_t", "domain": "rotation", "title": "t", "dimensions": 2,
		"modules": ["mechanics", "rotation"], "rules": {"push_force": 4},
		"world": {"bounds": [0, 0, 40, 13], "gravity": [0, -6],
			"bob": {"position": [2, 1.45], "radius": 0.45},
			"walls": [{"rect": [0, 0, 40, 1]}], "grips": grips, "goal": {"rect": [38, 1, 1, 1]}}})


func test_grip_makes_a_push_slower() -> void:
	var ice := LevelSession.new(_flat([]))
	var grip := LevelSession.new(_flat([{"rect": [0, 1, 40, 1]}]))
	for s in [ice, grip]:
		s.set_push(Vector2(1, 0))
		for i in 120:
			s._step()
	var ratio: float = grip.bob.velocity.x / ice.bob.velocity.x
	check(absf(ratio - RotationModule.GRIP_FACTOR) < 0.06, "grip gives 2/3 of the speed, got %.2f" % ratio)


func _tower_level() -> LevelData:
	return _by_id()["spin_02"]


func test_tucking_spins_faster_and_keeps_angular_momentum() -> void:
	var s := LevelSession.new(_tower_level())
	var rot := s.rotation()
	check(rot.seat_kind == "tower", "Bob starts on the tower")
	var l0 := RotationModule.K * rot.tower_r * rot.tower_r * rot.omega
	var w0 := rot.omega
	s.set_push(Vector2(0, -1))
	for i in 60:
		s._step()
	check(rot.tower_r < 1.0, "pulling down tucks him in")
	check(absf(rot.omega) > absf(w0) * 1.2, "tucked Bob turns faster")
	var l1 := RotationModule.K * rot.tower_r * rot.tower_r * rot.omega
	check(absf(l1 - l0) < 0.02 * absf(l0), "angular momentum stays the same")


func test_stored_solutions_win() -> void:
	var by_id := _by_id()
	for id in ["spin_01", "spin_02", "spin_03"]:
		var l: LevelData = by_id[id]
		var s := LevelSession.new(l)
		check(s.run_solution(l.solution) == LevelSession.State.WON, "%s: the stored solution wins" % id)


func test_spin_01_short_push_loses() -> void:
	var l: LevelData = _by_id()["spin_01"]
	var s := LevelSession.new(l)
	var state := s.run_solution([{"push": [1, 0], "duration": 1.2}])
	check(state == LevelSession.State.LOST, "too little speed falls in the pit")


func test_wheel_needs_the_far_peg() -> void:
	var l: LevelData = _by_id()["spin_03"]
	var s := LevelSession.new(l)
	var rot := s.rotation()
	s.set_push(Vector2(-1, 0))
	for i in 1200:
		s._step()
		if rot.seat_kind == "peg":
			break
	check(rot.seat_kind == "peg", "Bob walks onto the near peg")
	check(rot.seat_b == 0, "the first peg he meets is the near one")
	for i in 720:
		s._step()
	check(rot.turns_done(0) < 0.02, "the near peg cannot turn the wheel")
	check(not rot.is_door_open(0), "the door stays shut")


func test_wheel_stops_at_its_turns() -> void:
	var l: LevelData = _by_id()["spin_03"]
	var s := LevelSession.new(l)
	s.run_solution(l.solution, 5.0)
	var rot := s.rotation()
	check(rot.turns_done(0) <= 1.0, "the pawl stop holds the wheel")
