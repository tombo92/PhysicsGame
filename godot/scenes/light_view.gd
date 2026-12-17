class_name LightView
extends RefCounted
## Draws the optics layer (chapter 7) for a WorldView: lamps, mirrors,
## glass, sleeping lamps, doors, light bridges and the beams themselves.
## Pure view, like WorldView: it only reads the OpticsModule.
##
## Colour rule (evolution roadmap, ch7): until the prism, the only light is
## Bob's amber. Goal mint and danger red stay reserved, so the spectrum's
## "green" leans yellow and its "red" leans orange, and every coloured lamp
## also carries a shape (triangle, square, circle) for colour-blind players.

const BEAM := {
	"amber": Color("ffcf7a"),
	"white": Color("fff9ee"),
	"red": Color("ff7a3a"),
	"green": Color("d4ef3a"),
	"blue": Color("5a8cff"),
}
const GLASS := Color("9fd6ff")
const MIRROR := Color("dfe8ff")
const SLEEP := Color("5f6a88")


static func colour(name: String) -> Color:
	return BEAM.get(name, BEAM.amber)


## Everything that sits in the world, drawn under Bob.
static func draw_world(v: WorldView, light: OpticsModule, t: float) -> void:
	var s := v.px_per_m()
	for g in light.glass:
		_draw_glass(v, g)
	for b in light.bridges:
		_draw_bridge(v, b, t)
	for d in light.doors:
		_draw_door(v, d)
	for i in light.mirrors.size():
		_draw_mirror(v, light, i, s)
	for i in light.receivers.size():
		_draw_receiver(v, light.receivers[i], s, t)
	for i in light.sockets.size():
		_draw_socket(v, light, i, s, t)


## The beams, on the additive layer: a wide soft glow and a bright core.
static func draw_beams(v: WorldView, fx: CanvasItem, light: OpticsModule, t: float) -> void:
	var flicker := 0.92 + 0.08 * sin(t * 13.0)
	for b in light.beams:
		var a := v.to_screen(b.a)
		var e := v.to_screen(b.b)
		var c := colour(b.colour)
		fx.draw_line(a, e, Color(c, 0.10 * flicker), 16.0, true)
		fx.draw_line(a, e, Color(c, 0.22 * flicker), 7.0, true)
		fx.draw_line(a, e, Color(c.lerp(Color.WHITE, 0.4), 0.9), 2.2, true)
	for r in light.receivers:
		if r.lit:
			var p := v.to_screen(r.pos)
			var c := colour(r.colour) if r.colour != "" else BEAM.amber
			UiKit.draw_glow(fx, p, float(r.radius) * v.px_per_m() * (4.0 + 0.3 * sin(t * 4.0)), Color(c, 0.35))


## On top of Bob while he sits in a lamp: which way to pull to hop out.
static func draw_exit_hint(v: WorldView, ci: CanvasItem, light: OpticsModule, t: float) -> void:
	if light.bob_socket < 0:
		return
	var s: Dictionary = light.sockets[light.bob_socket]
	var p := v.to_screen(s.pos)
	var back := Vector2(-s.facing.x, s.facing.y)  # screen y is down
	var r := maxf(18.0, 1.1 * v.px_per_m())
	var k := light.exit_progress
	# Once the door or bridge is there, the way out pulses: that is the next step.
	var done := light.job_done()
	var pulse := 0.5 + 0.5 * sin(t * (7.0 if done else 3.0))
	var a := (0.65 + 0.35 * pulse) if done else (0.55 + 0.25 * pulse)
	var from := p + back * (r + 4.0)
	var length := 24.0 + (8.0 * pulse if done else 0.0) + 6.0 * k
	UiKit.draw_arrow(ci, from, from + back * length, Color(Palette.TEXT, maxf(a, 0.8 * float(done)) + 0.2 * k), 4.0)
	if k > 0.0:
		ci.draw_arc(p, r + 3.0, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(Palette.BOB_GLOW, 0.9), 3.0, true)
		# The same fill on the stick, where the thumb (and the eye) is.
		if BobInput.pointer_active:
			var anchor := BobInput.pointer_anchor - v.global_position
			var rad := BobInput.stick_radius()
			ci.draw_arc(anchor, rad + 6.0, -PI * 0.5, -PI * 0.5 + TAU * k, 48, Color(Palette.BOB_GLOW, 0.9), 5.0, true)


static func _draw_glass(v: WorldView, g: Dictionary) -> void:
	var pts := PackedVector2Array()
	for p in g.points:
		pts.append(v.to_screen(p))
	v.draw_colored_polygon(pts, Color(GLASS, 0.10))
	var closed := pts.duplicate()
	closed.append(pts[0])
	v.draw_polyline(closed, Color(GLASS, 0.55), 2.0, true)
	# A highlight along the top-left edges sells "glass".
	for k in pts.size():
		var a := pts[k]
		var b := pts[(k + 1) % pts.size()]
		var n := (b - a).orthogonal().normalized()
		if n.y < -0.3 or n.x < -0.3:
			v.draw_line(a.lerp(b, 0.12) - n * 4.0, a.lerp(b, 0.5) - n * 4.0, Color(Color.WHITE, 0.25), 2.0, true)
	if g.label != "":
		var c := Vector2.ZERO
		for p in pts:
			c += p
		v.draw_string(UiKit.font(700), c / pts.size() + Vector2(-16, 5), str(g.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(GLASS, 0.6))


static func _draw_bridge(v: WorldView, b: Dictionary, t: float) -> void:
	var r := v.rect_to_screen(b.rect)
	if b.solid:
		UiKit.draw_glow(v, r.get_center(), r.size.x * 0.6, Color(BEAM.amber, 0.18))
		v.draw_rect(r, Color(BEAM.amber, 0.55))
		v.draw_line(r.position, Vector2(r.end.x, r.position.y), Color(Color.WHITE, 0.8), 2.0)
		var x := r.position.x + fposmod(t * 40.0, 24.0)
		while x < r.end.x:
			v.draw_line(Vector2(x, r.position.y + 2), Vector2(x - 6, r.end.y - 1), Color(Color.WHITE, 0.25), 1.5)
			x += 24.0
	else:
		_dashed_rect(v, r, Color(BEAM.amber, 0.28))


static func _draw_door(v: WorldView, d: Dictionary) -> void:
	var r := v.rect_to_screen(d.rect)
	if d.open:
		_dashed_rect(v, r, Color(Palette.WALL_EDGE, 0.5))
		return
	v.draw_rect(r, Palette.WALL)
	v.draw_rect(r, Palette.WALL_EDGE, false, 2.0)
	# A little sleeping-lamp keyhole: this door wants light.
	var c := r.get_center()
	var k := minf(r.size.x, r.size.y) * 0.3
	v.draw_arc(c, k, 0, TAU, 20, Color(SLEEP, 0.9), 2.0, true)
	v.draw_line(c - Vector2(k * 0.5, 0), c + Vector2(k * 0.5, 0), Color(SLEEP, 0.9), 2.0)


static func _draw_mirror(v: WorldView, light: OpticsModule, i: int, s: float) -> void:
	var m: Dictionary = light.mirrors[i]
	var ends := light.mirror_ends(i)
	var a := v.to_screen(ends[0])
	var b := v.to_screen(ends[1])
	if m.has("pedestal"):
		var pr := v.rect_to_screen(m.pedestal)
		var top := Vector2(pr.get_center().x, pr.position.y)
		v.draw_line(top, v.to_screen(m.center), Color(Palette.WALL_EDGE, 0.9), 3.0, true)
		v.draw_rect(pr, Palette.WALL)
		v.draw_rect(pr, Palette.WALL_TOP, false, 2.0)
		# Detent notches: where the mirror can click to.
		var c := v.to_screen(m.center)
		for k in int(m.steps):
			var ang := float(m.base) - float(m.step) * k
			var dir := Vector2(cos(ang), -sin(ang))
			var on := k == posmod(int(m.k), int(m.steps))
			v.draw_circle(c + dir * (float(m.length) * 0.5 * s + 7.0), 2.5 if on else 1.5,
				Color(MIRROR, 0.9 if on else 0.3))
	# Silver front, a dark back, a sheen that slides along.
	var n := (b - a).orthogonal().normalized()
	v.draw_line(a + n * 2.5, b + n * 2.5, Color(Palette.WALL_EDGE, 0.9), 3.0, true)
	v.draw_line(a, b, MIRROR, 4.0, true)
	v.draw_line(a.lerp(b, 0.2), a.lerp(b, 0.45), Color(Color.WHITE, 0.9), 2.0, true)
	v.draw_circle(v.to_screen(m.center), 3.0, Palette.WALL_EDGE)


static func _draw_receiver(v: WorldView, r: Dictionary, s: float, t: float) -> void:
	var p := v.to_screen(r.pos)
	var rad := float(r.radius) * s
	var tint := colour(r.colour) if r.colour != "" else BEAM.amber
	if r.lit:
		v.draw_circle(p, rad, Color(tint, 0.95))
		_glyph(v, r.glyph, p, rad * 0.55, Color(Palette.BOB_EYE, 0.8), true)
		return
	v.draw_circle(p, rad, Color(Palette.WORLD, 0.9))
	v.draw_arc(p, rad, 0, TAU, 32, Color(tint, 0.55), 2.5, true)
	_glyph(v, r.glyph, p, rad * 0.55, Color(tint, 0.7), false)
	# Asleep: a few z's drift up.
	var z := fposmod(t * 0.6, 1.0)
	v.draw_string(UiKit.font(700), p + Vector2(rad * 0.7, -rad * (0.9 + z)), "z", HORIZONTAL_ALIGNMENT_LEFT, -1,
		11, Color(SLEEP, 0.9 * (1.0 - z)))


static func _glyph(v: WorldView, glyph: String, p: Vector2, k: float, c: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	match glyph:
		"triangle":
			for j in 3:
				pts.append(p + Vector2.from_angle(-PI * 0.5 + TAU * j / 3.0) * k * 1.15)
		"square":
			for j in 4:
				pts.append(p + Vector2.from_angle(PI * 0.25 + TAU * j / 4.0) * k * 1.1)
		_:
			if filled:
				v.draw_circle(p, k * 0.8, c)
			else:
				v.draw_arc(p, k * 0.8, 0, TAU, 20, c, 2.0, true)
			return
	if filled:
		v.draw_colored_polygon(pts, c)
	else:
		pts.append(pts[0])
		v.draw_polyline(pts, c, 2.0, true)


static func _draw_socket(v: WorldView, light: OpticsModule, i: int, s: float, t: float) -> void:
	var sock: Dictionary = light.sockets[i]
	var p := v.to_screen(sock.pos)
	var up := Vector2(sock.facing.x, -sock.facing.y)
	var r := maxf(15.0, 0.75 * s)
	var c: Color = BEAM.white if sock.white else BEAM.amber
	if sock.lit:
		UiKit.draw_glow(v, p, r * 3.0, Color(c, 0.22 + 0.05 * sin(t * 3.0)))
	# The lamp: a cup that opens towards `facing`, with a little stand.
	var base := p - up * r * 0.35
	v.draw_line(base - up * r * 0.6, base - up * r * 0.1, Color(Palette.WALL_EDGE, 0.9), 4.0, true)
	UiKit.draw_cup(v, base, r, up, Color(c, 0.9 if sock.lit else 0.45))
	if not sock.lit:
		v.draw_arc(p, r * 0.45, 0, TAU, 20, Color(c, 0.25 + 0.2 * sin(t * 2.5)), 2.0, true)
		return
	# The aim: a short pointer on the lamp, so it reads even under Bob.
	var dir := Vector2(cos(sock.aim), -sin(sock.aim))
	v.draw_line(p + dir * r * 0.9, p + dir * r * 1.5, Color(c, 0.9), 3.0, true)


static func _dashed_rect(v: WorldView, r: Rect2, c: Color) -> void:
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		v.draw_dashed_line(corners[k], corners[(k + 1) % 4], c, 1.5, 6.0)


# ── Events and darkness (called by WorldView) ──────────────────────────

## Notice what the light layer did since the last frame. Returns whether
## Bob's velocity jump this frame was a hop out of a lamp (not a bonk).
static func track(v: WorldView, light: OpticsModule, riding: bool) -> bool:
	if light.release_serial != v._last_lamp_release:
		v._last_lamp_release = light.release_serial
		riding = true
		v.add_ring(v.to_screen(v.session.bob.position), 50.0, 0.35, Palette.BOB_GLOW)
		v.hopped.emit()
	if light.enter_serial != v._last_enter:
		v._last_enter = light.enter_serial
		riding = true
		v.add_ring(v.to_screen(v.session.bob.position), 60.0, 0.45, colour("amber"))
		v.seated.emit()
	if light.aim_serial != v._last_aim:
		v._last_aim = light.aim_serial
		v.aimed.emit()
	if light.bump_serial != v._last_bump:
		v._last_bump = light.bump_serial
		v.mirror_turned.emit()
	if light.lit_serial != v._last_lit:
		v._last_lit = light.lit_serial
		var r: Dictionary = light.receivers[light.last_lit]
		var c := colour(r.colour) if r.colour != "" else colour("amber")
		var p := v.to_screen(r.pos)
		v.add_ring(p, 70.0, 0.6, c)
		v.add_sparks(p, 18, c)
		v.lamp_woke.emit(light.last_lit)
	return riding


## Chapter 7's dark: holes of light around Bob, lamps, awake receivers,
## the goal and along every beam.
static func update_darkness(v: WorldView, rect: ColorRect) -> void:
	var light := v.session.optics()
	var dark := float(v.session.level.world_def.get("dark", 0.0))
	rect.visible = light != null and dark > 0.0
	if not rect.visible:
		return
	var m := rect.material as ShaderMaterial
	var wr := v.world_rect()
	var s := v.px_per_m()
	m.set_shader_parameter("darkness", dark)
	m.set_shader_parameter("world_rect", Vector4(wr.position.x, wr.position.y, wr.end.x, wr.end.y))
	# An Array, not a packed one: the lambda must append to this very list.
	var pts: Array[Vector3] = []
	var add := func(p: Vector2, metres: float) -> void:
		if pts.size() < 16:
			var q := v.to_screen(p)
			pts.append(Vector3(q.x, q.y, metres * s))
	if v.bob_shown():
		add.call(v.session.bob.position, 3.2)
	add.call(v.session.kernel.world.goal.get_center(), 2.4)
	for sock in light.sockets:
		add.call(sock.pos, 2.4 if sock.lit else 1.4)
	for r in light.receivers:
		add.call(r.pos, float(r.radius) * (4.0 if r.lit else 1.8))
	for b in light.bridges:
		if b.solid:
			add.call(b.rect.get_center(), b.rect.size.x * 0.6)
	var segs: Array[Vector4] = []
	for b in light.beams:
		if segs.size() >= 32:
			break
		var a := v.to_screen(b.a)
		var e := v.to_screen(b.b)
		segs.append(Vector4(a.x, a.y, e.x, e.y))
	var light_arr := pts.duplicate()
	while light_arr.size() < 16:
		light_arr.append(Vector3.ZERO)
	while segs.size() < 32:
		segs.append(Vector4.ZERO)
	m.set_shader_parameter("n_lights", pts.size())
	m.set_shader_parameter("lights", light_arr)
	m.set_shader_parameter("n_segs", mini(light.beams.size(), 32))
	m.set_shader_parameter("segs", segs)
	m.set_shader_parameter("seg_radius", maxf(14.0, 1.6 * s))
