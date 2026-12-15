class_name SimKernel
extends RefCounted
## The unified simulation kernel (spec §9.1).
##
## For the MVP it holds particles and static geometry. Vector/scalar fields,
## waves, rays and statistical ensembles will hang off this class as the
## matching domain modules arrive; modules reach them through the kernel so
## the rule stack stays the only place that knows how a step is composed.
##
## The kernel never reads input or the clock. Callers step it with a fixed
## dt, which keeps runs deterministic: the level tests replay recorded
## solutions and expect the exact same outcome every time.

const FIXED_DT := 1.0 / 120.0

var world: WorldGeometry
var rules := RuleStack.new()
var particles: Array[Particle] = []
var time := 0.0


func _init(p_world: WorldGeometry = null) -> void:
	world = p_world if p_world != null else WorldGeometry.new()


func add_particle(p: Particle) -> Particle:
	particles.append(p)
	return p


func find_particle(id: String) -> Particle:
	for p in particles:
		if p.id == id:
			return p
	return null


func step(dt: float = FIXED_DT) -> void:
	for p in particles:
		p.force = Vector2.ZERO
	rules.step(self, dt)
	time += dt
