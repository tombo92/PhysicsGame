extends Node
## Saves and loads ProgressModel to user://, and owns the concept graph.

const SAVE_PATH := "user://progress.json"

var model := ProgressModel.new()
var graph: ConceptGraph


func _ready() -> void:
	graph = ConceptGraph.load_default()
	load_progress()
	_sync_colour()


func current_stage() -> Dictionary:
	return graph.stage_for(model.physics_known)


func complete(level: LevelData, beat_par := false) -> Dictionary:
	var result := model.complete(level, graph, beat_par)
	_sync_colour()
	save_progress()
	return result


func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		model = ProgressModel.from_dict(parsed)
	_sync_colour()


## The world keeps its colour once Bob has met the prism (chapter 7), and
## Bob wears the mark of the form he has reached (UiKit.form_mark).
func _sync_colour() -> void:
	Palette.colour = 1.0 if model.physics_known.has("colour") else 0.0
	if graph != null:
		UiKit.form_mark = str(current_stage().get("id", ""))


func save_progress() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("GameProgress: could not write %s" % SAVE_PATH)
		return
	f.store_string(JSON.stringify(model.to_dict(), "  "))


func reset_progress() -> void:
	model = ProgressModel.new()
	_sync_colour()
	save_progress()
