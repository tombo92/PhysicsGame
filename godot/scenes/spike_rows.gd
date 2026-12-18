class_name SpikeRows
extends RefCounted
## Where the rows of spike teeth go on a hazard block (WorldView draws them).


## Which way the teeth of a free-standing thin strip point (screen
## directions): towards the side Bob starts on, which is where he comes
## from. A flat strip points up or down, a standing one left or right.
static func strip_facing(r: Rect2, bob_start: Vector2) -> Vector2:
	if r.size.x >= r.size.y:
		return Vector2.DOWN if bob_start.y < r.get_center().y else Vector2.UP
	return Vector2.LEFT if bob_start.x < r.get_center().x else Vector2.RIGHT


## True when side `d` of `r` lies on the world's edge (no spikes there).
static func side_on_edge(r: Rect2, d: Vector2, bounds: Rect2, eps: float) -> bool:
	match d:
		Vector2.UP:
			return absf(r.end.y - bounds.end.y) < eps
		Vector2.DOWN:
			return absf(r.position.y - bounds.position.y) < eps
		Vector2.LEFT:
			return absf(r.position.x - bounds.position.x) < eps
		Vector2.RIGHT:
			return absf(r.end.x - bounds.end.x) < eps
	return false


## The stretch of `sr` a row facing `d` covers. Side rows stop where the
## top and bottom rows begin, so teeth at a corner never cross (Tom,
## 2026-12-18: mech_07's block had overlapping teeth at its corners).
static func row_rect(sr: Rect2, d: Vector2, dirs: Array, depth: float) -> Rect2:
	if d.x == 0.0:
		return sr
	var top := depth if Vector2.UP in dirs else 0.0
	var bottom := depth if Vector2.DOWN in dirs else 0.0
	return Rect2(sr.position.x, sr.position.y + top, sr.size.x, maxf(sr.size.y - top - bottom, 0.0))
