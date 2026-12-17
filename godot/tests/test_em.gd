extends TestCase
## Chapters 5 and 6: the electricity and magnetism layer and its levels.


func _session(extra: Dictionary, rules := {}) -> LevelSession:
	var w := {
		"bounds": [0, 0, 24, 13],
		"gravity": [0, 0],
		"bob": {"position": [4, 6.5]},
		"goal": {"rect": [22, 0, 2, 2]},
	}
	w.merge(extra, true)
	var l := LevelData.from_dict({"id": "t", "domain": "em", "title": "t",
		"modules": ["mechanics", "em"], "rules": rules, "world": w})
	check(l.is_valid(), "test level valid: %s" % [l.errors])
	return LevelSession.new(l)


func _by_id() -> Dictionary:
	var out := {}
	for l in LevelCatalog.load_all():
		out[l.id] = l
	return out


func test_opposites_attract_likes_repel_neutral_ignores() -> void:
	var ball := [{"position": [8, 6.5], "charge": 20, "core": 0.5}]
	for q in [-1, 0, 1]:
		var s := _session({"bob": {"position": [4, 6.5], "charge": q}, "charges": ball})
		s.run_solution([], 0.5)
		var moved := s.bob.position.x - 4.0
		if q < 0:
			check(moved > 0.1, "minus is pulled towards the plus (%.2f)" % moved)
		elif q > 0:
			check(moved < -0.1, "plus is pushed away (%.2f)" % moved)
		else:
			near(moved, 0.0, 1e-6, "neutral Bob feels nothing")


func test_coulomb_falls_off_with_the_square_of_the_distance() -> void:
	var s := _session({"charges": [{"position": [0, 0], "charge": 8, "core": 0.2}]})
	var em := s.em()
	near(em.e_field(Vector2(2, 0)).x, 2.0, 1e-6, "8 / 2^2")
	near(em.e_field(Vector2(4, 0)).x, 0.5, 1e-6, "twice as far, a quarter")


func test_pads_set_the_charge_and_ground_takes_it_away() -> void:
	var s := _session({"chargers": [{"rect": [5, 6, 1, 1], "charge": -1}, {"rect": [8, 6, 1, 1], "charge": 0},
		{"rect": [11, 6, 1, 1], "charge": 1}]}, {"push_force": 3})
	var em := s.em()
	s.run_solution([{"push": [1, 0], "duration": 0.5}], 0.0)
	var seen := []
	for i in 600:
		s._step()
		if seen.is_empty() or seen[seen.size() - 1] != em.bob_charge:
			seen.append(em.bob_charge)
	check(seen == [0, -1, 0, 1], "wool, ground, glass in order: %s" % [seen])


func test_even_field_between_plates_cancels_gravity_for_a_minus() -> void:
	var cap := [{"rect": [0, 0, 24, 13], "field": [0, -6]}]
	var minus := _session({"gravity": [0, -6], "bob": {"position": [4, 6.5], "charge": -1}, "capacitors": cap})
	minus.run_solution([], 1.0)
	near(minus.bob.position.y, 6.5, 1e-4, "weightless")
	var plus := _session({"gravity": [0, -6], "bob": {"position": [4, 6.5], "charge": 1}, "capacitors": cap})
	plus.run_solution([], 0.5)
	near(plus.bob.position.y, 6.5 - 0.5 * 12.0 * 0.25, 0.1, "a plus falls twice as fast")


func test_magnet_turns_a_moving_charge_in_a_circle_without_changing_speed() -> void:
	var s := _session({"bob": {"position": [12, 6.5], "velocity": [2, 0], "charge": 1},
		"magnets": [{"rect": [0, 0, 24, 13], "b": 1}]})
	var start := s.bob.position
	var lowest := INF
	for i in int(PI * 2.0 / LevelSession.DT):
		s._step()
		lowest = minf(lowest, s.bob.position.y)
		if absf(s.bob.velocity.length() - 2.0) > 1e-3:
			check(false, "speed changed: %.4f" % s.bob.velocity.length())
			break
	near(lowest, 6.5 - 4.0, 0.05, "radius m v / (q B) = 2: the circle dips 4 m below")
	check(s.bob.position.distance_to(start) < 0.1, "one period later he is back (%s)" % [s.bob.position])
	var still := _session({"bob": {"position": [12, 6.5], "charge": 1}, "magnets": [{"rect": [0, 0, 24, 13], "b": 1}]})
	still.run_solution([], 1.0)
	near_vec(still.bob.position, Vector2(12, 6.5), 1e-6, "a resting charge feels no magnet")


func test_loop_lights_only_for_a_fast_charged_bob_and_opens_its_door() -> void:
	var w := {"bob": {"position": [4, 6.5], "velocity": [3, 0]}, "coils": [{"rect": [8, 5, 1, 3]}],
		"doors": [{"rect": [15, 0, 1, 13], "needs": [0]}]}
	var neutral := _session(w)
	neutral.run_solution([], 3.0)
	check(not neutral.em().coils[0].lit, "neutral: no current")
	w.bob.charge = -1
	var charged := _session(w)
	charged.run_solution([], 3.0)
	check(charged.em().coils[0].lit, "charged and fast: current")
	check(charged.em().doors[0].open, "the door opens")
	var slow := _session({"bob": {"position": [4, 6.5], "velocity": [0.5, 0], "charge": 1},
		"coils": [{"rect": [5, 5, 1, 3]}]})
	slow.run_solution([], 6.0)
	check(not slow.em().coils[0].lit, "too slow: nothing")


## A neutral Bob (pads removed, start charge 0) cannot win these levels
## with their stored plan, and a charged one can: the charge is the point.
## (mag_02 is left out: a neutral Bob would fly through the speed filter at
## any speed, which is right; Bob is always charged there.)
func test_chapter_levels_need_the_charge() -> void:
	var by_id := _by_id()
	for id: String in ["em_01", "em_02", "em_03", "mag_01", "mag_03"]:
		check(by_id.has(id), "%s exists" % id)
		if not by_id.has(id):
			continue
		var l: LevelData = by_id[id]
		check(LevelSession.new(l).run_solution(l.solution) == LevelSession.State.WON, "%s: stored plan wins" % id)
		var d: Dictionary = l.world_def.duplicate(true)
		d.erase("chargers")
		d.bob.erase("charge")
		var flat := LevelData.from_dict({"id": l.id, "domain": "em", "title": "t", "modules": ["mechanics", "em"],
			"rules": {"push_force": l.push_force, "fuel": l.fuel, "time_limit": l.time_limit}, "world": d})
		check(LevelSession.new(flat).run_solution(l.solution) != LevelSession.State.WON,
			"%s: without a charge the same plan does not win" % id)


func test_grounded_needs_the_ground_plate() -> void:
	var l: LevelData = _by_id()["em_04"]
	for plan: Array in [[{"push": [1, 0], "duration": 0.6}], [{"push": [1, 0], "duration": 1.5}], []]:
		check(LevelSession.new(l).run_solution(plan) != LevelSession.State.WON, "charged Bob is caught: %s" % [plan])


func test_speed_check_window_is_forgiving_but_not_free() -> void:
	var l: LevelData = _by_id()["mag_02"]
	var wins := 0
	for k in 11:
		var d := 1.0 + 0.06 * k
		if LevelSession.new(l).run_solution([{"push": [1, 0], "duration": d}]) == LevelSession.State.WON:
			wins += 1
	check(wins >= 4 and wins <= 9, "some speeds pass, not all (%d of 11)" % wins)


# ── Abilities (docs/design/abilities.md) ────────────────────────────────

func test_brake_stops_bob_and_costs_juice_for_the_speed() -> void:
	var l := LevelData.from_dict({"id": "t", "domain": "em", "title": "t", "modules": ["mechanics", "em"],
		"rules": {"push_force": 3, "fuel": 2.0, "abilities": ["brake"]},
		"world": {"bounds": [0, 0, 24, 13], "bob": {"position": [2, 6.5], "velocity": [3, 0]},
			"goal": {"rect": [22, 0, 2, 2]}}})
	var s := LevelSession.new(l)
	check(s.use_ability(), "brake fires")
	near(s.bob.velocity.length(), 0.0, 1e-6, "stopped")
	near(s.fuel_left, 1.0, 1e-6, "3 m/s at 3 N cost 1 s of juice")
	check(not s.use_ability(), "nothing to brake")
	var none := LevelSession.new(l)
	none.abilities = PackedStringArray()
	check(not none.use_ability(), "not unlocked: nothing happens")


func test_flip_swaps_the_charge_only_when_charged() -> void:
	var s := _session({"bob": {"position": [4, 6.5], "charge": 1}}, {"abilities": ["flip"]})
	check(s.use_ability() and s.em().bob_charge == -1, "plus to minus")
	check(s.use_ability() and s.em().bob_charge == 1, "and back")
	var neutral := _session({}, {"abilities": ["flip"]})
	check(not neutral.use_ability(), "neutral has nothing to flip")


func test_abilities_unlock_with_their_section() -> void:
	var l: LevelData = _by_id()["mag_04"]
	check(Abilities.usable(l, PackedStringArray(["fields"])).is_empty(), "flip not yet earned")
	check(Abilities.usable(l, PackedStringArray(["induction"])) == PackedStringArray(["flip"]), "earned by mag_03")
	var known := PackedStringArray()
	for id: String in ["mag_01", "mag_02", "mag_03"]:
		known.append_array(_by_id()[id].physics_unlock)
	known.append_array(_by_id()["mag_03"].concepts)
	check(known.has("induction"), "the wire loop level teaches induction")


## S-Bend needs the flip; em_03 allows the brake and is solvable both with
## and without it.
func test_levels_with_abilities_with_and_without() -> void:
	var by_id := _by_id()
	var s_bend: LevelData = by_id["mag_04"]
	check(LevelSession.new(s_bend).run_solution(s_bend.solution) == LevelSession.State.WON, "S-Bend: with the flip")
	var without := LevelSession.new(s_bend)
	without.abilities = PackedStringArray()
	check(without.run_solution(s_bend.solution) != LevelSession.State.WON, "S-Bend: no flip, no win")
	for plan: Array in [[], [{"push": [1, 0], "duration": 0.1}], [{"push": [0.7, 0.7], "duration": 0.1}]]:
		check(LevelSession.new(s_bend).run_solution(plan) != LevelSession.State.WON, "S-Bend: juice alone fails")
	var plates: LevelData = by_id["em_03"]
	var braked := [{"push": [1, 0], "duration": 0.5}, {"push": [0, 0], "duration": 3.5}, {"push": [0, 1], "duration": 0.4},
		{"push": [0, 0], "duration": 1.0}, {"ability": "brake", "push": [1, 0], "duration": 0.3}]
	var off := LevelSession.new(plates)
	off.abilities = PackedStringArray()
	check(off.run_solution(plates.solution) == LevelSession.State.WON, "em_03 without the brake (stored plan)")
	check(LevelSession.new(plates).run_solution(braked) == LevelSession.State.WON, "em_03 with the brake")
