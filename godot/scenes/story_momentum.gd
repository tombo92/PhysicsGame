class_name StoryMomentum
extends RefCounted
## The chapter 8 intro scenes (momentum), drawn on a StoryIntro's stage.
## Kept apart from story_intro.gd, like StoryLight; StoryIntro asks here for
## any scene it does not draw itself. Bob's radius on the stage is 0.55 u.

const SCENES := ["rob", "tap", "rock", "cradle", "we"]
const BOB_R := 0.55
const ROB_R := 0.55


static func draw(o: StoryIntro, scene: String, c: Vector2, u: float, t: float) -> void:
	_floor(o, c + Vector2(0, u * 1.0), u * 5.2)
	match scene:
		"rob":
			_scene_rob(o, c, u, t)
		"tap":
			_scene_tap(o, c, u, t)
		"rock":
			_scene_rock(o, c, u, t)
		"cradle":
			_scene_cradle(o, c, u, t)
		"we":
			_scene_we(o, c, u, t)


## An air-hockey table edge: a faint line under everyone.
static func _floor(o: StoryIntro, at: Vector2, half: float) -> void:
	o._stage.draw_line(at - Vector2(half, 0), at + Vector2(half, 0), Color(Palette.TEXT_FAINT, 0.5), 2.0, true)


static func _puck(o: StoryIntro, p: Vector2, u: float, t: float, mass := 1.0, face := false) -> void:
	var r := u * ROB_R * (1.0 if mass < 2.5 else 1.5)
	MomentumView.draw_puck(o._stage, p, r, mass, {"face": face}, t)


static func _arrow(o: StoryIntro, p: Vector2, u: float, length: float) -> void:
	if absf(length) < 0.05:
		return
	var from := p + Vector2(signf(length) * u * 0.8, -u * 1.0)
	UiKit.draw_arrow(o._stage, from, from + Vector2(length * u, 0), Color(Palette.VELOCITY, 0.85), 3.0)


## Rob is there, asleep. Bob notices him.
static func _scene_rob(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var rob := c + Vector2(u * 2.0, u * 0.45)
	_puck(o, rob, u, t, 1.0, true)
	var k := clampf((t - 0.6) / 1.0, 0.0, 1.0)
	var bob := c + Vector2(-u * 3.0 + u * 1.6 * ease(k, 0.5), u * 0.45)
	var mood := "wow" if t > 1.8 else "normal"
	o._bob(bob, u, Vector2(1, 0.1), mood)
	if t > 1.8:
		o._text(bob + Vector2(-u * 0.2, -u * 1.0), "!", int(u * 0.8), Palette.ACCENT)


## Bob slides into Rob: Bob stops dead, Rob leaves with Bob's speed.
static func _scene_tap(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var y := c.y + u * 0.45
	var contact := c.x - u * (BOB_R + ROB_R) * 0.5
	var speed := 2.2
	var hit_t := 1.2
	var bob_x := minf(contact - u * speed * (hit_t - t), contact)
	var rob_x := contact + u * (BOB_R + ROB_R) + maxf(0.0, t - hit_t) * u * speed
	var rob := Vector2(rob_x, y)
	_puck(o, rob, u, t, 1.0, t < hit_t)
	var bob := Vector2(bob_x, y)
	var hit := t >= hit_t
	o._bob(bob, u, Vector2.RIGHT, "wow" if hit else "normal")
	_arrow(o, rob if hit else bob, u, speed * 0.9)
	if hit and t < hit_t + 0.25:
		o._stage.draw_arc(Vector2(contact + u * BOB_R, y), u * (0.4 + (t - hit_t) * 3.0), 0, TAU, 24,
			Color(Palette.BOB_GLOW, 1.0 - (t - hit_t) * 4.0), 2.0, true)


## Bob runs into a rock four times his weight and bounces back.
static func _scene_rock(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var y := c.y + u * 0.45
	var rock_r := u * ROB_R * 1.5
	var contact := c.x + u * 0.6
	var hit_t := 1.1
	var v_in := 2.4
	var bob_x := contact - u * v_in * (hit_t - t) if t < hit_t else contact - u * v_in * 0.6 * (t - hit_t)
	var rock_x := contact + u * BOB_R + rock_r + maxf(0.0, t - hit_t) * u * v_in * 0.4
	_puck(o, Vector2(rock_x, y - (rock_r - u * ROB_R) * 0.5), u, t, 4.0)
	o._text(Vector2(rock_x - u * 0.4, y + rock_r + u * 0.6), "×4", int(u * 0.45), Palette.TEXT_DIM)
	var hit := t >= hit_t
	o._bob(Vector2(bob_x, y), u, Vector2.RIGHT, "wow" if hit and t < hit_t + 1.2 else "normal")
	if hit:
		_arrow(o, Vector2(bob_x, y), u, -v_in * 0.6 * 0.9)
		_arrow(o, Vector2(rock_x, y), u, v_in * 0.4 * 0.9)
	else:
		_arrow(o, Vector2(bob_x, y), u, v_in * 0.9)


## Four pucks in a row: Bob hits one end, only the far end leaves.
static func _scene_cradle(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var y := c.y + u * 0.45
	var d := u * ROB_R * 2.0
	var first := c.x - d * 1.2
	var hit_t := 1.0
	var speed := 2.4
	var bob_x := minf(first - u * (BOB_R + ROB_R) - u * speed * (hit_t - t), first - u * (BOB_R + ROB_R))
	for i in 4:
		var x := first + d * i
		if i == 3:
			x += maxf(0.0, t - hit_t - 0.06) * u * speed
		_puck(o, Vector2(x, y), u, t)
	o._bob(Vector2(bob_x, y), u, Vector2.RIGHT, "wow" if t > hit_t + 0.4 else "normal")
	if t >= hit_t + 0.06:
		_arrow(o, Vector2(first + d * 3 + (t - hit_t) * u * speed, y), u, speed * 0.9)
	else:
		_arrow(o, Vector2(bob_x, y), u, speed * 0.9)


## Bob and Rob drift side by side. Bob wonders. ("We" is saved for mom_06.)
static func _scene_we(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var drift := Vector2(sin(t * 0.8) * u * 0.3, 0)
	var y := c.y + u * 0.45
	var bob := Vector2(c.x - u * 0.8, y) + drift
	var rob := Vector2(c.x + u * 0.8, y) + drift
	_puck(o, rob, u, t, 1.0, true)
	o._bob(bob, u, Vector2(1, -0.2), "happy" if t > 0.8 else "normal")
	if t > 1.2:
		var a := clampf((t - 1.2) / 0.4, 0.0, 1.0)
		o._text(bob + Vector2(-u * 0.2, -u * 1.3), "?", int(u * 0.6), Color(Palette.ACCENT, a))
