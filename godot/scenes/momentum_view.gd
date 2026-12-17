class_name MomentumView
extends RefCounted
## Draws the collisions layer (chapter 8) for a WorldView: pucks, Rob, the
## rock, the sticky blob, thrown pebbles, pressure plates and their doors,
## plus each moving body's momentum arrow and the dotted "cue" line that
## shows where a resting Bob is about to go. Pure view, like WorldView: it
## only reads the MomentumModule.

const PUCK := Color("8b93ad")
const ROCK := Color("7d7466")
const BLOB := Color("a77fa0")
const PEBBLE := Color("a9a39a")
## Momentum arrows: metres of arrow per kg m/s.
const P_SCALE := 0.35
## Below this speed Bob counts as resting and the cue line shows.
const CUE_SPEED := 0.35
const CUE_LENGTH := 7.0


## Everything that sits in the world, drawn under Bob.
static func draw_world(v: WorldView, mom: MomentumModule, t: float) -> void:
	var s := v.px_per_m()
	for i in mom.plates.size():
		_draw_plate(v, mom.plates[i], s, t)
	for d in mom.doors:
		_draw_door(v, d)
	_draw_cue(v, mom, s)
	for i in mom.pucks.size():
		var p := mom.pucks[i]
		var at := v.to_screen(p.position)
		draw_puck(v, at, p.radius * s, p.mass, mom.info[i], t)
		if not mom.info[i].pebble and p.velocity.length() > 0.15:
			var pv := Vector2(p.velocity.x, -p.velocity.y) * p.mass * P_SCALE * s
			var from := at + pv.normalized() * (p.radius * s + 3.0)
			UiKit.draw_arrow(v, from, from + pv, Color(Palette.VELOCITY, 0.8), 3.0)
		if mom.info[i].label != "" and v.session.level.dimensions == 2:
			var tag: String = mom.info[i].label
			if absf(p.mass - 1.0) > 0.01 and not mom.info[i].pebble:
				tag += "  ×%s" % _num(p.mass)
			var size := clampi(int(s * 0.42), 12, 16)
			# Above the puck: goals write "stop here" below themselves.
			_label(v, at - Vector2(0, p.radius * s + 6.0), tag, size, Palette.TEXT_DIM)


## A round body seen from slightly above. `r` in pixels. `kind` is the
## puck's info ({sticky, face, pebble, label}); a heavy one is a rock.
static func draw_puck(ci: CanvasItem, p: Vector2, r: float, mass: float, kind: Dictionary, t: float) -> void:
	var base := PUCK
	if kind.get("pebble", false):
		base = PEBBLE
	elif kind.get("sticky", false):
		base = BLOB
	elif mass >= 2.5:
		base = ROCK
	var ink := Costumes.INK
	var outline := clampf(0.05 * r, 1.0, 2.5)
	# Contact shadow, a little low and to the right.
	ci.draw_circle(p + Vector2(r * 0.12, r * 0.22), r * 1.02, Color(0, 0, 0, 0.35))
	var pts := _outline(p, r, mass, kind, t)
	ci.draw_colored_polygon(pts, base.darkened(0.3))
	var lit := PackedVector2Array()
	var key := p + Vector2(-r * 0.35, -r * 0.4)
	for q in pts:
		lit.append(key + (q - key) * 0.86)
	ci.draw_colored_polygon(lit, base)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, ink, outline, true)
	if r >= 12.0:
		# Air-hockey rim: a thin inner ring, and one highlight.
		if not kind.get("sticky", false) and mass < 2.5:
			ci.draw_arc(p, r * 0.62, 0, TAU, 32, Color(base.lightened(0.25), 0.8), maxf(1.0, r * 0.06), true)
		ci.draw_arc(p, r * 0.8, PI * 1.05, PI * 1.45, 10, Color(1, 1, 1, 0.35), maxf(1.0, r * 0.08), true)
	if kind.get("face", false):
		_sleepy_face(ci, p, r, t)


## Rob's face: closed eyes, and a "z" now and then.
static func _sleepy_face(ci: CanvasItem, p: Vector2, r: float, t: float) -> void:
	var w := maxf(1.2, r * 0.09)
	for side in [-1.0, 1.0]:
		var e := p + Vector2(side * r * 0.32, r * 0.05)
		ci.draw_arc(e, r * 0.16, 0.15, PI - 0.15, 8, Costumes.INK, w, true)
	if r >= 10.0:
		var k := fmod(t * 0.5, 1.0)
		var z := p + Vector2(r * (0.8 + 0.3 * k), -r * (0.9 + 0.8 * k))
		_label(ci, z, "z", int(maxf(10.0, r * 0.7)), Color(Palette.TEXT_FAINT, 1.0 - k))


static func _outline(p: Vector2, r: float, mass: float, kind: Dictionary, t: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 28
	for i in n:
		var a := TAU * i / n
		var k := 1.0
		if kind.get("sticky", false):
			k += 0.06 * sin(a * 3.0 + t * 2.4) + 0.04 * sin(a * 5.0 - t * 1.7)
		elif mass >= 2.5 and not kind.get("pebble", false):
			k += 0.05 * sin(a * 4.0 + 1.3) + 0.04 * sin(a * 7.0)
		pts.append(p + Vector2.from_angle(a) * r * k)
	return pts


static func _draw_plate(v: WorldView, plate: Dictionary, s: float, t: float) -> void:
	var r := v.rect_to_screen(plate.rect)
	var down: bool = plate.down
	var col := Palette.BOB_GLOW if down else Palette.WALL_EDGE
	v.draw_rect(r, Color(col, 0.22 if down else 0.1))
	_dashed(v, r, Color(col, 0.9 if down else 0.6))
	# A press-down arrow (gone once pressed) and the weight it needs.
	var c := r.get_center()
	var k := minf(r.size.x, r.size.y) * 0.22
	if not down:
		var bob := 2.0 * sin(t * 3.0)
		UiKit.draw_arrow(v, c + Vector2(0, -k * 1.2 + bob), c + Vector2(0, k * 0.2 + bob), Color(col, 0.8), 2.5)
	else:
		v.draw_rect(Rect2(c - Vector2(k, k * 0.25), Vector2(k * 2.0, k * 0.5)), Color(col, 0.9))
	var need := float(plate.mass)
	if need > 1.0:
		var size := clampi(int(s * 0.42), 12, 16)
		_label(v, Vector2(c.x, r.end.y + size + 2.0), "needs ×%s" % _num(need), size, Palette.TEXT_DIM)


static func _draw_door(v: WorldView, d: Dictionary) -> void:
	var r := v.rect_to_screen(d.rect)
	if d.open:
		_dashed(v, r, Color(Palette.WALL_EDGE, 0.5))
		return
	v.draw_rect(r, Palette.WALL)
	v.draw_rect(r, Palette.WALL_EDGE, false, 2.0)
	# A little plate glyph: this door wants something pressed.
	var c := r.get_center()
	var k := minf(r.size.x, r.size.y) * 0.3
	v.draw_rect(Rect2(c - Vector2(k, k * 0.35), Vector2(k * 2.0, k * 0.7)), Color(Palette.TEXT_FAINT, 0.9), false, 1.5)


## Where a resting Bob is about to go: a dotted line along the stick, up to
## the first puck it would meet. Helps aiming a hit (a pool cue). A light
## touch (below MomentumModule.AIM_ZONE) only aims, so the line can be
## lined up before Bob moves.
static func _draw_cue(v: WorldView, mom: MomentumModule, s: float) -> void:
	var session := v.session
	if session.state != LevelSession.State.PLAYING or session.bob.velocity.length() > CUE_SPEED:
		return
	var push := BobInput.get_push()
	if session.level.dimensions == 1:
		push.y = 0.0
	if push.length() < 0.12 or session.fuel_left <= 0.0:
		return
	var dir := push.normalized()
	var o := session.bob.position
	var reach := CUE_LENGTH
	for p in mom.pucks:
		var hit := _ray_circle(o, dir, p.position, p.radius + MomentumModule.BOB_CONTACT)
		if hit > 0.0:
			reach = minf(reach, hit)
	var a := v.to_screen(o)
	var d := Vector2(dir.x, -dir.y)
	var step := maxf(8.0, s * 0.35)
	var x := MomentumModule.BOB_CONTACT * s + 4.0
	while x < reach * s:
		v.draw_circle(a + d * x, 1.8, Color(Palette.TEXT, 0.55 * (1.0 - x / (reach * s + 1.0)) + 0.15))
		x += step
	if reach < CUE_LENGTH:
		v.draw_arc(a + d * reach * s, MomentumModule.BOB_CONTACT * s, 0, TAU, 20, Color(Palette.TEXT, 0.45), 1.5, true)


static func _ray_circle(o: Vector2, d: Vector2, c: Vector2, r: float) -> float:
	var oc := o - c
	var b := oc.dot(d)
	var disc := b * b - (oc.length_squared() - r * r)
	if disc < 0.0:
		return -1.0
	var hit := -b - sqrt(disc)
	return hit if hit > 0.0 else -1.0


static func _dashed(ci: CanvasItem, r: Rect2, c: Color) -> void:
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var n := maxi(1, int(a.distance_to(b) / 10.0))
		for k in n:
			if k % 2 == 0:
				ci.draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), c, 2.0)


static func _label(ci: CanvasItem, at: Vector2, text: String, size: int, c: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


static func _num(x: float) -> String:
	return str(int(round(x))) if absf(x - round(x)) < 0.01 else "%.1f" % x


# ── Events (called by WorldView) ────────────────────────────────────────

## Notice what the collisions layer did since the last frame: rings and
## sparks at hits, puffs at throws, a flash at plates; signals for sound.
## Returns whether Bob's velocity jump this frame was a hit or a throw (the
## view then skips its own wall bonk).
static func track(v: WorldView, mom: MomentumModule, riding: bool) -> bool:
	var seen: Dictionary = v.mom_seen
	if int(seen.get("clack", 0)) != mom.clack_serial:
		seen.clack = mom.clack_serial
		riding = true
		var p := v.to_screen(mom.last_clack_at)
		var k := clampf(mom.last_clack_strength / 3.0, 0.2, 1.0)
		v.add_ring(p, 30.0 + 40.0 * k, 0.3, Palette.BOB_GLOW)
		v.add_sparks(p, int(6 + 10 * k), Palette.BOB_GLOW)
		v.shake(3.0 * k)
		v.momentum_event.emit("clack", mom.last_clack_mass)
	if int(seen.get("stick", 0)) != mom.stick_serial:
		seen.stick = mom.stick_serial
		riding = true
		v.momentum_event.emit("stick", 1.0)
	if int(seen.get("throw", 0)) != mom.throw_serial:
		seen.throw = mom.throw_serial
		riding = true
		var pebble := mom.pucks[mom.pucks.size() - 1]
		v.add_sparks(v.to_screen(pebble.position), 6, PEBBLE)
		v.momentum_event.emit("throw", 1.0)
	if int(seen.get("press", 0)) != mom.press_serial:
		seen.press = mom.press_serial
		for plate in mom.plates:
			if plate.down:
				var c := v.rect_to_screen(plate.rect).get_center()
				v.add_ring(c, 70.0, 0.6, Palette.BOB_GLOW)
		v.momentum_event.emit("press", 1.0)
	return riding


## Start counting from the session's current state (after a reset).
static func sync(v: WorldView, mom: MomentumModule) -> void:
	v.mom_seen = {"clack": mom.clack_serial, "stick": mom.stick_serial, "throw": mom.throw_serial,
		"press": mom.press_serial}
