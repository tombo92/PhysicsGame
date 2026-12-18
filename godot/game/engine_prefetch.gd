class_name EnginePrefetch
extends RefCounted
## Warms the browser cache with the 3D engine (docs/design/3d-entry.md §7.1)
## while the player is still in 2D levels, so the switch to a 3D level is a
## repeat visit: no 3.6 MB download behind the loading screen.
##
## "prefetch_3d_from" in res://levels/index.json names the level id from
## which the game starts fetching (the chapter before the first 3D one;
## move the key when the 3D chapter lands). Every level from there on
## triggers it, once per session. Only the web build on the 2D engine does
## anything; the 3D engine itself, desktop and tests do nothing.
##
## No JavaScript eval (the CSP forbids it): the page /game/bob?engine=3d
## is fetched, its preload links name the versioned engine files, and those
## are fetched with the same default request Godot's loader uses, so the
## browser serves them from cache later. Failures are silent: prefetching
## is only a head start.

const PAGE := "/game/bob?engine=3d"
const BASE := "/game/bob/play/"

static var _started := false
static var _keep: Array = []  # callbacks must outlive the promises


## True when level `id` comes at or after `from_id` in `ids`. An unknown
## `from_id` (key missing) never triggers.
static func is_due(id: String, ids: PackedStringArray, from_id: String) -> bool:
	var from := ids.find(from_id)
	var at := ids.find(id)
	return from >= 0 and at >= from


## The versioned engine files a 3D page preloads, as absolute paths. Only
## the engine's own .wasm and .js: the pack is shared with the 2D engine.
static func urls_from_page(html: String) -> PackedStringArray:
	var out := PackedStringArray()
	var re := RegEx.new()
	re.compile("href=\"(v/[A-Za-z0-9._-]+/bob\\.(?:wasm|js))\"")
	for m in re.search_all(html):
		var url := BASE + m.get_string(1)
		if url not in out:
			out.append(url)
	return out


static func maybe_start(level_id: String) -> bool:
	if not _can_start():
		return false
	var from := str(LevelCatalog._index().get("prefetch_3d_from", ""))
	var ids := PackedStringArray()
	for path in LevelCatalog.level_paths():
		ids.append(path.get_file().get_basename())
	if not is_due(level_id, _short_ids(ids), from):
		return false
	return start_now()


## Every level is open (Tom, 2026-12-18), so a player can reach the 3D
## chapter straight from the menu: the menu starts the prefetch once it has
## been on screen for MENU_DELAY seconds (main_menu.gd), and the engine
## switch itself starts it at the latest.
const MENU_DELAY := 4.0


static func _can_start() -> bool:
	return not _started and OS.has_feature("web") and not ClassDB.class_exists("Node3D")


static func start_now() -> bool:
	if not _can_start():
		return false
	var win = JavaScriptBridge.get_interface("window")
	if win == null:
		return false
	_started = true
	var got_page := JavaScriptBridge.create_callback(_on_page_response)
	var failed := JavaScriptBridge.create_callback(func(_a): pass)
	_keep.append_array([got_page, failed])
	win.fetch(PAGE).then(got_page).catch(failed)
	return true


## "mag_03_wire_loop" -> "mag_03", the form the index keys use.
static func _short_ids(files: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for f in files:
		var parts := f.split("_")
		out.append(parts[0] + "_" + parts[1] if parts.size() > 1 else f)
	return out


static func _on_page_response(args: Array) -> void:
	var response = args[0]
	var quiet := JavaScriptBridge.create_callback(func(_a): pass)
	_keep.append(quiet)
	var on_text := JavaScriptBridge.create_callback(_on_page_text)
	_keep.append(on_text)
	response.text().then(on_text).catch(quiet)


static func _on_page_text(args: Array) -> void:
	var win = JavaScriptBridge.get_interface("window")
	if win == null:
		return
	var quiet := JavaScriptBridge.create_callback(func(_a): pass)
	_keep.append(quiet)
	var drain := JavaScriptBridge.create_callback(_drain)
	_keep.append(drain)
	for url in urls_from_page(str(args[0])):
		win.fetch(url).then(drain).catch(quiet)


## Read the body to the end: an unread stream can stall before the browser
## has cached the whole file. The bytes stay in JavaScript.
static func _drain(args: Array) -> void:
	args[0].arrayBuffer()
