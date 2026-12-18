extends TestCase
## Bob's seven abilities (docs/design/abilities.md): what each one does, that
## each unlocks at the end of its section, and that each has a level right
## after that needs it (Tom, 2026-12-18: "the abilities get lost").


func _session(modules: Array, world: Dictionary, rules := {}) -> LevelSession:
	var w := {"bounds": [0, 0, 24, 13], "gravity": [0, 0], "bob": {"position": [4, 6.5]},
		"goal": {"rect": [22, 0, 2, 2]}}
	w.merge(world, true)
	var l := LevelData.from_dict({"id": "t", "domain": "mechanics", "title": "t",
		"modules": ["mechanics"] + modules, "rules": rules, "world": w})
	check(l.is_valid(), "test level valid: %s" % [l.errors])
	return LevelSession.new(l)


func _by_id() -> Dictionary:
	var out := {}
	for l in LevelCatalog.load_all():
		out[l.id] = l
	return out


func test_alpha_kick_goes_where_the_stick_points_three_times() -> void:
	var s := _session(["nuclear"], {}, {"fuel": 0, "abilities": ["alpha"]})
	s.set_push(Vector2(0, 1))
	check(s.use_ability(), "kick")
	near(s.bob.velocity.y, AbilityPower.ALPHA_KICK, 1e-6, "up, as aimed, without juice")
	check(s.use_ability() and s.use_ability(), "two more")
	check(not s.use_ability(), "three nuclei, then nothing")


func test_pebble_recoils_and_presses_a_plate() -> void:
	var s := _session(["momentum"], {"plates": [{"rect": [10, 6, 1, 1], "mass": 0.1}],
		"doors": [{"rect": [20, 0, 0.5, 13], "needs": [0]}]}, {"abilities": ["pebble"]})
	s.set_push(Vector2(1, 0))
	s.set_push(Vector2.ZERO)
	check(s.use_ability(), "throw")
	check(s.bob.velocity.x < -0.9, "Bob drifts back: recoil")
	var p := s.bob.mass * s.bob.velocity + AbilityPower.PEBBLE_MASS * s.momentum().pucks[-1].velocity
	near(p.length(), 0.0, 1e-6, "momentum before (0) = after")
	s.run_solution([], 2.0)
	check(s.momentum().doors[0].open, "the pebble pressed the plate")


func test_hum_opens_a_gate_nearby_only() -> void:
	var far := _session(["wave"], {"gates": [{"rect": [20, 0, 1, 13], "period": 1000, "open_at": 600}]},
		{"fuel": 2, "abilities": ["hum"]})
	check(not far.use_ability(), "nothing in earshot")
	near(far.fuel_left, 2.0, 1e-6, "a hum at nothing is free")
	var s := _session(["wave"], {"gates": [{"rect": [8, 0, 1, 13], "period": 1000, "open_at": 600}]},
		{"fuel": 2, "abilities": ["hum"]})
	check(not s.waves().gate_open(0), "closed")
	check(s.use_ability(), "hum")
	check(s.waves().gate_open(0), "the gate joins in")
	near(s.fuel_left, 2.0 - AbilityPower.JUICE.hum, 1e-6, "costs juice")
	s.run_solution([], WaveModule.HUM_OPEN + 0.1)
	check(not s.waves().gate_open(0), "and swings shut again")


func test_glow_wakes_a_lamp_for_two_seconds() -> void:
	var s := _session(["optics"], {"receivers": [{"position": [6, 6.5]}],
		"doors": [{"rect": [12, 0, 1, 13], "needs": [0]}]}, {"fuel": 3, "abilities": ["glow"]})
	check(s.use_ability(), "glow")
	s.run_solution([], 0.1)
	check(s.optics().receivers[0].lit and s.optics().doors[0].open, "lamp awake, door open")
	s.run_solution([], OpticsModule.GLOW_TIME)
	check(not s.optics().doors[0].open, "dark again")


func test_warm_up_heats_the_zone_bob_is_in() -> void:
	var s := _session(["thermo"], {"zones": [{"rect": [0, 0, 8, 13], "temp": 0.0}]}, {"fuel": 3, "abilities": ["warm"]})
	check(s.use_ability(), "warm")
	s.run_solution([], 1.0)
	near(float(s.thermo().zones[0].temp), AbilityPower.WARM_STEP, 1e-3, "warmer by one step, over a moment")
	var out := _session(["thermo"], {"zones": [{"rect": [10, 0, 8, 13], "temp": 0.0}]}, {"fuel": 3, "abilities": ["warm"]})
	check(not out.use_ability(), "outside every zone: nothing to warm")


func test_each_ability_unlocks_once_its_section_ends() -> void:
	var by_id := _by_id()
	for pair: Array in [["brake", "field_04"], ["flip", "mag_03"], ["alpha", "rad_03"], ["hum", "wave_04"],
			["glow", "light_06"], ["pebble", "mom_06"], ["warm", "thermo_07"]]:
		var l: LevelData = by_id[pair[1]]
		var after := l.physics_unlock.duplicate()
		check(Abilities.newly_unlocked(PackedStringArray(), after).has(pair[0]),
				"%s comes with %s" % [pair[0], pair[1]])


## Right after its unlock, each ability has a level that needs it: the
## stored plan wins with it, and neither that plan nor plain pushing wins
## without it.
func test_every_ability_has_a_level_that_needs_it() -> void:
	var needed := {}
	for l in LevelCatalog.load_all():
		if not l.ability_needed:
			continue
		needed[l.abilities[0]] = true
		check(LevelSession.new(l).run_solution(l.solution, 20.0) == LevelSession.State.WON, "%s: wins with it" % l.id)
		var off := LevelSession.new(l)
		off.abilities = PackedStringArray()
		off.reset()
		check(off.run_solution(l.solution, 20.0) != LevelSession.State.WON, "%s: not without it" % l.id)
		for deg in range(0, 360, 45):
			var d := Vector2.from_angle(deg_to_rad(deg))
			for dur in [0.4, 1.2]:
				var s := LevelSession.new(l)
				s.abilities = PackedStringArray()
				s.reset()
				check(s.run_solution([{"push": [d.x, d.y], "duration": dur}], 10.0) != LevelSession.State.WON,
						"%s: pushing %d deg for %s s alone wins" % [l.id, deg, dur])
	for id: String in Abilities.ALL:
		check(needed.has(id), "%s has a level that needs it" % id)
