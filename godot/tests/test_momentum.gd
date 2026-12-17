extends TestCase
## Chapter 8: the collisions layer (pucks, plates, doors, pebbles) and its levels.


func _session(extra: Dictionary, rules := {}, dims := 2) -> LevelSession:
	var w := {
		"bounds": [0, 0, 30, 12],
		"bounds_restitution": 1.0,
		"bob": {"position": [2, 6]},
		"goal": {"rect": [27, 1, 2, 2]},
	}
	w.merge(extra, true)
	var l := LevelData.from_dict({"id": "t", "domain": "momentum", "title": "t", "dimensions": dims,
		"modules": ["mechanics", "momentum"], "rules": rules, "world": w})
	check(l.is_valid(), "test level valid: %s" % [l.errors])
	return LevelSession.new(l)


func _coast(s: LevelSession, seconds: float) -> void:
	for i in int(seconds / LevelSession.DT):
		s._step()


func test_equal_masses_swap_velocities_head_on() -> void:
	var s := _session({"bob": {"position": [2, 6], "velocity": [3, 0]}, "pucks": [{"position": [8, 6]}]})
	_coast(s, 3.0)
	var puck := s.momentum().pucks[0]
	near(s.bob.velocity.length(), 0.0, 1e-3, "Bob stops dead")
	near(puck.velocity.x, 3.0, 1e-3, "the puck leaves with Bob's speed")


func test_heavy_body_barely_moves_and_bob_bounces_back() -> void:
	var s := _session({"bob": {"position": [2, 6], "velocity": [3, 0]},
		"pucks": [{"position": [8, 6], "mass": 4, "radius": 0.8}]})
	_coast(s, 3.0)
	var rock := s.momentum().pucks[0]
	# Elastic: v_bob = (1 - 4) / 5 * 3, v_rock = 2 / 5 * 3.
	near(s.bob.velocity.x, -1.8, 1e-3, "Bob bounces back")
	near(rock.velocity.x, 1.2, 1e-3, "the rock creeps on")


func test_momentum_is_conserved_in_a_glancing_hit() -> void:
	var s := _session({"bob": {"position": [2, 6], "velocity": [3, 0.4]},
		"pucks": [{"position": [8, 6.3], "mass": 2}, {"position": [12, 4], "mass": 0.5}]})
	var before := s.momentum().total_momentum()
	_coast(s, 2.5)
	near_vec(s.momentum().total_momentum(), before, 1e-3, "momentum before = after")
	var p := s.momentum().pucks[0]
	check(absf(p.velocity.angle()) > 0.1, "a glancing hit sends the puck off at an angle")


func test_cradle_passes_momentum_through_the_row() -> void:
	var row := []
	for i in 4:
		row.append({"position": [8.0 + i * 0.9, 6.0]})
	var s := _session({"bob": {"position": [2, 6], "velocity": [2, 0]}, "pucks": row}, {}, 1)
	_coast(s, 4.0)
	var mom := s.momentum()
	for i in 3:
		near(mom.pucks[i].velocity.x, 0.0, 0.02, "puck %d stays" % i)
	near(mom.pucks[3].velocity.x, 2.0, 0.02, "the last puck flies off")
	near(s.bob.velocity.x, 0.0, 0.02, "Bob stays")


func test_sticky_puck_catches_bob_and_both_slow_down() -> void:
	var s := _session({"bob": {"position": [2, 6], "velocity": [4, 0]},
		"pucks": [{"position": [8, 6], "mass": 3, "sticky": true}]})
	_coast(s, 3.0)
	var blob := s.momentum().pucks[0]
	check(s.momentum().stuck_to == 0, "Bob is stuck")
	near(s.bob.velocity.x, 1.0, 1e-3, "m v = (m + M) v'")
	near_vec(blob.velocity, s.bob.velocity, 1e-4, "they move as one")


func test_throwing_pebbles_pushes_bob_the_other_way() -> void:
	var s := _session({"bob": {"position": [10, 6], "pebbles": 4, "pebble_mass": 0.25}}, {"fuel": 4})
	near(s.bob.mass, 2.0, 1e-6, "Bob carries his pebbles")
	var before := s.momentum().total_momentum()
	check(s.run_solution([{"push": [1, 0], "duration": 0.2}], 0.0) == LevelSession.State.PLAYING, "still playing")
	var mom := s.momentum()
	check(mom.pebbles_left == 3, "one pebble per THROW_EVERY: %d left" % mom.pebbles_left)
	near(s.bob.mass, 1.75, 1e-6, "Bob got lighter")
	near(s.bob.velocity.x, 0.25 * MomentumModule.THROW_SPEED / 1.75, 1e-4, "recoil = m u / M")
	near_vec(mom.total_momentum(), before, 1e-4, "momentum is conserved")
	near(s.fuel_fraction(), 0.75, 1e-6, "the tank shows pebbles")
	check(s.bob.thrust == Vector2.ZERO, "no juice thrust in a pebble level")


func test_heavy_plate_ignores_light_pucks_and_opens_its_door() -> void:
	var s := _session({
		"pucks": [{"position": [6, 9], "velocity": [4, 0], "mass": 1}, {"position": [6, 3], "velocity": [4, 0], "mass": 3}],
		"plates": [{"rect": [12, 8, 2, 2], "mass": 2}, {"rect": [12, 2, 2, 2], "mass": 2}],
		"doors": [{"rect": [20, 0, 1, 12], "needs": [0]}, {"rect": [22, 0, 1, 12], "needs": [1]}],
	})
	_coast(s, 2.0)
	var mom := s.momentum()
	check(not mom.plates[0].down, "a light puck does not press a heavy plate")
	check(mom.plates[1].down, "a heavy one does")
	check(not mom.doors[0].open and mom.doors[1].open, "each door follows its plate")


func test_closed_doors_stop_bob_and_pucks() -> void:
	var s := _session({"bob": {"position": [2, 6], "velocity": [4, 0]},
		"pucks": [{"position": [2, 3], "velocity": [4, 0]}],
		"doors": [{"rect": [10, 0, 1, 12], "needs": [0]}], "plates": [{"rect": [28, 10, 1, 1]}]})
	_coast(s, 4.0)
	check(s.bob.position.x < 10.0, "Bob stays left of the door")
	check(s.momentum().pucks[0].position.x < 10.0, "so does the puck")


func test_chapter_levels_teach_their_lesson() -> void:
	# The roadmap's ahas, checked on the shipped levels.
	var by_id := {}
	for l in LevelCatalog.load_all():
		by_id[l.id] = l
	for id: String in ["mom_01", "mom_02", "mom_03", "mom_04", "mom_05", "mom_06"]:
		check(by_id.has(id), "%s exists" % id)
	if not by_id.has("mom_01"):
		return
	# mom_01: braking with juice instead of hitting Rob is too slow.
	var brake := LevelSession.new(by_id.mom_01)
	var half := float(by_id.mom_01.fuel) * 0.5
	var plan := [{"push": [1, 0], "duration": half}, {"push": [0, 0], "duration": 1.0},
		{"push": [-1, 0], "duration": half}]
	check(brake.run_solution(plan) != LevelSession.State.WON, "mom_01 cannot be won by braking")


func test_light_touch_only_aims() -> void:
	# Game-designer review: the cue line must be visible before Bob moves.
	var s := _session({"pucks": [{"position": [12, 6]}]}, {"fuel": 1.0, "push_force": 3})
	s.run_solution([{"push": [0.3, 0], "duration": 1.0}], 0.0)
	near(s.bob.velocity.length(), 0.0, 1e-6, "a light touch does not push")
	near(s.fuel_left, 1.0, 1e-6, "and costs no juice")
	s.run_solution([{"push": [0.6, 0], "duration": 0.2}], 0.0)
	check(s.bob.velocity.x > 0.0, "a firmer push does")
