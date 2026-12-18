extends TestCase
## The 3D level screen and world view (scenes3d/): the engine switch URL,
## and Bob staying on screen, below the top bar, in every view of every
## 3D level, on a landscape and a portrait phone.

const Main := preload("res://scenes/main.gd")
const WorldView := preload("res://scenes3d/world_3d.gd")
const LevelScreen3D := preload("res://scenes3d/level_screen_3d.gd")


func test_switch_url_keeps_other_keys() -> void:
	check(Main.engine_3d_url("/game/bob", "", "deep_01") == "/game/bob?engine=3d&level=deep_01", "plain")
	check(Main.engine_3d_url("/game/bob", "?dev=1&level=x&engine=2d", "deep_02")
		== "/game/bob?dev=1&engine=3d&level=deep_02", "dev kept, old level and engine replaced")
	check(Main.level_from_search("?engine=3d&level=deep_03") == "deep_03", "level read back")
	check(Main.level_from_search("?dev=1") == "", "no level")


func _three_d_levels() -> Array[LevelData]:
	var out: Array[LevelData] = []
	for l in LevelCatalog.load_all():
		if l.dimensions == 3:
			out.append(l)
	return out


func test_chapter_holds_the_four_3d_levels_after_magnetism() -> void:
	var ids := PackedStringArray()
	for l in _three_d_levels():
		ids.append(l.id)
	check(ids == PackedStringArray(["deep_01", "deep_02", "deep_03", "deep_04"]), "3D levels: %s" % ids)
	var ch := ChapterCatalog.load_default().chapter_for("deep_01")
	check(ch.get("id") == "ch_deep", "deep_01 opens 'Another Direction'")
	var order := PackedStringArray()
	for l in LevelCatalog.load_all():
		order.append(l.id)
	check(order.find("deep_01") == order.find("mag_04") + 1, "right after magnetism")


func test_bob_stays_on_screen_in_every_view() -> void:
	for screen_size in [Vector2i(844, 390), Vector2i(390, 844)]:
		for l in _three_d_levels():
			var vp := SubViewport.new()
			vp.size = screen_size
			tree.root.add_child(vp)
			var sim := Sim3D.from_level(l.sim3d_def())
			var world: Node3D = WorldView.new()
			vp.add_child(world)
			world.setup(sim)
			var worst := ""
			for seg in l.solution + [{"stick": [0, 0], "duration": 20.0}]:
				for k in int(round(float(seg.duration) / Sim3D.DT)):
					if sim.state != Sim3D.State.PLAYING:
						break
					sim.step(Vector2(seg.stick[0], seg.stick[1]))
					if sim.just_gated >= 0 or world.is_following():
						world.snap_view()
					if k % 15 != 0:
						continue
					var p: Vector2 = world.camera.unproject_position(sim.centre())
					var ok := Rect2(Vector2(0, screen_size.y * 0.1), Vector2(screen_size) * Vector2(1, 0.9)).has_point(p)
					if not ok and worst == "":
						worst = "%s at %s (view %s) -> %s" % [l.id, sim.pos, sim.view_name(), p]
			check(worst == "", "%s: Bob on screen: %s" % [screen_size, worst])
			vp.queue_free()


func test_screen_wins_with_the_solution() -> void:
	var l: LevelData = _three_d_levels()[0]
	var screen: Control = LevelScreen3D.new()
	screen.setup(l, true, 24)
	tree.root.add_child(screen)
	await tree.process_frame
	check(screen._briefing.visible and not screen._started, "briefing first")
	var saved: ProgressModel = GameProgress.model
	GameProgress.model = ProgressModel.new()
	screen._start()
	check(screen.sim.run(l.solution) == Sim3D.State.WON, "solution wins on the screen's sim")
	screen._on_won()
	check(screen._result_body.text.contains("Clock star"), "clock star reported: %s" % screen._result_body.text)
	check(GameProgress.model.is_completed(l.id) and GameProgress.model.has_clock_star(l.id), "progress kept")
	GameProgress.model = saved
	GameProgress.save_progress()
	screen._restart()
	check(screen.sim.state == Sim3D.State.PLAYING and not screen._result.visible, "again resets")
	screen.queue_free()
