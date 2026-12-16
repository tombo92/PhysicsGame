extends TestCase
## Boot the real scenes headless and play a few frames, so script errors in
## the UI layer show up in CI and not on a phone.

const MAIN_SCENE := "res://scenes/main.tscn"


func test_menu_and_every_level_screen_build() -> void:
	var main: Control = load(MAIN_SCENE).instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	check(main.levels.size() >= 8, "levels loaded: %d" % main.levels.size())
	check(main._screen is MainMenu, "starts on the menu")
	for i in main.levels.size():
		main.play(i, false)
		await tree.process_frame
		var screen: LevelScreen = main._screen
		check(screen != null and screen.session != null, "level %d screen built" % i)
		for f in 5:
			await tree.process_frame
		check(screen.session.state != LevelSession.State.LOST, "level %d does not lose by itself" % i)
	main.show_menu()
	await tree.process_frame
	main.queue_free()


func test_first_level_of_a_chapter_opens_with_its_intro() -> void:
	Settings.forget_intros()
	var main: Control = load(MAIN_SCENE).instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	main.play(0)
	await tree.process_frame
	check(main._screen is StoryIntro, "level 1 starts with the chapter 1 intro")
	var intro: StoryIntro = main._screen
	# Tap through every beat: each tap first finishes the text, then moves on.
	for i in 40:
		intro._advance()
		await tree.process_frame
		if intro._done:
			break
	check(intro._done, "the intro can be tapped through to the end")
	check(Settings.has_seen("ch1_line"), "a finished intro is remembered")
	main.play(0)
	await tree.process_frame
	check(main._screen is LevelScreen, "a watched intro does not play again")
	main.play(1)
	await tree.process_frame
	check(main._screen is LevelScreen, "levels inside a chapter have no intro")
	main.queue_free()
	Settings.forget_intros()


func test_every_intro_scene_draws() -> void:
	var catalog := ChapterCatalog.load_default()
	for ch in catalog.chapters:
		var intro := StoryIntro.new()
		intro.chapter = ch
		tree.root.add_child(intro)
		for b in ch.intro.size():
			intro._show_beat(b)
			for f in 3:
				await tree.process_frame
		check(not intro._done, "%s still running" % ch.id)
		intro._finish()
		check(intro._done, "%s skips" % ch.id)
		intro.queue_free()
	Settings.forget_intros()
