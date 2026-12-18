class_name RelativityModule
extends DomainModule
## Speed Limit (relativity, 1+1 spacetime), a layer above mechanics.
##
## Light is slow in Bob's world (world.light_speed, default C = 8 m/s), so
## the effects are big. Pushing changes Bob's proper velocity u = gamma v
## (Newton for u), so his speed creeps towards c and never reaches it.
## Bob carries his own clock: tau grows by dt / gamma. The par star counts
## tau (LevelSession.par_clock).
##
##   speed_doors   {rect, need}: solid unless Bob moves at >= need * c.
##   clock_doors   {rect, open_for, clock}: open until `open_for` seconds
##                 have passed on "bob" (his clock) or "world".
##   carried_ice   {melt}: Bob carries ice that melts after `melt` s of his
##                 own time; melted before the goal = lost ("melted").
##   barns         {from, to}: two shutters on the track at x = from, to.
##                 They flash shut once, when Bob's centre passes the
##                 middle. Bob (rest length 2 * bob.radius) fits only if
##                 his contracted length L / gamma is under to - from;
##                 otherwise a shutter hits him ("hazard").
##   colour_doors  {rect, lamp, sees, need}: a lamp at x = lamp; the door
##                 opens while the lamp looks "blue" (Bob moves towards it)
##                 or "red" (away from it) at beta >= need.
##   friend        {velocity}: the goal drifts at this velocity (the
##                 friend Bob has to meet in spacetime).
##   now_doors     {rect, flashes, at, need}: two lamps at the x values in
##                 `flashes` flash at world time `at`. In Bob's frame the
##                 right one comes first if he moves right; the door opens
##                 for good if at that moment beta >= need.
## The world-line history (x, world t, tau) is kept for the spacetime view.

const C := 8.0
## Bob never gets closer to c than this (keeps gamma finite).
const MAX_BETA := 0.995
const HISTORY_EVERY := 0.05

var c := C
## Bob's own time.
var tau := 0.0
var time := 0.0
var u := Vector2.ZERO  # proper velocity (gamma * v)
## Each: {rect: Rect2, need: float, open: bool}
var speed_doors: Array[Dictionary] = []
## Each: {rect: Rect2, open_for: float, clock: String, open: bool}
var clock_doors: Array[Dictionary] = []
var ice_melt := -1.0
var melted := false
## Each: {from: float, to: float, fired: bool, fit: bool}
var barns: Array[Dictionary] = []
## Each: {rect: Rect2, lamp: float, sees: String, need: float, open: bool}
var colour_doors: Array[Dictionary] = []
var friend_velocity := Vector2.ZERO
## Where the friend (the goal) started, for the spacetime picture.
var friend_x0 := 0.0
## Each: {rect: Rect2, flashes: Array, at: float, need: float, open: bool, fired: bool, beta: float}
var now_doors: Array[Dictionary] = []
## Bob's rest length along the track (m).
var rest_length := 0.3
## [Vector3(x, world t, tau)], one sample every HISTORY_EVERY s.
var history: Array[Vector3] = []
## Set when a shutter hit Bob this step (the session loses with "hazard").
var hit := false
var event_serial := 0
var last_event := ""

var _sample_left := 0.0
var _prev_x := 0.0
var _world: WorldGeometry


func _init() -> void:
	id = "relativity"


func setup(world_def: Dictionary, world: WorldGeometry, bob: Particle) -> void:
	_world = world
	c = maxf(1.0, float(world_def.get("light_speed", C)))
	speed_doors.clear()
	for d in world_def.get("speed_doors", []):
		speed_doors.append({"rect": LevelData._rect(d.get("rect")), "need": float(d.get("need", 0.9)), "open": false})
	clock_doors.clear()
	for d in world_def.get("clock_doors", []):
		clock_doors.append({"rect": LevelData._rect(d.get("rect")), "open_for": float(d.get("open_for", 3.0)),
			"clock": str(d.get("clock", "bob")), "open": true})
	var ice: Variant = world_def.get("carried_ice")
	ice_melt = float(ice.get("melt", 3.0)) if ice is Dictionary else -1.0
	melted = false
	barns.clear()
	for b in world_def.get("barns", []):
		barns.append({"from": float(b.get("from", 0.0)), "to": float(b.get("to", 1.0)), "fired": false, "fit": false,
			"at": -9.0})
	colour_doors.clear()
	for d in world_def.get("colour_doors", []):
		colour_doors.append({"rect": LevelData._rect(d.get("rect")), "lamp": float(d.get("lamp", 0.0)),
			"sees": str(d.get("sees", "blue")), "need": float(d.get("need", 0.5)), "open": false})
	var friend: Variant = world_def.get("friend")
	friend_velocity = LevelData._vec(friend.get("velocity")) if friend is Dictionary else Vector2.ZERO
	friend_x0 = world.goal.get_center().x
	now_doors.clear()
	for d in world_def.get("now_doors", []):
		now_doors.append({"rect": LevelData._rect(d.get("rect")), "flashes": d.get("flashes", [0.0, 1.0]),
			"at": float(d.get("at", 1.0)), "need": float(d.get("need", 0.5)), "open": false, "fired": false,
			"beta": 0.0})
	var bob_def: Dictionary = world_def.get("bob", {})
	rest_length = 2.0 * float(bob_def.get("radius", bob.radius))
	bob.velocity = bob.velocity.limit_length(c * MAX_BETA)
	u = bob.velocity * gamma_of(bob.velocity.length())
	tau = 0.0
	time = 0.0
	hit = false
	history.clear()
	history.append(Vector3(bob.position.x, 0.0, 0.0))
	_sample_left = HISTORY_EVERY
	_prev_x = bob.position.x


func gamma_of(speed: float) -> float:
	var b := clampf(speed / c, 0.0, MAX_BETA)
	return 1.0 / sqrt(1.0 - b * b)


func beta(bob: Particle) -> float:
	return bob.velocity.length() / c


## How much the lamp at x shifts in colour for Bob: > 1 bluer, < 1 redder.
func doppler(bob: Particle, lamp_x: float) -> float:
	var towards := signf(lamp_x - bob.position.x)
	var b := clampf(bob.velocity.x * towards / c, -MAX_BETA, MAX_BETA)
	return sqrt((1.0 + b) / (1.0 - b))


## Bob's contracted length now.
func length_now(bob: Particle) -> float:
	return rest_length / gamma_of(bob.velocity.length())


## Mechanics has moved Bob with Newton; redo the step for proper velocity:
## the push changes u, and v = u / sqrt(1 + u^2 / c^2) stays under c.
func integrate(kernel: SimKernel, dt: float) -> void:
	var bob := kernel.find_particle("bob")
	var start := bob.position - bob.velocity * dt
	u += bob.acceleration * dt
	if kernel.world.dimensions == 1:
		u.y = 0.0
	var v := u / sqrt(1.0 + u.length_squared() / (c * c))
	bob.velocity = v.limit_length(c * MAX_BETA)
	bob.position = start + bob.velocity * dt


func resolve_constraints(kernel: SimKernel, dt: float) -> void:
	var bob := kernel.find_particle("bob")
	time += dt
	var g := gamma_of(bob.velocity.length())
	tau += dt / g
	var b := bob.velocity.length() / c
	for d in speed_doors:
		d.open = b >= float(d.need) - 1e-6
		if not d.open:
			MechanicsModule._collide_rect(bob, d.rect, 0.2)
	for d in clock_doors:
		var t := tau if d.clock == "bob" else time
		var was: bool = d.open
		d.open = t < float(d.open_for)
		if was and not d.open:
			_event("door")
		if not d.open:
			MechanicsModule._collide_rect(bob, d.rect, 0.2)
	for d in colour_doors:
		var shift := doppler(bob, float(d.lamp))
		var want := 1.0 / sqrt((1.0 - float(d.need)) / (1.0 + float(d.need)))
		d.open = shift >= want - 1e-6 if d.sees == "blue" else shift <= 1.0 / want + 1e-6
		if not d.open:
			MechanicsModule._collide_rect(bob, d.rect, 0.2)
	hit = false
	for bn in barns:
		var mid := (float(bn.from) + float(bn.to)) * 0.5
		if not bn.fired and (_prev_x - mid) * (bob.position.x - mid) <= 0.0 and _prev_x != bob.position.x:
			bn.fired = true
			bn.at = time
			bn.fit = length_now(bob) <= float(bn.to) - float(bn.from)
			_event("flash")
			hit = not bn.fit
	for d in now_doors:
		if not d.fired and time >= float(d.at):
			d.fired = true
			d.beta = bob.velocity.x / c
			d.open = d.beta >= float(d.need)
			_event("flash")
		if not d.open:
			MechanicsModule._collide_rect(bob, d.rect, 0.2)
	if ice_melt > 0.0 and not melted and tau >= ice_melt:
		melted = true
		_event("melt")
	if friend_velocity != Vector2.ZERO and _world != null:
		_world.goal.position += friend_velocity * dt
	# Bounces change v; keep u in step with what Bob really does.
	bob.velocity = bob.velocity.limit_length(c * MAX_BETA)
	u = bob.velocity * gamma_of(bob.velocity.length())
	_prev_x = bob.position.x
	_sample_left -= dt
	if _sample_left <= 0.0:
		_sample_left += HISTORY_EVERY
		history.append(Vector3(bob.position.x, time, tau))


func _event(kind: String) -> void:
	last_event = kind
	event_serial += 1
