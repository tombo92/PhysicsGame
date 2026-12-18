extends SceneTree
## Dev helper: render a level after replaying part of its solution and save
## a PNG. Needs a display (xvfb-run works).
##   godot --path godot -s tools/screenshot.gd -- <level index|menu> <seconds of solution> <out.png>
##   godot --path godot -s tools/screenshot.gd -- intro<chapter index> <beat> <out.png>
## Pick a phone-like window with --resolution, e.g. --resolution 844x390.
## Add --dev for levels behind the "coming soon" lock.
## Level shots skip the briefing card unless a flag asks for a state:
##   brief    keep the briefing card open (what the player sees first)
##   empty    drain Bob's tank and hold a push on the stick (out of juice)
##   stick    hold a push on the stick (shows the tank ring)
##   stranded drain the tank and show the retry offer
##   settings open the settings card (levels and menu)
##   trophy   show a trophy toast with its surprise moment
## The menu takes egg:<name> to freeze an easter egg at 0.6 of its length.

func _init() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)


## 3D levels (Level3DScreen): replay `budget` s of the solution on its
## Sim3D, jumping to each new view; 99+ also shows the result card.
func _shoot_3d(screen: Control, budget: float, flags: Array) -> void:
	if "brief" in flags:
		return
	screen._start()
	var sim: Sim3D = screen.sim
	var t := 0.0
	for seg in screen.level.solution + [{"stick": [0, 0], "duration": 30.0 if budget >= 99.0 else 99.0}]:
		var d := minf(float(seg.duration), budget - t) if budget < 99.0 else float(seg.duration)
		for k in int(round(d / Sim3D.DT)):
			if sim.state != Sim3D.State.PLAYING:
				break
			sim.step(Vector2(seg.stick[0], seg.stick[1]))
			if sim.just_gated >= 0:
				screen._world.snap_view()
			screen._world._update_bob(Sim3D.DT)
		t += d
	screen._world.snap_view()
	if sim.state == Sim3D.State.WON:
		screen._on_won()
		screen._show_result()
	screen.set_process(false)
	screen._world.set_process(false)


func _go() -> void:
	var all := OS.get_cmdline_user_args()
	var flags := []
	var args := []
	for a in all:
		(flags if a in ["brief", "empty", "stick", "stranded", "settings", "trophy", "--dev"] \
				or a.begins_with("egg:") else args).append(a)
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
		if "sim" in screen:
			_shoot_3d(screen, float(args[1]), flags)
		elif not "brief" in flags:
			screen.close_briefing()
	if args[0] != "menu" and not args[0].begins_with("intro") and not "sim" in main._screen:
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
		if "empty" in flags or "stranded" in flags:
			s.fuel_left = 0.0
			screen._on_out_of_juice()
			screen._view.juice_low = true
		if "empty" in flags or "stick" in flags:
			var c: Vector2 = screen._view.global_position + screen._view.size * Vector2(0.72, 0.6)
			var input := root.get_node("BobInput")  # autoloads are not globals in -s scripts
			input.pointer_active = true
			input.pointer_anchor = c
			input.pointer_current = c + Vector2(60, -30)
			screen._view._tank_alpha = 1.0
			if "empty" in flags:
				screen._view.flash_empty()
		if "stranded" in flags:
			screen._show_stranded()
		screen.set_process(false)
		screen._update_hud()
		if s.state == LevelSession.State.WON:
			screen._on_won()
			screen._show_result()
		if args.size() > 3:
			screen._show_line(int(args[3]))
		if "brief" in flags:
			for f in 20:
				await process_frame
			screen._briefing.modulate.a = 1.0
			screen._brief_card.scale = Vector2.ONE
		if "trophy" in flags:
			screen._fx.trophy("look_down")
			screen._fx.moment("look_down")
			screen._fx.moment("zzz")
	for f in flags:
		if f.begins_with("egg:"):
			var menu = main._screen
			menu._egg = f.substr(4)
			menu._egg_t = 0.6 * float(load("res://scenes/easter_eggs.gd").DURATION.get(menu._egg, 2.0))
			menu.set_process(false)
			menu._hero.queue_redraw()
	if "settings" in flags:
		var panel = load("res://scenes/settings_panel.gd").open(main._screen)
		for f in 20:
			await process_frame
		panel._card.modulate.a = 1.0
		panel._card.scale = Vector2.ONE
	for f in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[2])
	quit()
