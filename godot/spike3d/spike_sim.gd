extends RefCounted
## 3D spike (docs/design/3d-entry.md §7 step 1): a tiny deterministic sim
## for the greybox level deep_01 "Sideways Into Depth". Throwaway on
## purpose: it answers "does the control work and is 3D fast enough on
## phones?", not "how does the real 3D kernel look". No Godot physics, fixed
## dt, so a stored input trace replays exactly.
##
## In 3D Bob has a body and WALKS (Tom, 2026-12-17): he stands on the floor,
## the stick sets where he walks, he hops in the side-on lane view. He does
## not fly. Axes: x right, y up, z towards the front camera; `pos` is where
## his feet are.
##
## Lane view (FRONT): z is locked to his lane, so he walks only along x, like
## in the 2D chapters, and the stick up hops. Floor view: he walks anywhere
## on the floor, stick up = away (-z), the stick cannot lift him.

enum View { FRONT, FLOOR }

const DT := 1.0 / 60.0
## Walking circle on the floor: the size of the big head, so it never clips a wall.
const RADIUS := 0.8
## Head top above his feet, for the ring check and the camera.
const HEIGHT := 2.4
const WALK_SPEED := 4.5
const WALK_ACCEL := 40.0
const GRAVITY := -22.0
const HOP_SPEED := 7.0
const HOP_STICK := 0.6
## World box: x 0..16, y 0..7, z 0..9.
const WORLD := AABB(Vector3.ZERO, Vector3(16, 7, 9))
## A full-height wall across the lane; the far part of the floor is open.
const WALLS: Array[AABB] = [AABB(Vector3(8, 0, 3), Vector3(1, 7, 6))]
const GOAL := AABB(Vector3(12, 0, 0), Vector3(3.5, 3, 2.5))
const LANE_Z := 7.0
const START := Vector3(4.5, 0, LANE_Z)
## The view ring: a gate standing in the plane x = RING_X, behind Bob, so the
## first walk right is a wall bump and the way on is back through the gate.
const RING_X := 1.8
const RING_CENTER := Vector2(1.5, LANE_Z)  # (y, z)
const RING_RADIUS := 1.7

var pos := START
var vel := Vector3.ZERO
var view := View.FRONT
var won := false
var ring_used := false
var time := 0.0
## Unit direction he faces on the floor (x, z) and how far he has walked: the
## view animates the legs from this.
var facing := Vector2(1, 0)
var walked := 0.0
var grounded := true
## Set for one step when something happened (the view layer reacts).
var just_ringed := false
var just_bumped := 0.0
var just_landed := 0.0
var just_hopped := false


## Walking direction in world space for a stick vector (y up) in a view.
static func map_push(stick: Vector2, v: View) -> Vector3:
	if v == View.FLOOR:
		return Vector3(stick.x, 0.0, -stick.y)
	return Vector3(stick.x, 0.0, 0.0)


## Stick up hops in the lane view only.
static func wants_hop(stick: Vector2, v: View) -> bool:
	return v == View.FRONT and stick.y > HOP_STICK


func step(walk: Vector3, hop := false) -> void:
	just_ringed = false
	just_bumped = 0.0
	just_landed = 0.0
	just_hopped = false
	if won:
		walk = Vector3.ZERO
		hop = false
	var prev := pos
	var target := walk.limit_length(1.0) * WALK_SPEED
	var flat := Vector3(vel.x, 0, vel.z).move_toward(target, WALK_ACCEL * DT)
	vel.x = flat.x
	vel.z = flat.z
	if hop and grounded:
		vel.y = HOP_SPEED
		grounded = false
		just_hopped = true
	vel.y += GRAVITY * DT
	pos += vel * DT
	if pos.y <= 0.0:
		if not grounded and vel.y < -2.0:
			just_landed = -vel.y
		pos.y = 0.0
		vel.y = 0.0
		grounded = true
	_collide_world()
	for w in WALLS:
		_collide_box(w)
	if Vector2(vel.x, vel.z).length() > 0.3:
		facing = Vector2(vel.x, vel.z).normalized()
	walked += Vector2(pos.x - prev.x, pos.z - prev.z).length()
	_check_ring(prev)
	time += DT
	if GOAL.has_point(pos + Vector3(0, 0.5, 0)):
		won = true


func _check_ring(prev: Vector3) -> void:
	if ring_used or (prev.x - RING_X) * (pos.x - RING_X) > 0.0 or prev.x == pos.x:
		return
	var t := (RING_X - prev.x) / (pos.x - prev.x)
	var hit := prev.lerp(pos, t)
	# His chest has to pass through the hoop.
	if Vector2(hit.y + 1.0, hit.z).distance_to(RING_CENTER) <= RING_RADIUS - 0.5:
		ring_used = true
		just_ringed = true
		view = View.FLOOR


func _collide_world() -> void:
	var lo := Vector2(WORLD.position.x, WORLD.position.z) + Vector2.ONE * RADIUS
	var hi := Vector2(WORLD.end.x, WORLD.end.z) - Vector2.ONE * RADIUS
	if pos.x < lo.x or pos.x > hi.x:
		pos.x = clampf(pos.x, lo.x, hi.x)
		_stop_axis(0)
	if pos.z < lo.y or pos.z > hi.y:
		pos.z = clampf(pos.z, lo.y, hi.y)
		_stop_axis(2)


func _stop_axis(i: int) -> void:
	just_bumped = maxf(just_bumped, absf(vel[i]))
	vel[i] = 0.0


## Circle (his feet) against the wall's footprint.
func _collide_box(box: AABB) -> void:
	var lo := Vector2(box.position.x, box.position.z)
	var hi := Vector2(box.end.x, box.end.z)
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
		just_bumped = maxf(just_bumped, -vn)


## Where a following camera looks along x: Bob's x, held inside the world
## so a window `span` units wide never shows beyond its walls. A world no
## wider than the window is simply centred.
static func follow_focus_x(bob_x: float, span: float) -> float:
	var lo := WORLD.position.x + span * 0.5
	var hi := WORLD.end.x - span * 0.5
	if lo >= hi:
		return WORLD.get_center().x
	return clampf(bob_x, lo, hi)
