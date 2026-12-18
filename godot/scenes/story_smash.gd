class_name StorySmash
extends RefCounted
## The intro scenes of "Smash!" (particle physics), drawn on a StoryIntro's
## stage. Bob's radius is 0.55 u. Tracks are dotted lines of bubbles.

const SCENES := ["chamber", "curls", "pair", "smash"]


static func draw(o: StoryIntro, scene: String, c: Vector2, u: float, t: float) -> void:
	match scene:
		"chamber":
			_scene_chamber(o, c, u, t)
		"curls":
			_scene_curls(o, c, u, t)
		"pair":
			_scene_pair(o, c, u, t)
		"smash":
			_scene_smash(o, c, u, t)


static func _tank(o: StoryIntro, c: Vector2, u: float) -> Rect2:
	var r := Rect2(c - Vector2(u * 4.0, u * 1.9), Vector2(u * 8.0, u * 3.6))
	o._stage.draw_rect(r, Color(0.3, 0.45, 0.7, 0.18))
	o._stage.draw_rect(r, Color(0.62, 0.7, 1.0, 0.4), false, 2.0)
	return r


## Bubbles along a circle arc from p, starting along dir, turning by `turn`
## (signed radians per unit), `n` bubbles shown.
static func _arc(o: StoryIntro, p: Vector2, dir: Vector2, turn: float, n: int, u: float, col: Color) -> Vector2:
	var d := dir.normalized()
	for i in n:
		p += d * u * 0.2
		d = d.rotated(turn * 0.2)
		o._stage.draw_circle(p, maxf(1.5, u * 0.05), col)
	return p


## A chamber of fizzy liquid: a straight track of bubbles grows across.
static func _scene_chamber(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var r := _tank(o, c, u)
	var n := int(clampf(t * 18.0, 0.0, 38.0))
	_arc(o, r.position + Vector2(u * 0.2, r.size.y * 0.6), Vector2(1, -0.1), 0.0, n, u, EMView.NEUTRAL)
	o._bob(c + Vector2(-u * 2.6, u * 2.6), u * 0.8, Vector2(1, -0.5), "normal")


## Plus curls one way, minus the other; slow tight, fast wide.
static func _scene_curls(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	_tank(o, c, u)
	var n := int(clampf(t * 16.0, 0.0, 40.0))
	var start := c + Vector2(-u * 3.6, 0)
	_arc(o, start, Vector2.RIGHT, -0.12, n, u, EMView.PLUS)
	_arc(o, start, Vector2.RIGHT, 0.12, n, u, EMView.MINUS)
	_arc(o, start, Vector2.RIGHT, -0.3, mini(n, 20), u, Color(EMView.PLUS, 0.6))
	o._bob(start - Vector2(u * 0.4, 0), u * 0.6, Vector2(1, 0), "happy" if n >= 40 else "normal")


## Light hits a sheet and becomes a plus and a minus.
static func _scene_pair(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	_tank(o, c, u)
	var sheet := c + Vector2(-u * 0.8, 0)
	o._stage.draw_rect(Rect2(sheet - Vector2(u * 0.1, u * 1.5), Vector2(u * 0.2, u * 3.0)), SmashView.LEAD)
	var k := clampf(t / 1.2, 0.0, 1.0)
	var from := c + Vector2(-u * 3.8, 0)
	o._stage.draw_line(from, from.lerp(sheet, k), SmashView.LIGHT, 3.0, true)
	if k >= 1.0:
		var n := int(clampf((t - 1.2) * 18.0, 0.0, 30.0))
		_arc(o, sheet, Vector2(1, -0.2), -0.12, n, u, EMView.PLUS)
		_arc(o, sheet, Vector2(1, 0.2), 0.12, n, u, EMView.MINUS)


## Two Bobs fly at each other and flash.
static func _scene_smash(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	_tank(o, c, u)
	var k := clampf(t / 1.4, 0.0, 1.0)
	if k < 1.0:
		o._bob(c + Vector2(-u * 3.0 * (1.0 - k), 0), u * 0.6, Vector2(1, 0), "normal")
		SmashView._draw_anti_at(o._stage, c + Vector2(u * 3.0 * (1.0 - k), 0), u * 0.33)
		return
	var f := clampf((t - 1.4) / 0.6, 0.0, 1.0)
	UiKit.draw_glow(o._stage, c, u * 2.5 * (1.0 - f * 0.5), Color(SmashView.LIGHT, 0.6 * (1.0 - f)))
	var d := Vector2.from_angle(-1.0) * u * 3.5 * f
	o._stage.draw_line(c, c + d, SmashView.LIGHT, 3.0, true)
	o._stage.draw_line(c, c - d, SmashView.LIGHT, 3.0, true)
