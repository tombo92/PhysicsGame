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
## Radial fields: something small and heavy that pulls Bob towards it.
## Each entry: {center: Vector2, strength: float (N/kg at 1 m), core: float (m),
## deadly: bool (touching the core counts as a hazard), label: String}.
## The pull falls off with the square of the distance, like real gravity,
## and is capped inside `core` so it never becomes infinite.
var wells: Array[Dictionary] = []
## Ponds (chapter 6): two coherent wave sources fill `rect` with ripples.
## Each entry: {rect: Rect2, sources: Array[Vector2], wavelength: float,
## deadly_above: float}. Where the time-averaged wave is stronger than
## `deadly_above` (0..1) the water is a hazard: the ripples themselves
## flicker, their average does not, so the calm lines hold still.
var ponds: Array[Dictionary] = []
var goal := Rect2()
## Bob only counts as arrived if he is this slow inside the goal. < 0 = any speed.
var goal_max_speed := -1.0


func field_at(point: Vector2) -> Vector2:
	var total := gravity
	for zone in force_zones:
		if (zone.rect as Rect2).has_point(point):
			total += zone.field
	for well in wells:
		total += well_field(well, point)
	return total


static func well_field(well: Dictionary, point: Vector2) -> Vector2:
	var to: Vector2 = well.center - point
	var r := to.length()
	if r < 1e-6:
		return Vector2.ZERO
	var rr := maxf(r, float(well.core))
	return to / r * float(well.strength) / (rr * rr)


## Time-averaged strength of a pond's waves at a point, 0 (calm) .. 1.
## Two equal sources in step: cos^2(pi * (r1 - r2) / wavelength).
static func pond_intensity(pond: Dictionary, point: Vector2) -> float:
	var src: Array = pond.sources
	if src.size() < 2:
		return 1.0
	var d := point.distance_to(src[0]) - point.distance_to(src[1])
	var c := cos(PI * d / float(pond.wavelength))
	return c * c


func in_hazard(point: Vector2) -> bool:
	for h in hazards:
		if h.has_point(point):
			return true
	for pond in ponds:
		if (pond.rect as Rect2).has_point(point) and pond_intensity(pond, point) > float(pond.deadly_above):
			return true
	for well in wells:
		if well.get("deadly", false) and point.distance_to(well.center) < float(well.core):
			return true
	return false
