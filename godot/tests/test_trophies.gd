extends TestCase
## Trophies (docs/design/settings-trophies.md): the catalogue, the score for
## the arcade leaderboard, the watcher's rules, replays with every unlocked
## ability, and the ability eggs on the title screen.


func _level(id: String) -> LevelData:
	for path in LevelCatalog.level_paths():
		if path.get_file().begins_with(id):
			return LevelData.load_file(path)
	return null


func _watch(id: String, model := ProgressModel.new(), replay := false) -> TrophyWatcher:
	return TrophyWatcher.new(model, LevelSession.new(_level(id)), replay)


func test_catalogue_has_every_tier() -> void:
	var tiers := {}
	for id: String in Trophies.ALL:
		var t: Dictionary = Trophies.ALL[id]
		check(Trophies.POINTS.has(str(t.tier)), "%s has a known tier" % id)
		check(str(t.name) != "" and str(t.line) != "", "%s has a name and a line" % id)
		tiers[str(t.tier)] = true
	check(tiers.size() == 4, "easy to very hard: bronze, silver, gold and platinum")


func test_score_and_the_last_trophy() -> void:
	var m := ProgressModel.new()
	m.completed["a"] = true
	m.completed["b"] = true
	check(Trophies.score(m) == 2 * Trophies.LEVEL_POINTS, "levels count")
	check(Trophies.award(m, "nap") == PackedStringArray(["nap"]), "new trophy")
	check(Trophies.award(m, "nap").is_empty(), "only once")
	check(Trophies.score(m) == 200 + Trophies.POINTS.bronze, "trophies add points")
	for id: String in Trophies.ALL:
		if id not in ["all", "streak25"]:
			Trophies.award(m, id)
	check(not m.has_trophy("all"), "not before every other one")
	check(Trophies.award(m, "streak25") == PackedStringArray(["streak25", "all"]), "the last one brings Bob the Great")


func test_progress_keeps_trophies() -> void:
	var m := ProgressModel.new()
	m.award("skid")
	m.bump("streak", 3)
	var back := ProgressModel.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	check(back.has_trophy("skid") and back.stat("streak") == 3, "trophies and counters survive a save")
	check(ProgressModel.from_dict({"completed": []}).trophies.is_empty(), "old saves load")


func test_nap_after_fifteen_quiet_seconds() -> void:
	var w := _watch("mech_01")
	w.session.elapsed = 14.0
	check(w.tick().is_empty(), "not yet")
	w.session.elapsed = 15.5
	check(w.tick() == PackedStringArray(["nap"]), "Bob dozes off")
	check(w.moments.has("zzz"), "with the zzz")
	var pushed := _watch("mech_01")
	pushed.session.has_pushed = true
	pushed.session.elapsed = 20.0
	check(pushed.tick().is_empty(), "not after pushing")


func test_brake_in_mid_air() -> void:
	var w := _watch("mech_06", ProgressModel.new(), true)
	var s := w.session
	s.abilities = PackedStringArray(["brake"])
	s.bob.position = s.level.bob_start + Vector2(0, 3)
	s.bob.velocity = Vector2(1, 1)
	check(s.use_ability(), "the brake works")
	var got := w.ability_used("brake")
	check(got.has("skid") and got.has("look_down"), "skid and don't look down")
	check(w.moments.has("look_down"), "Bob looks down")
	var low := _watch("mech_06")
	low.session.bob.velocity = Vector2(1, 0)
	check(not low.ability_used("brake").has("look_down"), "not at the start height")


func test_flip_inside_the_magnet() -> void:
	var w := _watch("mag_04")
	var s := w.session
	for i in int(2.6 / LevelSession.DT):
		s._step()
	check(absf(s.em().b_field(s.bob.position)) > 0.0, "Bob is in the magnet")
	check(s.use_ability(), "flip works")
	check(w.ability_used("flip") == PackedStringArray(["contrarian"]), "contrarian")


func test_wins_and_streaks() -> void:
	var m := ProgressModel.new()
	var w := _watch("mech_01", m)
	w.session.elapsed = 1.0
	var got := w.won()
	check(got.has("first_win") and got.has("hurry"), "first win, in a hurry")
	check(not got.has("deja_vu"), "not yet a replay")
	m.completed[w.session.level.id] = true
	w.session.elapsed = 5.0
	check(w.won().has("deja_vu"), "deja vu")
	for i in 3:
		w.won()
	check(m.has_trophy("streak5"), "5 in a row")
	w.session.has_pushed = true
	w.restart()
	check(m.stat("streak") == 0, "restarting after pushing breaks the streak")


func test_juice_trophies() -> void:
	var w := _watch("mech_03")
	var s := w.session
	s.has_pushed = true
	s.elapsed = 5.0
	s.fuel_left = s.level.fuel * 0.8
	check(w.won().has("frugal"), "more than half left")
	s.fuel_left = s.level.fuel * 0.01
	check(w.won().has("last_drop"), "the last drop")
	s.elapsed = s.level.par_time - 0.1
	check(w.won().has("photo_finish"), "photo finish")


func test_losses() -> void:
	var m := ProgressModel.new()
	var w := _watch("mech_07", m)
	w.session.fail_reason = "hazard"
	for i in 9:
		check(w.lost().is_empty(), "not yet %d" % i)
	check(w.lost() == PackedStringArray(["ouch"]), "ten times ouch")


func test_replays_bring_unlocked_abilities() -> void:
	var known := PackedStringArray(["superposition"])
	var mech := _level("mech_06")
	check(Abilities.for_play(mech, known, false).is_empty(), "first try: only what the level allows")
	check(Abilities.for_play(mech, known, true) == PackedStringArray(["brake"]), "replay: the brake")
	check(Abilities.for_play(mech, PackedStringArray(), true).is_empty(), "nothing unlocked, nothing")
	known.append("induction")
	check(Abilities.for_play(_level("em_02"), known, true) == PackedStringArray(["flip"]), "charge levels: flip")
	check(Abilities.for_play(_level("mag_04"), known, true) == PackedStringArray(["flip"]), "own ability first")


func test_every_ability_has_an_egg_and_an_icon() -> void:
	check(EasterEggs.menu_pool().size() == EasterEggs.MENU_EGGS.size(), "no ability eggs for a beginner")
	check(EasterEggs.menu_pool(PackedStringArray(["superposition"])).has("skid"), "the brake egg after superposition")
	for egg: String in EasterEggs.ABILITY_EGGS:
		check(EasterEggs.LINES.has(egg) and EasterEggs.DURATION.has(egg), "%s has a line and a length" % egg)
	if EasterEggs.forced() == "":
		var all := PackedStringArray(EasterEggs.ABILITY_EGGS.values())
		var seen := {}
		for i in 100:
			seen[EasterEggs.pick_menu_egg(0.0, i / 100.0, true, all)] = true
		check(seen.size() == EasterEggs.MENU_EGGS.size() + EasterEggs.ABILITY_EGGS.size(), "every egg can play")



func test_clock_bar_counts_down_to_par() -> void:
	var s := LevelSession.new(_level("mech_02"))
	var bar := ClockBar.new(s)
	check(s.level.par_time > 0.0, "mech_02 has a par")
	check(bar.seconds_left() == int(ceilf(s.level.par_time)), "full at the start")
	s.elapsed = s.level.par_time - 0.5
	check(bar.seconds_left() == 1, "the last second")
	s.elapsed = s.level.par_time + 1.0
	check(bar.seconds_left() == -1, "star gone, no loss")
	check(s.state == LevelSession.State.PLAYING, "time never ends the level")
	bar.free()
