class_name ProgressModel
extends RefCounted
## What Bob has done and learned. Pure data; the GameProgress autoload
## handles saving it.

var completed := {}  # level id -> true
var clock_stars := {}  # level id -> true: won within par_time once
var physics_known := PackedStringArray()
var math_known := PackedStringArray()
## Trophies won (id -> true) and the counters some of them need
## (Trophies.gd): hazard_losses, streak (wins in a row without a loss).
var trophies := {}
var stats := {}


## Record a win. Returns {new_physics, new_math, evolved_from, evolved_to}
## so the level screen can celebrate whatever changed.
func complete(level: LevelData, graph: ConceptGraph, beat_par := false) -> Dictionary:
	var before: Dictionary = graph.stage_for(physics_known)
	completed[level.id] = true
	var new_star := beat_par and not clock_stars.has(level.id)
	if beat_par:
		clock_stars[level.id] = true
	var new_physics := PackedStringArray()
	for c in level.physics_unlock:
		if not physics_known.has(c):
			physics_known.append(c)
			new_physics.append(c)
	var new_math := PackedStringArray()
	for c in level.math_unlock:
		if not math_known.has(c):
			math_known.append(c)
			new_math.append(c)
	var after: Dictionary = graph.stage_for(physics_known)
	return {
		"new_physics": new_physics,
		"new_math": new_math,
		"evolved_from": before,
		"evolved_to": after if after.get("id") != before.get("id") else {},
		"new_clock_star": new_star,
	}


func has_clock_star(level_id: String) -> bool:
	return clock_stars.has(level_id)


func is_completed(level_id: String) -> bool:
	return completed.has(level_id)


func has_trophy(id: String) -> bool:
	return trophies.has(id)


## Records a trophy; returns false if Bob already had it.
func award(id: String) -> bool:
	if trophies.has(id):
		return false
	trophies[id] = true
	return true


func stat(key: String) -> int:
	return int(stats.get(key, 0))


func bump(key: String, by := 1) -> int:
	stats[key] = stat(key) + by
	return int(stats[key])


func to_dict() -> Dictionary:
	return {
		"completed": completed.keys(),
		"clock_stars": clock_stars.keys(),
		"physics_known": Array(physics_known),
		"math_known": Array(math_known),
		"trophies": trophies.keys(),
		"stats": stats,
	}


static func from_dict(d: Dictionary) -> ProgressModel:
	var p := ProgressModel.new()
	for id in d.get("completed", []):
		p.completed[str(id)] = true
	for id in d.get("clock_stars", []):
		p.clock_stars[str(id)] = true
	p.physics_known = PackedStringArray(d.get("physics_known", []))
	p.math_known = PackedStringArray(d.get("math_known", []))
	for id in d.get("trophies", []):
		p.trophies[str(id)] = true
	var st: Variant = d.get("stats", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in st:
			p.stats[str(k)] = int(st[k])
	return p
