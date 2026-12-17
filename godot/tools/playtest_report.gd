extends SceneTree
## Dev helper: a numbers-only playtest of levels, one line of JSON per level.
## For each level it measures what a careful human would notice by playing:
##   sol      stored solution: state, time, juice left, par time, clock star
##   idle     doing nothing (must lose or never win)
##   jitter   share of near-miss replays that still win (durations ±0.1/0.2 s,
##            directions ±8°/±15°, everything rounded to 0.1 s like a thumb)
##   windows  per pushing segment: longest winning run of its duration
##            (0.05 s steps, ±0.8 s); the tightest one is the level's timing
##   simple   one straight full push in 16 directions x 0.1..4 s: how many win
##            (a lot = the lesson can be skipped)
##   random   random plans (search_solution style) that win, and the best one
##   coast    seconds the level runs after the solution until it is decided
##   gap      shortest distance from the solution path to a hazard (m)
##   godot --headless --path godot -s tools/playtest_report.gd -- [from] [to] [random tries] [--dev]

const JITTER_DT := [-0.2, -0.1, 0.1, 0.2]
const JITTER_DEG := [-15.0, -8.0, 8.0, 15.0]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var files: Array = JSON.parse_string(
			FileAccess.get_file_as_string("res://levels/index.json")).levels
	var from := int(args[0]) if args.size() > 0 else 0
	var to := int(args[1]) if args.size() > 1 else files.size() - 1
	var tries := int(args[2]) if args.size() > 2 else 400
	for i in range(from, mini(to, files.size() - 1) + 1):
		var level := LevelData.load_file("res://levels/" + files[i])
		print(JSON.stringify(_report(i, level, tries)))
	quit()


func _run(level: LevelData, plan: Array) -> LevelSession:
	var s := LevelSession.new(level)
	s.run_solution(plan, 40.0)
	return s


func _won(level: LevelData, plan: Array) -> bool:
	return _run(level, plan).state == LevelSession.State.WON


func _report(i: int, level: LevelData, tries: int) -> Dictionary:
	var r := {"i": i, "id": level.id, "title": level.title, "fuel": level.fuel,
			"par": level.par_time, "abilities": level.abilities}
	var sol := level.solution
	var s := _run(level, sol)
	r.sol = {"state": LevelSession.State.keys()[s.state], "t": snappedf(s.elapsed, 0.01),
			"fuel_left": snappedf(s.fuel_left, 0.01) if s.fuel_left != INF else -1,
			"star": s.beat_par(), "why": s.fail_reason}
	var plan_t := 0.0
	for seg in sol:
		plan_t += float(seg.get("duration", 0.0))
	r.coast = snappedf(s.elapsed - plan_t, 0.01)
	r.gap = _hazard_gap(level, sol)
	var idle := _run(level, [])
	r.idle = LevelSession.State.keys()[idle.state] + ("/" + idle.fail_reason if idle.fail_reason else "")
	# near misses
	var wins := 0
	var total := 0
	for k in sol.size():
		if not _pushes(sol[k]):
			continue
		for dt in JITTER_DT:
			var p := sol.duplicate(true)
			p[k].duration = maxf(0.0, float(p[k].duration) + dt)
			total += 1
			wins += int(_won(level, p))
		for deg in JITTER_DEG:
			var p := sol.duplicate(true)
			var v := Vector2(p[k].push[0], p[k].push[1]).rotated(deg_to_rad(deg))
			p[k].push = [v.x, v.y]
			total += 1
			wins += int(_won(level, p))
	var rounded := sol.duplicate(true)
	for seg in rounded:
		seg.duration = snappedf(float(seg.get("duration", 0.0)), 0.1)
	r.rounded_wins = _won(level, rounded)
	r.jitter = "%d/%d" % [wins, total]
	# timing windows
	var windows := []
	for k in sol.size():
		if sol.size() > 8 and not _pushes(sol[k]):
			continue
		windows.append(snappedf(_window(level, sol, k), 0.01))
	r.windows = windows
	r.tightest = windows.min() if not windows.is_empty() else -1
	# straight single pushes
	var simple := 0
	var simple_ex := ""
	for d in 16:
		var ang := TAU * d / 16.0
		for t10 in [1, 2, 3, 5, 8, 12, 16, 20, 25, 30, 40]:
			var plan := [{"push": [cos(ang), sin(ang)], "duration": t10 / 10.0}]
			if _won(level, plan):
				simple += 1
				if simple_ex == "":
					simple_ex = "%d° %.1fs" % [int(rad_to_deg(ang)), t10 / 10.0]
	r.simple = simple
	r.simple_ex = simple_ex
	# random plans
	seed(1000 + i)
	var rwins := 0
	var best_fuel := INF
	var best := ""
	for t in tries:
		var plan: Array = []
		var fuel := 0.0
		for k in randi_range(1, 3):
			var push := [0.0, 0.0]
			if randf() < 0.65 or k == 0:
				var ang := TAU * randi_range(0, 15) / 16.0
				push = [snappedf(cos(ang), 0.01), snappedf(sin(ang), 0.01)]
			var dur := snappedf(randf_range(0.05, 3.0) if push != [0.0, 0.0] else randf_range(0.1, 6.0), 0.05)
			if push != [0.0, 0.0]:
				fuel += dur
			plan.append({"push": push, "duration": dur})
		if _won(level, plan):
			rwins += 1
			if fuel < best_fuel:
				best_fuel = fuel
				best = JSON.stringify(plan)
	r.random = "%d/%d" % [rwins, tries]
	r.random_best = best
	return r


func _pushes(seg: Dictionary) -> bool:
	var p: Array = seg.get("push", [0, 0])
	return absf(float(p[0])) + absf(float(p[1])) > 0.0


## Longest run of winning durations for segment k (0.05 s steps, ±0.8 s)
## that contains the stored duration.
func _window(level: LevelData, sol: Array, k: int) -> float:
	var base := float(sol[k].duration)
	var lo := base
	var hi := base
	while lo - 0.05 >= 0.0 and lo > base - 0.8:
		var p := sol.duplicate(true)
		p[k].duration = lo - 0.05
		if not _won(level, p):
			break
		lo -= 0.05
	while hi < base + 0.8:
		var p := sol.duplicate(true)
		p[k].duration = hi + 0.05
		if not _won(level, p):
			break
		hi += 0.05
	return hi - lo + 0.05


func _hazard_gap(level: LevelData, sol: Array) -> float:
	var s := LevelSession.new(level)
	var w := s.kernel.world
	var rects: Array = level.world_def.get("hazards", [])
	if rects.is_empty():
		return -1.0
	var best := INF
	for seg in sol:
		var p: Array = seg.get("push", [0, 0])
		s.set_push(Vector2(float(p[0]), float(p[1])))
		for n in int(round(float(seg.get("duration", 0.0)) / LevelSession.DT)):
			if s.state != LevelSession.State.PLAYING:
				break
			s._step()
			best = minf(best, _gap(rects, s.bob.position))
	s.set_push(Vector2.ZERO)
	for n in int(40.0 / LevelSession.DT):
		if s.state != LevelSession.State.PLAYING:
			break
		s._step()
		best = minf(best, _gap(rects, s.bob.position))
	if w == null:
		return -1.0
	return snappedf(best, 0.01)


func _gap(rects: Array, pos: Vector2) -> float:
	var best := INF
	for h in rects:
		var r: Array = h.rect
		var rect := Rect2(r[0], r[1], r[2], r[3])
		var dx := maxf(maxf(rect.position.x - pos.x, 0.0), pos.x - rect.end.x)
		var dy := maxf(maxf(rect.position.y - pos.y, 0.0), pos.y - rect.end.y)
		best = minf(best, Vector2(dx, dy).length())
	return best
