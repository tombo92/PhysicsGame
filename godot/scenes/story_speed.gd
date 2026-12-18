class_name StorySpeed
extends RefCounted
## The intro scenes of "Speed Limit" (relativity), drawn on a StoryIntro's
## stage. Bob's radius is 0.55 u. Light is the warm yellow of RelView.

const SCENES := ["limit", "creep", "twoclocks", "squash", "lightcone"]


static func draw(o: StoryIntro, scene: String, c: Vector2, u: float, t: float) -> void:
	match scene:
		"limit":
			_scene_limit(o, c, u, t)
		"creep":
			_scene_creep(o, c, u, t)
		"twoclocks":
			_scene_twoclocks(o, c, u, t)
		"squash":
			_scene_squash(o, c, u, t)
		"lightcone":
			_scene_lightcone(o, c, u, t)


## A light pulse runs along the track; Bob jogs after it and loses.
static func _scene_limit(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var half := o._stage.size.x * 0.42
	o._rail(c + Vector2(0, u * 0.6), half)
	var k := fmod(t, 3.0) / 3.0
	var pulse := c + Vector2(-half + 2.0 * half * k, u * 0.6)
	UiKit.draw_glow(o._stage, pulse, u * 1.4, Color(RelView.LIGHT, 0.6))
	o._stage.draw_circle(pulse, u * 0.18, RelView.LIGHT)
	var bob := c + Vector2(-half + 2.0 * half * k * 0.55, 0)
	o._bob(bob, u, Vector2.RIGHT, "wow", Vector2(0.15, 0))
	o._text(c + Vector2(0, -u * 1.8), "c = 8 m/s", int(u * 0.6), RelView.LIGHT)


## Speed against pushing time: the curve flattens under the c line.
static func _scene_creep(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var w := u * 7.0
	var h := u * 3.2
	var o0 := c + Vector2(-w * 0.5, h * 0.5)
	o._stage.draw_line(o0, o0 + Vector2(w, 0), Palette.TEXT_FAINT, 2.0)
	o._stage.draw_line(o0, o0 - Vector2(0, h), Palette.TEXT_FAINT, 2.0)
	o._stage.draw_dashed_line(o0 - Vector2(0, h * 0.85), o0 + Vector2(w, -h * 0.85), RelView.LIGHT, 2.0, 10.0)
	o._text(o0 + Vector2(w - u * 0.4, -h * 0.85 - u * 0.25), "c", int(u * 0.6), RelView.LIGHT)
	var k := minf(fmod(t, 4.0) / 3.0, 1.0)
	var pts := PackedVector2Array()
	var newton := PackedVector2Array()
	for i in 41:
		var s := k * i / 40.0
		var push := s * 3.0  # c-units of push
		pts.append(o0 + Vector2(w * s, -h * 0.85 * push / sqrt(1.0 + push * push)))
		if push < 1.1:
			newton.append(o0 + Vector2(w * s, -h * 0.85 * push))
	if newton.size() > 1:
		o._stage.draw_polyline(newton, Color(Palette.TEXT_DIM, 0.5), 2.0, true)
	if pts.size() > 1:
		o._stage.draw_polyline(pts, RelView.BOB_CLOCK, 3.0, true)
		o._bob(pts[pts.size() - 1], u * 0.6, Vector2.RIGHT, "normal")


## The station clock races, Bob's clock dawdles while he zooms past.
static func _scene_twoclocks(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var half := o._stage.size.x * 0.42
	o._rail(c + Vector2(0, u * 1.2), half)
	var st := c + Vector2(-u * 2.2, -u * 1.2)
	_clock(o, st, u * 0.8, t * 1.0, RelView.WORLD_CLOCK)
	o._text(st + Vector2(0, u * 1.4), "station", int(u * 0.4), RelView.WORLD_CLOCK)
	var x := -half + fmod(t * u * 4.0, 2.0 * half)
	var bp := c + Vector2(x, u * 0.6)
	o._bob(bp, u, Vector2.RIGHT, "happy", Vector2(0, -0.3))
	_clock(o, bp + Vector2(0, -u * 1.3), u * 0.5, t * 0.4, RelView.BOB_CLOCK)


static func _clock(o: StoryIntro, p: Vector2, r: float, secs: float, col: Color) -> void:
	o._stage.draw_circle(p, r, Color(Palette.PANEL, 0.9))
	o._stage.draw_arc(p, r, 0, TAU, 36, col, 3.0, true)
	o._stage.draw_line(p, p + Vector2.from_angle(-PI * 0.5 + TAU * fmod(secs, 1.0)) * r * 0.8, col, 3.0, true)


## Bob speeds up and gets flatter along the track, then stops and is round.
static func _scene_squash(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var half := o._stage.size.x * 0.42
	o._rail(c + Vector2(0, u * 0.6), half)
	var k := fmod(t, 3.0) / 3.0
	var b := sin(PI * k)
	var bp := c + Vector2(-half * 0.8 + half * 1.6 * k, 0)
	o._bob(bp, u, Vector2.RIGHT, "wow" if b > 0.6 else "normal", Vector2(0, -0.4 * b))
	o._text(bp + Vector2(0, -u * 1.2), "%.1f c" % (0.9 * b), int(u * 0.45), Palette.VELOCITY)


## The spacetime picture: light cone, Bob's world line inside it.
static func _scene_lightcone(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var base := c + Vector2(0, u * 2.0)
	var h := u * 4.0
	o._stage.draw_line(base - Vector2(h * 1.3, 0), base + Vector2(h * 1.3, 0), Palette.TEXT_FAINT, 2.0)
	o._stage.draw_line(base, base - Vector2(0, h), Palette.TEXT_FAINT, 1.5)
	o._text(base - Vector2(-u * 0.5, h), "time", int(u * 0.4), Palette.TEXT_DIM)
	var k := minf(fmod(t, 4.0) / 3.0, 1.0)
	for d in [-1.0, 1.0]:
		o._stage.draw_line(base, base + Vector2(d * h, -h) * k, RelView.LIGHT, 3.0, true)
	var pts := PackedVector2Array()
	for i in 31:
		var s := k * i / 30.0
		pts.append(base + Vector2(h * 0.6 * s * s, -h * s))
	if pts.size() > 1:
		o._stage.draw_polyline(pts, RelView.BOB_CLOCK, 3.0, true)
		o._bob(pts[pts.size() - 1], u * 0.5, Vector2(1, -1), "normal")
	o._text(base + Vector2(h * 0.95, -h * 0.75), "light", int(u * 0.45), RelView.LIGHT)
