extends TestCase
## The web page's loading screen (tools/web_shell.html) shows before the
## engine downloads, so it must stay tiny, self-contained and keep what the
## homeserver's router and the export rely on.

const SHELL := "res://tools/web_shell.html"
## The whole page, loading screen included (it is fetched before anything
## else on every visit, uncached). 24 KB raw is about 8.5 KB gzipped; the
## costumes generated from scenes/costumes.gd are about 1.4 KB of that.
const MAX_SHELL_BYTES := 24 * 1024


func _shell() -> String:
	return FileAccess.get_file_as_string(SHELL)


func test_export_uses_the_shell() -> void:
	var cfg := ConfigFile.new()
	check(cfg.load("res://export_presets.cfg") == OK, "export presets load")
	check(str(cfg.get_value("preset.0.options", "html/custom_html_shell", "")) == SHELL, "Web preset uses " + SHELL)


func test_shell_is_small_and_self_contained() -> void:
	var html := _shell()
	check(html.length() > 0, "shell exists")
	check(html.to_utf8_buffer().size() <= MAX_SHELL_BYTES, "%d bytes (budget %d)" % [html.to_utf8_buffer().size(),
			MAX_SHELL_BYTES])
	# No extra requests and nothing the CSP would block: no external URLs,
	# no images or fonts to fetch, no eval.
	for bad in ["http://", "https://", "<img", "url(", "@import", "eval(", "new Function"]:
		check(not html.contains(bad), "shell has no " + bad)


func test_shell_keeps_what_the_router_and_godot_need() -> void:
	var html := _shell()
	# router.py rewrites these to versioned URLs and adds preloads.
	for need in ["<head>", "</head>", '<script src="$GODOT_URL"></script>', "const GODOT_CONFIG = $GODOT_CONFIG;",
			"$GODOT_THREADS_ENABLED", 'id="canvas"', 'id="status"', "window.bobHere", "onProgress"]:
		check(html.contains(need), "shell contains " + need)
	# The loading screen's script runs before the engine script, so it shows
	# while bob.js is still downloading.
	check(html.find("window.bobLoader") < html.find('<script src="$GODOT_URL">'), "loader script comes before bob.js")
	check(html.contains("prefers-reduced-motion"), "respects reduced motion")
	# A broken loading screen must not keep the game from starting.
	check(html.contains("window.bobLoader || {"), "engine start falls back when the loader is missing")


func test_menu_bob_matches_hand_off() -> void:
	check(MainMenu.HERO_BOB_RADIUS > 0.0, "menu Bob has a radius to glide to")


func test_loader_costumes_match_the_game() -> void:
	# The loading screen's hats are generated from scenes/costumes.gd, so
	# they look like the menu's. Out of date? Run
	#   godot --headless --path godot -s tools/costume_svg_write.gd
	var svg: GDScript = load("res://tools/costume_svg.gd")
	var html := _shell()
	check(html.contains(svg.get("DRESS")), "the costume group squashes with Bob and has the ink defaults")
	var fresh: String = svg.call("patch", html)
	check(fresh != "" and fresh == html, "web_shell.html costume block is up to date (run tools/costume_svg_write.gd)")
	for kind in ["hat", "easter", "valentine", "halloween"]:
		check(html.contains('<g class="%s" display="none">' % kind), "shell has the %s costume" % kind)
		check(html.contains("|" + kind if kind != "hat" else "(hat|"), "the date picker knows " + kind)


## Tom (2026-12-18): the loading screen froze while the 3D engine started.
## Animations on the compositor keep Bob moving while the main thread is
## busy; the 3D switch page has its own lines and waits for the level.
func test_loader_keeps_moving_and_knows_the_3d_switch() -> void:
	var html := _shell()
	check(".done .bob svg{animation:" in html, "Bob keeps hopping after the last byte")
	check("@keyframes wt" in html, "the hop is a CSS animation")
	check("engine=3d" in html and "third dimension" in html, "own lines on the 3D switch page")
	check("three ? 12000 : 1500" in html, "a 3D level hands off itself, the timer is only a fallback")
