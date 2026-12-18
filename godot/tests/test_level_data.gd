extends TestCase
## Level JSON parsing and validation.


func _base() -> Dictionary:
	return {
		"id": "t", "domain": "mechanics", "title": "T", "dimensions": 2,
		"world": {
			"bounds": [0, 0, 10, 10],
			"bob": {"position": [1, 1]},
			"goal": {"rect": [8, 8, 1, 1]},
		},
	}


func test_minimal_level_is_valid() -> void:
	var l := LevelData.from_dict(_base())
	check(l.is_valid(), "errors: %s" % [l.errors])
	check(l.modules == PackedStringArray(["mechanics"]), "modules default to the domain")
	check(not l.has_limited_fuel(), "fuel defaults to unlimited")


func test_spec_example_metadata_is_kept() -> void:
	var d := _base()
	d.merge({"objectives": ["a"], "concepts": ["b"], "math_unlock": ["c"], "physics_unlock": ["d"]}, true)
	var l := LevelData.from_dict(d)
	check(l.objectives[0] == "a" and l.concepts[0] == "b" and l.math_unlock[0] == "c" and l.physics_unlock[0] == "d",
		"spec §11 keys are parsed")


func test_missing_keys_are_reported() -> void:
	var l := LevelData.from_dict({"id": "x"})
	check(not l.is_valid(), "should be invalid")
	check("; ".join(l.errors).contains("'world'"), "names the missing key")


func test_planned_domain_is_rejected_with_a_clear_message() -> void:
	var d := _base()
	d.domain = "fluid"
	var l := LevelData.from_dict(d)
	check(not l.is_valid(), "fluid is not implemented")
	check("; ".join(l.errors).contains("not implemented yet"), "says why: %s" % [l.errors])


func test_three_d_levels_are_checked_by_their_own_rules() -> void:
	var d := _base()
	d.dimensions = 3
	check(not LevelData.from_dict(d).is_valid(), "a 2D world block is not a 3D level")
	d.dimensions = 4
	check(not LevelData.from_dict(d).is_valid(), "4D waits for Speed Limit")
	var deep := LevelData.load_file("res://levels/deep_01_sideways_into_depth.json")
	check(deep.is_valid() and deep.dimensions == 3, "deep_01 loads: %s" % [deep.errors])
	check(deep.sim3d_def().rules.mode == "body", "rules reach Sim3D")


func test_bob_cannot_start_inside_things() -> void:
	var d := _base()
	d.world.walls = [{"rect": [0, 0, 2, 2]}]
	check(not LevelData.from_dict(d).is_valid(), "inside a wall")
	d = _base()
	d.world.hazards = [{"rect": [0, 0, 2, 2]}]
	check(not LevelData.from_dict(d).is_valid(), "inside a hazard")
	d = _base()
	d.world.goal = {"rect": [0, 0, 2, 2]}
	check(not LevelData.from_dict(d).is_valid(), "inside the goal")
	d = _base()
	d.world.bob = {"position": [50, 50]}
	check(not LevelData.from_dict(d).is_valid(), "outside the world")
