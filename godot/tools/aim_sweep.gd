extends SceneTree
## Dev helper for light levels: for every lamp, every mirror detent and
## every allowed beam direction (15 degree steps), print which receivers
## wake up and which doors open. Shows at a glance how many aims solve a
## level (and that the obvious "aim straight at it" does not).
##   godot --headless --path godot -s tools/aim_sweep.gd -- levels/light_02_bounce_off.json [socket] [-v]
## -v also prints the beam's corner points for each aim.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var level := LevelData.load_file("res://" + args[0])
	if not level.is_valid():
		print("INVALID: ", level.errors)
		quit(1)
		return
	var only := int(args[1]) if args.size() > 1 and args[1] != "-v" else -1
	var verbose := args.has("-v")
	var s := LevelSession.new(level)
	var light := s.optics()
	var detents := [[]]
	for m in light.mirrors:
		var next := []
		for combo in detents:
			for k in int(m.steps):
				next.append(combo + [k])
		detents = next
	for si in light.sockets.size():
		if only >= 0 and si != only:
			continue
		var sock: Dictionary = light.sockets[si]
		for combo in detents:
			var line := "socket %d detents %s:" % [si, combo]
			var hits := 0
			for k in range(-6, 7):
				for other in light.sockets:
					other.lit = false
				sock.lit = true
				sock.aim = OpticsModule._clamp_aim(sock.facing.angle() + k * OpticsModule.AIM_SNAP, sock.facing)
				for mi in light.mirrors.size():
					light.mirrors[mi].k = combo[mi]
				light._update_light()
				var lit := []
				for ri in light.receivers.size():
					if light.receivers[ri].lit:
						lit.append(ri)
				var opened := []
				for di in light.doors.size():
					if light.doors[di].open:
						opened.append("d%d" % di)
				for bi in light.bridges.size():
					if light.bridges[bi].solid:
						opened.append("b%d" % bi)
				var deg := roundi(rad_to_deg(sock.aim))
				if not lit.is_empty():
					hits += 1
					line += "\n  aim %4d deg: lit %s %s" % [deg, lit, opened]
				if verbose:
					var pts := []
					for b in light.beams:
						pts.append("%s(%.1f,%.1f)" % [b.colour[0], b.b.x, b.b.y])
					line += "\n    %4d: %s" % [deg, " ".join(pts)]
			print(line if hits > 0 or verbose else line + " nothing")
	quit()
