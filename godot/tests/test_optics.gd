extends TestCase
## Chapter 7: the optics layer (lamps, mirrors, glass, prism) and its levels.


func _world(extra: Dictionary) -> Dictionary:
	var w := {
		"bounds": [0, 0, 24, 13],
		"gravity": [0, -6],
		"bob": {"position": [1.5, 1.15]},
		"walls": [{"rect": [0, 0, 24, 1]}],
		"sockets": [{"position": [4, 1.15], "facing": [0, 1], "aim": 90}],
		"goal": {"rect": [20, 1, 2, 2]},
	}
	w.merge(extra, true)
	return w


func _session(extra: Dictionary, rules := {}) -> LevelSession:
	var l := LevelData.from_dict({"id": "t", "domain": "optics", "title": "t",
		"modules": ["mechanics", "optics"], "rules": rules, "world": _world(extra)})
	check(l.is_valid(), "test level valid: %s" % [l.errors])
	return LevelSession.new(l)


## An optics level with a lamp to sit in (Glow Worm has none: Bob shines).
func _lamp_level(l: LevelData) -> bool:
	return l.domain == "optics" and not (l.world_def.get("sockets", []) as Array).is_empty()


## Light the lamp at `deg` and retrace.
func _shine(s: LevelSession, deg: float, socket := 0) -> OpticsModule:
	var light := s.optics()
	light.sockets[socket].lit = true
	light.sockets[socket].aim = deg_to_rad(deg)
	light._update_light()
	return light


func test_mirror_angle_in_equals_angle_out() -> void:
	var s := _session({"mirrors": [{"center": [10, 7], "length": 4, "angle": 0}]})
	var light := _shine(s, 45.0)
	check(light.beams.size() >= 2, "beam reflects")
	var d_in: Vector2 = (light.beams[0].b - light.beams[0].a).normalized()
	var d_out: Vector2 = (light.beams[1].b - light.beams[1].a).normalized()
	near(d_in.angle(), deg_to_rad(45.0), 1e-4, "in at 45")
	near(d_out.angle(), deg_to_rad(-45.0), 1e-4, "out at -45")


func test_snell_and_total_internal_reflection() -> void:
	# Entering glass (n = 1.5) at 60 degrees from the normal.
	var d := Vector2(sin(deg_to_rad(60.0)), -cos(deg_to_rad(60.0)))
	var up := Vector2(0, 1)  # the sim's y points up (Vector2.UP is screen-up)
	var r := OpticsModule.refract(d, up, 1.5)
	near(r.x, sin(deg_to_rad(60.0)) / 1.5, 1e-5, "sin r = sin i / n")
	check(r.y < 0.0, "keeps going down, into the glass")
	# Leaving the same glass at 30 degrees: below the critical angle (41.8), it gets out.
	var out := OpticsModule.refract(Vector2(sin(deg_to_rad(30.0)), cos(deg_to_rad(30.0))), up, 1.5)
	check(out.y > 0.0, "30 degrees inside: escapes")
	near(out.x, 1.5 * 0.5, 1e-5, "sin out = n sin in")
	# At 45 degrees it cannot: the surface is a mirror.
	var tir := OpticsModule.refract(Vector2(sin(PI / 4), cos(PI / 4)), up, 1.5)
	check(tir.y < 0.0, "45 degrees inside: reflected back")
	near(tir.x, sin(PI / 4), 1e-5, "same angle back")


func test_prism_splits_white_and_bends_blue_most() -> void:
	var l := LevelCatalog.load_all().filter(func(x: LevelData) -> bool: return x.id == "light_06")[0] as LevelData
	var s := LevelSession.new(l)
	var light := _shine(s, 45.0)
	var dirs := {}
	for b in light.beams:
		if b.colour in OpticsModule.SPECTRUM:
			dirs[b.colour] = (b.b - b.a).normalized().angle()  # the last piece: out in the air
	check(dirs.size() == 3, "three colours come out: %s" % [dirs.keys()])
	if dirs.size() == 3:
		check(dirs.blue < dirs.green and dirs.green < dirs.red, "blue bends most: %s" % [dirs])
		check(rad_to_deg(dirs.red - dirs.blue) >= 8.0, "fan at least 8 degrees wide (readable on a phone)")
	for i in light.receivers.size():
		check(light.receivers[i].lit, "receiver %d lit by its colour" % i)
	check(light.doors[0].open, "all three open the door")


func test_coloured_receiver_ignores_other_colours() -> void:
	check(OpticsModule._colour_matches("red", "red"), "red wakes red")
	check(OpticsModule._colour_matches("red", "white"), "white holds every colour")
	check(not OpticsModule._colour_matches("red", "blue"), "blue does not wake red")
	check(not OpticsModule._colour_matches("red", "amber"), "Bob's amber is not the key")
	check(OpticsModule._colour_matches("", "amber"), "plain receivers take any light")


func test_lamp_seats_bob_aims_in_steps_and_costs_no_juice() -> void:
	var s := _session({}, {"push_force": 2.5, "fuel": 2.0})
	s.run_solution([{"push": [1, 0], "duration": 1.2}, {"push": [0, 0], "duration": 0.6}], 0.0)
	var light := s.optics()
	check(light.bob_socket == 0, "Bob rolled into the lamp")
	check(light.sockets[0].lit, "and lit it")
	var fuel := s.fuel_left
	s.run_solution([{"push": [cos(deg_to_rad(38.0)), sin(deg_to_rad(38.0))], "duration": 0.5}], 0.0)
	near(rad_to_deg(light.sockets[0].aim), 45.0, 1e-3, "38 degrees snaps to 45")
	near(s.fuel_left, fuel, 1e-6, "aiming is free")
	near_vec(s.bob.position, light.sockets[0].pos, 1e-6, "Bob stays seated while aiming")
	s.run_solution([{"push": [-1, -0.2], "duration": 0.5}], 0.0)
	near(rad_to_deg(light.sockets[0].aim), 45.0, 1e-3, "a drag just below the horizon keeps the aim")
	check(light.bob_socket == 0, "a sideways-down drag is not 'pull back'")
	s.run_solution([{"push": [0, -1], "duration": 0.2}], 0.0)
	check(light.bob_socket == 0, "a short pull does not hop out")
	s.run_solution([{"push": [0, -1], "duration": 0.15}], 0.0)
	check(light.bob_socket == -1, "0.3 s pulling back hops out")
	near(rad_to_deg(light.sockets[0].aim), 45.0, 1e-3, "the beam stays where it was aimed")
	s.run_solution([{"push": [0, 0], "duration": 1.0}], 0.0)
	check(light.bob_socket == -1, "landing back on the lamp does not seat him again")


func test_bumping_the_stand_turns_the_mirror_one_notch() -> void:
	var s := _session({"bob": {"position": [12, 1.15]}, "mirrors": [{"center": [16.6, 4], "length": 2, "angle": 90,
		"step": 7.5, "steps": 4, "pedestal": [16, 1, 1.2, 1.6]}]}, {"push_force": 2.5})
	var light := s.optics()
	s.run_solution([{"push": [1, 0], "duration": 3.0}], 0.0)
	check(light.mirrors[0].k == 1, "pushing against the stand: one notch, got %d" % light.mirrors[0].k)
	near(rad_to_deg(light.mirror_angle(0)), 82.5, 1e-3, "clockwise from the left")
	s.run_solution([{"push": [-1, 0], "duration": 0.5}, {"push": [1, 0], "duration": 2.0}], 0.0)
	check(light.mirrors[0].k == 2, "back off and bump again: next notch")


func test_light_levels_need_the_trick() -> void:
	# Aiming straight at the sleeping lamp must not work where the lesson is
	# that light bounces or bends (and the stored solution must).
	for l in LevelCatalog.load_all():
		if not _lamp_level(l) or l.id == "light_01":
			continue
		var s := LevelSession.new(l)
		var light := s.optics()
		var sock: Dictionary = light.sockets[0]
		var to: Vector2 = light.receivers[0].pos - sock.pos
		var light2 := _shine(s, rad_to_deg(OpticsModule._clamp_aim(to.angle(), sock.facing)))
		check(not light2.receivers[0].lit, "%s: aiming straight at the lamp already works" % l.id)


func test_pit_in_light_01_cannot_be_jumped() -> void:
	var l := LevelCatalog.load_all().filter(func(x: LevelData) -> bool: return x.id == "light_01")[0] as LevelData
	# Run past the lamp's capture by starting beyond it, all juice to the right.
	var s := LevelSession.new(l)
	s.bob.position = Vector2(5.8, 2.15)
	s.run_solution([{"push": [1, 0], "duration": l.fuel + 1.0}], 10.0)
	check(s.state == LevelSession.State.LOST, "a full-tank run-up still drops into the pit")


func test_light_solutions_forgive_a_sloppy_aim() -> void:
	# A thumb is not a protractor: every stored aim also wins 6 degrees off.
	for l in LevelCatalog.load_all():
		if not _lamp_level(l):
			continue
		for off in [-6.0, 6.0]:
			var plan := l.solution.duplicate(true)
			for seg in plan:
				var p := Vector2(float(seg.push[0]), float(seg.push[1]))
				if p.length() > 0.5 and absf(p.x) > 0.05 and p.y > 0.05:
					p = p.rotated(deg_to_rad(off))
					seg.push = [p.x, p.y]
			var s := LevelSession.new(l)
			check(s.run_solution(plan) == LevelSession.State.WON, "%s: aim %+d degrees loses" % [l.id, off])


func test_light_is_cheap_to_trace() -> void:
	# Every level's light at every aim stays well inside the segment budget.
	for l in LevelCatalog.load_all():
		if not _lamp_level(l):
			continue
		var s := LevelSession.new(l)
		for k in range(-6, 7):
			var light := _shine(s, 90.0 + 15.0 * k)
			check(light.beams.size() < OpticsModule.MAX_SEGMENTS, "%s: %d segments" % [l.id, light.beams.size()])


func test_sitting_down_alone_never_solves_a_light_level() -> void:
	# The player must aim: the lamp's starting direction must not wake anything.
	for l in LevelCatalog.load_all():
		if not _lamp_level(l):
			continue
		var s := LevelSession.new(l)
		var light := s.optics()
		light.sockets[0].lit = true
		light._update_light()
		for r in light.receivers:
			check(not r.lit, "%s: the lamp's start aim already wakes a receiver" % l.id)


func test_hop_out_mutes_the_stick_briefly() -> void:
	var s := _session({"bob": {"position": [4, 1.15], "socket": 0}}, {"push_force": 2.5, "fuel": 2.0})
	var fuel := s.fuel_left
	s.run_solution([{"push": [0, -1], "duration": 0.5}], 0.0)
	check(s.optics().bob_socket == -1, "hopped out")
	near(s.fuel_left, fuel, 0.05, "the still-held pull burns (almost) no juice")
	var s2 := _session({"bob": {"position": [4, 1.15], "socket": 0}})
	s2.run_solution([{"push": [cos(deg_to_rad(-30.0)), sin(deg_to_rad(-30.0))], "duration": 0.5}], 0.0)
	near(rad_to_deg(s2.optics().sockets[0].aim), 90.0, 1e-3, "a drag below the horizon does not aim")
