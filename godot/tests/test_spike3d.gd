extends TestCase
## The 3D spike's sim (spike3d/spike_sim.gd): Bob walks, the view ring, the
## meaning of the stick per view, and that deep_01 needs the player.

const Sim := preload("res://spike3d/spike_sim.gd")


func _walk(sim, stick: Vector2, seconds: float) -> void:
	for i in int(round(seconds / Sim.DT)):
		sim.step(Sim.map_push(stick, sim.view), Sim.wants_hop(stick, sim.view))


func test_doing_nothing_never_wins() -> void:
	var sim = Sim.new()
	_walk(sim, Vector2.ZERO, 20.0)
	check(not sim.won, "Bob wins without input")
	check(sim.view == Sim.View.FRONT, "the ring triggered by itself")


func test_bob_walks_at_walking_speed_and_stays_on_the_floor() -> void:
	var sim = Sim.new()
	var x0: float = sim.pos.x
	_walk(sim, Vector2(1, 0), 0.6)  # short of the wall
	near(sim.pos.x - x0, Sim.WALK_SPEED * 0.6, 0.4, "distance walked in 0.6 s")
	near(sim.pos.y, 0.0, 1e-6, "feet on the floor")
	check(sim.walked > 2.0, "the walk cycle needs the distance walked")


func test_walking_right_bumps_the_wall_and_misses_the_ring() -> void:
	var sim = Sim.new()
	var bumped := false
	for i in int(round(4.0 / Sim.DT)):
		sim.step(Sim.map_push(Vector2.RIGHT, Sim.View.FRONT))
		bumped = bumped or sim.just_bumped > 0.5
	check(bumped, "the first walk right should be a wall bump")
	check(not sim.ring_used, "walking right must not trigger the ring behind Bob")
	check(not sim.won, "no win in the lane")
	near(sim.pos.z, Sim.LANE_Z, 1e-6, "the lane view keeps Bob in his lane")


func test_walking_back_through_the_gate_switches_view_but_does_not_win() -> void:
	var sim = Sim.new()
	_walk(sim, Vector2(-1, 0), 1.2)
	check(sim.ring_used and sim.view == Sim.View.FLOOR, "the gate switches to the floor view")
	_walk(sim, Vector2(1, 0), 5.0)
	check(not sim.won, "the gate plus walking right must not win (wall in the way)")


func test_hop_leaves_the_floor_and_lands_but_cannot_clear_the_wall() -> void:
	var sim = Sim.new()
	sim.step(Vector3.ZERO, true)
	check(not sim.grounded and sim.pos.y > 0.0, "a hop lifts Bob")
	var peak: float = sim.pos.y
	for i in 90:
		sim.step(Vector3.ZERO)
		peak = maxf(peak, sim.pos.y)
	check(sim.grounded, "Bob lands again")
	check(peak > 0.8 and peak < 1.6, "hop height %.2f" % peak)
	var wall_top: float = Sim.WALLS[0].end.y
	check(peak < wall_top * 0.5, "a hop must not clear the wall")


func test_floor_view_up_means_away_and_never_lifts() -> void:
	near(Sim.map_push(Vector2(0, 1), Sim.View.FLOOR).z, -1.0, 1e-6, "stick up in the floor view")
	near(Sim.map_push(Vector2(0, 1), Sim.View.FLOOR).y, 0.0, 1e-6, "the floor view cannot lift Bob")
	check(not Sim.wants_hop(Vector2(0, 1), Sim.View.FLOOR), "no hop in the floor view")
	check(Sim.wants_hop(Vector2(0, 1), Sim.View.FRONT), "stick up hops in the lane view")
	near(Sim.map_push(Vector2(0.5, 1), Sim.View.FRONT).z, 0.0, 1e-6, "the lane view never walks in depth")


func test_gate_then_away_then_right_wins() -> void:
	var sim = Sim.new()
	_walk(sim, Vector2(-1, 0), 1.2)
	check(sim.ring_used, "gate reached (pos %s)" % sim.pos)
	_walk(sim, Vector2(0, 1), 1.6)
	_walk(sim, Vector2(1, 0), 3.5)
	check(sim.won, "gate, away, right should win (pos %s)" % sim.pos)


func test_replays_are_deterministic() -> void:
	var a = Sim.new()
	var b = Sim.new()
	for sim in [a, b]:
		_walk(sim, Vector2(-1, 0.8), 1.2)
		_walk(sim, Vector2(0.2, 1), 1.0)
		_walk(sim, Vector2(1, 0.3), 2.0)
	check(a.pos == b.pos and a.vel == b.vel, "same inputs, different result")
