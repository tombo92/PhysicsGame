class_name RotationView
extends RefCounted
## Draws the rotation layer (RotationModule) for a WorldView: rough grip
## floor, tower pedestals with their stripe aim line, heavy wheels with
## pegs and the door they lift, and Bob's turning stripe. Pure view.

const ROUGH := Color("c9a46a")
const ROPE := Color("d8c9a0")


static func draw_world(v: WorldView, rot: RotationModule, _t: float) -> void:
	var s := v.px_per_m()
	for g in rot.grips:
		_draw_grip(v, g.rect)
	for tw in rot.towers:
		_draw_tower(v, tw, s)
	for i in rot.wheels.size():
		_draw_wheel(v, rot, i, s)


static func _draw_grip(v: WorldView, rect: Rect2) -> void:
	var r := v.rect_to_screen(rect)
	v.draw_rect(r, Color(ROUGH, 0.55))
	var x := r.position.x
	while x < r.end.x:
		v.draw_line(Vector2(x, r.end.y), Vector2(minf(x + 6.0, r.end.x), r.position.y), Color(ROUGH, 0.9), 1.5)
		x += 8.0


static func _draw_tower(v: WorldView, tw: Dictionary, s: float) -> void:
	var p := v.to_screen(tw.pos)
	v.draw_circle(p, s * 0.25, Palette.WALL_EDGE)
	v.draw_arc(p, s * float(tw.r_max), PI * 1.05, PI * 1.95, 24, Color(Palette.ACCENT, 0.3), 1.5, true)
	v.draw_arc(p, s * float(tw.r_min), 0.0, TAU, 20, Color(Palette.ACCENT, 0.3), 1.0, true)


static func _draw_wheel(v: WorldView, rot: RotationModule, i: int, s: float) -> void:
	var w: Dictionary = rot.wheels[i]
	var c := v.to_screen(w.center)
	var rad: float = s * float(w.radius)
	v.draw_circle(c, rad, Color(Palette.WALL, 0.9))
	v.draw_arc(c, rad, 0.0, TAU, 48, Palette.WALL_EDGE, 3.0, true)
	for k in 6:
		var a := -float(w.angle) + TAU * k / 6.0
		v.draw_line(c, c + Vector2.from_angle(a) * rad, Color(Palette.WALL_EDGE, 0.5), 2.0)
	v.draw_circle(c, s * 0.3, Palette.WALL_EDGE)
	for k in w.pegs.size():
		var p := v.to_screen(rot.peg_pos(i, k))
		v.draw_circle(p, s * 0.28, Palette.ACCENT.darkened(0.3))
		v.draw_arc(p, s * 0.28, 0.0, TAU, 14, Palette.ACCENT, 2.0, true)
	var d := v.rect_to_screen(w.door_rect)
	var base := v.rect_to_screen(w.base)
	v.draw_line(Vector2(c.x, c.y - rad), Vector2(d.get_center().x, base.position.y - 2.0), ROPE, 2.0)
	v.draw_rect(d, Palette.ACCENT.darkened(0.3))
	v.draw_rect(d, Palette.ACCENT, false, 2.0)
	if rot.torque_shown != 0.0 and rot.seat_a == i:
		var p2 := v.to_screen(rot.peg_pos(i, rot.seat_b))
		UiKit.draw_arrow(v, p2, p2 + Vector2(signf(rot.torque_shown) * (14.0 + 12.0 * absf(rot.torque_shown)), 0),
			Color(Palette.BOB_GLOW, 0.8), 3.0)


## Bob's turning stripe on top of his body.
static func draw_over(v: WorldView, ci: CanvasItem, rot: RotationModule, t: float) -> void:
	var p := v.to_screen(v.session.bob.position)
	var r := rot.bob_radius * v.px_per_m()
	var a := -rot.angle
	var d := Vector2.from_angle(a)
	ci.draw_line(p - d * r * 0.9, p + d * r * 0.9, Color(Palette.BOB_GLOW, 0.9), maxf(2.0, r * 0.18))
	ci.draw_circle(p + d * r * 0.9, maxf(2.0, r * 0.14), Color.WHITE)
	if rot.seat_kind == "":
		return
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	var k := rot.exit_progress
	UiKit.draw_arrow(ci, p + Vector2(0, r + 4.0), p + Vector2(0, r + 24.0 + 6.0 * k),
		Color(Palette.TEXT, 0.5 + 0.25 * pulse + 0.2 * k), 4.0)
	if rot.seat_kind == "tower":
		var tip := p + d * (r + 14.0 + 40.0 * clampf(absf(rot.omega) / 4.0, 0.0, 1.0)) * signf(rot.omega + 1e-6)
		UiKit.draw_arrow(ci, p + d * r, tip, Color(Palette.ACCENT, 0.6), 3.0)
	if k > 0.0:
		ci.draw_arc(p, r + 6.0, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(Palette.BOB_GLOW, 0.9), 3.0, true)


static func track(v: WorldView, rot: RotationModule) -> void:
	var seen: Dictionary = v.rot_seen
	var bp := v.to_screen(v.session.bob.position)
	if int(seen.get("enter", 0)) != rot.enter_serial:
		seen.enter = rot.enter_serial
		v.add_ring(bp, 55.0, 0.4, Palette.ACCENT)
		v.seated.emit()
	if int(seen.get("release", 0)) != rot.release_serial:
		seen.release = rot.release_serial
		v.add_ring(bp, 70.0, 0.5, Palette.BOB_GLOW)
		v.hopped.emit()
	if int(seen.get("skid", 0)) != rot.skid_serial:
		seen.skid = rot.skid_serial
		v.add_ring(bp, 36.0, 0.3, ROUGH)
	if int(seen.get("door", 0)) != rot.door_serial:
		seen.door = rot.door_serial
		v.add_ring(bp, 80.0, 0.6, Palette.ACCENT)


static func sync(v: WorldView, rot: RotationModule) -> void:
	v.rot_seen = {"enter": rot.enter_serial, "release": rot.release_serial, "skid": rot.skid_serial,
		"door": rot.door_serial}
