class_name OpticsModule
extends DomainModule
## Ray optics (chapter 7), a layer above mechanics.
##
## World objects (all from level JSON, see docs/levels.md):
##   sockets    lamps Bob sits in. Walking into one seats him (no fuel
##              used while seated) and lights it. The stick then aims the
##              beam instead of pushing Bob: directions snap to 15 degrees
##              and stay inside the half circle the lamp faces, and the beam
##              stays where it was aimed when the thumb lifts, also after
##              Bob leaves. Pulling back (against `facing`) for EXIT_HOLD s
##              hops him out. Aiming can never point backwards, so aiming
##              and leaving cannot be mixed up. `white: true` lamps shine
##              white light (all colours); the others Bob's amber.
##   mirrors    two-sided flat mirrors. A mirror with a `pedestal` turns
##              one detent (`step` degrees) each time Bob bumps the
##              pedestal: clockwise from the left, the other way from the
##              right, round and round over `steps` detents.
##   glass      polygons with a refractive index `n`; light bends at every
##              surface (Snell), and inside glass past the critical angle a
##              surface is a mirror (total internal reflection). With
##              `dispersion` > 0, white light splits into red, green and
##              blue, which bend by n - d, n and n + d.
##   receivers  sleeping lamps that wake while a beam of their colour hits
##              them ("" = any colour; white light holds every colour).
##   doors      solid and opaque while closed; open while all the
##              receivers in `needs` are lit.
##   bridges    platforms of light: solid while all `needs` are lit.
##
## Walls, closed doors and pedestals block light; bridges and Bob do not.
## The beam is traced again only when something it depends on changes, so
## runs stay cheap and exactly repeatable.

const AIM_SNAP := PI / 12.0  # 15 degrees
## Below this stick length a seated Bob keeps the current aim.
const AIM_DEADZONE := 0.35
## A push this far against the lamp's facing (cosine) counts as "pull back".
const EXIT_PUSH := 0.6
## Only pushes at least this far along the facing (cosine) aim; between
## this and "pull back" the stick does nothing, so a sloppy exit drag
## cannot flip the beam on the way out.
const AIM_MIN := 0.1
## After hopping out the stick is ignored this long: the thumb is usually
## still pulling back and would push Bob into the floor (and burn juice).
const HOP_MUTE := 0.25
const EXIT_HOLD := 0.3
const CAPTURE_RADIUS := 0.6
## After hopping out, a lamp only takes Bob back once he was this far away.
const RECAPTURE_DISTANCE := 1.5
const MAX_SEGMENTS := 48
const MAX_BOUNCES := 16
const BEAM_LENGTH := 80.0
const EPS := 1e-4
## Colours a beam can have. White splits into the last three in a prism.
const COLOURS := ["amber", "white", "red", "green", "blue"]
const SPECTRUM := ["red", "green", "blue"]
## The Glow ability: how long Bob shines (s) and how far it reaches (m).
const GLOW_TIME := 2.0
const GLOW_RADIUS := 3.0

var sockets: Array[Dictionary] = []
var mirrors: Array[Dictionary] = []
var glass: Array[Dictionary] = []
var receivers: Array[Dictionary] = []
var doors: Array[Dictionary] = []
var bridges: Array[Dictionary] = []
## The traced light: each entry {a: Vector2, b: Vector2, colour: String}.
var beams: Array[Dictionary] = []
## Index of the lamp Bob sits in, or -1.
var bob_socket := -1
## Counters the view and the sound read to notice events between frames.
var enter_serial := 0
var release_serial := 0
var aim_serial := 0
var bump_serial := 0
var lit_serial := 0
## Index of the receiver that woke up last (for the chime's pitch).
var last_lit := -1
## 0..1 while Bob pulls back to leave a lamp.
var exit_progress := 0.0
## Seconds left in which the session ignores the stick (see HOP_MUTE).
var mute_left := 0.0
## The Glow ability: seconds Bob still shines (0 = dark). While he shines,
## sleeping lamps within GLOW_RADIUS of him that take amber light wake.
var glow_left := 0.0
var _glow_at := Vector2.INF

var _push_force := 4.0
var _hold := 0.0
var _cooldown := -1
var _bounds := Rect2()
var _walls: Array[Rect2] = []
var _dirty := true


func _init() -> void:
	id = "optics"


func configure(rules: Dictionary) -> void:
	_push_force = float(rules.get("push_force", 4.0))


## Build the runtime state from the level's world block. Called by the
## session after the stack is built, with Bob already placed.
func setup(world_def: Dictionary, world: WorldGeometry, bob: Particle) -> void:
	_bounds = world.bounds
	_walls.clear()
	for w in world.walls:
		_walls.append(w.rect)
	sockets.clear()
	for s in world_def.get("sockets", []):
		var facing := LevelData._vec(s.get("facing"), Vector2(0, 1)).normalized()  # y up
		sockets.append({
			"pos": LevelData._vec(s.get("position")),
			"facing": facing,
			"aim": _clamp_aim(deg_to_rad(float(s.get("aim", rad_to_deg(facing.angle())))), facing),
			"lit": bool(s.get("lit", false)),
			"white": bool(s.get("white", false)),
			"launch": float(s.get("launch", 3.0)),
		})
	mirrors.clear()
	for m in world_def.get("mirrors", []):
		var mirror := {
			"center": LevelData._vec(m.get("center")),
			"length": maxf(0.2, float(m.get("length", 2.0))),
			"base": deg_to_rad(float(m.get("angle", 0.0))),
			"step": deg_to_rad(float(m.get("step", 7.5))),
			"steps": maxi(1, int(m.get("steps", 1))),
			"k": int(m.get("detent", 0)),
			"touching": false,
		}
		if m.has("pedestal"):
			mirror.pedestal = LevelData._rect(m.get("pedestal"))
		mirrors.append(mirror)
	glass.clear()
	for g in world_def.get("glass", []):
		var pts := PackedVector2Array()
		for p in g.get("points", []):
			pts.append(LevelData._vec(p))
		glass.append({
			"points": pts,
			"n": maxf(1.0, float(g.get("n", 1.5))),
			"dispersion": maxf(0.0, float(g.get("dispersion", 0.0))),
			"ccw": _signed_area(pts) > 0.0,
			"label": str(g.get("label", "")),
		})
	receivers.clear()
	for r in world_def.get("receivers", []):
		receivers.append({
			"pos": LevelData._vec(r.get("position")),
			"radius": maxf(0.3, float(r.get("radius", 0.75))),
			"colour": str(r.get("colour", "")),
			"glyph": str(r.get("glyph", "circle")),
			"lit": false,
		})
	doors.clear()
	for d in world_def.get("doors", []):
		doors.append({"rect": LevelData._rect(d.get("rect")), "needs": _ints(d.get("needs", [])), "open": false})
	bridges.clear()
	for b in world_def.get("bridges", []):
		bridges.append({"rect": LevelData._rect(b.get("rect")), "needs": _ints(b.get("needs", [])), "solid": false})
	bob_socket = -1
	var start := int(world_def.get("bob", {}).get("socket", -1))
	if start >= 0 and start < sockets.size():
		_seat(bob, start)
	_hold = 0.0
	exit_progress = 0.0
	_cooldown = -1
	glow_left = 0.0
	_glow_at = Vector2.INF
	_dirty = true
	_update_light()


func is_holding_bob() -> bool:
	return bob_socket >= 0


## Whatever the light was for (a door or bridge) is done: time to hop out.
func job_done() -> bool:
	for d in doors:
		if d.open:
			return true
	for b in bridges:
		if b.solid:
			return true
	return false


func mirror_angle(i: int) -> float:
	var m: Dictionary = mirrors[i]
	return float(m.base) - float(m.step) * float(posmod(int(m.k), int(m.steps)))


## The two ends of mirror i.
func mirror_ends(i: int) -> Array[Vector2]:
	var m: Dictionary = mirrors[i]
	var half := Vector2.from_angle(mirror_angle(i)) * float(m.length) * 0.5
	return [m.center - half, m.center + half]


## Snap an aim to 15 degrees and keep it inside the half circle the lamp faces.
static func _clamp_aim(angle: float, facing: Vector2) -> float:
	var f := facing.angle()
	var rel := clampf(wrapf(angle - f, -PI, PI), -PI * 0.5, PI * 0.5)
	return f + roundf(rel / AIM_SNAP) * AIM_SNAP


func accumulate_forces(_kernel: SimKernel, _dt: float) -> void:
	pass


func resolve_constraints(kernel: SimKernel, dt: float) -> void:
	var bob := kernel.find_particle("bob")
	var push := bob.thrust / _push_force if _push_force > 0.0 else Vector2.ZERO
	mute_left = maxf(0.0, mute_left - dt)
	if glow_left > 0.0:
		glow_left = maxf(0.0, glow_left - dt)
		_glow_at = bob.position if glow_left > 0.0 else Vector2.INF
		_dirty = true
	if bob_socket >= 0:
		_steer(bob, push, dt)
	else:
		for d in doors:
			if not d.open:
				MechanicsModule._collide_rect(bob, d.rect, 0.3)
		for b in bridges:
			if b.solid:
				MechanicsModule._collide_rect(bob, b.rect, 0.2)
		for i in mirrors.size():
			_bump(bob, i)
		_maybe_seat(bob)
	if _dirty:
		_update_light()


## Bob is seated: the stick aims, pulling back leaves.
func _steer(bob: Particle, push: Vector2, dt: float) -> void:
	var s: Dictionary = sockets[bob_socket]
	bob.position = s.pos
	bob.velocity = Vector2.ZERO
	bob.acceleration = Vector2.ZERO
	if push.length() < AIM_DEADZONE:
		_hold = 0.0
	elif push.normalized().dot(s.facing) <= -EXIT_PUSH:
		_hold += dt
		if _hold >= EXIT_HOLD - 1e-6:
			bob.velocity = Vector2(0.0, float(s.launch))
			_cooldown = bob_socket
			bob_socket = -1
			_hold = 0.0
			mute_left = HOP_MUTE
			release_serial += 1
	elif push.normalized().dot(s.facing) < AIM_MIN:
		_hold = 0.0
	else:
		_hold = 0.0
		var aim := _clamp_aim(push.angle(), s.facing)
		if not is_equal_approx(aim, float(s.aim)):
			s.aim = aim
			aim_serial += 1
			_dirty = true
	exit_progress = clampf(_hold / EXIT_HOLD, 0.0, 1.0)


func _maybe_seat(bob: Particle) -> void:
	if _cooldown >= 0 and bob.position.distance_to(sockets[_cooldown].pos) > RECAPTURE_DISTANCE:
		_cooldown = -1
	for i in sockets.size():
		if i != _cooldown and bob.position.distance_to(sockets[i].pos) < CAPTURE_RADIUS:
			_seat(bob, i)
			return


func _seat(bob: Particle, i: int) -> void:
	bob_socket = i
	bob.position = sockets[i].pos
	bob.velocity = Vector2.ZERO
	if not sockets[i].lit:
		sockets[i].lit = true
		_dirty = true
	enter_serial += 1


## A pedestal turns its mirror one detent per bump.
func _bump(bob: Particle, i: int) -> void:
	var m: Dictionary = mirrors[i]
	if not m.has("pedestal"):
		return
	var r: Rect2 = m.pedestal
	# A dead stop, no rebound: one push into the stand is one notch.
	MechanicsModule._collide_rect(bob, r, 0.0)
	var touching := r.grow(bob.radius + 0.06).has_point(bob.position)
	if touching and not m.touching:
		m.k = posmod(int(m.k) + (1 if bob.position.x < r.get_center().x else -1), int(m.steps))
		bump_serial += 1
		_dirty = true
	elif not touching and r.grow(bob.radius + 0.16).has_point(bob.position):
		touching = bool(m.touching)  # hysteresis: no double bumps while resting against it
	m.touching = touching


# ── Light ───────────────────────────────────────────────────────────────

## Trace the beams, wake receivers, open doors. Doors that open change the
## light again, so repeat until nothing changes (a few rounds at most).
func _update_light() -> void:
	_dirty = false
	for _pass in 4:
		_trace()
		var changed := false
		for d in doors:
			var open := _all_lit(d.needs)
			if open != d.open:
				d.open = open
				changed = true
		for b in bridges:
			b.solid = _all_lit(b.needs)
		if not changed:
			break


func _all_lit(needs: Array) -> bool:
	if needs.is_empty():
		return false
	for i in needs:
		if i < 0 or i >= receivers.size() or not receivers[i].lit:
			return false
	return true


func _trace() -> void:
	beams.clear()
	var hit := []
	hit.resize(receivers.size())
	hit.fill(false)
	var edges := _edges()
	var stack: Array[Dictionary] = []
	for s in sockets:
		if s.lit:
			stack.append({"o": s.pos, "d": Vector2.from_angle(s.aim), "c": "white" if s.white else "amber", "n": 0})
	while not stack.is_empty() and beams.size() < MAX_SEGMENTS:
		var ray: Dictionary = stack.pop_back()
		var o: Vector2 = ray.o
		var d: Vector2 = ray.d
		var best := BEAM_LENGTH
		var best_edge := {}
		for e in edges:
			var t := _ray_segment(o, d, e.a, e.b)
			if t > EPS and t < best:
				best = t
				best_edge = e
		var best_rx := -1
		for i in receivers.size():
			var t := _ray_circle(o, d, receivers[i].pos, receivers[i].radius)
			if t > EPS and t < best:
				best = t
				best_rx = i
		var p := o + d * best
		beams.append({"a": o, "b": p, "colour": ray.c})
		if best_rx >= 0:
			if _colour_matches(receivers[best_rx].colour, ray.c):
				hit[best_rx] = true
			continue
		if best_edge.is_empty() or best_edge.kind == "opaque" or int(ray.n) >= MAX_BOUNCES:
			continue
		var n: Vector2 = best_edge.normal
		if best_edge.kind == "mirror":
			var r := d - 2.0 * d.dot(n) * n
			stack.append({"o": p + r * EPS, "d": r, "c": ray.c, "n": ray.n + 1})
			continue
		# Glass: split white light, then bend each colour.
		var g: Dictionary = glass[best_edge.glass]
		var colours: Array = [ray.c]
		if ray.c == "white" and float(g.dispersion) > 0.0:
			colours = SPECTRUM
		for c in colours:
			var out := refract(d, n, _index(g, c))
			stack.append({"o": p + out * EPS, "d": out, "c": c, "n": ray.n + 1})
	for i in receivers.size():
		if _glow_at.is_finite() and _glow_reaches(i, _glow_at):
			hit[i] = true
		var was: bool = receivers[i].lit
		receivers[i].lit = hit[i]
		if hit[i] and not was:
			lit_serial += 1
			last_lit = i


## The Glow ability: Bob shines for GLOW_TIME. Returns whether there was
## anything to shine on (a sleeping amber-friendly lamp in reach).
func glow(at: Vector2) -> bool:
	if sleeping_near(at) < 0:
		return false
	glow_left = GLOW_TIME
	_glow_at = at
	_dirty = true
	_update_light()
	return true


## A sleeping receiver that Bob's glow would wake from `at`, or -1.
func sleeping_near(at: Vector2) -> int:
	for i in receivers.size():
		if not receivers[i].lit and _glow_reaches(i, at):
			return i
	return -1


func _glow_reaches(i: int, at: Vector2) -> bool:
	var r: Dictionary = receivers[i]
	return _colour_matches(r.colour, "amber") and at.distance_to(r.pos) <= GLOW_RADIUS + float(r.radius)


## Direction of a ray with direction d after meeting a glass surface whose
## outward normal is n, glass index `index` (air = 1). Returns the bent ray,
## or the reflected one past the critical angle.
static func refract(d: Vector2, n_out: Vector2, index: float) -> Vector2:
	var entering := d.dot(n_out) < 0.0
	var nn := n_out if entering else -n_out  # points back towards the incoming ray
	var eta := (1.0 / index) if entering else index
	var cos_i := -d.dot(nn)
	var k := 1.0 - eta * eta * (1.0 - cos_i * cos_i)
	if k < 0.0:
		return d + 2.0 * cos_i * nn
	return (eta * d + (eta * cos_i - sqrt(k)) * nn).normalized()


static func _index(g: Dictionary, colour: String) -> float:
	var n: float = g.n
	match colour:
		"red":
			return n - float(g.dispersion)
		"blue":
			return n + float(g.dispersion)
	return n


static func _colour_matches(want: String, beam: String) -> bool:
	return want == "" or want == beam or beam == "white"


## Every surface light can meet: {a, b, normal, kind, glass}.
func _edges() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rects: Array[Rect2] = [_bounds]
	rects.append_array(_walls)
	for d in doors:
		if not d.open:
			rects.append(d.rect)
	for m in mirrors:
		if m.has("pedestal"):
			rects.append(m.pedestal)
	for r in rects:
		var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for k in 4:
			out.append({"a": c[k], "b": c[(k + 1) % 4], "normal": Vector2.ZERO, "kind": "opaque", "glass": -1})
	for i in mirrors.size():
		var ends := mirror_ends(i)
		var dir := (ends[1] - ends[0]).normalized()
		out.append({"a": ends[0], "b": ends[1], "normal": Vector2(-dir.y, dir.x), "kind": "mirror", "glass": -1})
	for gi in glass.size():
		var pts: PackedVector2Array = glass[gi].points
		for k in pts.size():
			var a := pts[k]
			var b := pts[(k + 1) % pts.size()]
			var e := (b - a).normalized()
			var n := Vector2(e.y, -e.x)
			if not glass[gi].ccw:
				n = -n
			out.append({"a": a, "b": b, "normal": n, "kind": "glass", "glass": gi})
	return out


## Distance along the ray (o, d) to the segment a-b, or INF.
static func _ray_segment(o: Vector2, d: Vector2, a: Vector2, b: Vector2) -> float:
	var e := b - a
	var den := d.cross(e)
	if absf(den) < 1e-9:
		return INF
	var ao := a - o
	var t := ao.cross(e) / den
	var u := ao.cross(d) / den
	if t < 0.0 or u < -1e-6 or u > 1.0 + 1e-6:
		return INF
	return t


static func _ray_circle(o: Vector2, d: Vector2, c: Vector2, r: float) -> float:
	var oc := o - c
	var b := oc.dot(d)
	var q := oc.length_squared() - r * r
	var disc := b * b - q
	if disc < 0.0:
		return INF
	var t := -b - sqrt(disc)
	return t if t > 0.0 else INF


static func _signed_area(pts: PackedVector2Array) -> float:
	var a := 0.0
	for k in pts.size():
		a += pts[k].cross(pts[(k + 1) % pts.size()])
	return a * 0.5


static func _ints(v: Variant) -> Array[int]:
	var out: Array[int] = []
	if v is Array:
		for x in v:
			out.append(int(x))
	return out
