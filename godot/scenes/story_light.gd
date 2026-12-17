class_name StoryLight
extends RefCounted
## The chapter 7 intro scenes (light), drawn on a StoryIntro's stage. Kept
## apart from story_intro.gd so neither file gets too long; StoryIntro asks
## here for any scene it does not draw itself.

const SCENES := ["glow", "beam", "mirror", "bend", "prism"]


static func draw(o: StoryIntro, scene: String, c: Vector2, u: float, t: float) -> void:
	match scene:
		"glow":
			_scene_glow(o, c, u, t)
		"beam":
			_scene_beam(o, c, u, t)
		"mirror":
			_scene_mirror(o, c, u, t)
		"bend":
			_scene_bend(o, c, u, t)
		"prism":
			_scene_prism(o, c, u, t)


static func _ray(o: StoryIntro, a: Vector2, b: Vector2, col: Color, alpha := 1.0) -> void:
	o._stage.draw_line(a, b, Color(col, 0.12 * alpha), 14.0, true)
	o._stage.draw_line(a, b, Color(col, 0.3 * alpha), 6.0, true)
	o._stage.draw_line(a, b, Color(col.lerp(Color.WHITE, 0.4), 0.95 * alpha), 2.0, true)


static func _lamp(o: StoryIntro, p: Vector2, u: float, lit := true) -> void:
	var col := LightView.colour("amber")
	if lit:
		UiKit.draw_glow(o._stage, p, u * 1.8, Color(col, 0.25))
	UiKit.draw_cup(o._stage, p + Vector2(0, u * 0.2), u * 0.75, Vector2.UP, Color(col, 0.9 if lit else 0.45))


static func _sleeper(o: StoryIntro, p: Vector2, u: float, awake: bool, col := Color("ffcf7a")) -> void:
	if awake:
		UiKit.draw_glow(o._stage, p, u * 1.8, Color(col, 0.45))
		o._stage.draw_circle(p, u * 0.45, col)
	else:
		o._stage.draw_circle(p, u * 0.45, Palette.WORLD)
		o._stage.draw_arc(p, u * 0.45, 0, TAU, 24, Color(col, 0.5), 2.0, true)
		o._text(p + Vector2(u * 0.5, -u * 0.5), "z", int(u * 0.4), Color(Palette.TEXT_FAINT, 0.8))


static func _scene_glow(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var k := clampf(t / 2.5, 0.0, 1.0)
	UiKit.draw_glow(o._stage, c, u * (1.5 + 3.0 * k + 0.2 * sin(t * 3.0)), Color(Palette.BOB_GLOW, 0.15 + 0.25 * k))
	# The glow reveals a lamp socket nearby.
	_lamp(o, c + Vector2(u * 2.6, u * 0.8), u * 0.8, false)
	o._bob(c, u, Vector2(0.3, 0.6) if t > 1.5 else Vector2.DOWN, "wow" if t > 1.2 else "normal")


static func _scene_beam(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var at := c + Vector2(-u * 3.5, u * 1.5)
	var target := c + Vector2(u * 3.2, -u * 1.6)
	var want := (target - at).angle()
	# The aim sweeps up from flat, then clicks onto the sleeping lamp.
	var a := lerpf(0.0, want, ease(clampf((t - 0.4) / 1.4, 0.0, 1.0), 0.4))
	var dir := Vector2.from_angle(a)
	var hit := absf(a - want) < 0.01
	var end := target if hit else at + dir * u * 9.0
	_lamp(o, at, u)
	_ray(o, at, end, LightView.colour("amber"))
	_sleeper(o, target, u, hit)
	o._bob(at, u, dir, "happy" if hit else "normal")


static func _scene_mirror(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var at := c + Vector2(-u * 3.5, u * 2.0)
	var m := c + Vector2(0, -u * 1.8)
	var out := c + Vector2(u * 3.5, u * 2.0)
	_lamp(o, at, u)
	var k := clampf(t / 0.8, 0.0, 1.0)
	_ray(o, at, at.lerp(m, k), LightView.colour("amber"))
	if k >= 1.0:
		var k2 := clampf((t - 0.8) / 0.8, 0.0, 1.0)
		_ray(o, m, m.lerp(out, k2), LightView.colour("amber"))
		_sleeper(o, out, u, k2 >= 1.0)
		# Equal angles either side of the mirror's normal.
		if k2 >= 1.0:
			var n := Vector2.DOWN
			var a_in := (at - m).angle()
			var a_out := (out - m).angle()
			o._stage.draw_dashed_line(m, m + n * u * 2.2, Color(Palette.TEXT_DIM, 0.6), 1.5, 6.0)
			o._stage.draw_arc(m, u * 1.2, a_in, n.angle(), 16, Color(Palette.ACCENT, 0.9), 2.5, true)
			o._stage.draw_arc(m, u * 1.3, n.angle(), a_out, 16, Color(Palette.ACCENT, 0.9), 2.5, true)
	else:
		_sleeper(o, out, u, false)
	o._stage.draw_line(m - Vector2(u * 1.3, 0), m + Vector2(u * 1.3, 0), LightView.MIRROR, 4.0, true)
	o._stage.draw_line(m - Vector2(u * 1.3, -3), m + Vector2(u * 1.3, -3), Palette.WALL_EDGE, 3.0, true)
	o._bob(at, u, (m - at).normalized(), "wow" if t > 1.8 else "normal")


static func _scene_bend(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var top := c.y + u * 0.2
	var block := Rect2(c.x - u * 4.0, top, u * 8.0, u * 2.6)
	o._stage.draw_rect(block, Color(LightView.GLASS, 0.12))
	o._stage.draw_rect(block, Color(LightView.GLASS, 0.6), false, 2.0)
	var at := c + Vector2(-u * 3.6, -u * 2.6)
	var entry := Vector2(c.x - u * 0.6, top)
	var dir := (entry - at).normalized()
	# Snell, n = 1.5: steeper inside.
	var sin_r := dir.x / 1.5
	var inside := Vector2(sin_r, sqrt(1.0 - sin_r * sin_r))
	var bottom := entry + inside * (block.size.y / inside.y)
	var k := clampf(t / 1.0, 0.0, 1.0)
	_ray(o, at, at.lerp(entry, k), LightView.colour("amber"))
	if k >= 1.0:
		var k2 := clampf((t - 1.0) / 0.8, 0.0, 1.0)
		_ray(o, entry, entry.lerp(bottom, k2), LightView.colour("amber"))
		# Where it would have gone: a faint straight ghost.
		var ghost := entry + dir * (block.size.y / dir.y)
		o._stage.draw_dashed_line(entry, ghost, Color(Palette.TEXT_DIM, 0.5 * k2), 2.0, 7.0)
	o._bob(at - Vector2(u * 0.6, u * 0.4), u, dir, "wow" if t > 1.6 else "normal")


static func _scene_prism(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var h := u * 3.0
	var p0 := c + Vector2(-h * 0.58, h * 0.5)
	var p1 := c + Vector2(h * 0.58, h * 0.5)
	var p2 := c + Vector2(0, -h * 0.5)
	o._stage.draw_colored_polygon(PackedVector2Array([p0, p1, p2]), Color(LightView.GLASS, 0.14))
	o._stage.draw_polyline(PackedVector2Array([p0, p1, p2, p0]), Color(LightView.GLASS, 0.7), 2.0, true)
	var at := c + Vector2(-u * 4.4, u * 0.9)
	var entry := p0.lerp(p2, 0.45)
	var exit := p1.lerp(p2, 0.45)
	var k := clampf(t / 0.9, 0.0, 1.0)
	_ray(o, at, at.lerp(entry, k), LightView.colour("white"))
	if k >= 1.0:
		_ray(o, entry, exit, LightView.colour("white"), 0.6)
		var k2 := clampf((t - 0.9) / 0.9, 0.0, 1.0)
		var n := Palette.SPECTRUM.size()
		for i in n:
			var a := -0.05 + 0.16 * i
			var end := exit + Vector2.from_angle(a) * u * 4.5 * k2
			_ray(o, exit, end, Palette.SPECTRUM[i])
			if k2 >= 1.0:
				UiKit.draw_glow(o._stage, end, u * (1.0 + 0.2 * sin(t * 3.0 + i)), Color(Palette.SPECTRUM[i], 0.3))
	o._bob(at - Vector2(u * 0.4, u * 0.2), u, Vector2.RIGHT, "happy" if t > 2.0 else "wow")
