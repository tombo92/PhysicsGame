extends TestCase
## The 3D engine prefetch (docs/design/3d-entry.md §7.1) and the portrait
## following camera of the 3D spike.

const Sim := preload("res://spike3d/spike_sim.gd")

const IDS := ["mech_01", "mag_01", "mag_02", "mag_03", "mag_04", "rad_01"]


func test_due_from_the_named_level_on() -> void:
	var ids := PackedStringArray(IDS)
	check(not EnginePrefetch.is_due("mech_01", ids, "mag_03"), "not in the first level")
	check(not EnginePrefetch.is_due("mag_02", ids, "mag_03"), "not just before")
	check(EnginePrefetch.is_due("mag_03", ids, "mag_03"), "from the named level")
	check(EnginePrefetch.is_due("rad_01", ids, "mag_03"), "and every later one")
	check(not EnginePrefetch.is_due("mag_03", ids, ""), "no key, no prefetch")
	check(not EnginePrefetch.is_due("mag_03", ids, "nope_99"), "unknown key, no prefetch")


func test_index_key_names_a_real_level() -> void:
	var from := str(LevelCatalog._index().get("prefetch_3d_from", ""))
	var ids := PackedStringArray()
	for path in LevelCatalog.level_paths():
		var level := LevelData.load_file(path)
		ids.append(level.id)
	check(from != "" and from in ids, "prefetch_3d_from '%s' is a level in the index" % from)
	var short := EnginePrefetch._short_ids(PackedStringArray(["mag_03_wire_loop", "intro"]))
	check(short[0] == "mag_03" and short[1] == "intro", "file names shorten to level ids")


func test_urls_are_the_versioned_engine_files_only() -> void:
	var html := '<head><base href="/game/bob/play/">'
	html += '<link rel="preload" href="v/ab12-cd/bob.wasm" as="fetch" crossorigin>'
	html += '<link rel="preload" href="v/9f.7/bob.pck" as="fetch" crossorigin></head>'
	html += '<script src="v/ab12-cd/bob.js"></script>'
	var urls := EnginePrefetch.urls_from_page(html)
	check(urls.size() == 1 and urls[0] == "/game/bob/play/v/ab12-cd/bob.wasm", "wasm found, pack left out: %s" % [urls])
	check(EnginePrefetch.urls_from_page("<html>nothing</html>").is_empty(), "no links, no urls")
	var absolute := EnginePrefetch.urls_from_page('href="http://evil.test/v/x/bob.wasm"')
	check(absolute.is_empty(), "absolute urls are ignored")


func test_does_nothing_off_the_web() -> void:
	check(not EnginePrefetch.maybe_start("mag_03"), "desktop and tests never start it")
	check(not EnginePrefetch.start_now(), "nor does the menu's early start")
	check(EnginePrefetch.MENU_DELAY > 0.0 and EnginePrefetch.MENU_DELAY <= 10.0, "the menu starts it after a short wait")


func test_follow_focus_stays_inside_the_world() -> void:
	var span := 11.0
	var lo := Sim.WORLD.position.x + span * 0.5
	var hi := Sim.WORLD.end.x - span * 0.5
	check(is_equal_approx(Sim.follow_focus_x(Sim.WORLD.position.x, span), lo), "left wall: window touches it")
	check(is_equal_approx(Sim.follow_focus_x(Sim.WORLD.end.x, span), hi), "right wall: window touches it")
	var mid := (lo + hi) * 0.5
	check(is_equal_approx(Sim.follow_focus_x(mid, span), mid), "in between: Bob in the middle")
	var wide := Sim.follow_focus_x(3.0, 100.0)
	check(is_equal_approx(wide, Sim.WORLD.get_center().x), "world narrower than the window: centred")
