class_name StorySpin
extends RefCounted
## The rotation chapter intro scenes, drawn on a StoryIntro's stage. Bob's
## radius is 0.55 u.

const SCENES := ["size", "roll", "skater", "lever"]


static func draw(o: StoryIntro, scene: String, c: Vector2, u: float, t: float) -> void:
	match scene:
		"size":
			_scene_size(o, c, u, t)
		"roll":
			_scene_roll(o, c, u, t)
		"skater":
			_scene_skater(o, c, u, t)
		"lever":
			_scene_lever(o, c, u, t)


static func _stripe(o: StoryIntro, p: Vector2, r: float, a: float) -> void:
	var d := Vector2.from_angle(a)
	o._stage.draw_line(p - d * r * 0.9, p + d * r * 0.9, Color(Palette.BOB_GLOW, 0.9), maxf(2.0, r * 0.18))
	o._stage.draw_circle(p + d * r * 0.9, maxf(2.0, r * 0.14), Color.WHITE)


## Bob has been a dot. Now he has a size, a ring grows around him.
static func _scene_size(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var k := ease(clampf(t / 1.6, 0.0, 1.0), 0.5)
	o._stage.draw_arc(c, u * 0.55 * (0.3 + 0.7 * k), 0.0, TAU, 40, Color(Palette.ACCENT, 0.8), 3.0, true)
	o._bob(c, u, Vector2(0.2, 0.1), "happy" if k >= 1.0 else "normal")
	_stripe(o, c, u * 0.55, t * 1.5)


## A rolling Bob has to turn too, so he is slower than a sliding one.
static func _scene_roll(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var half := u * 3.5
	o._floor(c + Vector2(0, u * 1.2), u, 0.0, half)
	var x := -half + fposmod(t * u * 1.2, half * 2.0)
	var p := Vector2(c.x + x, c.y + u * 0.1)
	o._bob(p, u, Vector2(1, 0), "normal")
	_stripe(o, p, u * 0.55, -x / (u * 0.55))
	var xs := -half + fposmod(t * u * 1.8, half * 2.0)
	o._stage.draw_circle(Vector2(c.x + xs, c.y - u * 0.9), u * 0.2, Color(Palette.VELOCITY, 0.6))


## The skater pulls her arms in and spins faster.
static func _scene_skater(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var tuck := 0.5 + 0.5 * sin(t * 1.2)
	var r := u * (1.5 - 0.9 * tuck)
	var rate := 1.5 / pow(r / u, 2.0) * 0.7
	var ang := t * rate
	o._stage.draw_arc(c, u * 1.5, 0.0, TAU, 40, Color(Palette.ACCENT, 0.2), 1.5, true)
	o._stage.draw_arc(c, u * 0.6, 0.0, TAU, 40, Color(Palette.ACCENT, 0.2), 1.5, true)
	for s in [-1.0, 1.0]:
		var d: Vector2 = Vector2.from_angle(ang) * s
		o._stage.draw_line(c, c + d * r, Color(Palette.VELOCITY, 0.7), 4.0)
		o._stage.draw_circle(c + d * r, u * 0.14, Palette.VELOCITY)
	o._bob(c, u * 0.8, Vector2.ZERO, "happy")


## A long arm turns a heavy wheel more easily than a short one.
static func _scene_lever(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var ang := -0.5 * (1.0 - cos(t * 0.8))
	var wc := c + Vector2(0, u * 0.2)
	o._stage.draw_circle(wc, u * 2.2, Color(Palette.WALL, 0.9))
	o._stage.draw_arc(wc, u * 2.2, 0.0, TAU, 40, Palette.WALL_EDGE, 3.0, true)
	for r in [0.9, 1.9]:
		var p: Vector2 = wc + Vector2.from_angle(ang - PI * 0.5) * u * r
		o._stage.draw_circle(p, u * 0.18, Palette.ACCENT)
	var pf := wc + Vector2.from_angle(ang - PI * 0.5) * u * 1.9
	o._bob(pf + Vector2(0, -u * 0.55), u * 0.6, Vector2(1, 0), "happy")
