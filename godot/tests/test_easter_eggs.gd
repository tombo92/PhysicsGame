extends TestCase
## Bob's forms on the title screen and the rare easter eggs.


func test_every_form_has_a_look() -> void:
	var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/concept_graph.json"))
	for stage in cfg.evolution:
		check(str(stage.id) in BobForms.IDS, "%s has its own title-screen look" % stage.id)
		check(str(stage.get("blurb", "")) != "", "%s has a description" % stage.id)


func test_santa_hat_only_in_december() -> void:
	check(EasterEggs.santa_season({"month": 12, "day": 1}), "1 December")
	check(EasterEggs.santa_season({"month": 12, "day": 26}), "26 December")
	if EasterEggs.forced() != "hat":
		check(not EasterEggs.santa_season({"month": 12, "day": 27}), "not after Boxing Day")
		check(not EasterEggs.santa_season({"month": 7, "day": 10}), "not in July")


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
	UiKit.santa_hat = true
	var main: Control = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await tree.process_frame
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
	UiKit.santa_hat = EasterEggs.santa_season()
	main.queue_free()
