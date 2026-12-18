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
##             a push that is mostly up (y >= RELEASE_PUSH, so also a
##               diagonal like right+up on the keys, or a drag that started
##               sideways) held RELEASE_HOLD s hops Bob out, `launch` m/s
##               upwards on top of the cup's velocity
##           Sideways pumping stays well below that, so "pump" and "let go"
##           cannot be mixed up, whatever angle a pendulum is at.
##           A pendulum cup sits on a rigid rod and Bob holds on to it, like
##           a loop swing with fixed arms: pumped hard enough it swings
##           right over the top.
##           `hop: false` keeps Bob in the cup for the whole level.
##   clocks  small pendulums that only keep time (and tick)
##   gates   walls that are open for `open_for` s once every `period` s
##   ropes   (chapter 6) a horizontal rope Bob can stand on. Its height is a
##           sum of travelling pulses and an optional standing wave, all
##           analytic, so runs stay deterministic. A rope only moves up
##           and down: it lifts Bob, it never carries him sideways.
##
## The spring is linear, so its period never depends on how wide it swings.
## The pendulum is the real one, theta'' = -(g/L) sin(theta): for small
## swings its period is 2 pi sqrt(L/g) whatever the swing (what chapter 5
## is about), wide swings take a little longer (+4 % at 45 degrees), and it
## can loop. It is stepped in SUBSTEPS semi-implicit Euler steps per frame,
## which keeps its energy steady, and runs stay exactly repeatable.

const RELEASE_PUSH := 0.45
const RELEASE_HOLD := 0.15
const SUBSTEPS := 4
## The Hum ability: how long a humming gate stays open (s) and how hard a
## hum pushes a cup along its swing (m/s).
const HUM_OPEN := 2.5
const HUM_KICK := 0.8

## Runtime state of each cup: {type, axis, opening, pos, vel, s, v (spring)
## or theta, omega (pendulum), ...the JSON fields}.
var cups: Array[Dictionary] = []
var clocks: Array[Dictionary] = []
var gates: Array[Dictionary] = []
var ropes: Array[Dictionary] = []
## Index of the cup Bob sits in, or -1.
var bob_cup := -1
## Counters the view and the sound read to notice events between frames.
var release_serial := 0
var clock_serial := 0
var cup_serial := 0
## Pendulum loops over the top.
var loop_serial := 0
var hum_serial := 0

var _push_force := 4.0
var _hold := 0.0
var _g := 6.0
var _time := 0.0
var _bob_prev_y := 0.0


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
			"hummed_until": -1.0,
		})
	ropes.clear()
	for r in world_def.get("ropes", []):
		ropes.append(_make_rope(r))
	_bob_prev_y = bob.position.y
	var start := int(world_def.get("bob", {}).get("cup", -1))
	bob_cup = start if start >= 0 and start < cups.size() else -1
	_hold = 0.0
	_time = 0.0
	if bob_cup >= 0:
		bob.position = cups[bob_cup].pos
		bob.velocity = cups[bob_cup].vel


func _make_rope(r: Dictionary) -> Dictionary:
	var pulses: Array[Dictionary] = []
	for p in r.get("pulses", []):
		pulses.append({
			"dir": -1.0 if str(p.get("from", "left")) == "right" else 1.0,
			"amplitude": float(p.get("amplitude", 1.0)),
			"width": maxf(0.1, float(p.get("width", 1.5))),
			"speed": maxf(0.1, float(p.get("speed", 4.0))),
			"every": maxf(0.5, float(p.get("every", 4.0))),
			"first": float(p.get("first", 0.0)),
		})
	var rope := {
		"x0": float(r.get("x0", 0.0)),
		"x1": float(r.get("x1", 10.0)),
		"y": float(r.get("y", 1.0)),
		"pulses": pulses,
		"standing": {},
	}
	var st: Dictionary = r.get("standing", {})
	if not st.is_empty():
		rope.standing = {
			"amplitude": float(st.get("amplitude", 1.0)),
			"k": TAU / maxf(0.2, float(st.get("wavelength", 4.0))),
			"w": TAU / maxf(0.2, float(st.get("period", 2.0))),
			"phase": deg_to_rad(float(st.get("phase", 0.0))),
			"node": float(st.get("node", rope.x0)),
		}
	return rope


## Height of rope i at x and time t (absolute, metres).
func rope_height(i: int, x: float, t := -1.0) -> float:
	var r: Dictionary = ropes[i]
	var tt := _time if t < 0.0 else t
	var u := 0.0
	for p in r.pulses:
		if tt < p.first:
			continue
		var src: float = r.x0 if p.dir > 0.0 else r.x1
		var span: float = r.x1 - r.x0 + 6.0 * p.width
		var n_max := floori((tt - p.first) / p.every)
		var n_min := maxi(0, n_max - ceili(span / (p.speed * p.every)))
		for n in range(n_min, n_max + 1):
			var c: float = src + p.dir * p.speed * (tt - p.first - n * p.every)
			var q: float = (x - c) / p.width
			if absf(q) < 4.0:
				u += p.amplitude * exp(-q * q)
	if not r.standing.is_empty():
		var st: Dictionary = r.standing
		u += st.amplitude * sin(st.k * (x - st.node)) * cos(st.w * tt + st.phase)
	return r.y + u


func _support_on_ropes(bob: Particle, dt: float) -> void:
	for i in ropes.size():
		var r: Dictionary = ropes[i]
		if bob.position.x < r.x0 or bob.position.x > r.x1:
			continue
		var h := rope_height(i, bob.position.x) + bob.radius
		var h_prev := rope_height(i, bob.position.x, _time - dt) + bob.radius
		# Only from above: Bob was on or over the rope a step ago.
		if bob.position.y <= h and _bob_prev_y >= h_prev - 0.25:
			bob.position.y = h
			var vy := (h - h_prev) / dt
			if bob.velocity.y < vy:
				bob.velocity.y = vy
			if bob.acceleration.y < 0.0:
				bob.acceleration.y = 0.0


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
	return tt < float(g.hummed_until) or fposmod(tt - g.open_at, g.period) < g.open_for


## Seconds until gate i next opens (0 while open).
func gate_wait(i: int) -> float:
	var g: Dictionary = gates[i]
	var ph := fposmod(_time - g.open_at, g.period)
	return 0.0 if ph < g.open_for or _time < float(g.hummed_until) else g.period - ph


## The Hum ability: Bob hums at his own beat. Gates within `radius` of `at`
## resonate open for HUM_OPEN s (or their own open_for if longer), cups get
## a kick along the way they already swing (pumped from a distance).
## Returns how many things answered; `dry` only counts them.
func hum(at: Vector2, radius: float, dry := false) -> int:
	var n := 0
	for g in gates:
		var r: Rect2 = g.rect
		if r.grow(radius).has_point(at) and _time >= float(g.hummed_until):
			n += 1
			if not dry:
				g.hummed_until = _time + maxf(HUM_OPEN, float(g.open_for))
	for i in cups.size():
		var cup: Dictionary = cups[i]
		if i == bob_cup or (cup.pos as Vector2).distance_to(at) > radius:
			continue
		n += 1
		if dry:
			continue
		if cup.type == "pendulum":
			cup.omega += HUM_KICK / cup.length * (1.0 if cup.omega >= 0.0 else -1.0)
		else:
			cup.v += HUM_KICK * (1.0 if cup.v >= 0.0 else -1.0)
	if n > 0 and not dry:
		hum_serial += 1
	return n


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
		_support_on_ropes(bob, dt)
	_bob_prev_y = bob.position.y


func _step_cup(cup: Dictionary, drive: float, dt: float) -> void:
	var before: float
	if cup.type == "pendulum":
		before = cup.theta
		var h := dt / SUBSTEPS
		var k: float = _g / cup.length
		for i in SUBSTEPS:
			cup.omega += (-k * sin(cup.theta) - cup.damping * cup.omega + drive / cup.length) * h
			cup.theta += cup.omega * h
		# Keep theta in [-pi, pi): a loop wraps it at the top.
		cup.theta = wrapf(cup.theta, -PI, PI)
		if signf(before) != signf(cup.theta):
			if absf(cup.theta) < PI * 0.5:
				cup_serial += 1  # through the bottom
			else:
				loop_serial += 1  # over the top
	else:
		before = cup.s
		var acc: float = -cup.w * cup.w * cup.s - cup.damping * cup.v + drive
		cup.v += acc * dt
		cup.s += cup.v * dt
		if signf(before) != signf(cup.s):
			cup_serial += 1
	_place(cup)


## Swing size of a cup right now (metres along the axis, or radians), from
## its energy, so it reads steady even mid-swing. A pendulum with enough
## energy to go over the top reports PI.
func cup_amplitude(i: int) -> float:
	var cup: Dictionary = cups[i]
	if cup.type == "pendulum":
		var k: float = _g / cup.length
		var e: float = 0.5 * cup.omega * cup.omega + k * (1.0 - cos(cup.theta))
		return acos(clampf(1.0 - e / k, -1.0, 1.0))
	return sqrt(cup.s * cup.s + cup.v * cup.v / (cup.w * cup.w))

