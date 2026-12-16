extends TestCase
## The simulation kernel and the mechanics base layer.


func _kernel(world := WorldGeometry.new()) -> SimKernel:
	world.bounds = Rect2(-1000, -1000, 2000, 2000)
	var k := SimKernel.new(world)
	k.rules = DomainRegistry.build_stack(PackedStringArray(["mechanics"]))
	return k


func _run(k: SimKernel, seconds: float) -> void:
	for i in int(round(seconds / SimKernel.FIXED_DT)):
		k.step()


func test_no_force_means_constant_velocity() -> void:
	var k := _kernel()
	var p := k.add_particle(Particle.new("bob", Vector2.ZERO, Vector2(3, -2)))
	_run(k, 2.0)
	near_vec(p.velocity, Vector2(3, -2), 1e-5, "velocity unchanged")
	near_vec(p.position, Vector2(6, -4), 1e-3, "x = v·t")


func test_constant_force_gives_constant_acceleration() -> void:
	var k := _kernel()
	var p := k.add_particle(Particle.new("bob", Vector2.ZERO, Vector2.ZERO, 2.0))
	for i in int(round(2.0 / SimKernel.FIXED_DT)):
		p.thrust = Vector2(8, 0)  # F = 8 N on 2 kg → a = 4 m/s²
		k.step()
	near_vec(p.acceleration, Vector2(4, 0), 1e-5, "a = F/m")
	near(p.velocity.x, 8.0, 1e-3, "v = a·t")
	# Semi-implicit Euler overshoots ½at² by a·t·dt/2.
	near(p.position.x, 8.0, 0.05, "x ≈ ½·a·t²")


func test_gravity_is_mass_independent() -> void:
	var w := WorldGeometry.new()
	w.gravity = Vector2(0, -3)
	var k := _kernel(w)
	var light := k.add_particle(Particle.new("light", Vector2.ZERO, Vector2.ZERO, 1.0))
	var heavy := k.add_particle(Particle.new("heavy", Vector2.ZERO, Vector2.ZERO, 5.0))
	_run(k, 1.0)
	near_vec(light.velocity, heavy.velocity, 1e-5, "both fall alike")
	near(light.velocity.y, -3.0, 1e-3, "v = g·t")


func test_force_zone_only_acts_inside() -> void:
	var w := WorldGeometry.new()
	w.force_zones.append({"rect": Rect2(0, -1, 5, 2), "field": Vector2(2, 0), "label": ""})
	var k := _kernel(w)
	var p := k.add_particle(Particle.new("bob", Vector2(1, 0)))
	_run(k, 3.0)
	check(p.position.x > 5.0, "the zone pushed Bob out")
	var v_after := p.velocity
	_run(k, 1.0)
	near_vec(p.velocity, v_after, 1e-5, "no force outside the zone")


func test_one_d_ignores_vertical_forces() -> void:
	var w := WorldGeometry.new()
	w.dimensions = 1
	w.gravity = Vector2(0, -9.81)
	var k := _kernel(w)
	var p := k.add_particle(Particle.new("bob", Vector2.ZERO))
	p.thrust = Vector2(1, 5)
	_run(k, 1.0)
	near(p.position.y, 0.0, 1e-9, "stays on the line")
	near(p.velocity.y, 0.0, 1e-9, "no vertical velocity")
	check(p.velocity.x > 0.9, "horizontal part still works")


func test_wall_bounce_uses_restitution() -> void:
	var w := WorldGeometry.new()
	w.walls.append({"rect": Rect2(5, -5, 1, 10), "restitution": 0.5})
	var k := _kernel(w)
	var p := k.add_particle(Particle.new("bob", Vector2.ZERO, Vector2(4, 0)))
	_run(k, 2.0)
	check(p.position.x < 5.0, "did not pass through the wall")
	near(p.velocity.x, -2.0, 1e-3, "rebounds at half speed")


func test_resting_on_floor_has_no_acceleration() -> void:
	var w := WorldGeometry.new()
	w.gravity = Vector2(0, -3)
	var k := _kernel(w)
	k.world.bounds = Rect2(0, 0, 10, 10)
	var p := k.add_particle(Particle.new("bob", Vector2(5, 2)))
	_run(k, 4.0)
	near(p.position.y, p.radius, 1e-6, "sits on the floor")
	near(p.velocity.y, 0.0, 1e-6, "no jitter")
	near(p.acceleration.y, 0.0, 1e-6, "floor cancels gravity")


func test_speed_is_capped() -> void:
	var k := _kernel()
	var p := k.add_particle(Particle.new("bob"))
	for i in 600:
		p.thrust = Vector2(100, 0)
		k.step()
	check(p.velocity.length() <= MechanicsModule.MAX_SPEED + 1e-4, "speed capped")


func test_runs_are_deterministic() -> void:
	var a := _kernel()
	var b := _kernel()
	var pa := a.add_particle(Particle.new("bob", Vector2.ZERO, Vector2(1, 1)))
	var pb := b.add_particle(Particle.new("bob", Vector2.ZERO, Vector2(1, 1)))
	for i in 500:
		var t := Vector2(sin(i * 0.1), cos(i * 0.07))
		pa.thrust = t
		pb.thrust = t
		a.step()
		b.step()
	check(pa.position == pb.position and pa.velocity == pb.velocity, "bit-identical replay")


func test_well_pulls_with_inverse_square() -> void:
	var w := WorldGeometry.new()
	w.wells.append({"center": Vector2.ZERO, "strength": 8.0, "core": 1.0})
	near_vec(w.field_at(Vector2(2, 0)), Vector2(-2, 0), 1e-6, "8 / 2² towards the centre")
	near_vec(w.field_at(Vector2(0, -4)), Vector2(0, 0.5), 1e-6, "8 / 4² towards the centre")
	near_vec(w.field_at(Vector2(0.5, 0)), Vector2(-8, 0), 1e-6, "capped inside the core")


func test_circular_orbit_keeps_its_radius() -> void:
	var w := WorldGeometry.new()
	w.wells.append({"center": Vector2.ZERO, "strength": 16.0, "core": 0.5})
	var k := _kernel(w)
	# v² / r = GM / r²  →  v = sqrt(16 / 4) = 2 at r = 4
	var p := k.add_particle(Particle.new("bob", Vector2(4, 0), Vector2(0, 2)))
	_run(k, 6.0)
	near(p.position.length(), 4.0, 0.1, "radius stays put while Bob falls around")


func test_deadly_well_core_is_a_hazard() -> void:
	var w := WorldGeometry.new()
	w.wells.append({"center": Vector2(5, 5), "strength": 8.0, "core": 1.0, "deadly": true})
	check(w.in_hazard(Vector2(5.5, 5)), "inside the core")
	check(not w.in_hazard(Vector2(6.5, 5)), "outside the core")
