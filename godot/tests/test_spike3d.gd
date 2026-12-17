extends TestCase
## The 3D spike's sim (spike3d/spike_sim.gd): the view ring, the meaning of
## the stick per view, and that deep_01 needs the player.

const Sim := preload("res://spike3d/spike_sim.gd")


func _run(sim, push: Vector3, seconds: float) -> void:
	for i in int(round(seconds / Sim.DT)):
		sim.step(push)


func test_doing_nothing_never_wins() -> void:
	var sim = Sim.new()
	_run(sim, Vector3.ZERO, 20.0)
	check(not sim.won, "Bob wins without input")
	check(sim.view == Sim.View.FRONT, "the ring triggered by itself")


func test_rolling_right_bumps_the_wall_and_misses_the_ring() -> void:
	var sim = Sim.new()
	var bumped := false
	for i in int(round(4.0 / Sim.DT)):
		sim.step(Sim.map_push(Vector2.RIGHT, Sim.View.FRONT))
		bumped = bumped or sim.just_bumped > 0.0
	check(bumped, "the first push right should be a wall bump")
	check(not sim.ring_used, "rolling along the floor must not trigger the raised ring")
	check(not sim.won, "no win along the floor")


func test_flying_through_the_ring_switches_view_but_does_not_win() -> void:
	var sim = Sim.new()
	_fly_through_ring(sim)
	check(sim.view == Sim.View.FLOOR, "the ring switches to the floor view")
	_run(sim, Sim.map_push(Vector2.RIGHT, Sim.View.FLOOR), 6.0)
	check(not sim.won, "the ring plus pushing right must not win (wall in the way)")


func test_front_view_cannot_get_past_the_wall() -> void:
	var sim = Sim.new()
	_run(sim, Sim.map_push(Vector2(1, 1).normalized(), Sim.View.FRONT), 3.0)
	_run(sim, Sim.map_push(Vector2(1, 0.4), Sim.View.FRONT), 8.0)
	check(not sim.won, "a front-view push reaches the flag over a full-height wall")


func test_floor_view_up_means_away() -> void:
	# Stick y is up (physics orientation); Vector2.UP would be screen up.
	near(Sim.map_push(Vector2(0, 1), Sim.View.FLOOR).z, -1.0, 1e-6, "stick up in the floor view")
	near(Sim.map_push(Vector2(0, 1), Sim.View.FLOOR).y, 0.0, 1e-6, "the floor view cannot lift Bob")
	near(Sim.map_push(Vector2(0, 1), Sim.View.FRONT).y, 1.0, 1e-6, "stick up in the front view")


## Up until level with the ring, then right through it.
func _fly_through_ring(sim) -> void:
	_run(sim, Sim.map_push(Vector2(0.15, 1), Sim.View.FRONT), 0.9)
	for i in int(round(3.0 / Sim.DT)):
		if sim.ring_used:
			return
		sim.step(Sim.map_push(Vector2(1, 0.6), Sim.View.FRONT))


func test_ring_then_away_then_right_wins() -> void:
	var sim = Sim.new()
	_fly_through_ring(sim)
	check(sim.ring_used, "ring reached (pos %s)" % sim.pos)
	_run(sim, Sim.map_push(Vector2(-0.3, 1), Sim.View.FLOOR), 1.6)
	_run(sim, Sim.map_push(Vector2(1, 0.2), Sim.View.FLOOR), 4.0)
	check(sim.won, "ring, away, right should win (pos %s)" % sim.pos)


func test_replays_are_deterministic() -> void:
	var a = Sim.new()
	var b = Sim.new()
	for sim in [a, b]:
		_run(sim, Sim.map_push(Vector2(1, 0.3), Sim.View.FRONT), 2.0)
		_run(sim, Sim.map_push(Vector2(0.2, 1), Sim.View.FLOOR), 2.0)
	check(a.pos == b.pos and a.vel == b.vel, "same inputs, different result")
