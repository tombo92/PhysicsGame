extends TestCase
## The oscillation layer (chapter 5): cups, clocks and gates.


func _level(cup: Dictionary, extra := {}) -> LevelData:
	var world := {
		"bounds": [0, 0, 40, 20], "gravity": [0, -6],
		"bob": {"position": [20, 10], "cup": 0},
		"cups": [cup],
		"goal": {"rect": [0, 18, 1, 1]},
	}
	world.merge(extra, true)
	return LevelData.from_dict({"id": "t", "domain": "wave", "title": "t",
		"modules": ["mechanics", "wave"], "rules": {"push_force": 1}, "world": world})


## Time between the first two up-crossings of the middle.
func _period(s: LevelSession) -> float:
	var w := s.waves()
	var crossings: Array[float] = []
	var last: float = w.cups[0].theta if w.cups[0].type == "pendulum" else w.cups[0].s
	for i in int(30.0 / LevelSession.DT):
		s._step()
		var now: float = w.cups[0].theta if w.cups[0].type == "pendulum" else w.cups[0].s
		if last < 0.0 and now >= 0.0:
			crossings.append(s.elapsed)
		last = now
		if crossings.size() == 2:
			break
	return crossings[1] - crossings[0] if crossings.size() == 2 else -1.0


func test_spring_period_matches_and_ignores_amplitude() -> void:
	for amp in [0.5, 5.0]:
		var l := _level({"type": "spring", "anchor": [20, 10], "axis": [1, 0], "amplitude": amp, "period": 2.5})
		check(l.is_valid(), "; ".join(l.errors))
		near(_period(LevelSession.new(l)), 2.5, 0.02, "spring period at amplitude %s" % amp)


func test_pendulum_period_ignores_small_swings_only() -> void:
	var periods := []
	for ang in [5.0, 20.0, 90.0]:
		var l := _level({"type": "pendulum", "pivot": [20, 14], "length": 4, "angle": ang})
		periods.append(_period(LevelSession.new(l)))
	near(periods[0], TAU * sqrt(4.0 / 6.0), 0.02, "small swing: 2 pi sqrt(L/g)")
	near(periods[1], periods[0], periods[0] * 0.01, "a 20 degree swing takes as long as a 5 degree one")
	# A real pendulum, not the small-angle one: 90 degrees takes 18 % longer
	# (complete elliptic integral, 2K(sin 45°)/pi = 1.180).
	near(periods[2] / periods[0], 1.180, 0.01, "a wild swing lags")


func test_pendulum_keeps_its_energy() -> void:
	var l := _level({"type": "pendulum", "pivot": [20, 14], "length": 4, "angle": 120})
	var s := LevelSession.new(l)
	var w := s.waves()
	var before := w.cup_amplitude(0)
	for i in int(30.0 / LevelSession.DT):
		s._step()
	near(rad_to_deg(w.cup_amplitude(0)), rad_to_deg(before), 0.5, "no energy gained or lost in 30 s")


func test_pendulum_can_loop_the_loop() -> void:
	# Tom: a full swing over the top must be physically possible.
	var l := _level({"type": "pendulum", "pivot": [20, 10], "length": 4})
	var s := LevelSession.new(l)
	var w := s.waves()
	var t := 0.0
	while w.loop_serial == 0 and t < 30.0:
		# Push the way the cup is going (above the pivot that is the other
		# way round from omega's sign).
		var vx: float = w.cups[0].vel.x
		s.set_push(Vector2(signf(vx) if absf(vx) > 1e-3 else 1.0, 0))
		s._step()
		t += LevelSession.DT
	check(w.loop_serial > 0, "pumping in time takes the cup over the top (%.1f s)" % t)
	check(w.bob_cup == 0, "Bob holds on over the top")
	near_vec(s.bob.position, w.cups[0].pos, 1e-6, "and he loops with it")
	check(absf(w.cups[0].theta) <= PI, "the angle stays wrapped")


func test_hop_works_from_a_diagonal_push() -> void:
	# Tom, level 20: holding right and then up (keys, or a drag that started
	# sideways) never let Bob go.
	var cup := {"type": "pendulum", "pivot": [20, 14], "length": 4, "angle": 20, "launch": 2}
	for push in [[0.707, 0.707], [0.86, 0.51], [-0.707, 0.707]]:
		var s := LevelSession.new(_level(cup))
		s.run_solution([{"push": push, "duration": 0.2}], 0.0)
		check(s.waves().bob_cup == -1, "push %s lets go" % [push])
	var s := LevelSession.new(_level(cup))
	s.run_solution([{"push": [1, 0.3], "duration": 2.0}, {"push": [-1, -0.3], "duration": 2.0}], 0.0)
	check(s.waves().bob_cup == 0, "a sloppy sideways pump does not")


func test_bob_rides_and_only_hops_on_an_up_push() -> void:
	var l := _level({"type": "spring", "anchor": [20, 10], "axis": [1, 0], "amplitude": 3, "period": 3, "launch": 5})
	var s := LevelSession.new(l)
	var w := s.waves()
	s.run_solution([{"push": [1, 0], "duration": 1.0}, {"push": [-1, 0], "duration": 1.0}], 0.0)
	check(w.bob_cup == 0, "sideways pushes pump, they never hop out")
	near_vec(s.bob.position, w.cups[0].pos, 1e-6, "Bob sits in the cup")
	s.run_solution([{"push": [0, 1], "duration": 0.1}], 0.0)
	check(w.bob_cup == 0, "a short tap up is not a hop")
	s.run_solution([{"push": [0, 1], "duration": 0.2}], 0.0)
	check(w.bob_cup == -1, "holding up hops out")
	check(s.bob.velocity.y > 4.0, "the hop launches Bob upwards")


func test_cup_without_hop_keeps_bob() -> void:
	var l := _level({"type": "spring", "anchor": [20, 10], "axis": [1, 0], "amplitude": 3, "period": 3, "hop": false})
	var s := LevelSession.new(l)
	s.run_solution([{"push": [0, 1], "duration": 1.0}], 0.0)
	check(s.waves().bob_cup == 0, "hop: false keeps Bob in")


func test_pushing_against_the_motion_damps() -> void:
	var l := _level({"type": "spring", "anchor": [20, 10], "axis": [1, 0], "amplitude": 4, "period": 3, "phase": 90})
	var s := LevelSession.new(l)
	var w := s.waves()
	var before := w.cup_amplitude(0)
	for i in int(6.0 / LevelSession.DT):
		s.set_push(Vector2(-signf(w.cups[0].v), 0))
		s._step()
	check(w.cup_amplitude(0) < before * 0.6, "braking shrinks the swing (%.2f -> %.2f)" % [before, w.cup_amplitude(0)])


func test_gate_blocks_until_it_opens() -> void:
	var l := _level({"type": "spring", "anchor": [5, 10], "axis": [1, 0], "amplitude": 0, "period": 3},
		{"bob": {"position": [10, 10]}, "gravity": [0, 0],
		"gates": [{"rect": [12, 0, 1, 20], "period": 4, "open_at": 2, "open_for": 1}]})
	var s := LevelSession.new(l)
	var w := s.waves()
	check(not w.gate_open(0), "closed at the start")
	near(w.gate_wait(0), 2.0, 1e-6, "opens in 2 s")
	s.run_solution([{"push": [1, 0], "duration": 1.5}], 0.0)
	check(s.bob.position.x < 12.0, "a closed gate is a wall")
	check(w.gate_open(0, 2.5) and not w.gate_open(0, 3.5) and w.gate_open(0, 6.2), "open for 1 s every 4 s")


func _rope_level(rope: Dictionary) -> LevelData:
	return LevelData.from_dict({"id": "r", "domain": "wave", "title": "r",
		"modules": ["mechanics", "wave"], "rules": {"push_force": 1},
		"world": {"bounds": [0, 0, 30, 15], "gravity": [0, -6], "bob": {"position": [10, 2.15]},
			"ropes": [rope], "goal": {"rect": [0, 13, 1, 1]}}})


func test_pulse_travels_but_rope_only_lifts_bob() -> void:
	var l := _rope_level({"x0": 0, "x1": 30, "y": 2,
		"pulses": [{"from": "left", "amplitude": 2, "width": 3, "speed": 2, "every": 100, "first": 0}]})
	var s := LevelSession.new(l)
	var w := s.waves()
	near(w.rope_height(0, 0.0, 0.0), 4.0, 1e-4, "the pulse starts at the left end")
	near(w.rope_height(0, 10.0, 5.0), 4.0, 1e-4, "and is at x = 10 five seconds later")
	var top := 0.0
	for i in int(8.0 / LevelSession.DT):
		s._step()
		top = maxf(top, s.bob.position.y)
	check(top > 3.8, "the pulse lifts Bob (top %.2f)" % top)
	near(s.bob.position.x, 10.0, 1e-4, "but never carries him sideways")


func test_standing_wave_nodes_stay_still() -> void:
	var l := _rope_level({"x0": 0, "x1": 30, "y": 2,
		"standing": {"amplitude": 1.5, "wavelength": 6, "period": 2, "node": 1}})
	var w := LevelSession.new(l).waves()
	for t in [0.0, 0.3, 0.77, 1.5]:
		near(w.rope_height(0, 4.0, t), 2.0, 1e-4, "a node (x = 1 + 3) does not move at t=%s" % t)
	near(absf(w.rope_height(0, 2.5, 0.0) - 2.0), 1.5, 1e-4, "a belly swings the full amplitude")


func test_pond_is_calm_where_paths_differ_by_half_a_wavelength() -> void:
	var pond := {"sources": [Vector2(0, 0), Vector2(4, 0)], "wavelength": 2.0}
	near(WorldGeometry.pond_intensity(pond, Vector2(2, 5)), 1.0, 1e-6, "equal paths: strong")
	near(WorldGeometry.pond_intensity(pond, Vector2(1.5, 0)), 0.0, 1e-6, "paths 1.5 and 2.5: calm")
