extends TestCase
## The 3D spike's sim (spike3d/spike_sim.gd): Bob walks, the view ring, the
## meaning of the stick per view, and that deep_01 needs the player.

const Sim := preload("res://spike3d/spike_sim.gd")
const BobBody := preload("res://spike3d/spike_bob.gd")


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


## Tom (2026-12-17): connect the limbs properly. Every joint lies inside the
## torso, every limb's rounded end covers its joint, the foot touches the leg
## and the head overlaps the torso, in the pose the sheet shows and mid-swing.
func test_bobs_limbs_are_attached_to_the_body() -> void:
	var bob = BobBody.new()
	bob.build()
	var r: Vector3 = BobBody.TORSO_RADII
	var centre := Vector3(0, BobBody.TORSO_Y, 0)
	for key in ["arm-1", "arm1", "leg-1", "leg1"]:
		var pivot: Node3D = bob.limb_pivot(key)
		var q: Vector3 = (pivot.position - centre) / r
		check(q.length() < 0.95, "%s joint %s is not inside the torso (%.2f)" % [key, pivot.position, q.length()])
		var limb: MeshInstance3D = pivot.get_child(0)
		var top: float = limb.position.y + (limb.mesh as CapsuleMesh).height * 0.5
		check(top >= (limb.mesh as CapsuleMesh).radius - 0.001, "%s end does not cover its joint" % key)
		check(absf(top - (limb.mesh as CapsuleMesh).radius) < 0.001, "%s top end should sit on the joint" % key)
	var leg: Node3D = bob.limb_pivot("leg1")
	var sole: float = leg.position.y - BobBody.LEG_LEN
	check(sole < 0.08 and sole > -0.01, "legs reach the floor (sole at %.3f)" % sole)
	var foot: MeshInstance3D = leg.get_child(1)
	near(leg.position.y + foot.position.y - foot.scale.y, 0.0, 0.01, "soles of the feet touch the floor")
	var foot_top: float = foot.position.y + foot.scale.y
	var leg_bottom: float = -BobBody.LEG_LEN
	check(foot_top > leg_bottom + 0.05, "foot overlaps the leg end")
	var head_bottom: float = BobBody.HEAD_Y - BobBody.HEAD_R * 0.94
	check(head_bottom < BobBody.TORSO_Y + r.y - 0.03, "head sits on the torso")
	bob.free()
