class_name MomentumModule
extends DomainModule
## Momentum and collisions (chapter 8), a layer above mechanics.
##
## World objects (all from level JSON, see docs/levels.md):
##   pucks   round bodies Bob can hit: {position, velocity, mass, radius,
##           restitution, sticky, label, face}. They are ordinary particles
##           in the kernel, so mechanics moves them (fields, walls, bounds);
##           this layer adds the collisions between round bodies. A
##           collision is an impulse along the line between the centres,
##           so momentum is conserved exactly: equal masses swap their
##           velocity on a head-on hit, a heavy body barely moves and Bob
##           bounces back, a glancing hit sends the struck puck along the
##           line of centres. `sticky` pucks catch Bob: from then on Bob and
##           the puck move as one body (a perfectly inelastic collision).
##           Pucks ignore spikes; only Bob can lose.
##   plates  pressure plates. A plate latches down for good when a puck of
##           at least `mass` slides over it (Bob is too light to count).
##   doors   solid while closed; open once every plate in `needs` is down.
##   bob.pebbles
##           Bob carries pebbles instead of juice. While the stick is held
##           he throws one every THROW_EVERY s backwards (opposite the
##           stick) and recoils forwards: a rocket, Newton's third law. He
##           gets lighter with every throw. Thrown pebbles are small pucks:
##           they can still press plates, they never hit Bob.

## Bob's size against pucks (his physical radius is smaller and only keeps
## him out of wall corners). Close to how big he is drawn.
const BOB_CONTACT := 0.3
## Collision passes per step: a row of touching pucks hands an impulse on
## from one end to the other within one step (Newton's cradle).
const PASSES := 6
const THROW_SPEED := 6.0
const THROW_EVERY := 0.35
## The stick must be pushed at least this far to throw.
const THROW_MIN := 0.5
## In push levels a stick held lighter than this only aims (the cue line):
## no thrust, no juice. Same idea as THROW_MIN and the lamps' dead zone.
const AIM_ZONE := 0.35
const PEBBLE_RADIUS := 0.12
const PEBBLE_RESTITUTION := 0.6
## Collisions softer than this (impulse, N s) make no sound.
const CLACK_IMPULSE := 0.25

## The pucks in the kernel, level pucks first, then thrown pebbles.
var pucks: Array[Particle] = []
## Per puck: {restitution, sticky, label, face, pebble}.
var info: Array[Dictionary] = []
## Each entry: {rect: Rect2, mass: float, label: String, down: bool}.
var plates: Array[Dictionary] = []
## Each entry: {rect: Rect2, needs: Array[int], open: bool}.
var doors: Array[Dictionary] = []
var pebbles_left := 0
var pebbles_total := 0
var pebble_mass := 0.1
## Index of the sticky puck Bob is stuck to, or -1.
var stuck_to := -1
## The stick, handed over by the session in pebble levels.
var stick := Vector2.ZERO
## Counters the view and the sound read to notice events between frames.
var clack_serial := 0
var throw_serial := 0
var press_serial := 0
var stick_serial := 0
## Where and how heavy the last loud collision was (the clack's pitch).
var last_clack_at := Vector2.ZERO
var last_clack_mass := 1.0
var last_clack_strength := 0.0

var _kernel: SimKernel
var _bob: Particle
var _offset := Vector2.ZERO
var _cooldown := 0.0


func _init() -> void:
	id = "momentum"


## Build the runtime state from the level's world block. Called by the
## session after the stack is built, with Bob already placed.
func setup(world_def: Dictionary, kernel: SimKernel, bob: Particle) -> void:
	_kernel = kernel
	_bob = bob
	pucks.clear()
	info.clear()
	var i := 0
	for d in world_def.get("pucks", []):
		var p := Particle.new("puck_%d" % i, LevelData._vec(d.get("position")),
			LevelData._vec(d.get("velocity")), maxf(0.01, float(d.get("mass", 1.0))))
		p.radius = maxf(0.1, float(d.get("radius", 0.45)))
		kernel.add_particle(p)
		pucks.append(p)
		info.append({
			"restitution": clampf(float(d.get("restitution", 1.0)), 0.0, 1.0),
			"sticky": bool(d.get("sticky", false)),
			"label": str(d.get("label", "")),
			"face": bool(d.get("face", false)),
			"pebble": false,
		})
		i += 1
	plates.clear()
	for d in world_def.get("plates", []):
		plates.append({"rect": LevelData._rect(d.get("rect")), "mass": float(d.get("mass", 0.0)),
			"label": str(d.get("label", "")), "down": false})
	doors.clear()
	for d in world_def.get("doors", []):
		var needs: Array[int] = []
		for n: Variant in d.get("needs", []):
			needs.append(int(n))
		doors.append({"rect": LevelData._rect(d.get("rect")), "needs": needs, "open": false})
	var b: Dictionary = world_def.get("bob", {})
	pebbles_total = maxi(0, int(b.get("pebbles", 0)))
	pebbles_left = pebbles_total
	pebble_mass = maxf(0.01, float(b.get("pebble_mass", 0.1)))
	bob.mass += pebbles_total * pebble_mass
	stuck_to = -1
	stick = Vector2.ZERO
	_cooldown = 0.0


## Bob throws pebbles instead of pushing (the session then gives him no thrust).
func throws_pebbles() -> bool:
	return pebbles_total > 0


func is_door_open(i: int) -> bool:
	return doors[i].open


func accumulate_forces(_k: SimKernel, dt: float) -> void:
	_cooldown = maxf(0.0, _cooldown - dt)
	if pebbles_left > 0 and stick.length() >= THROW_MIN and _cooldown <= 0.0:
		_throw(stick.normalized())
		_cooldown = THROW_EVERY


func resolve_constraints(_k: SimKernel, _dt: float) -> void:
	for d in doors:
		if not d.open:
			MechanicsModule._collide_rect(_bob, d.rect, 0.3)
			for p in pucks:
				_collide_door(p, d.rect)
	for _pass in PASSES:
		var any := false
		for i in pucks.size():
			if not info[i].pebble and i != stuck_to:
				any = _collide(_bob, pucks[i], BOB_CONTACT, i) or any
			for j in range(i + 1, pucks.size()):
				any = _collide(pucks[i], pucks[j], pucks[i].radius, j) or any
		if not any:
			break
	if stuck_to >= 0:
		_hold_together()
	_press_plates()


## Throw one pebble opposite `dir`; Bob recoils along `dir`. Total momentum
## (Bob + pebble) is exactly what it was.
func _throw(dir: Vector2) -> void:
	_launch(dir, pebble_mass, "pebble_%d" % (pebbles_total - pebbles_left))
	pebbles_left -= 1


## The Pebble ability: throw one pebble of `mass` towards -dir, Bob
## recoils along dir. It is a puck like the others (presses plates).
func throw_pebble(dir: Vector2, mass: float) -> void:
	_launch(dir, mass, "thrown_%d" % throw_serial)


func _launch(dir: Vector2, m: float, id: String) -> void:
	var big := maxf(_bob.mass - m, m)
	var at := _bob.position - dir * (BOB_CONTACT + PEBBLE_RADIUS + 0.02)
	var p := Particle.new(id, at, _bob.velocity - dir * THROW_SPEED, m)
	p.radius = PEBBLE_RADIUS
	_bob.velocity += dir * m * THROW_SPEED / big
	_bob.mass = big
	_kernel.add_particle(p)
	pucks.append(p)
	info.append({"restitution": PEBBLE_RESTITUTION, "sticky": false, "label": "", "face": false, "pebble": true})
	throw_serial += 1


## Resolve one contact between round bodies `a` (radius `ra`) and puck
## `pucks[jb]`. Returns whether they were touching.
func _collide(a: Particle, b: Particle, ra: float, jb: int) -> bool:
	var d := b.position - a.position
	var dist := d.length()
	var reach := ra + b.radius
	if dist >= reach or dist < 1e-6:
		return false
	var n := d / dist
	var ia := 1.0 / a.mass
	var ib := 1.0 / b.mass
	var pen := reach - dist
	a.position -= n * pen * ia / (ia + ib)
	b.position += n * pen * ib / (ia + ib)
	var vn := (b.velocity - a.velocity).dot(n)
	if vn >= 0.0:
		return true
	if a == _bob and info[jb].sticky:
		stuck_to = jb
		_offset = b.position - a.position
		_hold_together()
		stick_serial += 1
		_note_clack(a.position + n * ra, b.mass, -vn * b.mass)
		return true
	var e: float = info[jb].restitution
	var j := -(1.0 + e) * vn / (ia + ib)
	a.velocity -= n * j * ia
	b.velocity += n * j * ib
	if j > CLACK_IMPULSE:
		_note_clack(a.position + n * ra, maxf(a.mass, b.mass) if a != _bob else b.mass, j)
	return true


## Bob and the sticky puck move as one body: same velocity (their shared
## momentum over their total mass), fixed distance.
func _hold_together() -> void:
	var p := pucks[stuck_to]
	var total := _bob.mass + p.mass
	var v := (_bob.velocity * _bob.mass + p.velocity * p.mass) / total
	var com := (_bob.position * _bob.mass + p.position * p.mass) / total
	_bob.position = com - _offset * p.mass / total
	p.position = com + _offset * _bob.mass / total
	_bob.velocity = v
	p.velocity = v


func _note_clack(at: Vector2, mass: float, strength: float) -> void:
	last_clack_at = at
	last_clack_mass = mass
	last_clack_strength = strength
	clack_serial += 1


static func _collide_door(p: Particle, rect: Rect2) -> void:
	MechanicsModule._collide_rect(p, rect, 0.5)


func _press_plates() -> void:
	var changed := false
	for plate in plates:
		if plate.down:
			continue
		for p in pucks:
			if p.mass >= float(plate.mass) - 1e-6 and (plate.rect as Rect2).has_point(p.position):
				plate.down = true
				changed = true
				press_serial += 1
				break
	if not changed:
		return
	for d in doors:
		var open := true
		for n in d.needs:
			if n < 0 or n >= plates.size() or not plates[n].down:
				open = false
		d.open = open


## Total momentum of Bob and every puck (kg m/s), for the tests.
func total_momentum() -> Vector2:
	var sum := _bob.velocity * _bob.mass
	for p in pucks:
		sum += p.velocity * p.mass
	return sum
