extends Node
## Saves and loads ProgressModel to user://, and owns the concept graph.

const SAVE_PATH := "user://progress.json"

var model := ProgressModel.new()
var graph: ConceptGraph


func _ready() -> void:
	graph = ConceptGraph.load_default()
	load_progress()


func current_stage() -> Dictionary:
	return graph.stage_for(model.physics_known)


func complete(level: LevelData) -> Dictionary:
	var result := model.complete(level, graph)
	save_progress()
	return result


func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		model = ProgressModel.from_dict(parsed)


func save_progress() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("GameProgress: could not write %s" % SAVE_PATH)
		return
	f.store_string(JSON.stringify(model.to_dict(), "  "))


func reset_progress() -> void:
	model = ProgressModel.new()
	save_progress()
