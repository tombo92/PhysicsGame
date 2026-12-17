extends TestCase
## Chapter 7: the radioactivity layer (lumps, rays, sheets) and its levels.


func _session(extra: Dictionary) -> LevelSession:
	var w := {"bounds": [0, 0, 24, 13], "gravity": [0, 0], "bob": {"position": [2, 6.5]},
		"goal": {"rect": [22, 0, 2, 2]}}
	w.merge(extra, true)
	var l := LevelData.from_dict({"id": "t", "domain": "nuclear", "title": "t",
		"modules": ["mechanics", "nuclear"], "rules": {"push_force": 3}, "world": w})
	check(l.is_valid(), "test level valid: %s" % [l.errors])
	return LevelSession.new(l)


func test_half_is_gone_after_each_half_life() -> void:
	var s := _session({"lumps": [{"rect": [10, 0, 1, 13], "nuclei": 64, "half_life": 2, "gone_below": 0.25}]})
	var nuc := s.nuclear()
	s.run_solution([], 2.0)
	near(nuc.remaining(0), 32.0, 0.1, "one half-life: 32")
	check(not nuc.lumps[0].gone, "still there")
	s.run_solution([], 2.05)
	near(nuc.remaining(0), 16.0, 0.4, "two: 16")
	check(nuc.lumps[0].gone, "gives way at a quarter")
	near(nuc.crumble_time(0), 4.0, 1e-6, "crumble time = 2 half-lives")


func test_a_lump_is_solid_until_it_crumbles() -> void:
	var lump := [{"rect": [6, 0, 1, 13], "nuclei": 64, "half_life": 3, "gone_below": 0.5}]
	var s := _session({"lumps": lump})
	s.run_solution([{"push": [1, 0], "duration": 0.6}], 2.5)
	check(s.bob.position.x < 6.0, "blocked at first")
	s.run_solution([{"push": [1, 0], "duration": 0.6}], 3.0)
	check(s.bob.position.x > 7.0, "through once it crumbled")


func test_each_sheet_stops_its_rays() -> void:
	var cases := [["paper", "alpha", true], ["paper", "beta", false], ["aluminium", "beta", true],
		["aluminium", "gamma", false], ["lead", "gamma", true]]
	for c: Array in cases:
		var s := _session({"sources": [{"position": [12, 12], "direction": [0, -1], "kind": c[1], "length": 12}],
			"sheets": [{"rect": [11, 8, 2, 0.3], "material": c[0]}]})
		var end: Vector2 = s.nuclear().sources[0].end
		check((end.y > 8.0) == c[2], "%s %s %s" % [c[0], "stops" if c[2] else "lets through", c[1]])


func test_touching_a_ray_loses() -> void:
	var s := _session({"sources": [{"position": [6, 12], "direction": [0, -1], "kind": "gamma", "length": 12}]})
	check(s.run_solution([{"push": [1, 0], "duration": 0.6}]) == LevelSession.State.LOST, "zapped")
	check(s.fail_reason == "hazard", "as a hazard")


func test_shields_has_exactly_one_safe_lane() -> void:
	var l: LevelData = null
	for x in LevelCatalog.load_all():
		if x.id == "rad_02":
			l = x
	check(l != null, "rad_02 exists")
	if l == null:
		return
	# Fly straight through each lane's middle: only the bottom lane is safe.
	var won := []
	for lane_y: float in [2.2, 6.5, 10.8]:
		var d: Dictionary = l.world_def.duplicate(true)
		d.bob.position = [7.0, lane_y]
		var one := LevelData.from_dict({"id": "x", "domain": "nuclear", "title": "x",
			"modules": ["mechanics", "nuclear"], "rules": {"push_force": 3, "fuel": 1}, "world": d})
		won.append(LevelSession.new(one).run_solution([{"push": [1, 0], "duration": 0.8}]) == LevelSession.State.WON)
	check(won == [true, false, false], "bottom lane only: %s" % [won])


func test_two_clocks_punishes_waiting_and_hurrying() -> void:
	var l: LevelData = null
	for x in LevelCatalog.load_all():
		if x.id == "rad_01":
			l = x
	var late := [{"push": [0, 0], "duration": 5.0}, {"push": [1, 0], "duration": 1.6}]
	check(LevelSession.new(l).run_solution(late) == LevelSession.State.LOST, "start late: the bridge goes")
	var rush := [{"push": [1, 0], "duration": 1.6}]
	check(LevelSession.new(l).run_solution(rush) == LevelSession.State.LOST, "all juice at once: bounce off the door")


func test_count_the_halvings_rewards_the_bottom_door() -> void:
	var l: LevelData = null
	for x in LevelCatalog.load_all():
		if x.id == "rad_03":
			l = x
	check(l != null, "rad_03 exists")
	if l == null:
		return
	var s := LevelSession.new(l)
	near(s.nuclear().crumble_time(0), 6.0, 1e-6, "top: six halvings of 1 s")
	near(s.nuclear().crumble_time(1), 3.0, 1e-6, "bottom: one halving of 3 s")
	var top := [{"push": [0.6, 0.8], "duration": 0.3}, {"push": [0, 0], "duration": 5.5},
		{"push": [1, 0], "duration": 0.9}]
	# Time never loses (Tom 2026-12-17): the slow door still wins, but only
	# the quick one earns the clock star.
	var slow := LevelSession.new(l)
	check(slow.run_solution(top) == LevelSession.State.WON and not slow.beat_par(),
			"the top door is too slow for the star")
	var quick := LevelSession.new(l)
	check(quick.run_solution(l.solution) == LevelSession.State.WON and quick.beat_par(), "the bottom door earns it")
	check(LevelSession.new(l).run_solution(l.solution) == LevelSession.State.WON, "the bottom one in time")
