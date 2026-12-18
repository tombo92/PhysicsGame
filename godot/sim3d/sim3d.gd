class_name Sim3D
extends RefCounted
## The 3D kernel for the chapter "Another Direction" (docs/design/3d-entry.md
## step 3). Grown from the spike (spike3d/spike_sim.gd), but data-driven:
## one level file describes boxes, views, view gates, magnetic fields and a
## launcher. Fixed dt, no Godot physics: a stored input trace replays exactly.
##
## Axes: x right, y up, z towards the front camera ("away" is -z).
##
## Two ways Bob moves (rules.mode, the level decides, the player never switches):
##   "body"  Bob walks (free) and hops in the lane view. `pos` = his feet. He
##           stands on the floor or on the top of any box he lands on; a box
##           that overlaps his height (feet to head) is a wall.
##   "point" Bob is curled up into a charged ball (the corkscrew): he starts in
##           the launcher, sideways picks one of its speed stops, pulling down
##           for LAUNCH_HOLD s fires. In flight only fields act on him:
##           a magnetic field turns his velocity about B exactly (rotation, not
##           Euler), so speed is kept and the path is a helix.
##
## Level world block (all lengths in units, boxes are [x, y, z, w, h, d]):
##   bounds   box. Bob stays inside (x and z), the floor is its bottom.
##   boxes    [{box}]: solid.
##   bob      {position: [x, y, z]}
##   goal     {box}: Bob's centre (body: chest) inside wins.
##   views    [{name: "lane"|"floor"|"along"|"across", lane_z}]. View 0 first.
##            lane: stick x walks x, up hops, z held at lane_z.
##            floor: stick x walks x, stick up walks away (-z), no hop.
##   gates    [{center, radius, axis "x"|"y"|"z", to_view}]: walking (or
##            flying) through the hoop switches to that view, once.
##   fields   [{box, b: [bx, by, bz]}]: magnetic field inside the box.
##   pit_below  y: falling below it loses (bridges over a pit).
##   launcher {position, direction, speeds: [..], stop, side, charge}: point
##            mode start. Fires with speeds[stop] along `direction` plus
##            `side` across it (both world vectors).

const DT := 1.0 / 60.0
const RADIUS := 0.8
const HEIGHT := 2.4
const BALL_RADIUS := 0.4
const WALK_SPEED := 4.5
const WALK_ACCEL := 40.0
const GRAVITY := -22.0
const HOP_SPEED := 7.0
const HOP_STICK := 0.6
const STEP_UP := 0.05
const PICK_STICK := 0.5
const LAUNCH_HOLD := 0.3

enum State { PLAYING, WON, LOST }

var mode := "body"
var bounds := AABB()
var boxes: Array[AABB] = []
var goal := AABB()
var views: Array[Dictionary] = []
var gates: Array[Dictionary] = []
var fields: Array[Dictionary] = []
var launcher := {}
var pit_below := -INF

var view := 0
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var grounded := true
var state := State.PLAYING
var time := 0.0
var charge := 1.0
var in_launcher := false
var stop := 0
var facing := Vector2(1, 0)
var walked := 0.0
## Events for the view layer, set for one step.
var just_gated := -1
var just_hopped := false
var just_launched := false
var bumped := 0.0

var _pick_ready := true
var _hold := 0.0
var _start := Vector3.ZERO


static func _box(a: Variant) -> AABB:
	if a is Array and a.size() == 6:
		return AABB(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]))
	return AABB()


static func _v3(a: Variant, fallback := Vector3.ZERO) -> Vector3:
	if a is Array and a.size() == 3:
		return Vector3(a[0], a[1], a[2])
	return fallback


static func from_level(d: Dictionary) -> Sim3D:
	var s := Sim3D.new()
	s.load_level(d)
	return s


func load_level(d: Dictionary) -> void:
	var w: Dictionary = d.get("world", {})
	mode = str(d.get("rules", {}).get("mode", "body"))
	bounds = _box(w.get("bounds"))
	boxes.clear()
	for b in w.get("boxes", []):
		boxes.append(_box(b.get("box")))
	goal = _box(w.get("goal", {}).get("box"))
	views.clear()
	for v in w.get("views", [{"name": "lane"}]):
		views.append({"name": str(v.get("name", "lane")), "lane_z": float(v.get("lane_z", 0.0))})
	gates.clear()
	for g in w.get("gates", []):
		gates.append({"center": _v3(g.get("center")), "radius": float(g.get("radius", 1.5)),
			"axis": str(g.get("axis", "x")), "to_view": int(g.get("to_view", 1)), "used": false})
	fields.clear()
	for f in w.get("fields", []):
		fields.append({"box": _box(f.get("box")), "b": _v3(f.get("b"))})
	launcher = w.get("launcher", {})
	pit_below = float(w.get("pit_below", -INF))
	_start = _v3(w.get("bob", {}).get("position"))
	reset()


func reset() -> void:
	pos = _start
	vel = Vector3.ZERO
	view = 0
	grounded = mode == "body"
	state = State.PLAYING
	time = 0.0
	walked = 0.0
	for g in gates:
		g.used = false
	in_launcher = mode == "point" and not launcher.is_empty()
	if in_launcher:
		pos = _v3(launcher.get("position"), _start)
		stop = int(launcher.get("stop", 0))
		charge = float(launcher.get("charge", 1.0))
	_pick_ready = true
	_hold = 0.0


func view_name() -> String:
	return str(views[view].name) if view < views.size() else "lane"


## Walking direction in world space for a stick vector (y up) in this view.
func map_stick(stick: Vector2) -> Vector3:
	if view_name() == "floor":
		return Vector3(stick.x, 0.0, -stick.y)
	return Vector3(stick.x, 0.0, 0.0)


func step(stick: Vector2) -> void:
	just_gated = -1
	just_hopped = false
	just_launched = false
	bumped = 0.0
	if state != State.PLAYING:
		return
	var prev := pos
	if mode == "point":
		_step_point(stick)
	else:
		_step_body(stick)
	_check_gates(prev)
	if Vector2(vel.x, vel.z).length() > 0.3:
		facing = Vector2(vel.x, vel.z).normalized()
	walked += Vector2(pos.x - prev.x, pos.z - prev.z).length()
	time += DT
	if pos.y < pit_below:
		state = State.LOST
		return
	if goal.has_point(centre()):
		state = State.WON


## The point that has to reach the goal: his chest, or the ball.
func centre() -> Vector3:
	return pos + Vector3(0, 1.0, 0) if mode == "body" else pos


# ── Body mode ──────────────────────────────────────────────────────────

func _step_body(stick: Vector2) -> void:
	var target := map_stick(stick).limit_length(1.0) * WALK_SPEED
	var flat := Vector3(vel.x, 0, vel.z).move_toward(target, WALK_ACCEL * DT)
	vel.x = flat.x
	vel.z = flat.z
	if view_name() == "lane":
		vel.z = 0.0
		pos.z = float(views[view].lane_z)
	if stick.y > HOP_STICK and view_name() == "lane" and grounded:
		vel.y = HOP_SPEED
		grounded = false
		just_hopped = true
	vel.y += GRAVITY * DT
	var prev_y := pos.y
	pos += vel * DT
	_keep_inside()
	for b in boxes:
		_collide_box(b, prev_y)
	var support := _support_under(pos, prev_y)
	if pos.y <= support:
		pos.y = support
		if vel.y < 0.0:
			vel.y = 0.0
		grounded = true
	else:
		grounded = false


## Highest floor or box top under his feet that he was above last step.
func _support_under(p: Vector3, prev_y: float) -> float:
	var top := bounds.position.y
	for b in boxes:
		var t := b.end.y
		if t > top and prev_y >= t - STEP_UP and _footprint_hits(p, b, 0.0):
			top = t
	return top


func _footprint_hits(p: Vector3, b: AABB, grow: float) -> bool:
	var c := Vector2(p.x, p.z).clamp(Vector2(b.position.x, b.position.z), Vector2(b.end.x, b.end.z))
	return c.distance_to(Vector2(p.x, p.z)) < RADIUS * 0.5 + grow


## A box that overlaps his height is a wall: push his footprint out.
func _collide_box(b: AABB, prev_y: float) -> void:
	if prev_y >= b.end.y - STEP_UP or pos.y + HEIGHT <= b.position.y:
		return
	var lo := Vector2(b.position.x, b.position.z)
	var hi := Vector2(b.end.x, b.end.z)
	var p := Vector2(pos.x, pos.z)
	var closest := p.clamp(lo, hi)
	var d := p - closest
	var dist := d.length()
	if dist >= RADIUS:
		return
	var n: Vector2
	if dist > 1e-6:
		n = d / dist
	else:
		n = Vector2(-signf(vel.x), 0) if vel.x != 0.0 else Vector2.LEFT
	p = closest + n * RADIUS
	pos.x = p.x
	pos.z = p.y
	var v2 := Vector2(vel.x, vel.z)
	var vn := v2.dot(n)
	if vn < 0.0:
		v2 -= n * vn
		vel.x = v2.x
		vel.z = v2.y
		bumped = maxf(bumped, -vn)


func _keep_inside() -> void:
	var r := RADIUS if mode == "body" else BALL_RADIUS
	for i in [0, 2]:
		var lo: float = bounds.position[i] + r
		var hi: float = bounds.end[i] - r
		if pos[i] < lo or pos[i] > hi:
			pos[i] = clampf(pos[i], lo, hi)
			bumped = maxf(bumped, absf(vel[i]))
			vel[i] = 0.0


# ── Point mode (the corkscrew) ─────────────────────────────────────────

func _step_point(stick: Vector2) -> void:
	if in_launcher:
		_steer_launcher(stick)
		return
	var b := field_at(pos)
	var bl := b.length()
	if bl > 1e-6:
		# dv/dt = q v x B: turn v about B by -q|B| dt (mass 1), exactly.
		vel = vel.rotated(b / bl, -charge * bl * DT)
	pos += vel * DT
	if not bounds.grow(0.01).has_point(pos):
		state = State.LOST
	for box in boxes:
		if box.grow(BALL_RADIUS).has_point(pos):
			state = State.LOST


func field_at(p: Vector3) -> Vector3:
	var b := Vector3.ZERO
	for f in fields:
		if (f.box as AABB).has_point(p):
			b += f.b
	return b


func _steer_launcher(stick: Vector2) -> void:
	var speeds: Array = launcher.get("speeds", [1.0])
	if absf(stick.x) < PICK_STICK * 0.6:
		_pick_ready = true
	elif _pick_ready and absf(stick.x) >= PICK_STICK and absf(stick.x) > absf(stick.y):
		stop = clampi(stop + (1 if stick.x > 0.0 else -1), 0, speeds.size() - 1)
		_pick_ready = false
	if stick.y <= -PICK_STICK and absf(stick.y) > absf(stick.x):
		_hold += DT
		if _hold >= LAUNCH_HOLD - 1e-6:
			fire()
	else:
		_hold = 0.0


## Leave the launcher with the chosen stop's speed along its direction.
func fire() -> void:
	var speeds: Array = launcher.get("speeds", [1.0])
	var dir := _v3(launcher.get("direction"), Vector3.FORWARD).normalized()
	vel = dir * float(speeds[stop]) + _v3(launcher.get("side"))
	in_launcher = false
	just_launched = true
	_hold = 0.0


## 0..1 while the player pulls down to fire.
func launch_progress() -> float:
	return clampf(_hold / LAUNCH_HOLD, 0.0, 1.0)


# ── Gates ──────────────────────────────────────────────────────────────

func _check_gates(prev: Vector3) -> void:
	var c0 := prev + (centre() - pos)
	var c1 := centre()
	for i in gates.size():
		var g: Dictionary = gates[i]
		if g.used:
			continue
		var ax := {"x": 0, "y": 1, "z": 2}.get(g.axis, 0) as int
		var plane: float = g.center[ax]
		var a: float = c0[ax] - plane
		var b: float = c1[ax] - plane
		if a * b > 0.0 or a == b:
			continue
		var hit := c0.lerp(c1, a / (a - b))
		var off: Vector3 = hit - g.center
		off[ax] = 0.0
		if off.length() <= float(g.radius):
			g.used = true
			view = clampi(int(g.to_view), 0, views.size() - 1)
			just_gated = i
			vel = Vector3(vel.x, vel.y, vel.z)  # kept: the motion turns into the new plane


## Replay a trace of {stick: [x, y], duration} segments, then let it run.
func run(segments: Array, coast := 10.0) -> State:
	for seg in segments:
		var p: Array = seg.get("stick", [0, 0])
		var stick := Vector2(float(p[0]), float(p[1]))
		for i in int(round(float(seg.get("duration", 0.0)) / DT)):
			if state != State.PLAYING:
				return state
			step(stick)
	for i in int(coast / DT):
		if state != State.PLAYING:
			break
		step(Vector2.ZERO)
	return state
