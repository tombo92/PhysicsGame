extends Node
## Player preferences that are not game progress: sound on/off and which
## story intros have already been watched. Saved next to the progress file.

const SAVE_PATH := "user://settings.json"

signal changed

var sound_on := true
var seen_intros := PackedStringArray()


func _ready() -> void:
	load_settings()


func set_sound(on: bool) -> void:
	sound_on = on
	save_settings()
	changed.emit()


func has_seen(intro_id: String) -> bool:
	return intro_id in seen_intros


func mark_seen(intro_id: String) -> void:
	if intro_id not in seen_intros:
		seen_intros.append(intro_id)
		save_settings()


func forget_intros() -> void:
	seen_intros = PackedStringArray()
	save_settings()


func load_settings() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	sound_on = bool(parsed.get("sound_on", true))
	seen_intros = PackedStringArray(parsed.get("seen_intros", []))


func save_settings() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Settings: could not write %s" % SAVE_PATH)
		return
	f.store_string(JSON.stringify({"sound_on": sound_on, "seen_intros": Array(seen_intros)}, "  "))
