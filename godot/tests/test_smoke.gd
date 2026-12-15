extends TestCase
## Boot the real scenes headless and play a few frames, so script errors in
## the UI layer show up in CI and not on a phone.


func test_menu_and_every_level_screen_build() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	check(main.levels.size() >= 8, "levels loaded: %d" % main.levels.size())
	check(main._screen is MainMenu, "starts on the menu")
	for i in main.levels.size():
		main.play(i)
		await tree.process_frame
		var screen: LevelScreen = main._screen
		check(screen != null and screen.session != null, "level %d screen built" % i)
		for f in 5:
			await tree.process_frame
		check(screen.session.state != LevelSession.State.LOST, "level %d does not lose by itself" % i)
	main.show_menu()
	await tree.process_frame
	main.queue_free()
