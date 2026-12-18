extends TestCase
## The gas particle layer (GasModule): mixing happens by itself and never
## undoes itself, a lifted wall stays lifted, eyes and doors follow the gas,
## the gate sorts fast from slow, and a few hundred particles are cheap.


func _level(gas_walls: Array, extra := {}) -> LevelData:
	var world := {
		"bounds": [0, 0, 24, 13], "gravity": [0, -6],
		"bob": {"position": [1.5, 8.0]},
		"walls": [{"rect": [0, 0, 24, 1]}],
		"goal": {"rect": [21, 8, 2, 2]},
		"gas": {"rect": [3, 1, 14, 5], "seed": 7, "fill": [
			{"rect": [3, 1, 6.9, 5], "n": 60, "colour": 0, "speed": [2.0, 3.0]},
			{"rect": [10.1, 1, 6.9, 5], "n": 60, "colour": 1, "speed": [2.0, 3.0]}]},
		"gas_walls": gas_walls,
		"handles": [{"position": [5, 6.4], "wall": 0}],
		"eyes": [{"rect": [3, 1, 3, 5], "want": "pure", "colour": 0},
			{"rect": [12, 1, 5, 5], "want": "mixed"}],
		"gas_doors": [{"rect": [7, 6.4, 0.4, 3], "needs": [0]}, {"rect": [15, 6.4, 0.4, 3], "needs": [1]}],
	}
	world.merge(extra, true)
	return LevelData.from_dict({"id": "gas_t", "domain": "thermo", "title": "t", "dimensions": 2,
		"modules": ["mechanics", "gas"], "rules": {"push_force": 4}, "world": world})


func _run(s: LevelSession, seconds: float) -> void:
	for i in int(seconds / LevelSession.DT):
		s._step()


func test_wall_keeps_gases_apart() -> void:
	var s := LevelSession.new(_level([{"rect": [9.85, 1, 0.3, 5], "kind": "lift"}]))
	var g := s.gas()
	check(g.eyes[0].happy and not g.eyes[1].happy, "pure blue on the left, not mixed")
	check(g.doors[0].open and not g.doors[1].open, "door A open, door B shut")
	_run(s, 10.0)
	check(g.share(Rect2(3, 1, 3, 5), 1) == 0.0 or g.share(Rect2(3, 1, 3, 5), 0) >= 0.99, "the wall holds: still pure")
	var crossed := 0
	for i in g.pos.size():
		if (g.pos[i].x < 10.0) != (i < 60):
			crossed += 1
	check(crossed == 0, "no particle crossed the wall")


func test_mixing_is_one_way() -> void:
	var s := LevelSession.new(_level([{"rect": [9.85, 1, 0.3, 5], "kind": "lift"}]))
	var g := s.gas()
	var e0 := g.mean_energy(g.box)
	s.bob.position = g.handles[0].pos
	_run(s, 0.05)
	check(g.walls[0].open, "Bob touching the handle lifts the wall")
	_run(s, 12.0)
	check(not g.eyes[0].happy, "the left eye no longer sees pure blue")
	check(g.eyes[1].happy and g.doors[1].open, "mixed: door B opens")
	check(absf(g.mean_energy(g.box) - e0) / e0 < 0.001, "particles keep their energy (ideal gas)")
	var mixed: bool = g.eyes[1].happy
	_run(s, 60.0)
	check(g.eyes[1].happy == mixed and not g.eyes[0].happy, "a minute later: still mixed, never sorted back")
	for i in g.pos.size():
		if not g.box.grow(0.01).has_point(g.pos[i]):
			check(false, "a particle left the box")
			break


func test_replay_is_identical() -> void:
	var a := LevelSession.new(_level([{"rect": [9.85, 1, 0.3, 5], "kind": "lift"}]))
	var b := LevelSession.new(_level([{"rect": [9.85, 1, 0.3, 5], "kind": "lift"}]))
	a.bob.position = a.gas().handles[0].pos
	b.bob.position = b.gas().handles[0].pos
	_run(a, 5.0)
	_run(b, 5.0)
	check(a.gas().pos == b.gas().pos, "same seed, same gas")


func test_gate_sorts() -> void:
	var lvl := _level([{"rect": [9.85, 1, 0.3, 5], "kind": "gate"}], {
		"seat": {"position": [10.0, 3.5], "gate": 0, "cost": 0.25},
		"bob": {"position": [10.0, 3.5], "seated": true},
		"eyes": [{"rect": [10.3, 1, 6.7, 5], "want": "hot", "level": 1.1}],
		"gas_doors": [], "handles": []})
	lvl.fuel = 5.0
	var s := LevelSession.new(lvl)
	var g := s.gas()
	check(g.bob_seated, "Bob starts in the gate")
	_run(s, 6.0)
	check(g.share(Rect2(3, 1, 6.9, 5), 0) >= 0.99, "a shut gate sorts nothing")
	check(s.fuel_left == 5.0, "a shut gate costs nothing")
	s.set_push(Vector2(1, 0))
	_run(s, 3.0)
	check(g.gate_open, "sideways opens the gate")
	check(absf(s.fuel_left - (5.0 - 0.25 * 3.0)) < 0.02, "an open gate costs juice")


func test_empty_tank_shuts_the_gate() -> void:
	var lvl := _level([{"rect": [9.85, 1, 0.3, 5], "kind": "gate"}], {
		"seat": {"position": [10.0, 3.5], "gate": 0, "cost": 1.0},
		"bob": {"position": [10.0, 3.5], "seated": true}, "gas_doors": [], "handles": [], "eyes": []})
	lvl.fuel = 0.5
	var s := LevelSession.new(lvl)
	s.set_push(Vector2(1, 0))
	_run(s, 1.0)
	check(s.fuel_left <= 0.0 and not s.gas().gate_open, "no juice, the gate shuts")


func test_many_particles_are_cheap() -> void:
	var s := LevelSession.new(_level([]))
	var g := s.gas()
	check(g.pos.size() == 120, "120 particles")
	var t0 := Time.get_ticks_usec()
	_run(s, 5.0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / 600.0
	print("gas: %.3f ms per step for %d particles" % [ms, g.pos.size()])
	check(ms < 2.0, "well under the 8 ms frame budget (%.2f ms/step)" % ms)


func _maxwell() -> LevelData:
	for l in LevelCatalog.load_all():
		if l.id == "thermo_07":
			return l
	return null


func _sort(l: LevelData, stick: Callable, seconds: float) -> LevelSession:
	var s := LevelSession.new(l)
	var k := 0
	while s.elapsed < seconds and not s.gas().eyes[0].happy:
		s.set_push(stick.call(k))
		s._step()
		k += 1
	return s


func test_sorting_gate_lets_only_the_right_kind_through() -> void:
	var l := _maxwell()
	check(l != null, "thermo_07 exists")
	if l == null:
		return
	var s := LevelSession.new(l)
	var g := s.gas()
	var gx: float = (g.walls[0].rect as Rect2).get_center().x
	for dir in [1, -1]:
		s.set_push(Vector2(dir, 0))
		for k in 600:
			var before := g.pos.duplicate()
			s._step()
			for i in g.pos.size():
				if (before[i].x < gx) != (g.pos[i].x < gx):
					var fast: bool = g.vel[i].length_squared() > g.start_energy
					var rightward: bool = g.pos[i].x > gx
					check(fast == rightward and (fast == (dir > 0)), "only fast ones go right, only slow ones go left")


func test_maxwells_bob_sorts_by_feel_and_pays_for_it() -> void:
	var l := _maxwell()
	if l == null:
		return
	var never := _sort(l, func(_k: int) -> Vector2: return Vector2.ZERO, 40.0)
	check(not never.gas().eyes[0].happy, "a shut gate never heats the right box")
	var plans := {
		"hold right": func(_k: int) -> Vector2: return Vector2(1, 0),
		"hold left": func(_k: int) -> Vector2: return Vector2(-1, 0),
		"swap every 2 s": func(k: int) -> Vector2: return Vector2(1 if (k / 240) % 2 == 0 else -1, 0),
		"pulse": func(k: int) -> Vector2: return Vector2(1, 0) if (k / 60) % 2 == 0 else Vector2.ZERO,
	}
	for name: String in plans:
		var s := _sort(l, plans[name], 40.0)
		check(s.gas().eyes[0].happy and s.gas().doors[0].open, "%s heats the right box" % name)
		check(s.fuel_left >= 0.8, "%s leaves juice to get out (%.2f)" % [name, s.fuel_left])
		check(s.fuel_left <= l.fuel * 0.6, "%s: sorting is not free (%.2f left)" % [name, s.fuel_left])


func test_cant_unmix_race_is_fair() -> void:
	var l: LevelData = null
	for x in LevelCatalog.load_all():
		if x.id == "thermo_05":
			l = x
	check(l != null, "thermo_05 exists")
	if l == null:
		return
	var slow := LevelSession.new(l)
	slow.run_solution([{"push": [1, 0], "duration": 0.3}], 30.0)
	check(slow.state != LevelSession.State.WON and slow.bob.position.x < 9.0, "dawdling: door A shuts for good")
	var wins := 0
	for d in [0.5, 0.8, 1.0, 1.5, 2.0]:
		for wait in [5.0, 8.0, 12.0]:
			var s := LevelSession.new(l)
			if s.run_solution([{"push": [1, 0], "duration": d}, {"push": [0, 0], "duration": wait},
					{"push": [1, 0], "duration": 0.8}], 20.0) == LevelSession.State.WON:
				wins += 1
	check(wins >= 14, "a firm push, then wait at door B: wins (%d/15)" % wins)
