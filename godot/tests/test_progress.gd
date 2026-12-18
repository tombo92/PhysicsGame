extends TestCase
## Concept unlocks and Bob's evolution ladder.


func _level(unlocks: Array) -> LevelData:
	var l := LevelData.new()
	l.id = "l_" + "_".join(unlocks)
	l.physics_unlock = PackedStringArray(unlocks)
	return l


func test_bob_starts_as_a_point() -> void:
	var g := ConceptGraph.load_default()
	check(g.evolution.size() == 14, "spec §6: eight forms + Charged, Luminous, Social, Warm, Spinning, Swift")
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


func test_campaign_evolves_bob_chapter_by_chapter() -> void:
	var g := ConceptGraph.load_default()
	var p := ProgressModel.new()
	var by_id := {}
	for l in LevelCatalog.load_all():
		by_id[l.id] = l
	var expected := {
		"ch2_up": "force_aware_bob",
		"ch3_energy": "energy_aware_bob",
		"ch4_fields": "field_interacting_bob",
		"ch_charge": "charged_bob",
		"ch_magnet": "charged_bob",
		"ch_nuclear": "charged_bob",
		"ch5_osc": "charged_bob",
		"ch6_waves": "wave_bob",
		"ch7_light": "luminous_bob",
		"ch8_momentum": "social_bob",
		"ch9_thermo": "warm_bob",
		"ch_rotation": "spinning_bob",
	}
	for ch in ChapterCatalog.load_default().chapters:
		for id in ch.get("levels", []):
			p.complete(by_id[id], g)
		if expected.has(ch.id):
			var stage: String = g.stage_for(p.physics_known).get("id", "")
			check(stage == expected[ch.id], "after %s Bob is %s, got %s" % [ch.id, expected[ch.id], stage])


func test_round_trip() -> void:
	var g := ConceptGraph.load_default()
	var p := ProgressModel.new()
	p.complete(_level(["velocity"]), g)
	var q := ProgressModel.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(q.is_completed("l_velocity"), "completed survives")
	check(q.physics_known == p.physics_known, "concepts survive")
