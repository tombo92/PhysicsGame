extends SceneTree
## Dev helper: a contact sheet of Bob in every costume at the sizes the game
## uses (title screen, level, briefing icon) so art changes can be judged
## up close and small at once. Needs a display (xvfb-run works).
##   godot --path godot --resolution 860x1100 -s tools/costume_sheet.gd -- out.png [seconds]
## `seconds` sets the animation clock (default 0.8) to catch a pose.
## Add `zoom` for one big Bob per costume (e.g. --resolution 1600x520).
## Add `forms` for Bob growing from dot to disc to head and body (--resolution 1200x700).
## Add `evolution` for every concept_graph form as the title screen shows it (--resolution 1600x1500).

func _init() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)


func _go() -> void:
	var args := Array(OS.get_cmdline_user_args())
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var sheet: Control = load("res://tools/costume_sheet_view.gd").new()
	sheet.zoom = "zoom" in args
	sheet.forms = "forms" in args
	sheet.evolution = "evolution" in args
	args = args.filter(func(a): return a not in ["zoom", "forms", "evolution"])
	sheet.clock = float(args[1]) if args.size() > 1 else 0.8
	sheet.size = Vector2(root.size)
	root.add_child(sheet)
	var kit: GDScript = load("res://scenes/ui_kit.gd")
	kit.set("anim_clock", float(args[1]) if args.size() > 1 else 0.8)
	for f in 10:
		await process_frame
	sheet.queue_redraw()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	quit()
