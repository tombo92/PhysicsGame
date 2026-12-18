extends TestCase
## Chapter 9: the heat layer (zones, flows, stove sockets, pistons, ice) and its levels.


func _session(extra: Dictionary, rules := {}) -> LevelSession:
	var w := {
		"bounds": [0, 0, 24, 13],
		"gravity": [0, -6],
		"bob": {"position": [2, 1.15]},
		"walls": [{"rect": [0, 0, 24, 1]}],
		"zones": [{"rect": [0, 1, 8, 12], "temp": 0.2, "lift": 10}],
		"heaters": [{"position": [4, 1.15], "zone": 0}],
		"goal": {"rect": [20, 1, 2, 2]},
	}
	w.merge(extra, true)
	var l := LevelData.from_dict({"id": "t", "domain": "thermo", "title": "t",
		"modules": ["mechanics", "thermo"], "rules": rules, "world": w})
	check(l.is_valid(), "test level valid: %s" % [l.errors])
	return LevelSession.new(l)


func _hold(s: LevelSession, push: Vector2, seconds: float) -> void:
	s.run_solution([{"push": [push.x, push.y], "duration": seconds}], 0.0)


func test_bob_sits_in_the_stove_and_heats_with_the_stick() -> void:
	var roll := _session({})
	_hold(roll, Vector2(1, 0), 1.5)
	check(roll.thermo().is_holding_bob(), "Bob rolls into the stove")
	var s := _session({"bob": {"position": [2, 1.15], "heater": 0}})
	var heat := s.thermo()
	_hold(s, Vector2(1, 0), 1.0)
	near(heat.zones[0].temp, 0.7, 0.02, "full right heats by HEAT_RATE per second")
	_hold(s, Vector2(-1, 0), 0.4)
	near(heat.zones[0].temp, 0.5, 0.02, "left cools")
	_hold(s, Vector2(0, -1), 0.35)
	check(not heat.is_holding_bob(), "pulling down hops out")
	check(s.bob.velocity.y > 0.0, "upwards")


func test_hot_gas_lifts_bob_cold_gas_does_not() -> void:
	var cold := _session({"bob": {"position": [6, 3]}, "heaters": []})
	cold.run_solution([], 2.0)
	check(cold.bob.position.y < 1.5, "cold gas: Bob sinks to the floor")
	var hot_gas := [{"rect": [0, 1, 8, 12], "temp": 0.9, "lift": 10}]
	var hot := _session({"bob": {"position": [6, 3]}, "heaters": [], "zones": hot_gas})
	hot.run_solution([], 2.0)
	check(hot.bob.position.y > 4.0, "hot gas: Bob floats up (%.1f)" % hot.bob.position.y)


func test_heat_flows_from_hot_to_cold_and_nothing_is_lost() -> void:
	var s := _session({"heaters": [], "zones": [{"rect": [0, 1, 4, 12], "temp": 1.0}, {"rect": [4, 1, 4, 12], "temp": 0.0},
		{"rect": [8, 1, 4, 12], "temp": 0.0}], "flows": [{"a": 0, "b": 1, "rate": 0.5}, {"a": 1, "b": 2, "rate": 0.5}]})
	var heat := s.thermo()
	s.run_solution([], 1.0)
	check(heat.zones[1].temp > heat.zones[2].temp and heat.zones[2].temp > 0.0, "it spreads, nearest first")
	s.run_solution([], 30.0)
	near(heat.zones[0].temp, heat.zones[2].temp, 0.01, "it evens out")
	near(heat.total_heat(), 1.0, 1e-6, "nothing is lost")


func test_piston_rises_with_its_zone_and_carries_its_stove() -> void:
	var s := _session({"pistons": [{"zone": 0, "rect": [3, 1, 2, 0.4], "rise": 4}],
		"heaters": [{"position": [4, 1.55], "zone": 0, "piston": 0}], "bob": {"position": [2, 1.15], "heater": 0}})
	var heat := s.thermo()
	near(heat.pistons[0].rect.position.y, 1.8, 1e-4, "lid at T = 0.2")
	_hold(s, Vector2(1, 0), 1.6)
	check(heat.is_holding_bob(), "seated on the lid")
	check(heat.pistons[0].rect.position.y > 4.0, "the lid went up")
	near_vec(s.bob.position, heat.heater_pos(0), 1e-4, "Bob rides along")


func test_ice_melts_once_its_zone_is_warm_enough() -> void:
	var s := _session({"ice": [{"rect": [10, 1, 1, 4], "zone": 0, "melt": 0.6}],
		"zones": [{"rect": [0, 1, 12, 12], "temp": 0.2}]})
	var heat := s.thermo()
	_hold(s, Vector2(1, 0), 1.5)
	check(not heat.ice[0].melted, "not yet")
	_hold(s, Vector2(1, 0), 1.0)
	check(heat.ice[0].melted, "melted at 0.6")
	_hold(s, Vector2(-1, 0), 1.5)
	check(heat.ice[0].melted, "melted for good")


func test_sitting_in_the_stove_costs_no_juice() -> void:
	var s := _session({"bob": {"position": [2, 1.15], "heater": 0}}, {"fuel": 1.0, "push_force": 3})
	var before := s.fuel_left
	check(s.thermo().is_holding_bob(), "seated")
	_hold(s, Vector2(1, 0), 1.0)
	near(s.fuel_left, before, 1e-6, "knob work is free")


func test_chapter_levels_exist_and_need_the_stove() -> void:
	var by_id := {}
	for l in LevelCatalog.load_all():
		by_id[l.id] = l
	for id: String in ["thermo_01", "thermo_02", "thermo_03", "thermo_04"]:
		check(by_id.has(id), "%s exists" % id)
		if not by_id.has(id):
			continue
		# Without ever touching the knob nothing changes enough to win:
		# every stored plan must sit in a stove at some point.
		var s := LevelSession.new(by_id[id])
		var seated := false
		for seg in by_id[id].solution:
			var p: Array = seg.push
			s.set_push(Vector2(float(p[0]), float(p[1])))
			for i in int(round(float(seg.duration) / LevelSession.DT)):
				if s.state != LevelSession.State.PLAYING:
					break
				s._step()
				seated = seated or s.thermo().is_holding_bob()
		check(seated, "%s: the solution uses a stove" % id)


func test_a_hop_straight_back_down_lands_in_the_stove_again() -> void:
	# Game-designer review: an early hop must not strand Bob next to the stove.
	var s := _session({"bob": {"position": [2, 1.15], "heater": 0}}, {"fuel": 1.0})
	_hold(s, Vector2(0, -1), 0.35)
	check(not s.thermo().is_holding_bob(), "hopped out")
	_hold(s, Vector2.ZERO, 1.5)
	check(s.thermo().is_holding_bob(), "and dropped back into the seat")
	var away := _session({"bob": {"position": [2, 1.15], "heater": 0}}, {"fuel": 1.0})
	away.run_solution([{"push": [0, -1], "duration": 0.35}, {"push": [1, 0], "duration": 0.3},
		{"push": [0, 0], "duration": 1.2}], 0.0)
	check(not away.thermo().is_holding_bob(), "leaving sideways still works")


func _cycles(n: int, heat := 1.3) -> Array:
	var a := []
	for i in n:
		a.append_array([{"push": [1, 0], "duration": heat}, {"push": [-1, 0], "duration": heat}])
	return a


func test_ratchet_climbs_one_notch_per_full_cycle() -> void:
	var s := _session({"bob": {"position": [2, 1.15], "heater": 0},
		"zones": [{"rect": [3, 1, 2, 1], "temp": 0.2}],
		"pistons": [{"zone": 0, "rect": [3, 2, 2, 0.3], "rise": 0.8}],
		"ratchets": [{"piston": 0, "rect": [6, 1, 3, 1], "notch": 1.0, "notches": 3, "cold": 0.25, "hot": 0.75}]})
	var r: Dictionary = s.thermo().ratchets[0]
	_hold(s, Vector2(1, 0), 0.6)
	check(r.rect.position.y > 1.2 and int(r.count) == 0, "heating pushes the carriage up mid-stroke")
	_hold(s, Vector2(1, 0), 3.0)
	check(int(r.count) == 1, "a full stroke clicks one notch, more heat adds nothing")
	near(r.rect.position.y, 2.0, 1e-4, "held at one notch")
	_hold(s, Vector2(-1, 0), 0.6)
	near(r.rect.position.y, 2.0, 1e-4, "cooling: the pawl holds")
	_hold(s, Vector2(1, 0), 1.0)
	check(int(r.count) == 1, "re-heating without a full cool-down does nothing")
	_hold(s, Vector2(-1, 0), 2.0)
	s.run_solution(_cycles(4, 1.8), 0.0)
	check(int(r.count) == 3, "never past the last notch")
	near(r.rect.position.y, 4.0, 1e-4, "three notches up")


func test_tiny_engine_needs_all_three_cycles() -> void:
	var l: LevelData = null
	for x in LevelCatalog.load_all():
		if x.id == "thermo_06":
			l = x
	check(l != null, "thermo_06 exists")
	if l == null:
		return
	for n in 4:
		var wins := 0
		for wait in [0.0, 0.2, 0.4]:
			for dur in [0.8, 1.2, 2.0]:
				var plan := _cycles(n)
				plan.append_array([{"push": [0, -1], "duration": 0.35}, {"push": [0, 0], "duration": wait},
					{"push": [1, 0], "duration": dur}])
				if LevelSession.new(l).run_solution(plan, 15.0) == LevelSession.State.WON:
					wins += 1
		if n < 3:
			check(wins == 0, "%d cycles are not enough" % n)
		else:
			check(wins >= 8, "three cycles, then hop and steer: forgiving (%d/9)" % wins)
