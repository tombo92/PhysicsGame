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
		var s := LevelSession.new(l)
		var state := s.run_solution(l.solution)
		check(state == LevelSession.State.WON,
			"%s: solution ended %s (%s) at %s" % [l.id, LevelSession.State.keys()[state], s.fail_reason, s.bob.position])


func test_no_level_is_won_by_doing_nothing() -> void:
	for l in LevelCatalog.load_all():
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
