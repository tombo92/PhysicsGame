extends TestCase
## The level screen's own behaviour: the briefing card that holds every
## level until it is dismissed, the empty-tank feedback, and the bounce
## pad's spring. Frames are stepped by hand with a fixed delta.

const DT := 1.0 / 60.0


func _open(index: int) -> LevelScreen:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	main.play(index, false)
	await tree.process_frame
	var screen: LevelScreen = main._screen
	screen.set_process(false)
	return screen


func _run(screen: LevelScreen, seconds: float) -> void:
	for i in int(seconds / DT):
		screen._process(DT)
		screen._view._process(DT)


func _close(screen: LevelScreen) -> void:
	Input.action_release("push_left")
	Input.action_release("push_right")
	screen.get_parent().queue_free()
	await tree.process_frame


func test_briefing_holds_the_level_until_dismissed() -> void:
	var saved: Dictionary = GameProgress.model.completed.duplicate()
	GameProgress.model.completed.erase("mech_11")
	var screen: LevelScreen = await _open(10)
	check(screen.briefing_open and screen.paused, "the briefing opens with the level")
	check(screen._brief_lines.visible, "an unsolved level shows Bob's story lines")
	Input.action_press("push_right")
	_run(screen, 1.0)
	near(screen.session.elapsed, 0.0, 0.0001, "nothing moves behind the briefing")
	check(not screen.session.has_pushed, "pushes do not reach Bob while briefed")
	screen.close_briefing()
	_run(screen, 0.5)
	check(screen.session.elapsed > 0.4 and screen.session.has_pushed, "Let's go starts the level at once")
	screen._restart()
	check(not screen.briefing_open and not screen.paused, "a restart does not brief again")
	screen._help_button.pressed.emit()
	check(screen.briefing_open and screen.paused, "the ? button reopens the briefing and pauses")
	var t := screen.session.elapsed
	_run(screen, 0.5)
	near(screen.session.elapsed, t, 0.0001, "reopened briefing pauses the clock")
	screen.close_briefing()
	screen.session.state = LevelSession.State.WON
	screen._resolved = true
	screen._help_button.pressed.emit()
	check(not screen.briefing_open, "no briefing over a won level")
	await _close(screen)
	GameProgress.model.completed["mech_11"] = true
	screen = await _open(10)
	check(screen.briefing_open and not screen._brief_lines.visible, "a solved level gets the short briefing")
	await _close(screen)
	GameProgress.model.completed = saved


func test_empty_tank_is_unmistakable_and_offers_retry() -> void:
	# mech_11: Bob stands on a cliff by the left wall; pushing left only
	# burns juice, then he sits there with nothing left.
	var screen: LevelScreen = await _open(10)
	screen.close_briefing()
	Input.action_press("push_left")
	_run(screen, 0.4)
	check(screen._view._tank_alpha > 0.5, "the tank ring shows around Bob while pushing")
	_run(screen, screen.level.fuel * (1.0 - LevelScreen.JUICE_LOW) - 0.3)
	check(screen._juice_warned >= 1 and screen._view.juice_low,
		"low juice warns at %d %%" % int(LevelScreen.JUICE_LOW * 100))
	_run(screen, 1.0)
	check(screen.session.fuel_left <= 0.0, "the tank runs dry")
	check(screen._view.out_of_juice and screen._fuel_label.text == "empty", "empty is shown on Bob, stick and gauge")
	screen._empty_nudge = 0.0
	screen._view._empty_flash = 0.0
	_run(screen, DT)
	check(screen._view._empty_flash > 0.0, "pushing an empty tank answers at once")
	Input.action_release("push_left")
	check(not screen.is_stranded(), "no retry offer while Bob still moves")
	await _close(screen)
	# mech_03 (1D, no gravity): Bob standing still with an empty tank will
	# never move again.
	screen = await _open(2)
	screen.close_briefing()
	screen.session.fuel_left = 0.0
	_run(screen, LevelScreen.STRANDED_AFTER * 0.5)
	check(not screen.is_stranded(), "no retry offer before Bob has settled")
	_run(screen, LevelScreen.STRANDED_AFTER)
	check(screen.is_stranded(), "stuck with no juice: retry is offered")
	check(screen.session.state == LevelSession.State.PLAYING, "the offer does not end the level by itself")
	screen._stranded.pressed.emit()
	check(not screen.is_stranded() and screen.session.fuel_fraction() == 1.0, "retry refills and restarts")
	check(not screen._view.out_of_juice, "retry clears the empty look")
	await _close(screen)


func test_coasting_without_juice_is_not_stranded() -> void:
	# mech_03 (1D): a short push, then Bob glides on: still winnable.
	var screen: LevelScreen = await _open(2)
	screen.close_briefing()
	Input.action_press("push_right")
	_run(screen, screen.level.fuel + 0.2)
	Input.action_release("push_right")
	_run(screen, 2.0)
	check(screen.session.fuel_left <= 0.0 and not screen.is_stranded(), "a gliding Bob is not stranded")
	await _close(screen)


func test_bounce_pad_rings_like_a_damped_spring() -> void:
	var screen: LevelScreen = await _open(10)
	screen.close_briefing()
	var view := screen._view
	# The stored solution drops Bob onto the pad.
	Input.action_press("push_right")
	_run(screen, 2.1)
	Input.action_release("push_right")
	var hit := false
	for i in 240:
		_run(screen, DT)
		if view._pad_hits.has(1):
			hit = true
			break
	check(hit, "landing on the pad registers a hit")
	if hit:
		var u: float = view._pad_hits[1].u
		var a: float = view._pad_hits[1].a
		view._pad_hits[1].t = 0.0
		var idle := WorldView.PAD_IDLE_PX
		check(view.pad_dip(1, u) > a - idle - 0.01, "the pad dips under Bob on impact")
		view._pad_hits[1].t = 1.0 / (2.0 * WorldView.PAD_HZ)
		check(view.pad_dip(1, u) < 0.0, "and springs back past rest half a swing later")
		view._pad_hits[1].t = 0.45
		check(absf(view.pad_dip(1, u)) < idle + 0.5, "the ring has died down after 0.45 s")
	await _close(screen)


## Tom (2026-12-18): the result card showed Bob with a face and a hat after
## level 1, while he is still a point there. Every Bob on the screen (card,
## speech bubble, briefing) is drawn in the level's form, or the form he
## just reached if that is further on.
func test_result_card_shows_bob_in_his_form() -> void:
	var saved: ProgressModel = GameProgress.model
	GameProgress.model = ProgressModel.new()
	var screen: LevelScreen = await _open(0)
	check(screen.level.dimensions == 1, "level 1 is 1D")
	near(screen._result.form, UiKit.FORM_DOT, 0.001, "a 1D level shows the point before any win")
	screen._on_won()
	check(screen._result.title() == "Bob evolved!", "level 1 evolves Bob")
	check(screen._result.idea().begins_with("New idea: position"),
			"the new idea has its own box: %s" % screen._result.idea())
	check(not screen._result.body().contains("New idea"), "and is not repeated in the story text")
	near(screen._result.form, UiKit.FORM_DOT, 0.001, "Moving Bob is still a point on the card")
	GameProgress.model = saved
	GameProgress.save_progress()
	await _close(screen)
	screen = await _open(4)
	check(screen.level.dimensions == 2, "level 5 is 2D")
	near(screen._result.form, UiKit.FORM_DISC, 0.001, "a 2D level shows the disc")
	await _close(screen)


## Tom (2026-12-18): levels unlock one at a time up to the first 3D level
## (26 since Parking Spot); after it they are "coming soon". The admin
## (?dev=1) opens every level.
func test_levels_unlock_one_at_a_time_and_none_is_coming_soon() -> void:
	var saved: ProgressModel = GameProgress.model
	GameProgress.model = ProgressModel.new()
	var menu := MainMenu.new()
	menu.levels = LevelCatalog.load_all()
	menu.playable = LevelCatalog.playable_count(menu.levels, false)
	check(menu.playable == 26, "levels 1-26 are playable")
	check(menu._is_unlocked(0) and not menu._is_unlocked(1), "a fresh save opens only level 1")
	check(not menu._is_unlocked(24), "level 25 waits for level 24")
	for i in 24:
		GameProgress.model.completed[menu.levels[i].id] = true
	check(menu._is_unlocked(24) and not menu._is_unlocked(25), "finishing level 24 opens level 25, not 26")
	GameProgress.model.completed[menu.levels[24].id] = true
	check(menu._is_unlocked(25) and not menu._is_unlocked(26), "finishing 25 opens 26 (3D)")
	GameProgress.model.completed[menu.levels[25].id] = true
	check(not menu._is_unlocked(26), "level 27 stays coming soon after finishing 26")
	var last := menu.levels.size() - 1
	for i in last:
		GameProgress.model.completed[menu.levels[i].id] = true
	check(not menu._is_unlocked(last), "even a save with everything done keeps 27+ closed")
	GameProgress.model = ProgressModel.new()
	menu.admin = true
	check(menu._is_unlocked(last), "the admin opens every level")
	menu.free()
	GameProgress.model = saved
