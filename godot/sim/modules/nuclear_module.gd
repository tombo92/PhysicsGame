class_name NuclearModule
extends DomainModule
## Radioactivity (chapter 7), a layer above mechanics.
##
## Nothing here is random: the game shows decay the way a large sample
## behaves, which is exactly predictable even though each nucleus is not.
##
##   lumps    {rect, nuclei, half_life, gone_below, label}: a block made of
##            unstable nuclei. N(t) = nuclei * 0.5^(t / half_life). The
##            block is solid while N / nuclei > gone_below; after that it
##            has crumbled (a door that opens, a bridge that gives way).
##            The view takes nuclei away one by one in a fixed order.
##   sources  {position, direction, kind, length}: a source shooting a ray
##            of alpha, beta or gamma radiation. The ray is a hazard up to
##            the first sheet that stops it (or `length`).
##   sheets   {rect, material}: paper stops alpha; aluminium stops alpha
##            and beta; lead stops all three. Sheets are solid.

const KINDS := ["alpha", "beta", "gamma"]
const STOPS := {"paper": ["alpha"], "aluminium": ["alpha", "beta"], "lead": ["alpha", "beta", "gamma"]}
## How close Bob may come to a ray (m).
const RAY_REACH := 0.25

## Each: {rect: Rect2, nuclei: int, half_life: float, gone_below: float, label: String, gone: bool}
var lumps: Array[Dictionary] = []
## Each: {pos: Vector2, dir: Vector2, kind: String, length: float, end: Vector2}
var sources: Array[Dictionary] = []
## Each: {rect: Rect2, material: String}
var sheets: Array[Dictionary] = []
var time := 0.0
## Whether Bob touched a ray this step (the session turns it into a loss).
var hit := false
var crumble_serial := 0
var last_crumble := -1


func _init() -> void:
	id = "nuclear"


func setup(world_def: Dictionary, _world: WorldGeometry, _bob: Particle) -> void:
	lumps.clear()
	for l in world_def.get("lumps", []):
		lumps.append({"rect": LevelData._rect(l.get("rect")), "nuclei": maxi(1, int(l.get("nuclei", 64))),
			"half_life": maxf(0.05, float(l.get("half_life", 2.0))),
			"gone_below": clampf(float(l.get("gone_below", 0.5)), 0.0, 1.0),
			"label": str(l.get("label", "")), "gone": false})
	sheets.clear()
	for s in world_def.get("sheets", []):
		sheets.append({"rect": LevelData._rect(s.get("rect")), "material": str(s.get("material", "lead"))})
	sources.clear()
	for s in world_def.get("sources", []):
		var dir := LevelData._vec(s.get("direction"), Vector2(0, -1)).normalized()
		var src := {"pos": LevelData._vec(s.get("position")), "dir": dir, "kind": str(s.get("kind", "alpha")),
			"length": float(s.get("length", 30.0))}
		src.end = _ray_end(src)
		sources.append(src)
	time = 0.0
	hit = false


## Nuclei left in a lump now (a real number; the view rounds it).
func remaining(i: int) -> float:
	var l: Dictionary = lumps[i]
	return float(l.nuclei) * pow(0.5, time / float(l.half_life))


## The time at which a lump crumbles.
func crumble_time(i: int) -> float:
	var l: Dictionary = lumps[i]
	if float(l.gone_below) <= 0.0:
		return INF
	return float(l.half_life) * log(1.0 / float(l.gone_below)) / log(2.0)


func stops(material: String, kind: String) -> bool:
	return STOPS.get(material, []).has(kind)


## Where a ray ends: at the first sheet (or solid lump) in its way that
## stops it, otherwise after its length.
func _ray_end(src: Dictionary) -> Vector2:
	var from: Vector2 = src.pos
	var to: Vector2 = from + src.dir * float(src.length)
	var best := 1.0
	for s in sheets:
		if stops(str(s.material), str(src.kind)):
			best = minf(best, _segment_rect_hit(from, to, s.rect))
	return from + (to - from) * best


## Fraction (0..1) along from->to where the segment first enters `r`, or 1.
static func _segment_rect_hit(from: Vector2, to: Vector2, r: Rect2) -> float:
	var d := to - from
	var t0 := 0.0
	var t1 := 1.0
	for axis in 2:
		var p := from[axis]
		var dv := d[axis]
		var lo := r.position[axis]
		var hi := r.end[axis]
		if absf(dv) < 1e-9:
			if p < lo or p > hi:
				return 1.0
			continue
		var a := (lo - p) / dv
		var b := (hi - p) / dv
		if a > b:
			var tmp := a
			a = b
			b = tmp
		t0 = maxf(t0, a)
		t1 = minf(t1, b)
		if t0 > t1:
			return 1.0
	return t0


func resolve_constraints(kernel: SimKernel, dt: float) -> void:
	time += dt
	var bob := kernel.find_particle("bob")
	for i in lumps.size():
		var l: Dictionary = lumps[i]
		if not l.gone and time >= crumble_time(i) - 1e-9:
			l.gone = true
			last_crumble = i
			crumble_serial += 1
		if not l.gone:
			MechanicsModule._collide_rect(bob, l.rect, 0.1)
	for s in sheets:
		MechanicsModule._collide_rect(bob, s.rect, 0.2)
	hit = false
	for src in sources:
		var a: Vector2 = src.pos
		var b: Vector2 = src.end
		var q := Geometry2D.get_closest_point_to_segment(bob.position, a, b)
		if q.distance_to(bob.position) < RAY_REACH:
			hit = true
