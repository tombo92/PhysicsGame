extends RefCounted
## 3D spike (docs/design/3d-entry.md §7 step 1): a tiny deterministic sim
## for the greybox level deep_01 "Sideways Into Depth". Throwaway on
## purpose: it answers "does the view-ring control work and is 3D fast
## enough on phones?", not "how does the real 3D kernel look". No Godot
## physics, fixed dt, so a stored input trace replays exactly.
##
## Axes: x right, y up, z towards the front camera. The stick is a 2D push;
## the current view maps it into the world (front: x/y, floor: x/-z).

enum View { FRONT, FLOOR }

const DT := 1.0 / 60.0
const RADIUS := 0.8
const GRAVITY := -6.0
const PUSH := 9.0
const DRAG := 0.25
## Extra slow-down while rolling on the floor (per second), so depth pushes
## do not leave Bob sliding back and forth across the floor.
const FLOOR_FRICTION := 1.2
const RESTITUTION := 0.4
const MAX_SPEED := 12.0
## World box: x 0..16, y 0..7, z 0..9.
const WORLD := AABB(Vector3.ZERO, Vector3(16, 7, 9))
## A full-height wall over the near part of the depth; the far part is open.
const WALLS: Array[AABB] = [AABB(Vector3(8, 0, 3), Vector3(1, 7, 6))]
const GOAL := AABB(Vector3(12, 0, 0), Vector3(3.5, 3, 2.5))
const START := Vector3(2, RADIUS, 7)
## The view ring: a hoop standing in the plane x = RING_X.
## Raised, so the first push right is a wall bump, and the way out is to fly
## up through it (crossing it in either direction counts).
const RING_X := 6.5
const RING_CENTER := Vector2(3.4, 7.0)  # (y, z)
const RING_RADIUS := 1.4

var pos := START
var vel := Vector3.ZERO
var view := View.FRONT
var won := false
var ring_used := false
var time := 0.0
## Set for one step when something happened (the view layer reacts).
var just_ringed := false
var just_bumped := 0.0


## Push in world space for a stick vector (y up) in the given view.
static func map_push(stick: Vector2, v: View) -> Vector3:
	if v == View.FLOOR:
		return Vector3(stick.x, 0.0, -stick.y)
	return Vector3(stick.x, stick.y, 0.0)


func step(push_world: Vector3) -> void:
	just_ringed = false
	just_bumped = 0.0
	if won:
		return
	var prev := pos
	var a := push_world.limit_length(1.0) * PUSH + Vector3(0, GRAVITY, 0) - vel * DRAG
	if pos.y <= RADIUS + 0.01:
		a -= Vector3(vel.x, 0.0, vel.z) * FLOOR_FRICTION
	vel = (vel + a * DT).limit_length(MAX_SPEED)
	pos += vel * DT
	_collide_world()
	for w in WALLS:
		_collide_box(w)
	_check_ring(prev)
	time += DT
	if GOAL.has_point(pos):
		won = true


func _check_ring(prev: Vector3) -> void:
	if ring_used or (prev.x - RING_X) * (pos.x - RING_X) > 0.0 or prev.x == pos.x:
		return
	var t := (RING_X - prev.x) / (pos.x - prev.x)
	var hit := prev.lerp(pos, t)
	if Vector2(hit.y, hit.z).distance_to(RING_CENTER) <= RING_RADIUS - RADIUS * 0.3:
		ring_used = true
		just_ringed = true
		view = View.FLOOR


func _collide_world() -> void:
	var lo := WORLD.position + Vector3.ONE * RADIUS
	var hi := WORLD.end - Vector3.ONE * RADIUS
	for i in 3:
		if pos[i] < lo[i]:
			pos[i] = lo[i]
			_bounce_axis(i)
		elif pos[i] > hi[i]:
			pos[i] = hi[i]
			_bounce_axis(i)


func _bounce_axis(i: int) -> void:
	var speed := absf(vel[i])
	# Resting on the floor is not a bump.
	vel[i] = -vel[i] * RESTITUTION if speed > 0.5 else 0.0
	if speed > 1.5:
		just_bumped = maxf(just_bumped, speed)


func _collide_box(box: AABB) -> void:
	var closest := pos.clamp(box.position, box.end)
	var d := pos - closest
	var dist := d.length()
	if dist >= RADIUS:
		return
	var n: Vector3
	if dist > 1e-6:
		n = d / dist
	else:
		n = Vector3(-signf(vel.x), 0, 0) if vel.x != 0.0 else Vector3.LEFT
	pos = closest + n * RADIUS
	var vn := vel.dot(n)
	if vn < 0.0:
		vel -= n * vn * (1.0 + RESTITUTION)
		if -vn > 1.5:
			just_bumped = maxf(just_bumped, -vn)
