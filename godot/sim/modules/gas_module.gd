class_name GasModule
extends DomainModule
## Real gas particles (chapter "Bob Gets Hot", part 2: entropy and sorting).
## ThermoModule keeps one temperature per zone; here every particle flies on
## its own, so mixing and sorting can happen (or not happen) by themselves.
##
## Ideal gas: particles fly straight and bounce off the box and its inner
## walls, never off each other. That is enough for both lessons: two gases
## spread into each other once the wall is gone and never sort back, and a
## gate can sort fast from slow. Seeded, so every run is the same. Cost:
## one position update per particle per step (a few hundred are cheap).
##
##   gas      {rect, seed, fill: [{rect, n, colour 0|1, speed [lo, hi]}]}
##            The box (Bob stays outside it, it is solid to him).
##   walls    {rect, kind}: inner walls. kind "fixed", "lift" (gone for good
##            once its handle is bumped) or "gate" (open while Bob holds the
##            stick sideways in the gate seat).
##   handles  {position, wall}: Bob touching it lifts that wall.
##   eyes     {rect, want, colour, level}: look at the particles in rect.
##            want "pure" (>= PURE of `colour`), "mixed" (each colour
##            >= MIXED), "hot" (mean speed^2 >= level * start mean).
##            An eye blinks slowly: it averages what it sees over EYE_TAU
##            seconds and lets go only HYSTERESIS below its threshold, so a
##            door does not flicker with every particle that wanders by.
##   doors    {rect, needs: [eye]}: solid while any needed eye is unhappy.
##   seat     {position, gate, cost, sort}: Bob sits on the gate. Sideways
##            opens it (cost juice per second, the session pays), pulling
##            down for EXIT_HOLD s hops him out (`launch` m/s up).
##            With `sort` Bob is the demon: he looks at each particle and
##            only lets the right ones through. Stick right lets fast ones
##            (speed^2 above the start mean) pass left to right, stick left
##            lets slow ones pass right to left. Everything else bounces.

const PURE := 0.95
const MIXED := 0.35
const EYE_TAU := 0.6
const HYSTERESIS := 0.1
const KNOB_DEADZONE := 0.35
const EXIT_PUSH := 0.6
const EXIT_HOLD := 0.3
const HOP_MUTE := 0.4
const CAPTURE_RADIUS := 0.6
const HANDLE_RADIUS := 0.7
const BOB_CONTACT := 0.3

var box := Rect2()
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var colour := PackedInt32Array()
## Each: {rect: Rect2, kind: String, open: bool}
var walls: Array[Dictionary] = []
## Each: {pos: Vector2, wall: int, used: bool}
var handles: Array[Dictionary] = []
## Each: {rect: Rect2, want: String, colour: int, level: float, happy: bool, value: float}
var eyes: Array[Dictionary] = []
## Each: {rect: Rect2, needs: Array, open: bool}
var doors: Array[Dictionary] = []
## {pos, gate, cost, launch} or empty.
var seat := {}
var bob_seated := false
## The gate is open this step (the session charges juice for it).
var gate_open := false
## Sorting seat: +1 lets fast ones go right, -1 slow ones go left, 0 shut.
var gate_dir := 0
## The session clears this when Bob's juice is gone: the gate stays shut.
var can_open := true
var exit_progress := 0.0
var mute_left := 0.0
var start_energy := 1.0
var handle_serial := 0
var door_serial := 0
var seat_serial := 0

var _push_force := 4.0
var _hold := 0.0
var _left_seat := false


func _init() -> void:
	id = "gas"


func configure(rules: Dictionary) -> void:
	_push_force = float(rules.get("push_force", 4.0))


func setup(world_def: Dictionary, _world: WorldGeometry, bob: Particle) -> void:
	var g: Dictionary = world_def.get("gas", {})
	box = LevelData._rect(g.get("rect"), Rect2())
	pos = PackedVector2Array()
	vel = PackedVector2Array()
	colour = PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(g.get("seed", 1))
	for f in g.get("fill", []):
		var r := LevelData._rect(f.get("rect"), box)
		var sp: Array = f.get("speed", [2.0, 3.0])
		for i in int(f.get("n", 0)):
			pos.append(r.position + Vector2(rng.randf(), rng.randf()) * r.size)
			vel.append(Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(float(sp[0]), float(sp[-1])))
			colour.append(int(f.get("colour", 0)))
	start_energy = maxf(1e-6, mean_energy(box))
	walls.clear()
	for w in world_def.get("gas_walls", []):
		walls.append({"rect": LevelData._rect(w.get("rect")), "kind": str(w.get("kind", "fixed")), "open": false})
	handles.clear()
	for h in world_def.get("handles", []):
		handles.append({"pos": LevelData._vec(h.get("position")), "wall": int(h.get("wall", 0)), "used": false})
	eyes.clear()
	for e in world_def.get("eyes", []):
		eyes.append({"rect": LevelData._rect(e.get("rect")), "want": str(e.get("want", "pure")),
			"colour": int(e.get("colour", 0)), "level": float(e.get("level", 1.5)), "happy": false, "value": 0.0})
	doors.clear()
	for d in world_def.get("gas_doors", []):
		doors.append({"rect": LevelData._rect(d.get("rect")), "needs": d.get("needs", []), "open": false})
	seat = {}
	var s: Variant = world_def.get("seat")
	if typeof(s) == TYPE_DICTIONARY:
		seat = {"pos": LevelData._vec(s.get("position")), "gate": int(s.get("gate", 0)),
			"cost": float(s.get("cost", 0.25)), "launch": float(s.get("launch", 3.0)), "sort": bool(s.get("sort", false))}
	bob_seated = false
	gate_open = false
	can_open = true
	_hold = 0.0
	_left_seat = false
	exit_progress = 0.0
	mute_left = 0.0
	_look(0.0)
	if world_def.get("bob", {}).get("seated", false) and not seat.is_empty():
		_seat(bob)


func is_holding_bob() -> bool:
	return bob_seated


## Mean speed^2 of the particles in a rect (0 if none): the temperature.
func mean_energy(r: Rect2) -> float:
	var sum := 0.0
	var n := 0
	for i in pos.size():
		if r.has_point(pos[i]):
			sum += vel[i].length_squared()
			n += 1
	return sum / n if n > 0 else 0.0


## Fraction of colour c among the particles in a rect (-1 if none).
func share(r: Rect2, c: int) -> float:
	var n := 0
	var k := 0
	for i in pos.size():
		if r.has_point(pos[i]):
			n += 1
			if colour[i] == c:
				k += 1
	return float(k) / n if n > 0 else -1.0


func resolve_constraints(kernel: SimKernel, dt: float) -> void:
	var bob := kernel.find_particle("bob")
	var push := bob.thrust / _push_force if _push_force > 0.0 else Vector2.ZERO
	mute_left = maxf(0.0, mute_left - dt)
	gate_open = false
	gate_dir = 0
	if bob_seated:
		_steer(bob, push, dt)
	_move_particles(dt)
	_look(dt)
	if bob_seated:
		bob.position = seat.pos
		return
	MechanicsModule._collide_rect(bob, box, 0.0)
	for d in doors:
		if not d.open:
			MechanicsModule._collide_rect(bob, d.rect, 0.0)
	for h in handles:
		if not h.used and bob.position.distance_to(h.pos) < HANDLE_RADIUS:
			h.used = true
			walls[h.wall].open = true
			handle_serial += 1
	if not seat.is_empty() and not _left_seat and bob.position.distance_to(seat.pos) < CAPTURE_RADIUS:
		_seat(bob)
	elif _left_seat and bob.position.distance_to(seat.pos) > CAPTURE_RADIUS * 2.0:
		_left_seat = false


func _steer(bob: Particle, push: Vector2, dt: float) -> void:
	bob.velocity = Vector2.ZERO
	bob.acceleration = Vector2.ZERO
	if push.length() < KNOB_DEADZONE:
		_hold = 0.0
	elif push.y <= -EXIT_PUSH * push.length() and absf(push.y) > absf(push.x):
		_hold += dt
		if _hold >= EXIT_HOLD - 1e-6:
			bob_seated = false
			_left_seat = true
			_hold = 0.0
			mute_left = HOP_MUTE
			bob.velocity = Vector2(0.0, float(seat.launch))
			seat_serial += 1
	elif absf(push.x) > absf(push.y):
		_hold = 0.0
		gate_open = can_open
		gate_dir = (1 if push.x > 0.0 else -1) if can_open else 0
	exit_progress = clampf(_hold / EXIT_HOLD, 0.0, 1.0)


func _wall_solid(i: int) -> bool:
	var w: Dictionary = walls[i]
	if w.kind == "lift":
		return not w.open
	if w.kind == "gate":
		if not seat.is_empty() and int(seat.gate) == i and bool(seat.sort):
			return not gate_open  # open: sorting, see _move_particles
		return not (gate_open and not seat.is_empty() and int(seat.gate) == i)
	return true


func _move_particles(dt: float) -> void:
	var solid: Array[Rect2] = []
	for i in walls.size():
		if _wall_solid(i):
			solid.append(walls[i].rect)
	var sorter := Rect2()
	if gate_open and bool(seat.get("sort", false)):
		sorter = walls[int(seat.gate)].rect
		solid.append(sorter)
	for i in pos.size():
		var p := pos[i] + vel[i] * dt
		var v := vel[i]
		if p.x < box.position.x or p.x > box.end.x:
			v.x = -v.x
			p.x = clampf(p.x, box.position.x, box.end.x)
		if p.y < box.position.y or p.y > box.end.y:
			v.y = -v.y
			p.y = clampf(p.y, box.position.y, box.end.y)
		for r in solid:
			if r.has_point(p) and not (r == sorter and _lets_through(pos[i], v, r)):
				# Bounce back the way it came in: undo the step on the crossed axis.
				var was := pos[i]
				if was.x <= r.position.x or was.x >= r.end.x:
					v.x = -v.x
					p.x = was.x
				else:
					v.y = -v.y
					p.y = was.y
		pos[i] = p
		vel[i] = v


## The demon's choice at a sorting gate: the right kind, going the right way.
func _lets_through(was: Vector2, v: Vector2, gate: Rect2) -> bool:
	var fast := v.length_squared() > start_energy
	if gate_dir > 0:
		return fast and v.x > 0.0 and was.x < gate.end.x
	return not fast and v.x < 0.0 and was.x > gate.position.x


## What the eyes see. dt = 0 snaps them to the gas (level start).
func _look(dt: float) -> void:
	var blend := 1.0 if dt <= 0.0 else minf(1.0, dt / EYE_TAU)
	for e in eyes:
		var r: Rect2 = e.rect
		var raw := 0.0
		var on := 0.0
		var off := 0.0
		match str(e.want):
			"pure":
				raw = share(r, int(e.colour))
				on = PURE
				off = PURE
			"mixed":
				var a := share(r, 0)
				raw = minf(a, 1.0 - a) if a >= 0.0 else 0.0
				on = MIXED
				off = MIXED - HYSTERESIS
			"hot":
				raw = mean_energy(r) / start_energy
				on = float(e.level)
				off = on * (1.0 - HYSTERESIS)
		e.value = float(e.value) + (raw - float(e.value)) * blend
		e.happy = float(e.value) >= (off if bool(e.happy) and dt > 0.0 else on)
	for d in doors:
		var open := true
		for k in d.needs:
			if not bool(eyes[int(k)].happy):
				open = false
		if open != bool(d.open):
			d.open = open
			door_serial += 1


func _seat(bob: Particle) -> void:
	bob_seated = true
	bob.position = seat.pos
	bob.velocity = Vector2.ZERO
	seat_serial += 1
