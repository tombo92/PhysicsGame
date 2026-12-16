class_name WaveModule
extends DomainModule
## Oscillations (chapter 5), the first layer above mechanics.
##
## World objects (all from level JSON, see docs/levels.md):
##   cups    an oscillator Bob rides in: a spring cup sliding along an axis
##           or a pendulum cup on a rod. While Bob sits in a cup the stick
##           does two things:
##             the part along the swing (the cup's axis) pushes the cup:
##               pumping or braking it
##             a push up (y >= RELEASE_PUSH) held RELEASE_HOLD s hops Bob
##               out, `launch` m/s upwards on top of the cup's velocity
##           Sideways pumping never reaches y >= 0.8, so "pump" and "let go"
##           cannot be mixed up, whatever angle a pendulum is at.
##           `hop: false` keeps Bob in the cup for the whole level.
##   clocks  small pendulums that only keep time (and tick)
##   gates   walls that are open for `open_for` s once every `period` s
##
## Both oscillators are linear (a spring, and a pendulum in the small-angle
## form theta'' = -(g/L) theta), so their period never depends on how wide
## they swing. That is the physics chapter 5 is about, and it keeps the
## stored solutions exactly repeatable.

const RELEASE_PUSH := 0.8
const RELEASE_HOLD := 0.15

## Runtime state of each cup: {type, axis, opening, pos, vel, s, v (spring)
## or theta, omega (pendulum), ...the JSON fields}.
var cups: Array[Dictionary] = []
var clocks: Array[Dictionary] = []
var gates: Array[Dictionary] = []
## Index of the cup Bob sits in, or -1.
var bob_cup := -1
## Counters the view and the sound read to notice events between frames.
var release_serial := 0
var clock_serial := 0
var cup_serial := 0

var _push_force := 4.0
var _hold := 0.0
var _g := 6.0
var _time := 0.0


func _init() -> void:
	id = "wave"


func configure(rules: Dictionary) -> void:
	_push_force = float(rules.get("push_force", 4.0))


## Build the runtime state from the level's world block. Called by the
## session after the stack is built, with Bob already placed.
func setup(world_def: Dictionary, world: WorldGeometry, bob: Particle) -> void:
	_g = maxf(0.1, world.gravity.length()) if world.gravity != Vector2.ZERO else float(world_def.get("pendulum_g", 6.0))
	cups.clear()
	for c in world_def.get("cups", []):
		cups.append(_make_cup(c))
	clocks.clear()
	for c in world_def.get("clocks", []):
		var length := float(c.get("length", 3.0))
		clocks.append({
			"pivot": LevelData._vec(c.get("pivot")),
			"length": length,
			"amplitude": deg_to_rad(float(c.get("amplitude", 8.0))),
			"phase": deg_to_rad(float(c.get("phase", 0.0))),
			"w": sqrt(_g / length),
		})
	gates.clear()
	for g in world_def.get("gates", []):
		gates.append({
			"rect": LevelData._rect(g.get("rect")),
			"period": maxf(0.1, float(g.get("period", 2.0))),
			"open_at": float(g.get("open_at", 0.0)),
			"open_for": float(g.get("open_for", 0.5)),
		})
	var start := int(world_def.get("bob", {}).get("cup", -1))
	bob_cup = start if start >= 0 and start < cups.size() else -1
	_hold = 0.0
	_time = 0.0
	if bob_cup >= 0:
		bob.position = cups[bob_cup].pos
		bob.velocity = cups[bob_cup].vel


func _make_cup(c: Dictionary) -> Dictionary:
	var cup := {
		"type": str(c.get("type", "spring")),
		"launch": float(c.get("launch", 0.0)),
		"hop": bool(c.get("hop", true)),
		"damping": float(c.get("damping", 0.0)),
		"label": str(c.get("label", "")),
	}
	if cup.type == "pendulum":
		cup.pivot = LevelData._vec(c.get("pivot"))
		cup.length = maxf(0.5, float(c.get("length", 4.0)))
		cup.theta = deg_to_rad(float(c.get("angle", 0.0)))
		cup.omega = deg_to_rad(float(c.get("angular_velocity", 0.0)))
	else:
		cup.anchor = LevelData._vec(c.get("anchor"))
		cup.axis = LevelData._vec(c.get("axis"), Vector2.RIGHT).normalized()
		cup.base = LevelData._vec(c.get("base"), cup.anchor - cup.axis * 6.0)
		cup.w = TAU / maxf(0.2, float(c.get("period", 2.0)))
		var amp := float(c.get("amplitude", 0.0))
		var ph := deg_to_rad(float(c.get("phase", 0.0)))
		cup.s = amp * sin(ph)
		cup.v = amp * cup.w * cos(ph)
	_place(cup)
	return cup


## Position, velocity and the two directions of a cup from its state.
func _place(cup: Dictionary) -> void:
	if cup.type == "pendulum":
		var th: float = cup.theta
		cup.axis = Vector2(cos(th), sin(th))
		cup.opening = Vector2(-sin(th), cos(th))
		cup.pos = cup.pivot + Vector2(sin(th), -cos(th)) * cup.length
		cup.vel = cup.axis * cup.length * cup.omega
	else:
		cup.opening = Vector2(-cup.axis.y, cup.axis.x)
		if cup.opening.y < 0.0:
			cup.opening = -cup.opening
		cup.pos = cup.anchor + cup.axis * cup.s
		cup.vel = cup.axis * cup.v


func gate_open(i: int, t := -1.0) -> bool:
	var g: Dictionary = gates[i]
	var tt := _time if t < 0.0 else t
	return fposmod(tt - g.open_at, g.period) < g.open_for


## Seconds until gate i next opens (0 while open).
func gate_wait(i: int) -> float:
	var g: Dictionary = gates[i]
	var ph := fposmod(_time - g.open_at, g.period)
	return 0.0 if ph < g.open_for else g.period - ph


func clock_angle(i: int, t := -1.0) -> float:
	var c: Dictionary = clocks[i]
	var tt := _time if t < 0.0 else t
	return c.amplitude * sin(c.w * tt + c.phase)


func accumulate_forces(_kernel: SimKernel, _dt: float) -> void:
	pass


func resolve_constraints(kernel: SimKernel, dt: float) -> void:
	var bob := kernel.find_particle("bob")
	var push := bob.thrust / _push_force if _push_force > 0.0 else Vector2.ZERO
	for i in cups.size():
		var cup: Dictionary = cups[i]
		var drive := 0.0
		if i == bob_cup:
			drive = push.dot(cup.axis) * _push_force / bob.mass
		_step_cup(cup, drive, dt)
	var t_old := _time
	_time += dt
	for i in clocks.size():
		if signf(clock_angle(i, t_old)) != signf(clock_angle(i)):
			clock_serial += 1

	if bob_cup >= 0:
		var cup: Dictionary = cups[bob_cup]
		var old_v := bob.velocity
		bob.position = cup.pos
		bob.velocity = cup.vel
		bob.acceleration = (bob.velocity - old_v) / dt
		if cup.hop and push.y >= RELEASE_PUSH:
			_hold += dt
			if _hold >= RELEASE_HOLD - 1e-6:
				bob.velocity = cup.vel + Vector2(0, cup.launch)
				bob_cup = -1
				_hold = 0.0
				release_serial += 1
		else:
			_hold = 0.0
	else:
		for i in gates.size():
			if not gate_open(i):
				MechanicsModule._collide_rect(bob, gates[i].rect, 0.3)


func _step_cup(cup: Dictionary, drive: float, dt: float) -> void:
	var before: float
	if cup.type == "pendulum":
		before = cup.theta
		var acc: float = -(_g / cup.length) * cup.theta - cup.damping * cup.omega + drive / cup.length
		cup.omega += acc * dt
		cup.theta += cup.omega * dt
		if signf(before) != signf(cup.theta):
			cup_serial += 1
	else:
		before = cup.s
		var acc: float = -cup.w * cup.w * cup.s - cup.damping * cup.v + drive
		cup.v += acc * dt
		cup.s += cup.v * dt
		if signf(before) != signf(cup.s):
			cup_serial += 1
	_place(cup)


## Swing size of a cup right now (metres along the axis, or radians), from
## its energy, so it reads steady even mid-swing.
func cup_amplitude(i: int) -> float:
	var cup: Dictionary = cups[i]
	if cup.type == "pendulum":
		var w2: float = _g / cup.length
		return sqrt(cup.theta * cup.theta + cup.omega * cup.omega / w2)
	return sqrt(cup.s * cup.s + cup.v * cup.v / (cup.w * cup.w))
