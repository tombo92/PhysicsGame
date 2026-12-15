class_name MechanicsModule
extends DomainModule
## Base layer: Newtonian point mechanics.
##
## Forces: the world field (gravity and force zones, in N/kg) and each
## particle's own thrust. Integration is semi-implicit Euler at a fixed dt,
## which is stable and cheap. Constraints: 1D projection, solid walls and
## the world bounds, with a restitution coefficient per surface.

const MAX_SPEED := 30.0


func _init() -> void:
	id = "mechanics"
	owns_integration = true


func accumulate_forces(kernel: SimKernel, _dt: float) -> void:
	for p in kernel.particles:
		p.apply_force(kernel.world.field_at(p.position) * p.mass)
		p.apply_force(p.thrust)


func integrate(kernel: SimKernel, dt: float) -> void:
	var one_d := kernel.world.dimensions == 1
	for p in kernel.particles:
		var a := p.force / p.mass
		if one_d:
			a.y = 0.0
		p.acceleration = a
		p.velocity += a * dt
		if one_d:
			p.velocity.y = 0.0
		p.velocity = p.velocity.limit_length(MAX_SPEED)
		p.position += p.velocity * dt


func resolve_constraints(kernel: SimKernel, _dt: float) -> void:
	for p in kernel.particles:
		for wall in kernel.world.walls:
			_collide_rect(p, wall.rect, wall.restitution)
		_keep_in_bounds(p, kernel.world.bounds, kernel.world.bounds_restitution)


## Below this normal speed a contact is treated as resting: Bob settles on
## the surface instead of micro-bouncing, and the surface cancels the part
## of his acceleration that points into it (a normal force, in effect).
const RESTING_SPEED := 0.4


## Push a particle out of a solid rectangle along the shallowest axis.
static func _collide_rect(p: Particle, rect: Rect2, restitution: float) -> void:
	var r := rect.grow(p.radius)
	if not r.has_point(p.position):
		return
	var left := p.position.x - r.position.x
	var right := r.end.x - p.position.x
	var bottom := p.position.y - r.position.y
	var top := r.end.y - p.position.y
	var m := minf(minf(left, right), minf(bottom, top))
	if m == left:
		p.position.x = r.position.x
		_contact(p, Vector2(-1, 0), restitution)
	elif m == right:
		p.position.x = r.end.x
		_contact(p, Vector2(1, 0), restitution)
	elif m == bottom:
		p.position.y = r.position.y
		_contact(p, Vector2(0, -1), restitution)
	else:
		p.position.y = r.end.y
		_contact(p, Vector2(0, 1), restitution)


static func _keep_in_bounds(p: Particle, b: Rect2, restitution: float) -> void:
	var lo := b.position + Vector2(p.radius, p.radius)
	var hi := b.end - Vector2(p.radius, p.radius)
	if p.position.x <= lo.x:
		p.position.x = lo.x
		_contact(p, Vector2(1, 0), restitution)
	elif p.position.x >= hi.x:
		p.position.x = hi.x
		_contact(p, Vector2(-1, 0), restitution)
	if p.position.y <= lo.y:
		p.position.y = lo.y
		_contact(p, Vector2(0, 1), restitution)
	elif p.position.y >= hi.y:
		p.position.y = hi.y
		_contact(p, Vector2(0, -1), restitution)


## Resolve a contact with a surface whose outward normal is `n` (y up).
static func _contact(p: Particle, n: Vector2, restitution: float) -> void:
	var vn := p.velocity.dot(n)
	if vn < 0.0:
		if -vn < RESTING_SPEED:
			p.velocity -= n * vn
		else:
			p.velocity -= n * vn * (1.0 + restitution)
	var an := p.acceleration.dot(n)
	if an < 0.0:
		p.acceleration -= n * an
