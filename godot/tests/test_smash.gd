extends TestCase
## Chapter "Smash!" (SmashLayer in EMModule): launcher stops, decays, pair
## production, annihilation and the collider. Each puzzle has one answer
## among its stops, and charge and momentum come out as they went in.

const FIRE := [{"push": [0, -1], "duration": 0.4}]


func _level(id: String) -> LevelData:
	for l in LevelCatalog.load_all():
		if l.id == id:
			return l
	return null


## Play level `id` firing from launcher stop `stop`; returns the session.
func _shot(id: String, stop: int) -> LevelSession:
	var s := LevelSession.new(_level(id))
	s.em().smash.stop = stop
	s.run_solution(FIRE, 30.0)
	return s


func _winning_stops(id: String) -> Array[int]:
	var out: Array[int] = []
	for i in _level(id).em_stops():
		if _shot(id, i).state == LevelSession.State.WON:
			out.append(i)
	return out


func test_each_launcher_level_has_exactly_one_answer() -> void:
	var want := {"track_02": [2], "track_03": [2], "track_04": [3], "track_06": [2]}
	for id: String in want:
		var got := _winning_stops(id)
		check(got == want[id], "%s: winning stops %s, want %s" % [id, got, want[id]])
		check(LevelSession.new(_level(id)).em().smash.stop not in want[id], "%s: does not start on the answer" % id)


func test_stick_picks_stops_one_per_flick_and_holding_down_fires() -> void:
	var s := LevelSession.new(_level("track_02"))
	s.run_solution([{"push": [1, 0], "duration": 0.5}], 0.0)
	check(s.em().smash.stop == 1, "a held flick moves one stop, not more")
	check(s.em().smash.holding and s.bob.velocity == Vector2.ZERO, "still in the launcher")
	s.run_solution([{"push": [0, 0], "duration": 0.1}, {"push": [0, -1], "duration": 0.2}], 0.0)
	check(s.em().smash.holding, "a short pull does not fire")
	s.run_solution([{"push": [0, -1], "duration": 0.2}], 0.0)
	check(not s.em().smash.holding and is_equal_approx(s.bob.velocity.length(), 3.0), "fired at stop 1: 3 m/s")


func test_curl_tells_the_charge() -> void:
	var l := _level("track_01")
	var s := LevelSession.new(l)
	s.run_solution([{"push": [0, 0], "duration": 1.5}], 0.0)
	check(s.bob.velocity.y < 0.0, "minus curls down")
	var f := LevelSession.new(l)
	f.use_ability()
	f.run_solution([{"push": [0, 0], "duration": 1.5}], 0.0)
	check(f.bob.velocity.y > 0.0, "flipped to plus, curls up")
	for late in [0.0, 0.5, 1.0]:
		var w := LevelSession.new(l)
		w.run_solution([{"push": [0, 0], "duration": late}, {"ability": true, "push": [0, 0], "duration": 0.1}], 20.0)
		check(w.state == LevelSession.State.WON, "a flip %.1f s in still wins (before the field)" % late)
	near(f.bob.velocity.length(), 4.0, 1e-3, "a magnet never changes the speed")


func test_decay_and_pair_keep_the_total_charge() -> void:
	for id in ["track_03", "track_04"]:
		var s := _shot(id, 2 if id == "track_03" else 3)
		var sm := s.em().smash
		check(sm.products.size() == 1, "%s: one partner track" % id)
		check(s.em().bob_charge + int(sm.products[0].charge) == 0, "%s: plus and minus add up to zero" % id)


func test_neutral_bob_ignores_the_magnet() -> void:
	var s := _shot("track_03", 0)
	check(s.em().bob_charge == 0, "missed the V: still neutral")
	check(absf(s.bob.velocity.y) < 1e-3 or s.state == LevelSession.State.LOST, "flew straight")


func test_flashes_fly_back_to_back_and_collider_conserves_momentum() -> void:
	var a := LevelSession.new(_level("track_05"))
	a.run_solution(_level("track_05").solution, 30.0)
	var p: Array = a.em().smash.products
	check(p.size() == 2 and ((p[0].vel as Vector2) + (p[1].vel as Vector2)).length() < 1e-4, "two flashes, back to back")
	check(a.state == LevelSession.State.WON, "both gates lit")
	var c := LevelSession.new(_level("track_06"))
	c.em().smash.stop = 3  # 5 m/s against 4 m/s: the products drift
	c.run_solution(FIRE, 0.0)
	var anti: Vector2 = c.em().smash.antis[0].vel
	var bob_in := c.bob.velocity
	c.run_solution([], 4.0)
	var q: Array = c.em().smash.products
	check(q.size() == 2, "a collision made two products")
	if q.size() == 2:
		var out: Vector2 = (q[0].v0 as Vector2) + (q[1].v0 as Vector2)
		check(out.is_equal_approx(bob_in + anti), "momentum out %s = in %s" % [out, bob_in + anti])
		check(int(q[0].charge) + int(q[1].charge) == 0, "charge out is zero")
	check(c.state != LevelSession.State.WON, "drifting products miss a gate")
