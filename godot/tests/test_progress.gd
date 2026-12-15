extends TestCase
## Concept unlocks and Bob's evolution ladder.


func _level(unlocks: Array) -> LevelData:
	var l := LevelData.new()
	l.id = "l_" + "_".join(unlocks)
	l.physics_unlock = PackedStringArray(unlocks)
	return l


func test_bob_starts_as_a_point() -> void:
	var g := ConceptGraph.load_default()
	check(g.evolution.size() == 8, "spec §6 lists eight forms")
	check(g.stage_for(PackedStringArray()).get("id") == "point_bob", "first form")


func test_learning_evolves_bob_in_order() -> void:
	var g := ConceptGraph.load_default()
	var p := ProgressModel.new()
	var r := p.complete(_level(["position", "velocity"]), g)
	check(r.evolved_to.get("id") == "moving_bob", "velocity → Moving Bob")
	r = p.complete(_level(["acceleration"]), g)
	check(r.evolved_to.is_empty(), "acceleration alone is not enough")
	r = p.complete(_level(["force"]), g)
	check(r.evolved_to.get("id") == "force_aware_bob", "force → Force-aware Bob")
	r = p.complete(_level(["force"]), g)
	check(r.new_physics.is_empty(), "nothing new the second time")


func test_stages_cannot_be_skipped() -> void:
	var g := ConceptGraph.load_default()
	check(g.stage_for(PackedStringArray(["quantum"])).get("id") == "point_bob", "quantum alone does not skip ahead")


func test_mvp_campaign_reaches_force_aware_bob() -> void:
	var g := ConceptGraph.load_default()
	var p := ProgressModel.new()
	for l in LevelCatalog.load_all():
		p.complete(l, g)
	check(g.stage_for(p.physics_known).get("id") == "force_aware_bob", "the MVP ends with Force-aware Bob")


func test_round_trip() -> void:
	var g := ConceptGraph.load_default()
	var p := ProgressModel.new()
	p.complete(_level(["velocity"]), g)
	var q := ProgressModel.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(q.is_completed("l_velocity"), "completed survives")
	check(q.physics_known == p.physics_known, "concepts survive")
