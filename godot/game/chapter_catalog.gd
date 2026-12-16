class_name ChapterCatalog
extends RefCounted
## Story chapters, read from res://data/chapters.json. A chapter is one
## topic of the game (a slice of a physics domain), groups a run of levels
## and opens with an animated intro: a list of beats, each an animated
## scene id (drawn by StoryIntro) plus one line of Bob's story.
##
## Adding a topic is data only, unless it needs a new kind of scene.

const PATH := "res://data/chapters.json"

var chapters: Array[Dictionary] = []


static func load_default() -> ChapterCatalog:
	var c := ChapterCatalog.new()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ChapterCatalog: %s is missing or malformed" % PATH)
		return c
	for ch in parsed.get("chapters", []):
		if typeof(ch) == TYPE_DICTIONARY:
			c.chapters.append(ch)
	return c


## The chapter a level belongs to, or an empty dictionary.
func chapter_for(level_id: String) -> Dictionary:
	for ch in chapters:
		if level_id in ch.get("levels", []):
			return ch
	return {}


## True when this level is where its chapter starts (the intro plays here).
func opens_chapter(level_id: String) -> bool:
	var ch := chapter_for(level_id)
	return not ch.is_empty() and ch.levels.size() > 0 and str(ch.levels[0]) == level_id


## Problems that would break the game, as readable strings (for tests).
func validate(level_ids: PackedStringArray, known_scenes: PackedStringArray) -> PackedStringArray:
	var errors := PackedStringArray()
	var seen := {}
	for ch in chapters:
		var id := str(ch.get("id", ""))
		if id == "":
			errors.append("chapter without id")
		for key in ["title", "kicker"]:
			if str(ch.get(key, "")) == "":
				errors.append("%s: missing %s" % [id, key])
		var beats: Array = ch.get("intro", [])
		if beats.is_empty():
			errors.append("%s: intro has no beats" % id)
		for b in beats:
			if str(b.get("scene", "")) not in known_scenes:
				errors.append("%s: unknown scene '%s'" % [id, b.get("scene", "")])
			if str(b.get("text", "")) == "":
				errors.append("%s: a beat has no text" % id)
		for l in ch.get("levels", []):
			if str(l) not in level_ids:
				errors.append("%s: unknown level '%s'" % [id, l])
			if seen.has(str(l)):
				errors.append("%s: level '%s' is in two chapters" % [id, l])
			seen[str(l)] = true
	return errors
