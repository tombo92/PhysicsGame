extends TestCase
## Strict checks on the game's data files. LevelData and ChapterCatalog
## read JSON leniently (a misspelt key falls back to its default, a short
## array becomes a zero rect), which keeps the game running but hides
## typos: a wall without "restitution" because it was spelt "restitusion"
## still loads. These tests catch that before a player does.

## Allowed keys per object in a level file (docs/levels.md).
const LEVEL_KEYS := {
	"level":
	[
		"id",
		"domain",
		"title",
		"dimensions",
		"objectives",
		"concepts",
		"math_unlock",
		"physics_unlock",
		"modules",
		"story",
		"rules",
		"world",
		"solution",
	],
	"story": ["intro", "hint", "win", "fail_hazard", "fail_time", "fail_melted", "ability", "ability_cue"],
	"rules": ["push_force", "fuel", "par_time", "time_limit", "abilities", "ability_needed", "ability_cue", "form"],
	"world":
	[
		"bounds",
		"bounds_restitution",
		"gravity",
		"bob",
		"walls",
		"hazards",
		"force_zones",
		"wells",
		"cups",
		"clocks",
		"gates",
		"ropes",
		"ponds",
		"dark",
		"sockets",
		"mirrors",
		"glass",
		"receivers",
		"doors",
		"bridges",
		"pucks",
		"plates",
		"zones",
		"flows",
		"heaters",
		"pistons",
		"ice",
		"ratchets",
		"launcher",
		"cannon",
		"light_speed",
		"spacetime",
		"speed_doors",
		"clock_doors",
		"carried_ice",
		"barns",
		"colour_doors",
		"friend",
		"now_doors",
		"vertices",
		"converters",
		"antis",
		"catchers",
		"charges",
		"capacitors",
		"chargers",
		"magnets",
		"coils",
		"lumps",
		"sources",
		"sheets",
		"gas",
		"gas_walls",
		"handles",
		"eyes",
		"gas_doors",
		"seat",
		"grips",
		"towers",
		"wheels",
		"goal",
	],
	"bob": ["position", "velocity", "mass", "cup", "socket", "pebbles", "pebble_mass", "heater", "charge", "seated",
		"radius", "seat"],
	"walls": ["rect", "restitution"],
	"hazards": ["rect"],
	"force_zones": ["rect", "field", "label"],
	"wells": ["center", "strength", "core", "deadly", "label"],
	"cups":
	[
		"type",
		"anchor",
		"base",
		"axis",
		"amplitude",
		"period",
		"phase",
		"pivot",
		"length",
		"angle",
		"angular_velocity",
		"launch",
		"damping",
		"hop",
		"label",
	],
	"clocks": ["pivot", "length", "amplitude", "phase"],
	"ropes": ["x0", "x1", "y", "pulses", "standing", "label"],
	"ponds": ["rect", "sources", "wavelength", "deadly_above", "speed"],
	"gates": ["rect", "period", "open_at", "open_for"],
	"sockets": ["position", "facing", "aim", "lit", "white", "launch"],
	"mirrors": ["center", "length", "angle", "step", "steps", "detent", "pedestal"],
	"glass": ["points", "n", "dispersion", "label"],
	"receivers": ["position", "radius", "colour", "glyph"],
	"doors": ["rect", "needs"],
	"bridges": ["rect", "needs"],
	"pucks": ["position", "velocity", "mass", "radius", "restitution", "sticky", "label", "face"],
	"plates": ["rect", "mass", "label"],
	"zones": ["rect", "temp", "lift", "leak", "ambient", "label"],
	"flows": ["a", "b", "rate"],
	"heaters": ["position", "zone", "launch", "piston"],
	"pistons": ["zone", "rect", "rise"],
	"ice": ["rect", "zone", "melt"],
	"ratchets": ["piston", "rect", "notch", "notches", "cold", "hot"],
	"vertices": ["position", "radius", "charge", "split"],
	"converters": ["rect", "charge", "split"],
	"antis": ["position", "velocity", "meet", "angle", "kick"],
	"catchers": ["rect", "label"],
	"launcher": ["position", "direction", "speeds", "angles", "stop"],
	"cannon": ["position", "aim"],
	"speed_doors": ["rect", "need"],
	"clock_doors": ["rect", "open_for", "clock"],
	"carried_ice": ["melt"],
	"barns": ["from", "to"],
	"colour_doors": ["rect", "lamp", "sees", "need"],
	"friend": ["velocity"],
	"now_doors": ["rect", "flashes", "at", "need"],
	"charges": ["position", "charge", "core", "label"],
	"capacitors": ["rect", "field", "label"],
	"chargers": ["rect", "charge", "label"],
	"magnets": ["rect", "b", "label"],
	"coils": ["rect", "label"],
	"lumps": ["rect", "nuclei", "half_life", "gone_below", "label"],
	"sources": ["position", "direction", "kind", "length"],
	"sheets": ["rect", "material"],
	"gas": ["rect", "seed", "fill"],
	"gas_walls": ["rect", "kind"],
	"handles": ["position", "wall"],
	"eyes": ["rect", "want", "colour", "level"],
	"gas_doors": ["rect", "needs"],
	"seat": ["position", "gate", "cost", "launch", "sort"],
	"grips": ["rect"],
	"towers": ["position", "r0", "r_min", "r_max", "omega0", "launch"],
	"wheels": ["center", "radius", "inertia", "friction", "pegs", "turns", "door", "rise", "start_angle"],
	"goal": ["rect", "max_speed"],
	"solution": ["push", "duration", "ability"],
}
const CHAPTER_KEYS := ["id", "domain", "kicker", "title", "levels", "intro"]
const BEAT_KEYS := ["scene", "text"]
## A one-push level must forgive a phone player's timing: around the
## recorded push there must be a winning window at least twice this wide
## (see ai-toolchain skills/game-content, step 3).
const TIMING_SLACK := 0.1


func test_level_files_use_only_known_keys_and_types() -> void:
	for path in LevelCatalog.level_paths():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not d is Dictionary:
			check(false, "%s: not a JSON object" % path)
			continue
		for e in _level_problems(d):
			check(false, "%s: %s" % [path.get_file(), e])


func test_schema_check_catches_typos() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LevelCatalog.level_paths()[0]))
	d.world.goal["max_sped"] = 1.0
	d.world.bob.position = [1]
	d["rules"] = {"fuel": "lots"}
	var problems := _level_problems(d)
	check(problems.size() == 3, "typo, short vector and string number found: %s" % [problems])


func test_index_matches_the_level_files() -> void:
	var listed := {}
	for path in LevelCatalog.level_paths():
		check(not listed.has(path), "%s is listed twice in index.json" % path)
		listed[path] = true
		var level := LevelData.load_file(path)
		check(
			path.get_file().begins_with(level.id + "_"),
			"%s: file name should start with its id '%s_'" % [path.get_file(), level.id]
		)
	for f in DirAccess.get_files_at(LevelCatalog.LEVEL_DIR):
		if f.ends_with(".json") and f != "index.json":
			check(
				listed.has(LevelCatalog.LEVEL_DIR + f),
				"levels/%s is not in index.json, so nobody can play it" % f
			)


func test_chapters_use_only_known_keys() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ChapterCatalog.PATH))
	check(parsed is Dictionary and (parsed as Dictionary).keys() == ["chapters"], "chapters.json: {chapters: [...]}")
	if not parsed is Dictionary:
		return
	for ch: Variant in parsed.get("chapters", []):
		if not ch is Dictionary:
			check(false, "chapters.json: a chapter is not an object")
			continue
		var id := str(ch.get("id", "?"))
		_only_keys(ch, CHAPTER_KEYS, "chapter " + id)
		check(DomainRegistry.is_implemented(str(ch.get("domain", ""))), "%s: domain '%s' has no module" % [id,
				ch.get("domain")])
		check(ch.get("levels") is Array and not ch.levels.is_empty(), "%s: needs levels" % id)
		for beat: Variant in ch.get("intro", []):
			check(beat is Dictionary, "%s: a beat is not an object" % id)
			if beat is Dictionary:
				_only_keys(beat, BEAT_KEYS, "chapter %s beat" % id)


func test_chapters_follow_the_level_order() -> void:
	# The menu lists levels in index order and groups them by chapter; a
	# chapter whose levels are not one run in that order would split up.
	var order := PackedStringArray()
	for l in LevelCatalog.load_all():
		order.append(l.id)
	var flat := PackedStringArray()
	for ch in ChapterCatalog.load_default().chapters:
		for l: Variant in ch.get("levels", []):
			flat.append(str(l))
	check(flat == order, "chapters list the levels in index order: %s vs %s" % [flat, order])


func test_one_push_levels_forgive_timing() -> void:
	for l in LevelCatalog.load_all():
		if l.solution.size() != 1:
			continue  # multi-step plans come from the autopilot; see game-content
		var base := float(l.solution[0].duration)
		var window := _winning_window(l, base)
		check(
			window.y - window.x >= 2.0 * TIMING_SLACK - 1e-6,
			(
				"%s: only pushes of %.2f-%.2f s win (recorded %.2f s); a phone needs a %.1f s window"
				% [l.id, window.x, window.y, base, 2.0 * TIMING_SLACK]
			)
		)


## The run of push durations around `base` that still win, in 0.02 s
## steps, searched up to 3 * TIMING_SLACK either side.
func _winning_window(l: LevelData, base: float) -> Vector2:
	var step := 0.02
	var reach := int(3.0 * TIMING_SLACK / step)
	var lo := base
	var hi := base
	for dir: int in [-1, 1]:
		for i in range(1, reach + 1):
			var d: float = base + dir * i * step
			var plan: Array = [l.solution[0].duplicate()]
			plan[0].duration = d
			if LevelSession.new(l).run_solution(plan) != LevelSession.State.WON:
				break
			if dir < 0:
				lo = d
			else:
				hi = d
	return Vector2(lo, hi)


## Problems with a level dictionary, as readable strings.
func _level_problems(d: Dictionary) -> PackedStringArray:
	if int(d.get("dimensions", 2)) == 3:
		return _level_problems_3d(d)
	var out := PackedStringArray()
	out.append_array(_unknown(d, "level"))
	for key in ["id", "domain", "title"]:
		if not d.get(key) is String:
			out.append("'%s' must be a string" % key)
	for key in ["objectives", "concepts", "math_unlock", "physics_unlock", "modules"]:
		if d.has(key) and not _strings(d[key]):
			out.append("'%s' must be a list of strings" % key)
	var story: Variant = d.get("story", {})
	if story is Dictionary:
		out.append_array(_unknown(story, "story"))
		if not _strings(story.get("intro", [])):
			out.append("story.intro must be a list of strings")
	var rules: Variant = d.get("rules", {})
	if rules is Dictionary:
		out.append_array(_unknown(rules, "rules"))
		for key: String in rules:
			if key == "abilities":
				if not _strings(rules[key]):
					out.append("rules.abilities must be a list of ability ids")
			elif key == "ability_needed":
				if not rules[key] is bool:
					out.append("rules.ability_needed must be true or false")
			elif key == "ability_cue":
				out.append_array(_shape(rules, key, 4, "rules"))
			elif not _number(rules[key]):
				out.append("rules.%s must be a number" % key)
	var world: Variant = d.get("world", {})
	if not world is Dictionary:
		out.append("'world' must be an object")
		return out
	out.append_array(_unknown(world, "world"))
	out.append_array(_shape(world, "bounds", 4, "world"))
	out.append_array(_shape(world, "gravity", 2, "world"))
	var bob: Variant = world.get("bob", {})
	if bob is Dictionary:
		out.append_array(_unknown(bob, "bob"))
		out.append_array(_shape(bob, "position", 2, "bob"))
		out.append_array(_shape(bob, "velocity", 2, "bob"))
	var goal: Variant = world.get("goal", {})
	if goal is Dictionary:
		out.append_array(_unknown(goal, "goal"))
		out.append_array(_shape(goal, "rect", 4, "goal"))
	for list in ["walls", "hazards", "force_zones", "wells", "cups", "clocks", "gates", "ropes", "ponds",
			"sockets", "mirrors", "glass", "receivers", "doors", "bridges", "pucks", "plates",
			"zones", "flows", "heaters", "pistons", "ice", "charges", "capacitors", "chargers", "magnets", "coils",
			"lumps", "sources", "sheets", "gas_walls", "handles", "eyes", "gas_doors", "grips", "wheels", "towers", "ratchets",
			"vertices", "converters", "antis", "catchers", "speed_doors", "clock_doors", "barns", "colour_doors",
			"now_doors"]:
		for item: Variant in world.get(list, []):
			if not item is Dictionary:
				out.append("%s: every entry must be an object" % list)
				continue
			out.append_array(_unknown(item, list))
			out.append_array(_shape(item, "rect", 4, list))
			out.append_array(_shape(item, "field", 2, list))
			out.append_array(_shape(item, "center", 2, list))
			out.append_array(_shape(item, "pedestal", 4, list))
			for vec in ["anchor", "base", "axis", "pivot", "position", "facing", "velocity"]:
				out.append_array(_shape(item, vec, 2, list))
	var launcher: Variant = world.get("launcher", {})
	if launcher is Dictionary:
		out.append_array(_unknown(launcher, "launcher"))
		out.append_array(_shape(launcher, "position", 2, "launcher"))
		out.append_array(_shape(launcher, "direction", 2, "launcher"))
	var cannon: Variant = world.get("cannon", {})
	if cannon is Dictionary:
		out.append_array(_unknown(cannon, "cannon"))
		out.append_array(_shape(cannon, "position", 2, "cannon"))
		out.append_array(_shape(cannon, "aim", 2, "cannon"))
	for step: Variant in d.get("solution", []):
		if not step is Dictionary:
			out.append("solution: every step must be an object")
			continue
		out.append_array(_unknown(step, "solution"))
		out.append_array(_shape(step, "push", 2, "solution"))
		if not _number(step.get("duration")):
			out.append("solution: duration must be a number")
	return out


## 3D levels (Sim3D): boxes are [x, y, z, w, h, d], vectors have 3 numbers,
## solutions are {stick, duration}.
const KEYS_3D := {
	"rules": ["mode", "par_time"],
	"world": ["bounds", "boxes", "bob", "goal", "views", "gates", "fields", "pit_below", "launcher"],
	"boxes": ["box"], "bob": ["position"], "goal": ["box"], "views": ["name", "lane_z"],
	"gates": ["center", "radius", "axis", "to_view"], "fields": ["box", "b"],
	"launcher": ["position", "direction", "speeds", "stop", "side", "charge"], "solution": ["stick", "duration"],
}


func _level_problems_3d(d: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	out.append_array(_unknown(d, "level"))
	var rules: Dictionary = d.get("rules", {})
	out.append_array(_unknown_3d(rules, "rules"))
	if str(rules.get("mode", "body")) not in ["body", "point"]:
		out.append("rules.mode must be 'body' or 'point'")
	var world: Dictionary = d.get("world", {})
	out.append_array(_unknown_3d(world, "world"))
	out.append_array(_shape(world, "bounds", 6, "world"))
	for one in ["bob", "goal", "launcher"]:
		var item: Variant = world.get(one, {})
		if item is Dictionary:
			out.append_array(_unknown_3d(item, one))
			out.append_array(_shape(item, "box", 6, one))
			for vec in ["position", "direction", "side"]:
				out.append_array(_shape(item, vec, 3, one))
	for list in ["boxes", "views", "gates", "fields"]:
		for item: Variant in world.get(list, []):
			if not item is Dictionary:
				out.append("%s: every entry must be an object" % list)
				continue
			out.append_array(_unknown_3d(item, list))
			out.append_array(_shape(item, "box", 6, list))
			out.append_array(_shape(item, "center", 3, list))
			out.append_array(_shape(item, "b", 3, list))
	for step: Variant in d.get("solution", []):
		out.append_array(_unknown_3d(step, "solution"))
		out.append_array(_shape(step, "stick", 2, "solution"))
	return out


func _unknown_3d(d: Dictionary, kind: String) -> PackedStringArray:
	var out := PackedStringArray()
	for key: Variant in d:
		if str(key) not in KEYS_3D[kind]:
			out.append("unknown key '%s' in %s (3D; allowed: %s)" % [key, kind, ", ".join(KEYS_3D[kind])])
	return out


func _unknown(d: Dictionary, kind: String) -> PackedStringArray:
	var out := PackedStringArray()
	for key: Variant in d:
		if str(key) not in LEVEL_KEYS[kind]:
			out.append("unknown key '%s' in %s (typo? allowed: %s)" % [key, kind, ", ".join(LEVEL_KEYS[kind])])
	return out


func _only_keys(d: Dictionary, allowed: Array, where: String) -> void:
	for key: Variant in d:
		check(str(key) in allowed, "%s: unknown key '%s' (allowed: %s)" % [where, key, ", ".join(allowed)])


## An optional key that, when present, must be a list of `n` numbers.
static func _shape(d: Dictionary, key: String, n: int, where: String) -> PackedStringArray:
	if not d.has(key):
		return PackedStringArray()
	var v: Variant = d[key]
	if v is Array and v.size() == n and (v as Array).all(_number):
		return PackedStringArray()
	return PackedStringArray(["%s.%s must be %d numbers, got %s" % [where, key, n, JSON.stringify(v)]])


static func _number(v: Variant) -> bool:
	return v is float or v is int


static func _strings(v: Variant) -> bool:
	return v is Array and (v as Array).all(func(s: Variant) -> bool: return s is String)


## Tom (2026-12-18): levels up to the first 3D level can be played (one at
## a time; with Parking Spot that is level 26), from then on "coming soon".
func test_coming_soon_starts_after_level_26() -> void:
	var first: String = str(LevelCatalog._index().get("coming_soon_from", ""))
	var levels := LevelCatalog.load_all()
	check(first == "deep_02", "coming soon from deep_02, not '%s'" % first)
	check(LevelCatalog.playable_count(levels, false) == 26, "players get levels 1-26")
	check(levels[25].dimensions == 3, "level 26 is the first 3D level")
	check(LevelCatalog.playable_count(levels, true) == levels.size(), "dev mode opens every level")
	check(LevelCatalog.playable_before(levels, "") == levels.size(), "no key opens every level")
	# Level 25 runs on the 3D engine: warm the cache from the magnetism chapter on.
	check(str(LevelCatalog._index().get("prefetch_3d_from", "")) == "mag_01", "3D prefetch from mag_01")
