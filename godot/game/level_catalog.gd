class_name LevelCatalog
extends RefCounted
## The ordered list of levels, read from res://levels/index.json.
##
## An explicit index (rather than a directory scan) keeps the order under
## the designer's control and works the same inside exported .pck files.

const INDEX_PATH := "res://levels/index.json"
const LEVEL_DIR := "res://levels/"


static func level_paths() -> PackedStringArray:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH))
	var out := PackedStringArray()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("LevelCatalog: %s is missing or malformed" % INDEX_PATH)
		return out
	for name in parsed.get("levels", []):
		out.append(LEVEL_DIR + str(name))
	return out


static func load_all() -> Array[LevelData]:
	var levels: Array[LevelData] = []
	for path in level_paths():
		var level := LevelData.load_file(path)
		if level.is_valid():
			levels.append(level)
		else:
			push_error("LevelCatalog: skipping %s: %s" % [path, "; ".join(level.errors)])
	return levels
