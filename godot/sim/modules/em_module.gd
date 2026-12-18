class_name EMModule
extends DomainModule
## Electricity and magnetism (chapters 5 and 6), a layer above mechanics.
##
## Bob carries a charge q of -1, 0 or +1. Everything else is fixed in the
## level and analytic, so replays are exact:
##
##   charges     {position, charge, core, label}: a charged ball. It pushes
##               a charge of the same sign away and pulls the other sign in
##               (Coulomb): q * charge / r^2 newtons, capped inside `core`.
##               The ball is solid; a neutral Bob does not feel it at all.
##   capacitors  {rect, field, label}: two plates with a uniform field
##               between them (newtons per unit charge). A positive Bob is
##               pushed along the field, a negative one against it.
##   chargers    {rect, charge, label}: rub past wool (-1), glass (+1) or
##               touch the ground (0): Bob's charge is set while he is
##               inside. No button: the stick stays the only input.
##   magnets     {rect, b, label}: a uniform magnetic field out of the
##               screen (b > 0) or into it (b < 0). It pushes a MOVING
##               charge sideways, q * v x B: never faster, only round.
##   coils       {rect, needs, label}: a loop of wire. A charged Bob moving
##               through it makes a current (induction); once he has
##               crossed it, it stays lit and can open doors.
##   doors       {rect, needs: [coil indices]}: solid until every coil in
##               `needs` is lit.
##   launcher, vertices, converters, antis, catchers: the particle chapter
##               "Smash!", see SmashLayer.

const BOB_CONTACT := 0.3
## A coil lights once Bob has crossed it at least this fast.
const COIL_SPEED := 1.0

## Each: {pos: Vector2, charge: float, core: float, label: String}
var charges: Array[Dictionary] = []
## Each: {rect: Rect2, field: Vector2, label: String}
var capacitors: Array[Dictionary] = []
## Each: {rect: Rect2, charge: int, label: String}
var chargers: Array[Dictionary] = []
## Each: {rect: Rect2, b: float, label: String}
var magnets: Array[Dictionary] = []
## Each: {rect: Rect2, lit: bool, label: String, current: float (0..1, for the view)}
var coils: Array[Dictionary] = []
## Each: {rect: Rect2, needs: Array[int], open: bool}
var doors: Array[Dictionary] = []
## Bob's charge: -1, 0 or +1.
var bob_charge := 0
## The electric and magnetic force on Bob this step (for the view's arrow).
var last_force := Vector2.ZERO
## Counters the view and the sound read to notice events between frames.
var charge_serial := 0
var coil_serial := 0
var door_serial := 0
var last_coil := -1
## The particle chapter's keys (launcher, decays, pairs, anti-Bob, catchers).
var smash := SmashLayer.new()

var _inside_coil := -1


func _init() -> void:
	id = "em"


func setup(world_def: Dictionary, _world: WorldGeometry, bob: Particle) -> void:
	charges.clear()
	for c in world_def.get("charges", []):
		charges.append({"pos": LevelData._vec(c.get("position")), "charge": float(c.get("charge", 1.0)),
			"core": maxf(0.2, float(c.get("core", 0.6))), "label": str(c.get("label", ""))})
	capacitors.clear()
	for c in world_def.get("capacitors", []):
		capacitors.append({"rect": LevelData._rect(c.get("rect")), "field": LevelData._vec(c.get("field")),
			"label": str(c.get("label", ""))})
	chargers.clear()
	for c in world_def.get("chargers", []):
		chargers.append({"rect": LevelData._rect(c.get("rect")), "charge": clampi(int(c.get("charge", 0)), -1, 1),
			"label": str(c.get("label", ""))})
	magnets.clear()
	for m in world_def.get("magnets", []):
		magnets.append({"rect": LevelData._rect(m.get("rect")), "b": float(m.get("b", 1.0)),
			"label": str(m.get("label", ""))})
	coils.clear()
	for c in world_def.get("coils", []):
		coils.append({"rect": LevelData._rect(c.get("rect")), "lit": false, "label": str(c.get("label", "")),
			"current": 0.0})
	doors.clear()
	for d in world_def.get("doors", []):
		var needs: Array[int] = []
		for n in d.get("needs", []):
			needs.append(int(n))
		doors.append({"rect": LevelData._rect(d.get("rect")), "needs": needs, "open": needs.is_empty()})
	bob_charge = clampi(int(world_def.get("bob", {}).get("charge", 0)), -1, 1)
	last_force = Vector2.ZERO
	_inside_coil = -1
	_charge_from_pads(bob)
	smash.setup(world_def, bob)


## The electric field (force on a +1 charge) at a point.
func e_field(point: Vector2) -> Vector2:
	var total := Vector2.ZERO
	for c in charges:
		var d: Vector2 = point - c.pos
		var r := d.length()
		if r < 1e-6:
			continue
		var rr := maxf(r, float(c.core))
		total += d / r * float(c.charge) / (rr * rr)
	for cap in capacitors:
		if (cap.rect as Rect2).has_point(point):
			total += cap.field
	return total


## The magnetic field (out of the screen) at a point.
func b_field(point: Vector2) -> float:
	var total := 0.0
	for m in magnets:
		if (m.rect as Rect2).has_point(point):
			total += float(m.b)
	return total


## Force on charge q moving with v at a point: q (E + v x B).
func force_on(q: float, point: Vector2, v: Vector2) -> Vector2:
	if q == 0.0:
		return Vector2.ZERO
	var b := b_field(point)
	return q * (e_field(point) + Vector2(v.y * b, -v.x * b))


## The electric part is an ordinary force. The magnetic part only turns
## the velocity, so it is applied as an exact rotation after the step
## (resolve_constraints): a plain force there would let Euler steps pump
## up the speed a little every turn.
func accumulate_forces(kernel: SimKernel, _dt: float) -> void:
	var bob := kernel.find_particle("bob")
	last_force = force_on(float(bob_charge), bob.position, bob.velocity)
	bob.apply_force(float(bob_charge) * e_field(bob.position))


func resolve_constraints(kernel: SimKernel, dt: float) -> void:
	var bob := kernel.find_particle("bob")
	var b := b_field(bob.position)
	if bob_charge != 0 and b != 0.0:
		bob.velocity = bob.velocity.rotated(-float(bob_charge) * b * dt / bob.mass)
	for c in charges:
		_collide_ball(bob, c.pos, float(c.core) + BOB_CONTACT)
	for d in doors:
		if not d.open:
			MechanicsModule._collide_rect(bob, d.rect, 0.1)
	_charge_from_pads(bob)
	_update_coils(bob)
	smash.step(self, kernel.world, bob, dt)


func _charge_from_pads(bob: Particle) -> void:
	for c in chargers:
		if (c.rect as Rect2).has_point(bob.position) and bob_charge != int(c.charge):
			bob_charge = int(c.charge)
			charge_serial += 1


func _update_coils(bob: Particle) -> void:
	var inside := -1
	for i in coils.size():
		var c: Dictionary = coils[i]
		c.current = maxf(0.0, float(c.current) - 0.02)
		if (c.rect as Rect2).has_point(bob.position):
			inside = i
			if bob_charge != 0:
				c.current = clampf(bob.velocity.length() / (COIL_SPEED * 3.0), float(c.current), 1.0)
	# Going through it at speed with a charge is enough (no direction).
	if inside >= 0 and bob_charge != 0 and bob.velocity.length() >= COIL_SPEED and not coils[inside].lit:
		coils[inside].lit = true
		last_coil = inside
		coil_serial += 1
		_update_doors()
	_inside_coil = inside


func _update_doors() -> void:
	for d in doors:
		if d.open:
			continue
		var ok := true
		for n in d.needs:
			if n < 0 or n >= coils.size() or not coils[n].lit:
				ok = false
		if ok:
			d.open = true
			door_serial += 1


## Keep Bob outside a solid ball; he loses most of his speed into it.
static func _collide_ball(p: Particle, center: Vector2, r: float) -> void:
	var d := p.position - center
	var dist := d.length()
	if dist >= r or dist < 1e-6:
		return
	var n := d / dist
	p.position = center + n * r
	var vn := p.velocity.dot(n)
	if vn < 0.0:
		p.velocity -= n * vn * 1.3
	var an := p.acceleration.dot(n)
	if an < 0.0:
		p.acceleration -= n * an
