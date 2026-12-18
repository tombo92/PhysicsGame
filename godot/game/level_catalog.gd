class_name LevelCatalog
extends RefCounted
## The ordered list of levels, read from res://levels/index.json.
##
## An explicit index (rather than a directory scan) keeps the order under
## the designer's control and works the same inside exported .pck files.
##
## "coming_soon_from" in the index names the first level that players can't
## play yet: it and every level after it show as "coming soon" in the menu.
## Delete the key to open everything. Developers open them all with ?dev=1
## in the page URL (web) or `-- --dev` on the command line.

const INDEX_PATH := "res://levels/index.json"
const LEVEL_DIR := "res://levels/"


static func level_paths() -> PackedStringArray:
	var parsed := _index()
	var out := PackedStringArray()
	if parsed.is_empty():
		push_error("LevelCatalog: %s is missing or malformed" % INDEX_PATH)
		return out
	for name in parsed.get("levels", []):
		out.append(LEVEL_DIR + str(name))
	return out


static func _index() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## How many levels, from the start of `levels`, players may play. The rest
## are "coming soon".
static func playable_count(levels: Array[LevelData], dev := dev_mode()) -> int:
	if dev:
		return levels.size()
	return playable_before(levels, str(_index().get("coming_soon_from", "")))


static func playable_before(levels: Array[LevelData], first_soon: String) -> int:
	for i in levels.size():
		if first_soon != "" and levels[i].id == first_soon:
			return i
	return levels.size()


## Developer switch: ?dev=1 in the page URL, or `--dev` after `--` locally.
static func dev_mode() -> bool:
	if "--dev" in OS.get_cmdline_user_args():
		return true
	if OS.has_feature("web"):
		var loc = JavaScriptBridge.get_interface("location")
		if loc != null:
			return "dev=1" in str(loc.search)
	return false


## May this player wipe the saved progress? On the arcade the page carries
## <meta name="bob-admin"> only when the server saw an admin session (the
## router sets it; nothing in the page can); off the web (desktop, tests)
## there is no arcade to protect.
static func may_reset_progress() -> bool:
	if not OS.has_feature("web"):
		return true
	var doc = JavaScriptBridge.get_interface("document")
	return doc != null and doc.querySelector('meta[name="bob-admin"]') != null


static func load_all() -> Array[LevelData]:
	var levels: Array[LevelData] = []
	for path in level_paths():
		var level := LevelData.load_file(path)
		if level.is_valid():
			levels.append(level)
		else:
			push_error("LevelCatalog: skipping %s: %s" % [path, "; ".join(level.errors)])
	return levels
