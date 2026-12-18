class_name RelView
extends RefCounted
## Draws the Speed Limit layer (relativity) for a WorldView. Pure view: it
## only reads the RelativityModule.
##   in the world  speed doors ("0.9 c"), clock doors (seconds left on the
##                 clock they listen to), colour doors with their lamp in
##                 the colour Bob sees, flash gates, the friend, the lamps
##                 that flash "at the same time"
##   above it      the two clocks (world grey, Bob gold) and Bob's speed as
##                 a share of c; in spacetime levels the x-t picture: time
##                 goes up, light is the 45 degree line, Bob's world line,
##                 his friend's, and Bob's tilted "now" at the flash
##   on Bob        he gets flatter in the direction he moves; carried ice

const BOB_CLOCK := Color("ffcf4a")
const WORLD_CLOCK := Color("aab4c8")
const LIGHT := Color("ffe27a")
const ICE := Color("bfe8ff")


static func of(session: LevelSession) -> RelativityModule:
	return session.kernel.rules.get_module("relativity") as RelativityModule


## Bob's squish for UiKit.draw_bob: flatter along x by 1 / gamma (drawn as
## an upright stretch, the volume-keeping squash does the rest).
static func squish(session: LevelSession, stretch: Vector2) -> Vector2:
	var rel := of(session)
	if rel == null:
		return stretch
	var g := rel.gamma_of(session.bob.velocity.length())
	return Vector2(0, -minf(0.4, g - 1.0)) if g > 1.02 else stretch


static func draw_world(v: WorldView, rel: RelativityModule, t: float) -> void:
	var s := v.px_per_m()
	var bob := v.session.bob
	for d in rel.speed_doors:
		_door(v, d.rect, d.open, Palette.VELOCITY, "%s c" % _n(float(d.need)), s)
	for d in rel.clock_doors:
		var on_bob: bool = d.clock == "bob"
		var left := maxf(0.0, float(d.open_for) - (rel.tau if on_bob else rel.time))
		var col := BOB_CLOCK if on_bob else WORLD_CLOCK
		_door(v, d.rect, d.open, col, "%.1f s %s" % [left, "Bob" if on_bob else "station"], s)
	for d in rel.colour_doors:
		var want := Color("6fa8ff") if d.sees == "blue" else Color("ff6f5e")
		_door(v, d.rect, d.open, want, "sees %s" % d.sees, s)
		var lamp := v.to_screen(Vector2(float(d.lamp), 0.0))
		var seen := seen_colour(rel.doppler(bob, float(d.lamp)))
		UiKit.draw_glow(v, lamp, 1.6 * s, Color(seen, 0.6))
		v.draw_circle(lamp, maxf(6.0, 0.45 * s), seen)
	for bn in rel.barns:
		var flash: float = clampf(1.0 - (rel.time - float(bn.at)) / 0.4, 0.0, 1.0) if bn.fired else 0.0
		for x: float in [float(bn.from), float(bn.to)]:
			var a := v.to_screen(Vector2(x, 1.0))
			var b := v.to_screen(Vector2(x, -1.0))
			v.draw_line(a, b, Color(Palette.HAZARD, 0.6 + 0.4 * flash), maxf(3.0, 0.15 * s))
			if flash > 0.0:
				UiKit.draw_glow(v, (a + b) * 0.5, 2.0 * s, Color(1, 1, 1, 0.6 * flash))
		v.draw_string(UiKit.font(600), v.to_screen(Vector2(float(bn.from), 1.0)) + Vector2(0, -6),
			"gate %s m" % _n(float(bn.to) - float(bn.from)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.TEXT_DIM)
	for d in rel.now_doors:
		_door(v, d.rect, d.open, LIGHT, "right first", s)
		for x in d.flashes:
			var p := v.to_screen(Vector2(float(x), 0.0))
			var lit := clampf(1.0 - absf(rel.time - float(d.at)) / 0.3, 0.0, 1.0)
			v.draw_circle(p, maxf(5.0, 0.35 * s), LIGHT.darkened(0.5 - 0.5 * lit))
			if lit > 0.0:
				UiKit.draw_glow(v, p, 2.5 * s, Color(LIGHT, 0.7 * lit))
	if rel.friend_velocity != Vector2.ZERO:
		var g := v.rect_to_screen(v.session.kernel.world.goal).get_center()
		BobForms.ghost_bob(v, g, clampf(0.45 * s, 10.0, 16.0), 0.8)
	var _unused := t


## What a yellow lamp looks like for Bob: shift > 1 bluer, < 1 redder.
static func seen_colour(shift: float) -> Color:
	var k := clampf(log(shift) / log(3.0), -1.0, 1.0)
	return LIGHT.lerp(Color("5b8cff"), k) if k > 0.0 else LIGHT.lerp(Color("ff4d3d"), -k)


static func _door(v: WorldView, r: Rect2, open: bool, col: Color, label: String, s: float) -> void:
	var sr := v.rect_to_screen(r)
	if open:
		v.draw_rect(sr, Color(col, 0.12))
		v.draw_rect(sr, Color(col, 0.5), false, 1.5)
	else:
		v.draw_rect(sr, Color(col, 0.7))
		v.draw_rect(sr, col.lightened(0.3), false, 2.0)
	v.draw_string(UiKit.font(600), Vector2(sr.position.x - 10.0, sr.position.y - 6.0), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(11, int(s * 0.45)), col)


## Above the world: clocks, speed, the spacetime picture; on Bob: ice and
## his length at the gate.
static func draw_over(v: WorldView, ci: CanvasItem, rel: RelativityModule, t: float) -> void:
	var panel := v.rect_to_screen(v.session.kernel.world.bounds)
	var bob := v.session.bob
	var top := 8.0
	var room := Rect2(panel.position.x, top, panel.size.x, maxf(0.0, panel.position.y - top - 10.0))
	if v.session.level.world_def.get("spacetime", false) and room.size.y > 60.0:
		_draw_spacetime(v, ci, rel, room)
	var clocks := Vector2(panel.position.x + 6.0, maxf(top, panel.position.y - 74.0))
	if v.session.level.world_def.get("spacetime", false):
		clocks = Vector2(panel.end.x - 250.0, top + 16.0)  # out of the way of the world lines
	_draw_clocks(ci, rel, bob, clocks)
	var bp := v.to_screen(bob.position)
	var s := v.px_per_m()
	if rel.ice_melt > 0.0:
		var left := clampf(1.0 - rel.tau / rel.ice_melt, 0.0, 1.0)
		var side := (10.0 + 8.0 * left) * (0.6 + 0.4 * left)
		var c := bp + Vector2(0, -26.0)
		if left > 0.0:
			ci.draw_rect(Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), Color(ICE, 0.9))
			ci.draw_rect(Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side * 0.3)), Color(1, 1, 1, 0.6))
		ci.draw_string(UiKit.font(600), c + Vector2(12, 4), "ice %.1f s" % maxf(0.0, rel.ice_melt - rel.tau),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ICE)
		if left < 1.0:
			ci.draw_circle(bp + Vector2(sin(t * 9.0) * 4.0, -12.0 + fmod(t * 30.0, 14.0)), 1.8, Color(ICE, 0.7))
	if not rel.barns.is_empty():
		# Bob's own length on the track, so the gate can be compared.
		var half := rel.length_now(bob) * 0.5 * s
		var y := bp.y + 18.0
		ci.draw_line(Vector2(bp.x - half, y), Vector2(bp.x + half, y), BOB_CLOCK, 3.0)
		for e in [-half, half]:
			ci.draw_line(Vector2(bp.x + e, y - 5.0), Vector2(bp.x + e, y + 5.0), BOB_CLOCK, 2.0)
		ci.draw_string(UiKit.font(600), Vector2(bp.x - 30.0, y + 18.0), "Bob %s m" % _n(rel.length_now(bob)),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, BOB_CLOCK)


static func _draw_clocks(ci: CanvasItem, rel: RelativityModule, bob: Particle, at: Vector2) -> void:
	var f := UiKit.font(700)
	var r := 14.0
	var items := [[rel.time, WORLD_CLOCK, "station"], [rel.tau, BOB_CLOCK, "Bob"]]
	for i in items.size():
		var c := at + Vector2(r + i * 118.0, r + 2.0)
		var secs: float = items[i][0]
		var col: Color = items[i][1]
		ci.draw_circle(c, r, Color(Palette.PANEL, 0.85))
		ci.draw_arc(c, r, 0, TAU, 32, col, 2.0, true)
		ci.draw_line(c, c + Vector2.from_angle(-PI * 0.5 + TAU * fmod(secs, 1.0)) * (r - 4.0), col, 2.0, true)
		ci.draw_string(f, c + Vector2(r + 6.0, 5.0), "%s %.1f s" % [items[i][2], secs], HORIZONTAL_ALIGNMENT_LEFT,
			-1, 13, col)
	# Speed as a share of c: a bar that never fills.
	var b := clampf(bob.velocity.length() / rel.c, 0.0, 1.0)
	var bar := Rect2(at + Vector2(0, 2.0 * r + 10.0), Vector2(160.0, 6.0))
	ci.draw_rect(bar, Color(Palette.PANEL_EDGE, 0.8))
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * b, bar.size.y)), Palette.VELOCITY)
	ci.draw_line(bar.position + Vector2(bar.size.x, -3), bar.end + Vector2(0, 3), LIGHT, 2.0)
	ci.draw_string(f, bar.end + Vector2(8.0, 4.0), "%s c" % _n(b), HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
		Palette.VELOCITY)


## The x-t picture in `room`: x lines up with the track below, time goes
## up. Scaled so light is 45 degrees while it fits, flatter time if not.
static func _draw_spacetime(v: WorldView, ci: CanvasItem, rel: RelativityModule, room: Rect2) -> void:
	var base := room.end.y
	var span := maxf(4.0, rel.time * 1.15)
	for d in rel.now_doors:
		span = maxf(span, float(d.at) * 1.3)
	var per_s := minf(v.px_per_m() * rel.c, (room.size.y - 20.0) / span)
	var to := func(x: float, tt: float) -> Vector2: return Vector2(v.to_screen(Vector2(x, 0)).x, base - tt * per_s)
	ci.draw_rect(room, Color(Palette.PANEL, 0.35))
	ci.draw_line(Vector2(room.position.x, base), Vector2(room.end.x, base), Palette.TEXT_FAINT, 1.5)
	var x0 := rel.history[0].x if not rel.history.is_empty() else 0.0
	ci.draw_line(to.call(x0, 0.0), to.call(x0, span), Color(Palette.TEXT_FAINT, 0.6), 1.0)
	ci.draw_string(UiKit.font(600), to.call(x0, span) + Vector2(6, 12), "time", HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		Palette.TEXT_DIM)
	# Light from Bob's start: he can never get outside these lines. They
	# stop at the ends of the track.
	var w := v.session.kernel.world.bounds
	for dir in [-1.0, 1.0]:
		var x_end := clampf(x0 + dir * rel.c * span, w.position.x, w.end.x)
		var t_end := absf(x_end - x0) / rel.c
		if t_end > 0.05:
			ci.draw_line(to.call(x0, 0.0), to.call(x_end, t_end), Color(LIGHT, 0.55), 2.0, true)
		if t_end > span * 0.3:
			ci.draw_string(UiKit.font(600), to.call(x0 + (x_end - x0) * 0.6, t_end * 0.6) + Vector2(8, 0), "light",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, LIGHT)
	if rel.friend_velocity != Vector2.ZERO:
		var g := rel.friend_x0
		var g_end := minf(g + rel.friend_velocity.x * span, w.end.x)
		ci.draw_line(to.call(g, 0.0), to.call(g_end, (g_end - g) / rel.friend_velocity.x), Color(Palette.GOAL, 0.8),
			2.0, true)
	var pts := PackedVector2Array()
	for h in rel.history:
		pts.append(to.call(h.x, h.y))
	pts.append(to.call(v.session.bob.position.x, rel.time))
	if pts.size() > 1:
		ci.draw_polyline(pts, BOB_CLOCK, 3.0, true)
	for d in rel.now_doors:
		for x in d.flashes:
			ci.draw_circle(to.call(float(x), float(d.at)), 5.0, LIGHT)
		var a: Array = d.flashes
		ci.draw_dashed_line(to.call(float(a[0]) - 4.0, float(d.at)), to.call(float(a[1]) + 4.0, float(d.at)),
			Color(WORLD_CLOCK, 0.7), 1.5, 6.0)
		if d.fired:
			# Bob's "now" through his event at the flash: t - beta x / c = const.
			var bx := _x_at(rel, float(d.at))
			var k := float(d.beta) / rel.c
			ci.draw_line(to.call(bx - 10.0, float(d.at) - k * 10.0), to.call(bx + 10.0, float(d.at) + k * 10.0),
				BOB_CLOCK, 2.0, true)
			ci.draw_string(UiKit.font(600), to.call(bx + 10.0, float(d.at) + k * 10.0) + Vector2(4, -6),
				"Bob's now", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, BOB_CLOCK)


## Bob's x at world time tt, from the recorded world line.
static func _x_at(rel: RelativityModule, tt: float) -> float:
	for h in rel.history:
		if h.y >= tt:
			return h.x
	return rel.history[rel.history.size() - 1].x if not rel.history.is_empty() else 0.0


static func track(v: WorldView, rel: RelativityModule) -> void:
	if int(v.get_meta("rel_seen", 0)) == rel.event_serial:
		return
	v.set_meta("rel_seen", rel.event_serial)
	var bp := v.to_screen(v.session.bob.position)
	match rel.last_event:
		"flash":
			v.add_ring(bp, 120.0, 0.5, LIGHT)
			Sfx.play("sparkle")
		"door":
			v.add_ring(bp, 60.0, 0.4, BOB_CLOCK)
			Sfx.play("toggle")
		"melt":
			v.add_sparks(bp, 18, ICE)


static func _n(x: float) -> String:
	return ("%.2f" % x).rstrip("0").rstrip(".")
