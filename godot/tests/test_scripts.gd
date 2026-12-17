extends TestCase
## Every script in the project must compile. A type-inference error in one
## view (gas_view.gd, 2026-12-17) stopped world_view.gd from loading, so no
## level drew at all, and the whole suite still passed: Godot only prints
## compile errors, it does not fail the scenes that use the broken script.

const SKIP := ["res://.godot", "res://spike3d"]


func test_every_script_compiles() -> void:
	var paths := _scripts("res://")
	check(paths.size() > 50, "found the scripts: %d" % paths.size())
	var broken := []
	for p in paths:
		var s := ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REUSE) as GDScript
		if s == null or not s.can_instantiate():
			broken.append(p)
	check(broken.is_empty(), "scripts that do not compile: %s" % [broken])


func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	if dir.trim_suffix("/") in SKIP:
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			out.append_array(_scripts(dir.path_join(d)))
	return out
