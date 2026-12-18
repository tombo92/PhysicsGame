class_name StoryDeep
extends RefCounted
## The intro scenes of "Another Direction" (the 3D chapter), drawn flat on a
## StoryIntro's stage: the 2D engine has no 3D, so depth is faked with
## perspective trapezoids. Bob's radius is 0.55 u.

const SCENES := ["away", "tilt", "legs", "rings"]
const RING := Color("8aa2ff")


static func draw(o: StoryIntro, scene: String, c: Vector2, u: float, t: float) -> void:
	match scene:
		"away":
			_scene_away(o, c, u, t)
		"tilt":
			_scene_tilt(o, c, u, t)
		"legs":
			_scene_legs(o, c, u, t)
		"rings":
			_scene_rings(o, c, u, t)


## The crosses of the magnet chapter; one turns into an arrow that flies
## away into the screen, getting smaller.
static func _scene_away(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var g := o._stage
	for i in range(-4, 5):
		for j in range(-2, 3):
			var p := c + Vector2(i, j) * u * 0.9
			var a := 0.2 + 0.12 * sin(t * 2.0 + i + j)
			g.draw_line(p + Vector2(-5, -5), p + Vector2(5, 5), Color(RING, a), 2.0, true)
			g.draw_line(p + Vector2(-5, 5), p + Vector2(5, -5), Color(RING, a), 2.0, true)
	var k := fposmod(t * 0.5, 1.0)
	var start := c + Vector2(u * 1.8, -u * 0.9)
	var vanish := c + Vector2(u * 0.6, -u * 2.2)
	var tip := start.lerp(vanish, k)
	var s := 1.0 - 0.85 * k
	g.draw_line(tip + (start - vanish).normalized() * u * 1.2 * s, tip, Color(Palette.ACCENT, 1.0 - k), 4.0 * s, true)
	g.draw_circle(tip, 5.0 * s, Color(Palette.ACCENT, 1.0 - k))
	o._bob(c + Vector2(-u * 1.2, u * 0.6), u, (tip - c).normalized(), "normal")


## The flat world leans back and becomes a floor (a trapezoid in perspective).
static func _scene_tilt(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var k := ease(clampf(t / 2.2, 0.0, 1.0), -2.0)
	var w := u * 3.6
	var h := lerpf(u * 2.2, u * 1.3, k)
	var top := lerpf(w, w * 0.55, k)
	var y0 := c.y + u * 1.4
	var quad := PackedVector2Array([Vector2(c.x - w, y0), Vector2(c.x + w, y0),
			Vector2(c.x + top, y0 - h * 2.0), Vector2(c.x - top, y0 - h * 2.0)])
	o._stage.draw_colored_polygon(quad, Color(Palette.WALL, 0.8))
	quad.append(quad[0])
	o._stage.draw_polyline(quad, Palette.WALL_EDGE, 3.0, true)
	for i in range(1, 6):
		var f := float(i) / 6.0
		var a := quad[0].lerp(quad[3], f)
		var b := quad[1].lerp(quad[2], f)
		o._stage.draw_line(a, b, Color(Palette.GRID, 0.6 + k), 1.5)
	var bob := Vector2(c.x, lerpf(c.y, y0 - h * 0.7, k))
	o._bob(bob, u, Vector2(0, -1) * k, "happy" if k >= 1.0 else "normal")


## Bob grows tiny legs and walks into the picture, getting smaller.
static func _scene_legs(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var y0 := c.y + u * 1.6
	o._stage.draw_colored_polygon(PackedVector2Array([Vector2(c.x - u * 4, y0), Vector2(c.x + u * 4, y0),
			Vector2(c.x + u * 2, y0 - u * 3), Vector2(c.x - u * 2, y0 - u * 3)]), Color(Palette.WALL, 0.7))
	var grow := clampf(t / 1.0, 0.0, 1.0)
	var walk := maxf(0.0, t - 1.2)
	var depth := fposmod(walk * 0.35, 1.0)
	var s := 1.0 - 0.5 * depth
	var p := Vector2(c.x, y0 - u * 0.9 - depth * u * 2.0)
	var step := sin(walk * 9.0) * u * 0.12 * s
	for side in [-1.0, 1.0]:
		var hip: Vector2 = p + Vector2(side * u * 0.14, u * 0.3) * s
		var foot: Vector2 = hip + Vector2(side * step, u * 0.45 * grow) * s
		o._stage.draw_line(hip, foot, Palette.BOB.darkened(0.1), u * 0.1 * s, true)
		o._stage.draw_circle(foot, u * 0.08 * s, Palette.BOB.darkened(0.1))
	o._bob(p, u * s, Vector2(0, -0.3), "happy")


## A blue ring: walking through it turns the view from the side to the top.
static func _scene_rings(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var top := fposmod(t, 4.0) >= 2.0
	var k := fposmod(t, 2.0) / 2.0
	var y0 := c.y + u * 1.2
	if top:
		o._stage.draw_rect(Rect2(c - Vector2(u * 3.6, u * 1.8), Vector2(u * 7.2, u * 3.0)), Color(Palette.WALL, 0.6))
		o._stage.draw_rect(Rect2(c + Vector2(-u * 0.2, -u * 1.8), Vector2(u * 0.4, u * 2.0)), Palette.WALL_TOP)
		var p := c + Vector2(lerpf(-u * 2.5, u * 2.5, k), -u * 1.2 * sin(k * PI) + u * 0.6)
		o._bob(p, u * 0.7, Vector2(1, 0), "happy")
		o._text(c + Vector2(0, u * 2.0), "from above", int(u * 0.45), Color(RING, 0.9))
	else:
		o._floor(c, u, y0, u * 3.6)
		var x := lerpf(c.x - u * 2.8, c.x + u * 2.8, k)
		var rc := Vector2(c.x, y0 - u * 1.0)
		# The ring's back half, Bob, then its front half: he walks through it.
		o._stage.draw_set_transform(rc, 0.0, Vector2(0.35, 1.0))
		o._stage.draw_arc(Vector2.ZERO, u * 1.0, PI * 0.5, PI * 1.5, 24, Color(RING, 0.6), 5.0, true)
		o._stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		o._bob(Vector2(x, y0 - u * 0.55), u, Vector2(1, 0), "normal")
		o._stage.draw_set_transform(rc, 0.0, Vector2(0.35, 1.0))
		o._stage.draw_arc(Vector2.ZERO, u * 1.0, -PI * 0.5, PI * 0.5, 24, RING, 5.0, true)
		o._stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		o._text(c + Vector2(0, u * 2.4), "from the side", int(u * 0.45), Color(RING, 0.9))
