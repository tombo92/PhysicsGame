extends SceneTree
## Rewrites the costume block of tools/web_shell.html from scenes/costumes.gd
## (see tools/costume_svg.gd).
##   godot --headless --path godot -s tools/costume_svg_write.gd

const SHELL := "res://tools/web_shell.html"


func _init() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)


func _go() -> void:
	var html := FileAccess.get_file_as_string(SHELL)
	var fresh: String = load("res://tools/costume_svg.gd").patch(html)
	if fresh == html:
		print("web_shell.html: costumes already up to date")
	else:
		var f := FileAccess.open(SHELL, FileAccess.WRITE)
		f.store_string(fresh)
		f.close()
		print("web_shell.html: costumes rewritten")
	quit()
