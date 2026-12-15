class_name ProgressModel
extends RefCounted
## What Bob has done and learned. Pure data; the GameProgress autoload
## handles saving it.

var completed := {}  # level id -> true
var physics_known := PackedStringArray()
var math_known := PackedStringArray()


## Record a win. Returns {new_physics, new_math, evolved_from, evolved_to}
## so the level screen can celebrate whatever changed.
func complete(level: LevelData, graph: ConceptGraph) -> Dictionary:
	var before: Dictionary = graph.stage_for(physics_known)
	completed[level.id] = true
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
	}


func is_completed(level_id: String) -> bool:
	return completed.has(level_id)


func to_dict() -> Dictionary:
	return {
		"completed": completed.keys(),
		"physics_known": Array(physics_known),
		"math_known": Array(math_known),
	}


static func from_dict(d: Dictionary) -> ProgressModel:
	var p := ProgressModel.new()
	for id in d.get("completed", []):
		p.completed[str(id)] = true
	p.physics_known = PackedStringArray(d.get("physics_known", []))
	p.math_known = PackedStringArray(d.get("math_known", []))
	return p
