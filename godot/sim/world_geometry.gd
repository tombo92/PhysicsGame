class_name WorldGeometry
extends RefCounted
## Static description of a level's space: bounds, obstacles and fields.
## Built from level JSON by LevelData.build_world().

var bounds := Rect2(0, 0, 20, 10)
var bounds_restitution := 0.5
## 1 = motion restricted to the x axis, 2 = the plane.
var dimensions := 2
## Uniform field, in newtons per kilogram (so it acts like g).
var gravity := Vector2.ZERO
## Each entry: {rect: Rect2, restitution: float}
var walls: Array[Dictionary] = []
## Touching one of these sends Bob back to the start.
var hazards: Array[Rect2] = []
## Each entry: {rect: Rect2, field: Vector2 (N/kg), label: String}
var force_zones: Array[Dictionary] = []
var goal := Rect2()
## Bob only counts as arrived if he is this slow inside the goal. < 0 = any speed.
var goal_max_speed := -1.0


func field_at(point: Vector2) -> Vector2:
	var total := gravity
	for zone in force_zones:
		if (zone.rect as Rect2).has_point(point):
			total += zone.field
	return total


func in_hazard(point: Vector2) -> bool:
	for h in hazards:
		if h.has_point(point):
			return true
	return false
