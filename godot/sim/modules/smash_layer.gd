class_name SmashLayer
extends RefCounted
## Chapter "Smash!" (particle physics in a bubble chamber), run by EMModule
## after its magnetic step: the magnets bend charged tracks, which way tells
## the charge, how wide tells the momentum (docs/design/evolution-roadmap.md,
## design sheet bob-next-chapters/smash-teilchenphysik.png).
##
## Level keys (world), all optional:
##   launcher   {position, direction, speeds: [..], angles: [deg..], stop}:
##              Bob starts held in it. Stick left/right picks a stop (of the
##              speeds, or of the angles if given: then speeds[0] is the
##              speed); holding the stick down for LAUNCH_HOLD s fires.
##   vertices   [{position, radius, charge, split}]: where a neutral particle
##              decays (the tip of a V). A neutral Bob passing within radius
##              becomes `charge`, a partner with the other sign flies off;
##              both tracks open by `split` degrees.
##   converters [{rect, charge, split}]: a lead sheet. Bob as light (neutral)
##              hitting it turns into `charge`, a twin of the other sign
##              (pair production): one Bob becomes two.
##   antis      [{position, velocity, meet: "flash"|"pair", angle, kick}]:
##              anti-Bob drifting along. When Bob meets it both vanish:
##              "flash" sends two flashes of light back to back along `angle`
##              degrees; "pair" makes a + and a - whose momenta add up to
##              what came in (each gets half, plus/minus `kick` straight up).
##   catchers   [{rect, label}]: light up when a product or flash passes.
## With catchers, a level is won when every catcher is lit and Bob is in
## the goal (he waits there), or when every catcher is lit after Bob is gone.
## If every product is gone and a catcher is still dark, the level is lost.

const LAUNCH_HOLD := 0.3
const PICK_STICK := 0.5
const FLASH_SPEED := 14.0
const MEET := 0.7
const TRAIL_EVERY := 0.04
const TRAIL_MAX := 400

var launcher := {}
var holding := false
var stop := 0
var vertices: Array[Dictionary] = []
var converters: Array[Dictionary] = []
var antis: Array[Dictionary] = []
var catchers: Array[Dictionary] = []
## Each: {pos, vel, charge, flash: bool, alive: bool, start, v0 (velocity
## at birth), trail: PackedVector2Array}
var products: Array[Dictionary] = []
var bob_gone := false
var parked := false
var won := false
var failed := false
## The raw stick (the session sets it while Bob is held in the launcher).
var stick := Vector2.ZERO
## For the view and the sound: counts events; the last one's kind and place.
var event_serial := 0
var last_event := ""
var last_at := Vector2.ZERO

var _pick_ready := true
var _hold := 0.0
var _trail_clock := 0.0


func setup(world_def: Dictionary, bob: Particle) -> void:
	launcher = {}
	var l: Dictionary = world_def.get("launcher", {})
	if not l.is_empty():
		launcher = {"pos": LevelData._vec(l.get("position"), bob.position),
			"dir": LevelData._vec(l.get("direction"), Vector2.RIGHT).normalized(),
			"speeds": l.get("speeds", [3.0]), "angles": l.get("angles", [])}
		stop = int(l.get("stop", 0))
	vertices.clear()
	for v in world_def.get("vertices", []):
		vertices.append({"pos": LevelData._vec(v.get("position")), "radius": float(v.get("radius", 0.6)),
			"charge": clampi(int(v.get("charge", 1)), -1, 1), "split": deg_to_rad(float(v.get("split", 25.0))),
			"used": false})
	converters.clear()
	for c in world_def.get("converters", []):
		converters.append({"rect": LevelData._rect(c.get("rect")), "charge": clampi(int(c.get("charge", -1)), -1, 1),
			"split": deg_to_rad(float(c.get("split", 20.0))), "used": false})
	antis.clear()
	for a in world_def.get("antis", []):
		antis.append({"pos": LevelData._vec(a.get("position")), "vel": LevelData._vec(a.get("velocity")),
			"meet": str(a.get("meet", "flash")), "axis": deg_to_rad(float(a.get("angle", 90.0))),
			"kick": float(a.get("kick", 3.0)), "alive": true})
	catchers.clear()
	for c in world_def.get("catchers", []):
		catchers.append({"rect": LevelData._rect(c.get("rect")), "label": str(c.get("label", "")), "lit": false})
	products.clear()
	holding = not launcher.is_empty()
	if holding:
		bob.position = launcher.pos
		bob.velocity = Vector2.ZERO
	bob_gone = false
	parked = false
	won = false
	failed = false
	stick = Vector2.ZERO
	_pick_ready = true
	_hold = 0.0
	_trail_clock = 0.0


func is_active() -> bool:
	return not (launcher.is_empty() and vertices.is_empty() and converters.is_empty() and antis.is_empty()
		and catchers.is_empty())


## Bob takes no push: held in the launcher, waiting in the goal, or gone.
func holds_bob() -> bool:
	return holding or parked or bob_gone


func catchers_done() -> bool:
	for c in catchers:
		if not c.lit:
			return false
	return true


func stop_count() -> int:
	var angles: Array = launcher.get("angles", [])
	return angles.size() if not angles.is_empty() else (launcher.get("speeds", [1.0]) as Array).size()


## 0..1 while the player holds down to fire.
func launch_progress() -> float:
	return clampf(_hold / LAUNCH_HOLD, 0.0, 1.0)


## Where a shot from stop `i` goes: the launch velocity.
func launch_velocity(i: int) -> Vector2:
	var speeds: Array = launcher.get("speeds", [3.0])
	var angles: Array = launcher.get("angles", [])
	if not angles.is_empty():
		return (launcher.dir as Vector2).rotated(deg_to_rad(float(angles[i]))) * float(speeds[0])
	return (launcher.dir as Vector2) * float(speeds[i])


func step(em: EMModule, world: WorldGeometry, bob: Particle, dt: float) -> void:
	if holding:
		_steer(bob, dt)
		if holding:
			bob.position = launcher.pos
			bob.velocity = Vector2.ZERO
		return
	if parked or bob_gone:
		bob.velocity = Vector2.ZERO
	if not bob_gone:
		_check_bob(em, bob)
	for a in antis:
		if a.alive:
			a.pos += a.vel * dt
	_trail_clock += dt
	var sample := _trail_clock >= TRAIL_EVERY
	if sample:
		_trail_clock = 0.0
	for p in products:
		if p.alive:
			_move_product(em, world, p, dt, sample)
	if catchers.is_empty():
		return
	if catchers_done() and bob_gone:
		won = true
	elif not products.is_empty() and not catchers_done():
		var any := false
		for p in products:
			any = any or p.alive
		failed = not any


func park(bob: Particle) -> void:
	parked = true
	bob.velocity = Vector2.ZERO


func _steer(bob: Particle, dt: float) -> void:
	var n := stop_count()
	if absf(stick.x) < PICK_STICK * 0.6:
		_pick_ready = true
	elif _pick_ready and absf(stick.x) >= PICK_STICK and absf(stick.x) > absf(stick.y):
		stop = clampi(stop + (1 if stick.x > 0.0 else -1), 0, n - 1)
		_pick_ready = false
	if stick.y <= -PICK_STICK and absf(stick.y) > absf(stick.x):
		_hold += dt
		if _hold >= LAUNCH_HOLD - 1e-6:
			fire(bob)
	else:
		_hold = 0.0


func fire(bob: Particle) -> void:
	holding = false
	_hold = 0.0
	bob.position = launcher.pos
	bob.velocity = launch_velocity(stop)
	_event("launch", bob.position)


func _check_bob(em: EMModule, bob: Particle) -> void:
	if em.bob_charge == 0:
		for v in vertices:
			if not v.used and bob.position.distance_to(v.pos) <= float(v.radius):
				v.used = true
				_split(em, bob, int(v.charge), float(v.split), "decay")
				return
		for c in converters:
			if not c.used and (c.rect as Rect2).has_point(bob.position):
				c.used = true
				_split(em, bob, int(c.charge), float(c.split), "pair")
				return
	for a in antis:
		if a.alive and bob.position.distance_to(a.pos) <= MEET:
			_meet(bob, a)
			return


## Bob becomes `charge`, a partner with the other sign leaves with him.
func _split(em: EMModule, bob: Particle, charge: int, split: float, kind: String) -> void:
	em.bob_charge = charge
	em.charge_serial += 1
	var v := bob.velocity
	bob.velocity = v.rotated(split * 0.5 * charge)
	_add(bob.position, v.rotated(-split * 0.5 * charge), -charge, false)
	_event(kind, bob.position)


func _meet(bob: Particle, a: Dictionary) -> void:
	a.alive = false
	bob_gone = true
	var at := (bob.position + (a.pos as Vector2)) * 0.5
	if a.meet == "pair":
		var half := (bob.velocity + (a.vel as Vector2)) * 0.5
		var kick := Vector2(0, float(a.kick))
		_add(at, half + kick, 1, false)
		_add(at, half - kick, -1, false)
		_event("collide", at)
	else:
		var d := Vector2.from_angle(float(a.axis))
		_add(at, d * FLASH_SPEED, 0, true)
		_add(at, -d * FLASH_SPEED, 0, true)
		_event("annihilate", at)
	bob.velocity = Vector2.ZERO


func _add(pos: Vector2, vel: Vector2, charge: int, flash: bool) -> void:
	products.append({"pos": pos, "vel": vel, "charge": charge, "flash": flash, "alive": true,
		"start": pos, "v0": vel, "trail": PackedVector2Array([pos])})


func _move_product(em: EMModule, world: WorldGeometry, p: Dictionary, dt: float, sample: bool) -> void:
	var b := em.b_field(p.pos)
	if int(p.charge) != 0 and b != 0.0:
		p.vel = (p.vel as Vector2).rotated(-float(p.charge) * b * dt)
	p.pos += p.vel * dt
	if sample:
		var tr: PackedVector2Array = p.trail
		tr.append(p.pos)
		if tr.size() > TRAIL_MAX:
			tr.remove_at(0)
		p.trail = tr
	for c in catchers:
		if not c.lit and (c.rect as Rect2).has_point(p.pos):
			c.lit = true
			_event("catch", p.pos)
	var dead: bool = not world.bounds.has_point(p.pos) or world.in_hazard(p.pos)
	for wall in world.walls:
		dead = dead or (wall.rect as Rect2).has_point(p.pos)
	if dead:
		p.alive = false


func _event(kind: String, at: Vector2) -> void:
	last_event = kind
	last_at = at
	event_serial += 1
