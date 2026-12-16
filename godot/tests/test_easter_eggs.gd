extends TestCase
## Bob's forms on the title screen and the rare easter eggs.


func test_every_form_has_a_look() -> void:
	var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/concept_graph.json"))
	for stage in cfg.evolution:
		check(str(stage.id) in BobForms.IDS, "%s has its own title-screen look" % stage.id)
		check(str(stage.get("blurb", "")) != "", "%s has a description" % stage.id)


func _on(y: int, m: int, d: int) -> String:
	return EasterEggs.costume({"year": y, "month": m, "day": d})


func test_costumes_follow_the_calendar() -> void:
	if EasterEggs.forced() != "":
		return
	check(_on(2026, 12, 1) == "hat" and _on(2026, 12, 26) == "hat", "Santa hat 1-26 December")
	check(_on(2026, 12, 27) == "" and _on(2026, 7, 10) == "", "no costume on ordinary days")
	check(_on(2027, 2, 14) == "valentine", "Valentine's Day")
	check(_on(2027, 10, 31) == "halloween", "Halloween")
	check(_on(2027, 2, 15) == "" and _on(2027, 10, 30) == "", "only on the day")


func test_easter_is_computed() -> void:
	for want in [[2024, 3, 31], [2025, 4, 20], [2026, 4, 5], [2027, 3, 28], [2038, 4, 25], [2285, 3, 22]]:
		var e := EasterEggs.easter_sunday(want[0])
		check(e.month == want[1] and e.day == want[2], "Easter %d is %d/%d (got %d/%d)" % [want[0], want[2], want[1],
				e.day, e.month])
	if EasterEggs.forced() == "":
		check(_on(2027, 3, 26) == "easter" and _on(2027, 3, 29) == "easter", "Good Friday to Easter Monday")
		check(_on(2027, 3, 25) == "" and _on(2027, 3, 30) == "", "not around it")
		check(_on(2026, 4, 3) == "easter", "Good Friday 2026")


func test_pi_day() -> void:
	check(EasterEggs.pi_day({"month": 3, "day": 14}), "14 March")
	if EasterEggs.forced() != "pi":
		check(not EasterEggs.pi_day({"month": 3, "day": 15}), "not 15 March")


func test_menu_eggs_are_rare_and_once_per_session() -> void:
	var used := EasterEggs.used
	EasterEggs.used = false
	check(EasterEggs.pick_menu_egg(0.01, 0.0, true) == "sneeze", "a low roll plays one")
	check(EasterEggs.pick_menu_egg(0.01, 0.99, true) == "ghost", "the second roll picks which")
	check(EasterEggs.pick_menu_egg(0.5, 0.0, true) == "", "usually nothing")
	check(EasterEggs.pick_menu_egg(0.01, 0.0, false) == "", "not before the first level is won")
	EasterEggs.used = true
	check(EasterEggs.pick_menu_egg(0.0, 0.0, true) == "", "at most one per session")
	EasterEggs.used = used
	for egg in EasterEggs.MENU_EGGS:
		check(EasterEggs.LINES.has(egg) and EasterEggs.DURATION.get(egg, 0.0) > 0.0, "%s has a line and a length" % egg)


func test_forms_and_eggs_draw() -> void:
	# Draw every form and every egg through its whole length on the real
	# menu; the runner fails the test on any script or engine error.
	for kind in ["hat", "easter", "valentine", "halloween"]:
		var main: Control = load("res://scenes/main.tscn").instantiate()
		tree.root.add_child(main)
		await tree.process_frame
		UiKit.costume = kind  # main sets today's on start
		var menu: MainMenu = main._screen
		for form in BobForms.IDS:
			menu._form = form
			for f in 3:
				menu._clock = f * 0.7
				menu._hero.queue_redraw()
				await tree.process_frame
		for egg in EasterEggs.MENU_EGGS:
			menu._egg = egg
			for f in 6:
				menu._egg_t = EasterEggs.DURATION[egg] * f / 6.0
				menu._hero.queue_redraw()
				await tree.process_frame
		menu._egg = ""
		main.queue_free()
	UiKit.costume = EasterEggs.costume()


func test_costumes_draw_at_every_detail_level() -> void:
	# Each costume has three detail levels (silhouette, medium, full) and
	# follows Bob's squash; draw them all, stretched and mid-animation.
	var c := Control.new()
	c.size = Vector2(400, 400)
	var sizes := [8.0, 11.0, Costumes.SILHOUETTE_R, 16.0, Costumes.FULL_R, 48.0]
	c.draw.connect(func():
		for kind in ["hat", "easter", "valentine", "halloween"]:
			UiKit.costume = kind
			for r in sizes:
				for st in [Vector2.ZERO, Vector2(0.4, 0), Vector2(0, -0.3)]:
					UiKit.draw_bob(c, Vector2(200, 200), r, Vector2.ZERO, st))
	tree.root.add_child(c)
	for clock in [0.0, 0.37, 1.9, 7.3]:
		UiKit.anim_clock = clock
		c.queue_redraw()
		await tree.process_frame
	UiKit.anim_clock = -1.0
	UiKit.costume = EasterEggs.costume()
	c.queue_free()
	check(Costumes.SILHOUETTE_R < Costumes.FULL_R, "detail levels are ordered")
