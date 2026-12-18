extends TestCase
## Speed Limit (relativity): the speed cap, Bob's own clock, and that every
## door, gate and lamp really asks for its idea (a slow Bob never wins).


func _level(id: String) -> LevelData:
	for l in LevelCatalog.load_all():
		if l.id == id:
			return l
	return null


func _run(id: String, plan: Array, coast := 20.0) -> LevelSession:
	var s := LevelSession.new(_level(id))
	s.run_solution(plan, coast)
	return s


func test_pushing_never_reaches_light_speed() -> void:
	var s := LevelSession.new(_level("rel_01"))
	s.level.fuel = -1.0
	s.fuel_left = INF
	s.set_push(Vector2.RIGHT)
	var rel := RelView.of(s)
	var last := 0.0
	for i in int(6.0 / LevelSession.DT):
		s._step()
		if s.state != LevelSession.State.PLAYING:
			break
		check(s.bob.velocity.x >= last - 1e-6, "speed only grows while pushing")
		last = s.bob.velocity.x
	check(last < rel.c, "Bob stays under c (%.3f of %.1f)" % [last, rel.c])
	check(last > 0.85 * rel.c, "but gets close (%.2f c)" % (last / rel.c))
	check(rel.tau < rel.time - 1.0, "his clock fell behind the station's (%.1f vs %.1f s)" % [rel.tau, rel.time])


func test_par_counts_bobs_own_clock() -> void:
	var l := _level("rel_02")
	var s := LevelSession.new(l)
	check(s.run_solution(l.solution, 30.0) == LevelSession.State.WON, "solution wins")
	near(s.par_clock(), RelView.of(s).tau, 1e-9, "par clock is Bob's")
	check(s.par_clock() < s.elapsed, "and slower than the world's")


func test_every_door_needs_its_idea() -> void:
	var slow := [{"push": [1, 0], "duration": 1.5}, {"push": [0, 0], "duration": 2.0}]
	for id in ["rel_01", "rel_02", "rel_04", "rel_05", "rel_06", "rel_07"]:
		check(_run(id, slow, 40.0).state != LevelSession.State.WON, "%s: a slow Bob does not win" % id)
	var s := _run("rel_03", [{"push": [1, 0], "duration": 0.8}], 10.0)
	check(s.state == LevelSession.State.LOST and s.fail_reason == "melted", "rel_03: slow ice melts (%s)" % s.fail_reason)
	var gate := _run("rel_04", [{"push": [1, 0], "duration": 1.6}], 20.0)
	check(gate.state == LevelSession.State.LOST, "rel_04: too long for the gate at low speed")
	var late := _run("rel_07", [{"push": [0, 0], "duration": 3.5}, {"push": [1, 0], "duration": 20.0}], 5.0)
	check(late.state != LevelSession.State.WON, "rel_07: slow at the flash keeps the door shut")
	var lazy := _run("rel_06", [{"push": [0, 0], "duration": 1.5}, {"push": [1, 0], "duration": 20.0}], 5.0)
	check(lazy.state != LevelSession.State.WON, "rel_06: a late start never catches the friend")


func test_doppler_and_contraction_follow_the_formulas() -> void:
	var s := LevelSession.new(_level("rel_05"))
	var rel := RelView.of(s)
	s.bob.velocity = Vector2(0.6 * rel.c, 0)
	near(rel.doppler(s.bob, 1000.0), 2.0, 1e-6, "towards at 0.6 c: twice the frequency")
	near(rel.doppler(s.bob, -1000.0), 0.5, 1e-6, "away: half")
	near(rel.gamma_of(0.6 * rel.c), 1.25, 1e-6, "gamma at 0.6 c")
