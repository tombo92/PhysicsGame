class_name SmashView
extends RefCounted
## Draws the particle chapter "Smash!" (SmashLayer) for a WorldView, called
## by EMView: bubble tracks (a dotted line of tiny bubbles, red for plus,
## blue for minus, yellow light), the faint V of an old decay, lead sheets,
## gates that catch tracks, anti-Bob, and the launcher with its stops.
## Pure view: it only reads the module; sounds play straight from here.

const LIGHT := Color("ffe36b")
const LEAD := Color("6e7486")
const ANTI := Color("2a2f45")
const GATE := Color("4ef0a0")


static func draw_world(v: WorldView, em: EMModule, t: float) -> void:
	var sm := em.smash
	if not sm.is_active():
		return
	var s := v.px_per_m()
	for c in sm.converters:
		var r := v.rect_to_screen(c.rect)
		v.draw_rect(r, Color(LEAD, 0.9))
		v.draw_rect(r, Color(LEAD.lightened(0.4), 0.9), false, 2.0)
		v._label(r.get_center() + Vector2(0, -r.size.y * 0.5 - 14), "lead", Color(LEAD.lightened(0.5), 0.9))
	for vx in sm.vertices:
		_draw_old_v(v, em, vx, s)
	for c in sm.catchers:
		_draw_gate(v, c, t)
	for p in sm.products:
		_draw_track(v, p, s)
	for a in sm.antis:
		if a.alive:
			_draw_anti(v, v.to_screen(a.pos), s, t)
	if not sm.launcher.is_empty():
		_draw_launcher(v, sm, s, t)
	_draw_photon(v, em, s, t)


## The V of a decay that happened before: two short tracks from its tip,
## so the player can find where the neutral one must have gone.
static func _draw_old_v(v: WorldView, em: EMModule, vx: Dictionary, s: float) -> void:
	if vx.used:
		return
	var speed := 5.0
	var base := Vector2.RIGHT
	if not em.smash.launcher.is_empty():
		speed = float((em.smash.launcher.speeds as Array)[0])
		base = ((vx.pos as Vector2) - (em.smash.launcher.pos as Vector2)).normalized()
	# Both arms leave the tip as the old event did: along the hidden line.
	for side in [1, -1]:
		var q: int = int(vx.charge) * side
		var vel := base.rotated(float(vx.split) * 0.5 * q) * speed
		var p: Vector2 = vx.pos
		for i in 60:
			var b := em.b_field(p)
			vel = vel.rotated(-q * b / 60.0)
			p += vel / 60.0
			if i % 3 == 0:
				v.draw_circle(v.to_screen(p), maxf(1.5, s * 0.05), Color(EMView.sign_colour(q), 0.45 * (1.0 - i / 60.0)))
	v.draw_arc(v.to_screen(vx.pos), maxf(6.0, float(vx.radius) * s), 0, TAU, 24, Color(EMView.NEUTRAL, 0.5), 1.5, true)


static func _draw_gate(v: WorldView, c: Dictionary, t: float) -> void:
	var r := v.rect_to_screen(c.rect)
	var lit: bool = c.lit
	var col := Color(GATE, 0.9 if lit else 0.45)
	if lit:
		UiKit.draw_glow(v, r.get_center(), r.size.length() * 0.9, Color(GATE, 0.25 + 0.05 * sin(t * 6.0)))
	v.draw_rect(r, Color(GATE, 0.22 if lit else 0.06))
	v.draw_rect(r, col, false, 3.0)
	if str(c.label) != "":
		v._label(r.get_center(), str(c.label), col)


## A track of bubbles: dots along the stored trail, the head a bright dot.
static func _draw_track(v: WorldView, p: Dictionary, s: float) -> void:
	var col := LIGHT if p.flash else EMView.sign_colour(float(p.charge))
	var tr: PackedVector2Array = p.trail
	if p.flash:
		v.draw_line(v.to_screen(p.start), v.to_screen(p.pos), Color(col, 0.85), maxf(2.0, s * 0.08), true)
	else:
		for i in tr.size():
			v.draw_circle(v.to_screen(tr[i]), maxf(1.5, s * 0.06), Color(col, 0.75))
	if p.alive:
		var head := v.to_screen(p.pos)
		UiKit.draw_glow(v, head, maxf(10.0, s * 0.6), Color(col, 0.35))
		v.draw_circle(head, maxf(4.0, s * 0.18), col)


## Anti-Bob: Bob in negative, dark body with a light rim and light eyes.
static func _draw_anti(v: WorldView, p: Vector2, s: float, t: float) -> void:
	var r := maxf(12.0, s * 0.45)
	UiKit.draw_glow(v, p, r * 2.6, Color(EMView.PLUS, 0.18 + 0.05 * sin(t * 4.0)))
	_draw_anti_at(v, p, r)
	v._label(p + Vector2(0, -r - 14), "anti-Bob", Color(Palette.TEXT_DIM, 0.9))


static func _draw_anti_at(ci: CanvasItem, p: Vector2, r: float) -> void:
	ci.draw_circle(p, r, ANTI)
	ci.draw_arc(p, r, 0, TAU, 32, Color(Palette.BOB, 0.9), 2.5, true)
	for side in [-1.0, 1.0]:
		ci.draw_circle(p + Vector2(side * r * 0.32, -r * 0.1), r * 0.12, Palette.BOB)


static func _draw_launcher(v: WorldView, sm: SmashLayer, s: float, t: float) -> void:
	var at := v.to_screen(sm.launcher.pos)
	var r := maxf(18.0, s * 0.7)
	if sm.holding:
		var dir := sm.launch_velocity(sm.stop).normalized()
		var screen_dir := Vector2(dir.x, -dir.y)
		# The aim: a dashed line ahead of the barrel.
		for i in range(2, 9):
			var a := at + screen_dir * r * 0.9 * i
			v.draw_circle(a, 2.5, Color(Palette.ACCENT, 0.7 - i * 0.06))
		v.draw_line(at, at + screen_dir * r * 1.4, Color(Palette.ACCENT, 0.8), r * 0.5, true)
		var n := sm.stop_count()
		var gap := 26.0
		var y := at.y + r * 1.6
		var x0 := at.x - gap * (n - 1) * 0.5
		for i in n:
			var p := Vector2(x0 + gap * i, y)
			var on := i == sm.stop
			v.draw_circle(p, 9.0 if on else 5.0, Palette.ACCENT if on else Color(Palette.TEXT, 0.35))
			if on and sm.launch_progress() > 0.0:
				v.draw_arc(p, 14.0, -PI * 0.5, -PI * 0.5 + TAU * sm.launch_progress(), 24, GATE, 3.0, true)
	v.draw_arc(at, r, 0, TAU, 32, Color(Palette.ACCENT, 0.35 + 0.1 * sin(t * 3.0)), 3.0, true)


## Bob as light (before a lead sheet): a yellow ray from where he left.
static func _draw_photon(v: WorldView, em: EMModule, s: float, t: float) -> void:
	var sm := em.smash
	if sm.converters.is_empty() or sm.holding or em.bob_charge != 0 or sm.launcher.is_empty():
		return
	var a := v.to_screen(sm.launcher.pos)
	var b := v.to_screen(v.session.bob.position)
	var d := b - a
	var n := d.length()
	if n < 2.0:
		return
	var nrm := Vector2(-d.y, d.x) / n
	var pts := PackedVector2Array()
	for i in int(n / 4.0) + 1:
		var k := float(i) * 4.0
		pts.append(a + d / n * k + nrm * sin(k * 0.15 - t * 12.0) * maxf(2.0, s * 0.08))
	if pts.size() >= 2:
		v.draw_polyline(pts, Color(LIGHT, 0.85), 2.0, true)


## Called from EMView.track: hide Bob once he is gone, no trail while he is
## neutral (no charge, no bubbles), and a ring plus a sound for each event.
static func track(v: WorldView, em: EMModule) -> void:
	var sm := em.smash
	if not sm.is_active():
		return
	if sm.bob_gone:
		v._bob_visible = false
	if em.bob_charge == 0 or sm.holding:
		v.clear_trail()
	var seen: Dictionary = v.em_seen
	if int(seen.get("smash", 0)) == sm.event_serial:
		return
	seen.smash = sm.event_serial
	var p := v.to_screen(sm.last_at)
	match sm.last_event:
		"launch":
			Sfx.play("whoosh")
		"decay", "pair":
			v.add_ring(p, 60.0, 0.5, LIGHT)
			v.add_sparks(p, 14, LIGHT)
			Sfx.play("zap", 1.3)
		"annihilate", "collide":
			v.add_ring(p, 120.0, 0.7, LIGHT)
			v.add_sparks(p, 30, LIGHT)
			v.shake(4.0)
			Sfx.play("sparkle")
			Sfx.haptic(40)
		"catch":
			v.add_ring(p, 50.0, 0.5, GATE)
			Sfx.play("chime")


static func sync(v: WorldView, em: EMModule) -> void:
	v.em_seen["smash"] = em.smash.event_serial
