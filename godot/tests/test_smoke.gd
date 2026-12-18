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
	main.playable = main.levels.size()  # also the "coming soon" levels (dev view)
	for i in main.levels.size():
		main.play(i, false)
		await tree.process_frame
		if main.levels[i].dimensions == 3:
			var s3: Control = main._screen
			check(s3.sim != null, "level %d (3D) screen built" % i)
			s3._start()
			for f in 5:
				await tree.process_frame
			check(s3.sim.state != Sim3D.State.LOST, "level %d (3D) does not lose by itself" % i)
			continue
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


func test_coming_soon_levels_cannot_be_reached() -> void:
	var saved: ProgressModel = GameProgress.model
	GameProgress.model = ProgressModel.new()
	var main: Control = load(MAIN_SCENE).instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	var n: int = main.playable
	check(n == LevelCatalog.playable_count(main.levels, false), "players get the index's playable levels")
	if n >= main.levels.size():
		main.queue_free()
		GameProgress.model = saved
		return  # nothing is "coming soon" right now
	# Even a save that has every level done (an older version had them all open).
	for l: LevelData in main.levels:
		GameProgress.model.completed[l.id] = true
	main.show_menu()
	await tree.process_frame
	var menu: MainMenu = main._screen
	for i in main.levels.size():
		check(menu._is_unlocked(i) == (i < n), "level %d unlocked only if before %d" % [i + 1, n])
	check(menu._next_level() < n, "Play/Continue stays on a playable level")
	var cards := menu.find_children("*", "LevelCard", true, false)
	check(cards.size() == main.levels.size(), "every level has a card")
	for c: LevelCard in cards:
		var locked := c.number > n
		check(c.soon == locked and (c.disabled or not locked), "card %d coming soon = %s" % [c.number, locked])
	# The last playable level has no "Next level", and a locked one never opens.
	main.play(n - 1, false)
	await tree.process_frame
	check(main._screen is LevelScreen and not main._screen.has_next, "no Next level after level %d" % n)
	main.play(n, false)
	await tree.process_frame
	check(main._screen is MainMenu, "a coming-soon level shows the menu instead")
	main.queue_free()
	GameProgress.model = saved
