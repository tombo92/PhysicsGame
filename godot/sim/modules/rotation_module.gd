class_name RotationModule
extends DomainModule
## Rotation (chapter "Bob Gets a Size"): Bob stops being a point. He has a
## radius, an angle and a turning speed, drawn as a stripe.
##
##   grips    {rect}: floor Bob ROLLS on. A rolling disc has to turn as well
##            as move, so a push gets him only 1 / (1 + k) of the speed
##            (k = 1/2, a solid disc: two thirds), and sliding in from ice
##            skids once down to that rolling speed. Elsewhere (ice) he
##            slides and does not turn.
##   towers   {position, r0, r_min, r_max, omega0, launch}: a pedestal Bob
##            sits on and spins. Up spreads him (r grows), down tucks him in,
##            at TUCK_RATE m/s. Angular momentum L = I * omega stays the
##            same with I = k m r^2, so a smaller r means a faster turn.
##            Holding the stick sideways for EXIT_HOLD s lets go: Bob flies
##            off along the stripe at the speed of his rim, omega * r.
##   wheels   {center, radius, inertia, friction, pegs: [[r, angle]...], door, turns}:
##            a heavy wheel with pegs [radius, angle] at different radii. Bob sits on a peg
##            and pushes sideways: torque = r * force (right = clockwise).
##            The wheel only starts turning when the torque beats its
##            friction. A rope lifts `door` (a rect) by `rise` per turn.
##
## Seats cost no juice (the session treats them like a lamp).

const K := 0.5
const GRIP_FACTOR := 1.0 / (1.0 + K)
const TUCK_RATE := 0.8
const KNOB_DEADZONE := 0.35
const EXIT_PUSH := 0.6
const EXIT_HOLD := 0.3
const HOP_MUTE := 0.4
const CAPTURE_RADIUS := 0.7

## Each: {rect: Rect2}
var grips: Array[Dictionary] = []
## Each: {pos: Vector2, r0, r_min, r_max, omega0, launch}
var towers: Array[Dictionary] = []
## Each: {center: Vector2, radius, inertia, friction, pegs: Array, angle, omega, door: Rect2, base: Rect2,
##        rise: float, door_rect: Rect2}
var wheels: Array[Dictionary] = []
## Bob's turn (radians, counter-clockwise, y up) and turning speed.
var angle := 0.0
var omega := 0.0
## Bob's radius as drawn and collided with.
var bob_radius := 0.45
## Where Bob sits: "", "tower" or "peg".
var seat_kind := ""
var seat_a := -1
var seat_b := -1
var tower_r := 0.5
var tower_l := 0.0
var exit_progress := 0.0
var mute_left := 0.0
var enter_serial := 0
var release_serial := 0
var skid_serial := 0
var door_serial := 0
## Torque on the wheel this step, for the view (-1..1 of the peg's reach).
var torque_shown := 0.0
var on_grip := false

var _push_force := 4.0
var _was_on_grip := false
var _hold := 0.0
var _cooldown_a := -1
var _cooldown_b := -1
var _open := []


func _init() -> void:
	id = "rotation"


func configure(rules: Dictionary) -> void:
	_push_force = float(rules.get("push_force", 4.0))


func setup(world_def: Dictionary, _world: WorldGeometry, bob: Particle) -> void:
	bob_radius = float(world_def.get("bob", {}).get("radius", 0.45))
	bob.radius = bob_radius
	grips.clear()
	for g in world_def.get("grips", []):
		grips.append({"rect": LevelData._rect(g.get("rect"))})
	towers.clear()
	for t in world_def.get("towers", []):
		towers.append({"pos": LevelData._vec(t.get("position")), "r0": float(t.get("r0", 0.5)),
			"r_min": float(t.get("r_min", 0.3)), "r_max": float(t.get("r_max", 1.1)),
			"omega0": float(t.get("omega0", 2.0)), "launch": float(t.get("launch", 1.0))})
	wheels.clear()
	for w in world_def.get("wheels", []):
		var door := LevelData._rect(w.get("door"))
		wheels.append({"center": LevelData._vec(w.get("center")), "radius": float(w.get("radius", 3.0)),
			"inertia": float(w.get("inertia", 8.0)), "friction": float(w.get("friction", 4.0)),
			"pegs": [], "peg_a": [], "angle": 0.0, "driven": false, "omega": 0.0, "base": door, "door_rect": door,
			"rise": float(w.get("rise", 3.0)), "turns": float(w.get("turns", 1.0)),
			"start_angle": float(w.get("start_angle", 0.0))})
		wheels[-1].angle = wheels[-1].start_angle
		for peg in w.get("pegs", [[1.0, 0.0], [2.0, 0.0]]):
			wheels[-1].pegs.append(float(peg[0]))
			wheels[-1].peg_a.append(float(peg[1]) if peg.size() > 1 else 0.0)
	seat_kind = ""
	seat_a = -1
	seat_b = -1
	_cooldown_a = -1
	_cooldown_b = -1
	_hold = 0.0
	exit_progress = 0.0
	mute_left = 0.0
	angle = 0.0
	omega = 0.0
	torque_shown = 0.0
	_open = []
	_place_doors()
	var s: Variant = world_def.get("bob", {}).get("seat")
	if typeof(s) == TYPE_STRING:
		var parts := str(s).split(":")
		if parts[0] == "tower":
			_seat_tower(bob, int(parts[1]))
		elif parts[0] == "peg":
			_seat_peg(bob, int(parts[1]), int(parts[2]))


func is_holding_bob() -> bool:
	return seat_kind != ""


func in_grip(p: Vector2) -> bool:
	for g in grips:
		if (g.rect as Rect2).grow(bob_radius + 0.05).has_point(p):
			return true
	return false


func accumulate_forces(kernel: SimKernel, _dt: float) -> void:
	var bob := kernel.find_particle("bob")
	if seat_kind != "":
		return
	on_grip = in_grip(bob.position) and _grounded(kernel, bob)
	if on_grip:
		# A rolling disc must also speed up its turning: the push gets only
		# GRIP_FACTOR of the acceleration.
		bob.apply_force(-bob.thrust * (1.0 - GRIP_FACTOR))


func _grounded(kernel: SimKernel, bob: Particle) -> bool:
	for w in kernel.world.walls:
		var r: Rect2 = (w.rect as Rect2).grow(bob.radius + 0.12)
		if r.has_point(bob.position):
			return true
	return false


func resolve_constraints(kernel: SimKernel, dt: float) -> void:
	var bob := kernel.find_particle("bob")
	var push := bob.thrust / _push_force if _push_force > 0.0 else Vector2.ZERO
	mute_left = maxf(0.0, mute_left - dt)
	torque_shown = 0.0
	if seat_kind == "tower":
		_steer_tower(bob, push, dt)
	elif seat_kind == "peg":
		_steer_peg(bob, push, dt)
	_turn_wheels(dt)
	_place_doors()
	if seat_kind == "peg":
		bob.position = _peg_pos(seat_a, seat_b)
		bob.velocity = Vector2.ZERO
	elif seat_kind == "tower":
		bob.position = towers[seat_a].pos + Vector2(0, tower_r - bob_radius * 0.0)
	else:
		_roll(bob, dt)
		for w in wheels:
			MechanicsModule._collide_rect(bob, w.door_rect, 0.0)
		_maybe_seat(bob)


## Rolling follows the ground; on ice Bob keeps whatever turn he had.
func _roll(bob: Particle, dt: float) -> void:
	var was := on_grip
	if on_grip:
		omega = -bob.velocity.x / bob_radius
	if on_grip and not _was_on_grip and absf(bob.velocity.x) > 0.5:
		# Sliding in from ice: the floor grabs and skids Bob down to rolling speed.
		bob.velocity.x *= GRIP_FACTOR
		skid_serial += 1
	_was_on_grip = was
	angle = fposmod(angle + omega * dt, TAU)


func _steer_tower(bob: Particle, push: Vector2, dt: float) -> void:
	bob.velocity = Vector2.ZERO
	bob.acceleration = Vector2.ZERO
	var t: Dictionary = towers[seat_a]
	if push.length() >= KNOB_DEADZONE and absf(push.y) >= absf(push.x):
		tower_r = clampf(tower_r + push.y * TUCK_RATE * dt, t.r_min, t.r_max)
		_hold = 0.0
	elif push.length() >= KNOB_DEADZONE:
		_hold += dt
		if _hold >= EXIT_HOLD - 1e-6:
			_let_go(bob)
			return
	else:
		_hold = 0.0
	omega = tower_l / (K * tower_r * tower_r)
	angle = fposmod(angle + omega * dt, TAU)
	exit_progress = clampf(_hold / EXIT_HOLD, 0.0, 1.0)


func _let_go(bob: Particle) -> void:
	var t: Dictionary = towers[seat_a]
	var speed := absf(omega) * tower_r
	var dir := Vector2.from_angle(angle)
	bob.velocity = dir * speed + Vector2(0, float(t.launch))
	_cooldown_a = seat_a
	_cooldown_b = -1
	seat_kind = ""
	seat_a = -1
	_hold = 0.0
	mute_left = HOP_MUTE
	release_serial += 1


func _steer_peg(bob: Particle, push: Vector2, dt: float) -> void:
	var w: Dictionary = wheels[seat_a]
	var arm := float(w.pegs[seat_b])
	var turn := 0.0
	if push.length() >= KNOB_DEADZONE and push.y <= -EXIT_PUSH * push.length() and absf(push.y) > absf(push.x):
		_hold += dt
		if _hold >= EXIT_HOLD - 1e-6:
			bob.velocity = Vector2(0, 3.0)
			_cooldown_a = seat_a
			_cooldown_b = seat_b
			seat_kind = ""
			_hold = 0.0
			mute_left = HOP_MUTE
			release_serial += 1
			return
	elif absf(push.x) >= KNOB_DEADZONE and absf(push.x) > absf(push.y):
		_hold = 0.0
		turn = signf(push.x)
		var torque := -turn * arm * _push_force * absf(push.x)
		torque_shown = clampf(-turn * arm / maxf(1.0, w.radius), -1.0, 1.0)
		var tau_f: float = w.friction
		if absf(w.omega) < 1e-3 and absf(torque) <= tau_f:
			pass  # static friction holds the wheel
		else:
			var drive := torque - tau_f * signf(torque if absf(w.omega) < 1e-3 else w.omega)
			w.omega += drive / w.inertia * dt
			w.driven = true
	else:
		_hold = 0.0
	exit_progress = clampf(_hold / EXIT_HOLD, 0.0, 1.0)


func _turn_wheels(dt: float) -> void:
	for w in wheels:
		if not bool(w.driven) and w.omega != 0.0:
			# Not pushed: friction slows the wheel to a stop.
			var slow := float(w.friction) / float(w.inertia) * dt
			w.omega = move_toward(float(w.omega), 0.0, slow)
		w.driven = false
		w.angle += w.omega * dt
		# A pawl lets the wheel turn clockwise only, and a stop ends the
		# rope: the pegs never wind into the floor.
		var lo: float = float(w.start_angle) - TAU * float(w.turns)
		if w.angle > w.start_angle or w.angle < lo:
			w.angle = clampf(float(w.angle), lo, float(w.start_angle))
			w.omega = 0.0


func turns_done(i: int) -> float:
	var w: Dictionary = wheels[i]
	return clampf((float(w.start_angle) - float(w.angle)) / (TAU * float(w.turns)), 0.0, 1.0)


func _place_doors() -> void:
	for i in wheels.size():
		var w: Dictionary = wheels[i]
		var r: Rect2 = w.base
		r.position.y += float(w.rise) * turns_done(i)
		w.door_rect = r
		var open: bool = turns_done(i) >= 0.999
		if open and not _open.has(i):
			_open.append(i)
			door_serial += 1


func is_door_open(i: int) -> bool:
	return _open.has(i)


func _peg_pos(wi: int, pi: int) -> Vector2:
	var w: Dictionary = wheels[wi]
	return w.center + Vector2.from_angle(float(w.angle) + float(w.peg_a[pi])) * float(w.pegs[pi])


func peg_pos(wi: int, pi: int) -> Vector2:
	return _peg_pos(wi, pi)


func _maybe_seat(bob: Particle) -> void:
	if _cooldown_a >= 0:
		var far := true
		if _cooldown_b >= 0 and _cooldown_a < wheels.size():
			far = bob.position.distance_to(_peg_pos(_cooldown_a, _cooldown_b)) > CAPTURE_RADIUS * 1.5
		elif _cooldown_a < towers.size():
			far = bob.position.distance_to(towers[_cooldown_a].pos) > CAPTURE_RADIUS * 2.0
		if far:
			_cooldown_a = -1
			_cooldown_b = -1
	for wi in wheels.size():
		for pi in wheels[wi].pegs.size():
			if (wi != _cooldown_a or pi != _cooldown_b) and bob.position.distance_to(_peg_pos(wi, pi)) < CAPTURE_RADIUS:
				_seat_peg(bob, wi, pi)
				return


func _seat_tower(bob: Particle, i: int) -> void:
	seat_kind = "tower"
	seat_a = i
	seat_b = -1
	var t: Dictionary = towers[i]
	tower_r = float(t.r0)
	tower_l = K * tower_r * tower_r * float(t.omega0)
	omega = float(t.omega0)
	bob.velocity = Vector2.ZERO
	enter_serial += 1


func _seat_peg(bob: Particle, wi: int, pi: int) -> void:
	seat_kind = "peg"
	seat_a = wi
	seat_b = pi
	bob.velocity = Vector2.ZERO
	bob.position = _peg_pos(wi, pi)
	enter_serial += 1
