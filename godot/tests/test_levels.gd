extends TestCase
## Every shipped level: valid, unique, winnable, and not won by doing nothing.


func test_index_lists_levels() -> void:
	check(LevelCatalog.level_paths().size() >= 8, "the MVP ships at least 8 levels")


func test_every_level_is_valid_and_unique() -> void:
	var seen := {}
	for path in LevelCatalog.level_paths():
		var l := LevelData.load_file(path)
		check(l.is_valid(), "%s: %s" % [path, "; ".join(l.errors)])
		check(not seen.has(l.id), "%s: duplicate id %s" % [path, l.id])
		seen[l.id] = true
		check(DomainRegistry.is_implemented(l.domain), "%s: domain %s is not implemented" % [path, l.domain])
		check(not l.intro_lines().is_empty(), "%s: Bob should say something" % path)
		check(l.line("win") != "", "%s: needs a win line" % path)


func test_mvp_covers_one_d_and_two_d() -> void:
	var dims := {}
	for l in LevelCatalog.load_all():
		dims[l.dimensions] = true
	check(dims.has(1) and dims.has(2), "both 1D and 2D levels exist")


func test_every_level_is_winnable() -> void:
	for l in LevelCatalog.load_all():
		check(not l.solution.is_empty(), "%s: needs a recorded solution" % l.id)
		if l.dimensions == 3:
			var s3 := Sim3D.from_level(l.sim3d_def())
			check(s3.run(l.solution) == Sim3D.State.WON, "%s: solution ended at %s" % [l.id, s3.pos])
			continue
		var s := LevelSession.new(l)
		var state := s.run_solution(l.solution)
		check(state == LevelSession.State.WON,
			"%s: solution ended %s (%s) at %s" % [l.id, LevelSession.State.keys()[state], s.fail_reason, s.bob.position])


func test_no_level_is_won_by_doing_nothing() -> void:
	for l in LevelCatalog.load_all():
		if l.dimensions == 3:
			check(Sim3D.from_level(l.sim3d_def()).run([], 30.0) != Sim3D.State.WON, "%s: won by waiting" % l.id)
			continue
		var s := LevelSession.new(l)
		var state := s.run_solution([], 30.0)
		check(state != LevelSession.State.WON, "%s: won without touching anything" % l.id)


func test_fuel_runs_out() -> void:
	var l: LevelData = LevelCatalog.load_all()[2]
	check(l.has_limited_fuel(), "level 3 is the fuel level")
	var s := LevelSession.new(l)
	s.run_solution([{"push": [1, 0], "duration": l.fuel + 2.0}], 0.0)
	near(s.fuel_left, 0.0, 1e-6, "fuel empty")
	near(s.bob.velocity.x, l.fuel * l.push_force / l.bob_mass, 0.05, "no push after the juice is gone")


func test_hazard_loses_and_reset_restores() -> void:
	var level: LevelData
	for l in LevelCatalog.load_all():
		if not l.build_world().hazards.is_empty():
			level = l
			break
	check(level != null, "some level has hazards")
	if level == null:
		return
	var s := LevelSession.new(level)
	var h: Rect2 = s.kernel.world.hazards[0]
	s.bob.position = h.get_center()
	s.advance(LevelSession.DT * 1.5)
	check(s.state == LevelSession.State.LOST and s.fail_reason == "hazard", "touching spikes loses")
	s.reset()
	check(s.state == LevelSession.State.PLAYING, "reset resumes play")
	near_vec(s.bob.position, level.bob_start, 1e-6, "reset puts Bob back")


func test_free_spike_strips_face_where_bob_comes_from() -> void:
	# Tom, level 19: the spikes next to the spring pointed away from it.
	var want := {"mech_07": Vector2.UP, "osc_03": Vector2.LEFT, "wave_03": Vector2.DOWN}
	for l in LevelCatalog.load_all():
		if not want.has(l.id):
			continue
		var w := l.build_world()
		for h in w.hazards:
			if minf(h.size.x, h.size.y) <= 1.0 and w.bounds.grow(-0.01).encloses(h):
				check(SpikeRows.strip_facing(h, l.bob_start) == want[l.id],
					"%s: spikes at %s point %s" % [l.id, h, SpikeRows.strip_facing(h, l.bob_start)])


## Plays a swing level like a person: pump with the swing until it is
## `amp_deg` wide, wait until the cup moves towards +x past `rel_deg` while
## the gate (if any) is open, then hold `hop` for the release.
static func play_swing(level: LevelData, amp_deg: float, rel_deg: float, hop: Vector2) -> LevelSession:
	var s := LevelSession.new(level)
	var w := s.waves()
	var phase := "pump"
	for i in int(40.0 / LevelSession.DT):
		if s.state != LevelSession.State.PLAYING:
			break
		var cup: Dictionary = w.cups[0]
		var push := Vector2.ZERO
		if w.bob_cup < 0:
			phase = "fly"
		match phase:
			"pump":
				push = Vector2(signf(cup.omega) if absf(cup.omega) > 1e-3 else 1.0, 0)
				if w.cup_amplitude(0) >= deg_to_rad(amp_deg):
					phase = "wait"
			"wait":
				var gate_ok := w.gates.is_empty() or (w.gate_open(0, s.elapsed + 0.4) and w.gate_open(0, s.elapsed + 0.9))
				if cup.theta >= deg_to_rad(rel_deg) and cup.omega > 0.0 and gate_ok:
					phase = "hop"
			"hop":
				push = hop
		s.set_push(push)
		s._step()
	return s


func test_swing_levels_are_solvable_by_feel() -> void:
	# Tom, level 20 (osc_04): unsolvable in play. Not only the stored plan
	# has to win: most sensible ways of playing it must, with a straight
	# or a diagonal hop.
	for id in ["osc_02", "osc_04"]:
		var level: LevelData
		for l in LevelCatalog.load_all():
			if l.id == id:
				level = l
		for hop in [Vector2(0, 1), Vector2(0.7, 0.7)]:
			var wins := 0
			var tries := 0
			for amp in [60.0, 70.0, 80.0]:
				for rel in [-20.0, 0.0, 20.0, 40.0]:
					tries += 1
					if play_swing(level, amp, rel, hop).state == LevelSession.State.WON:
						wins += 1
			check(wins >= tries * 0.6, "%s, hop %s: %d of %d ways of playing win" % [id, hop, wins, tries])


func _level(id: String) -> LevelData:
	for l in LevelCatalog.load_all():
		if l.id == id:
			return l
	return null


func test_pump_level_wins_with_a_late_thumb() -> void:
	# Playtest 2026-12-17 (mech_12): pumping in time with Bob, but 0.15 s
	# late like a real thumb, ran out of juice. Up to 0.35 s late must win.
	var level := _level("mech_12")
	for lag in [0.0, 0.15, 0.25, 0.35]:
		var s := LevelSession.new(level)
		var vy := []
		while s.state == LevelSession.State.PLAYING and s.elapsed < 40.0:
			vy.append(s.bob.velocity.y)
			s.set_push(Vector2(0, signf(vy[maxi(0, vy.size() - 1 - int(lag / LevelSession.DT))])))
			s._step()
		check(s.state == LevelSession.State.WON, "mech_12 pumping %.2f s late wins" % lag)
	var hold := LevelSession.new(level)
	check(hold.run_solution([{"push": [0, 1], "duration": 8.0}], 30.0) != LevelSession.State.WON,
			"mech_12 is not won by just holding up")


func test_bank_shot_forgives_the_aim() -> void:
	# Playtest 2026-12-17 (mom_06): the stored shot only won within 1° and took
	# 21 s. Now Rob is bigger, Bob starts closer: ±2° wins, quickly.
	var level := _level("mom_06")
	var push := Vector2(level.solution[0].push[0], level.solution[0].push[1])
	for deg in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		var v := push.rotated(deg_to_rad(deg))
		var s := LevelSession.new(level)
		var st := s.run_solution([{"push": [v.x, v.y], "duration": level.solution[0].duration}], 30.0)
		check(st == LevelSession.State.WON, "mom_06 aimed %+.2f° off still wins" % deg)
		check(s.elapsed < 15.0, "mom_06 is decided quickly (%.1f s)" % s.elapsed)


func test_every_level_but_the_first_has_a_par_time() -> void:
	# Time is only a bonus (clock star), but every level offers it; the very
	# first one stays calm. Tom (2026-12-18, phone test): the star must be a
	# challenge. Par = his own time x 1.2 where he gave one, else
	# max(1.4x solution, solution + 3 s): never under 1.1x, never over 2x + 2 s.
	for l in LevelCatalog.load_all():
		if l.id == "mech_01":
			continue
		check(l.par_time > 0.0, "%s has a par time" % l.id)
		var s := LevelSession.new(l)
		# rad_03: the tight par is the puzzle's reward (open question for Tom,
		# docs/design/playtest-findings.md D3); spin_* are tuned in their thread.
		var exempt: bool = l.id == "rad_03" or l.id.begins_with("spin_")
		if s.run_solution(l.solution, 40.0) == LevelSession.State.WON and not exempt:
			var took := s.par_clock()  # Bob's own clock in Speed Limit
			check(l.par_time >= took * 1.1, "%s par %.0f s leaves room over %.1f s" % [l.id, l.par_time, took])
			check(l.par_time <= took * 2.0 + 2.0, "%s par %.0f s is a challenge for %.1f s" % [l.id, l.par_time, took])
