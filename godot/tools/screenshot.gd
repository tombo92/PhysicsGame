extends SceneTree
## Dev helper: render a level after replaying part of its solution and save
## a PNG. Needs a display (xvfb-run works).
##   godot --path godot -s tools/screenshot.gd -- <level index|menu> <seconds of solution> <out.png>
##   godot --path godot -s tools/screenshot.gd -- intro<chapter index> <beat> <out.png>
## Pick a phone-like window with --resolution, e.g. --resolution 844x390.

func _init() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	if args[0].begins_with("intro"):
		# intro<chapter>  <beat>  out.png  e.g. intro1 2 /tmp/x.png
		main.show_intro(main.chapters.chapters[int(args[0].substr(5))], -1)
		await process_frame
		main._screen._show_beat(int(args[1]))
		main._screen._clock = 5.0
		for f in 70:
			await process_frame
	elif args[0] != "menu":
		var i := int(args[0])
		main.play(i, false)
		await process_frame
		var screen = main._screen
		var s: LevelSession = screen.session
		s.reset()  # replay from a clean start, whatever the first frame did
		var budget := float(args[1])
		var t := 0.0
		for seg in s.level.solution:
			var d := minf(float(seg.duration), budget - t)
			if d <= 0.0:
				break
			s.set_push(Vector2(seg.push[0], seg.push[1]))
			for k in int(d / LevelSession.DT):
				if s.state != LevelSession.State.PLAYING:
					break
				s._step()
				if k % 4 == 0:
					screen._view._trail.append(s.bob.position)
			t += d
		if budget >= 99.0:
			s.run_solution([], 40.0)  # coast to the end: shows the result card
		set_pause(false)
		screen.set_process(false)
		screen._update_hud()
		if s.state == LevelSession.State.WON:
			screen._on_won()
			screen._show_result()
		if args.size() > 3:
			screen._show_line(int(args[3]))
	for f in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[2])
	quit()
