class_name LevelData
extends RefCounted
## One level, parsed and validated from JSON (spec §11).
##
## The JSON keeps the spec's metadata keys (id, domain, title, objectives,
## concepts, math_unlock, physics_unlock) and adds what the engine needs to
## build the world. Positions and sizes are in metres, y up. See
## docs/levels.md for the full schema.

var id := ""
var domain := ""
var title := ""
var dimensions := 2
var objectives := PackedStringArray()
var concepts := PackedStringArray()
var math_unlock := PackedStringArray()
var physics_unlock := PackedStringArray()
var modules := PackedStringArray()
## Bob's lines: intro (Array of String), hint, win, fail_hazard, fail_time.
var story := {}
var push_force := 4.0
## Seconds of full-strength pushing. < 0 = unlimited.
var fuel := -1.0
## Seconds for the bonus clock star (Tom 2026-12-17: time is only ever a
## bonus, never a way to lose). <= 0 = no clock in this level.
var par_time := 0.0
## Abilities this level allows (rules.abilities, see Abilities). The first
## one is the one the ability button fires.
var abilities := PackedStringArray()
## The level cannot be won without its ability (rules.ability_needed):
## the briefing says so and the tests check that no plan without it wins.
var ability_needed := false
## Where the first-time "Now!" hint fires (rules.ability_cue, a rect), or
## an empty rect for none.
var ability_cue := Rect2()
var bob_start := Vector2.ZERO
var bob_velocity := Vector2.ZERO
var bob_mass := 1.0
## Raw world block, turned into a WorldGeometry on demand so every reset
## gets a fresh copy.
var world_def := {}
## Raw rules block (3D levels hand it to Sim3D with world_def).
var rules_def := {}
## Optional replay used by the tests to prove the level can be won:
## Array of {push: [x, y], duration: seconds}.
var solution: Array = []
var errors := PackedStringArray()


static func load_file(path: String) -> LevelData:
	var level := LevelData.new()
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		level.errors.append("%s: file is empty or missing" % path)
		return level
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		level.errors.append("%s: not a JSON object" % path)
		return level
	return from_dict(parsed)


static func from_dict(d: Dictionary) -> LevelData:
	var level := LevelData.new()
	level._parse(d)
	return level


func is_valid() -> bool:
	return errors.is_empty()


func has_limited_fuel() -> bool:
	return fuel >= 0.0


func intro_lines() -> PackedStringArray:
	return PackedStringArray(story.get("intro", []))


func line(key: String, fallback := "") -> String:
	return str(story.get(key, fallback))


func build_world() -> WorldGeometry:
	var w := WorldGeometry.new()
	w.dimensions = dimensions
	w.bounds = _rect(world_def.get("bounds"), Rect2(0, 0, 20, 10))
	w.bounds_restitution = float(world_def.get("bounds_restitution", 0.5))
	w.gravity = _vec(world_def.get("gravity"), Vector2.ZERO)
	for wall in world_def.get("walls", []):
		w.walls.append({
			"rect": _rect(wall.get("rect")),
			"restitution": float(wall.get("restitution", 0.4)),
		})
	for hazard in world_def.get("hazards", []):
		w.hazards.append(_rect(hazard.get("rect")))
	for zone in world_def.get("force_zones", []):
		w.force_zones.append({
			"rect": _rect(zone.get("rect")),
			"field": _vec(zone.get("field")),
			"label": str(zone.get("label", "")),
		})
	for well in world_def.get("wells", []):
		w.wells.append({
			"center": _vec(well.get("center")),
			"strength": float(well.get("strength", 10.0)),
			"core": maxf(0.2, float(well.get("core", 1.0))),
			"deadly": bool(well.get("deadly", false)),
			"label": str(well.get("label", "")),
		})
	for pond in world_def.get("ponds", []):
		var sources: Array[Vector2] = []
		for c in pond.get("sources", []):
			sources.append(_vec(c))
		w.ponds.append({
			"rect": _rect(pond.get("rect")),
			"sources": sources,
			"wavelength": maxf(0.2, float(pond.get("wavelength", 2.0))),
			"deadly_above": float(pond.get("deadly_above", 0.5)),
			"speed": float(pond.get("speed", 2.0)),
		})
	var goal: Dictionary = world_def.get("goal", {})
	w.goal = _rect(goal.get("rect"))
	w.goal_max_speed = float(goal.get("max_speed", -1.0))
	return w


func _parse(d: Dictionary) -> void:
	for key in ["id", "domain", "title", "world"]:
		if not d.has(key):
			errors.append("missing required key '%s'" % key)
	id = str(d.get("id", ""))
	domain = str(d.get("domain", ""))
	title = str(d.get("title", ""))
	dimensions = int(d.get("dimensions", 2))
	objectives = PackedStringArray(d.get("objectives", []))
	concepts = PackedStringArray(d.get("concepts", []))
	math_unlock = PackedStringArray(d.get("math_unlock", []))
	physics_unlock = PackedStringArray(d.get("physics_unlock", []))
	modules = PackedStringArray(d.get("modules", [domain]))
	story = d.get("story", {})
	solution = d.get("solution", [])

	var rules: Dictionary = d.get("rules", {})
	rules_def = rules
	push_force = float(rules.get("push_force", 4.0))
	fuel = float(rules.get("fuel", -1.0))
	par_time = float(rules.get("par_time", 0.0))
	if not rules.has("par_time") and float(rules.get("time_limit", 0.0)) > 0.0:
		# Old levels: a fail deadline becomes a generous par.
		par_time = generous_par(float(rules["time_limit"]))
	abilities = PackedStringArray(rules.get("abilities", []))
	ability_needed = bool(rules.get("ability_needed", false))
	if rules.has("ability_cue"):
		ability_cue = _rect(rules["ability_cue"])
	for a in abilities:
		if not Abilities.is_known(a):
			errors.append("rules.abilities: unknown ability '%s'" % a)

	world_def = d.get("world", {})
	var bob: Dictionary = world_def.get("bob", {})
	bob_start = _vec(bob.get("position"))
	bob_velocity = _vec(bob.get("velocity"))
	bob_mass = float(bob.get("mass", 1.0))

	_validate()


## Launcher stops of a "Smash!" level (0 .. n-1), empty without a launcher.
func em_stops() -> Array:
	var l: Dictionary = world_def.get("launcher", {})
	if l.is_empty():
		return []
	var angles: Array = l.get("angles", [])
	return range(angles.size() if not angles.is_empty() else (l.get("speeds", [1]) as Array).size())


## The level as Sim3D reads it (3D levels only).
## Bob's body stage in this level (UiKit.FORM_*): the dimensions, unless
## rules.form says otherwise (Speed Limit runs on a line, but Bob is long
## past being a point there and has to show his squish).
func drawn_form() -> float:
	return float(rules_def.get("form", dimensions))


func sim3d_def() -> Dictionary:
	return {"world": world_def, "rules": rules_def}


func _validate() -> void:
	if dimensions == 3:
		_validate_3d()
		return
	if dimensions != 1 and dimensions != 2:
		errors.append("dimensions must be 1, 2 or 3, got %d" % dimensions)
	if not DomainRegistry.is_known(domain):
		errors.append("unknown domain '%s'" % domain)
	for m in modules:
		if not DomainRegistry.is_known(m):
			errors.append("unknown module '%s'" % m)
		elif not DomainRegistry.is_implemented(m):
			errors.append("module '%s' is planned but not implemented yet" % m)
	if bob_mass <= 0.0:
		errors.append("bob.mass must be positive")
	if push_force < 0.0:
		errors.append("rules.push_force must not be negative")
	if not world_def.has("goal"):
		errors.append("world.goal is required")
	if not world_def.has("bounds"):
		errors.append("world.bounds is required")
	if not errors.is_empty():
		return
	var w := build_world()
	if w.bounds.size.x <= 0.0 or w.bounds.size.y <= 0.0:
		errors.append("world.bounds must have a positive size")
	if not w.bounds.has_point(bob_start):
		errors.append("Bob starts outside the world bounds")
	if w.goal.size.x <= 0.0 or w.goal.size.y <= 0.0:
		errors.append("world.goal.rect must have a positive size")
	if w.goal.has_point(bob_start):
		errors.append("Bob starts inside the goal, which is a bit too easy")
	if w.in_hazard(bob_start):
		errors.append("Bob starts inside a hazard, which is a bit too mean")
	for well in w.wells:
		if float(well.strength) <= 0.0:
			errors.append("wells pull, they do not push: strength must be positive")
	for wall in w.walls:
		if (wall.rect as Rect2).grow(0.15).has_point(bob_start):
			errors.append("Bob starts inside a wall")
	for puck in world_def.get("pucks", []):
		var reach := float(puck.get("radius", 0.45)) + MomentumModule.BOB_CONTACT
		if _vec(puck.get("position")).distance_to(bob_start) < reach:
			errors.append("Bob starts inside a puck")
	if dimensions == 1 and not is_zero_approx(bob_velocity.y):
		errors.append("1D levels cannot give Bob a vertical velocity")


## 3D levels (docs/design/3d-entry.md): boxes are [x, y, z, w, h, d] and
## Sim3D runs them; only what would break the level is checked here.
func _validate_3d() -> void:
	if str(rules_def.get("mode", "body")) not in ["body", "point"]:
		errors.append("rules.mode must be 'body' or 'point'")
	for key in ["bounds", "goal", "bob"]:
		if not world_def.has(key):
			errors.append("world.%s is required" % key)
	if not errors.is_empty():
		return
	var sim := Sim3D.from_level(sim3d_def())
	if sim.bounds.size.x <= 0.0 or sim.bounds.size.y <= 0.0 or sim.bounds.size.z <= 0.0:
		errors.append("world.bounds must have a positive size")
	if sim.goal.size.x <= 0.0 or sim.goal.size.y <= 0.0 or sim.goal.size.z <= 0.0:
		errors.append("world.goal.box must have a positive size")
	if not sim.bounds.grow(0.01).has_point(sim.pos):
		errors.append("Bob starts outside the world bounds")
	if sim.goal.has_point(sim.centre()):
		errors.append("Bob starts inside the goal, which is a bit too easy")
	if sim.views.is_empty():
		errors.append("world.views needs at least one view")


static func _vec(v: Variant, fallback := Vector2.ZERO) -> Vector2:
	if v is Array and v.size() == 2:
		return Vector2(float(v[0]), float(v[1]))
	return fallback


static func _rect(v: Variant, fallback := Rect2()) -> Rect2:
	if v is Array and v.size() == 4:
		return Rect2(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
	return fallback


## A par from an old fail deadline: 25 % more, rounded up to 5 s.
static func generous_par(deadline: float) -> float:
	return ceilf(deadline * 1.25 / 5.0) * 5.0
