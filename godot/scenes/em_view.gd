class_name EMView
extends RefCounted
## Draws the electricity and magnetism layer (chapters 5 and 6) for a
## WorldView: charged balls with their field arrows, capacitor plates,
## wool / glass / ground pads, magnetic fields (crosses and dots), wire
## loops and their doors, and Bob's own charge. Pure view: it only reads
## the EMModule.
##
## The world has no colour yet when these chapters come (that is chapter
## 10), so a charge is always told by its glyph (+ / -) first; the warm and
## cool tints only help.

const PLUS := Color("ffb37a")
const MINUS := Color("8fc3ff")
const NEUTRAL := Color("98a2bd")
const WOOL := Color("d8cdb8")
const GLASS := Color("cfeaff")
const GROUND := Color("8f9bb8")
const MAGNET := Color("b79cff")
const WIRE := Color("e7b866")


static func sign_colour(q: float) -> Color:
	if q > 0.0:
		return PLUS
	if q < 0.0:
		return MINUS
	return NEUTRAL


static func glyph(q: float) -> String:
	return "+" if q > 0.0 else ("−" if q < 0.0 else "0")


## Everything that sits in the world, drawn under Bob.
static func draw_world(v: WorldView, em: EMModule, t: float) -> void:
	var s := v.px_per_m()
	for m in em.magnets:
		_draw_magnet(v, m, s, t)
	for cap in em.capacitors:
		_draw_capacitor(v, cap, s, t)
	for c in em.chargers:
		_draw_charger(v, c, s, t)
	for i in em.coils.size():
		_draw_coil(v, em.coils[i], t)
	for d in em.doors:
		_draw_door(v, d)
	for c in em.charges:
		_draw_charge(v, c, s, t)
	SmashView.draw_world(v, em, t)


## On top of Bob: his charge as a badge, and the electric push on him.
static func draw_bob_charge(v: WorldView, ci: CanvasItem, em: EMModule, t: float) -> void:
	if not v.bob_shown():
		return
	var p := v.to_screen(v.session.bob.position)
	var r := maxf(14.0, v.px_per_m() * 0.45)
	if em.bob_charge != 0:
		var col := sign_colour(em.bob_charge)
		UiKit.draw_glow(ci, p, r * 3.2, Color(col, 0.18 + 0.06 * sin(t * 5.0)))
		# The badge is the flip's feedback: at least 14 px, and it pops
		# for a moment when the charge changes.
		var pop := 1.0 + 0.5 * clampf(1.0 - (t - float(v.em_seen.get("changed_at", -9.0))) / 0.2, 0.0, 1.0)
		var br := maxf(14.0, r * 0.5) * pop
		var at := p + Vector2(r * 0.95 + br * 0.4, -r * 0.95 - br * 0.4)
		ci.draw_circle(at, br, Color(Palette.PANEL, 0.95))
		ci.draw_arc(at, br, 0, TAU, 24, col, 2.5, true)
		_sign(ci, at, br * 0.55, em.bob_charge, col)
		var f := em.last_force
		if f.length() > 0.2:
			var dir := Vector2(f.x, -f.y).normalized()
			var len := clampf(f.length() * 6.0, 18.0, 70.0)
			UiKit.draw_arrow(ci, p + dir * (r + 4.0), p + dir * (r + 4.0 + len), Color(col, 0.85), 3.5)


## A plus or a minus drawn as strokes (fonts differ on the web).
static func _sign(ci: CanvasItem, at: Vector2, k: float, q: float, col: Color) -> void:
	var w := maxf(2.0, k * 0.45)
	ci.draw_line(at - Vector2(k, 0), at + Vector2(k, 0), col, w, true)
	if q > 0.0:
		ci.draw_line(at - Vector2(0, k), at + Vector2(0, k), col, w, true)
	elif q == 0.0:
		ci.draw_arc(at, k * 0.8, 0, TAU, 16, col, w * 0.7, true)


## A charged ball: arrows on rings pointing out (+) or in (-), drifting the
## same way, and the ball with its sign.
static func _draw_charge(v: WorldView, c: Dictionary, s: float, t: float) -> void:
	var p := v.to_screen(c.pos)
	var q := float(c.charge)
	var col := sign_colour(q)
	var core := float(c.core) * s
	var out := 1.0 if q > 0.0 else -1.0
	for ring in [1.8, 3.0, 4.6]:
		var r_m: float = ring + fposmod(t * 0.25 * out, 1.0) * 0.6
		var n := int(clampf(r_m * 3.0, 8.0, 16.0))
		var a := clampf(absf(q) / (r_m * r_m) / 6.0, 0.08, 0.4)
		for i in n:
			var d := Vector2.from_angle(TAU * i / n + ring)
			var at := p + d * r_m * s
			var tip := at + d * out * 9.0
			UiKit.draw_arrow(v, at - d * out * 3.0, tip, Color(col, a), 2.0)
	UiKit.draw_glow(v, p, core * 2.6, Color(col, 0.3))
	v.draw_circle(p, core, Color(Palette.PANEL_HI, 1.0))
	v.draw_arc(p, core, 0, TAU, 40, Color(col, 0.95), 3.0, true)
	_sign(v, p, core * 0.5, q, col)


## Two plates and the even field between them: arrows marching along it.
static func _draw_capacitor(v: WorldView, cap: Dictionary, s: float, t: float) -> void:
	var r := v.rect_to_screen(cap.rect)
	var e: Vector2 = cap.field
	if e == Vector2.ZERO:
		return
	var dir := Vector2(e.x, -e.y).normalized()  # screen space
	v.draw_rect(r, Color(Palette.FIELD, 0.05))
	# Plates on the two sides the field runs between: + where it starts.
	var vertical := absf(dir.y) >= absf(dir.x)
	var plus_side: Rect2
	var minus_side: Rect2
	var th := 6.0
	if vertical:
		var top := Rect2(r.position - Vector2(0, th), Vector2(r.size.x, th))
		var bottom := Rect2(Vector2(r.position.x, r.end.y), Vector2(r.size.x, th))
		plus_side = top if dir.y > 0.0 else bottom
		minus_side = bottom if dir.y > 0.0 else top
	else:
		var left := Rect2(r.position - Vector2(th, 0), Vector2(th, r.size.y))
		var right := Rect2(Vector2(r.end.x, r.position.y), Vector2(th, r.size.y))
		plus_side = left if dir.x > 0.0 else right
		minus_side = right if dir.x > 0.0 else left
	v.draw_rect(plus_side, PLUS)
	v.draw_rect(minus_side, MINUS)
	var n := maxi(2, int((plus_side.size.x if vertical else plus_side.size.y) / maxf(s * 1.6, 30.0)))
	for k in n:
		var u := (k + 0.5) / n
		var a := plus_side.position + (Vector2(plus_side.size.x * u, th * 0.5) if vertical
			else Vector2(th * 0.5, plus_side.size.y * u))
		var b := minus_side.position + (Vector2(minus_side.size.x * u, th * 0.5) if vertical
			else Vector2(th * 0.5, minus_side.size.y * u))
		var outer := (a - r.get_center()).normalized() * 12.0
		_sign(v, a + outer, 5.0, 1.0, PLUS)
		_sign(v, b + (b - r.get_center()).normalized() * 12.0, 5.0, -1.0, MINUS)
		# Field arrows marching from + to -.
		var len := a.distance_to(b)
		var step := maxf(s * 1.4, 26.0)
		var off := fposmod(t * s * 0.6, step)
		var d := 0.0 + off
		while d < len - 8.0:
			var at := a.lerp(b, d / len)
			UiKit.draw_arrow(v, at - dir * 6.0, at + dir * 6.0, Color(Palette.FIELD, 0.35), 2.0)
			d += step


## Wool is fluffy, glass shines, ground is a plate with the earth sign.
static func _draw_charger(v: WorldView, c: Dictionary, s: float, t: float) -> void:
	var r := v.rect_to_screen(c.rect)
	var q := int(c.charge)
	var col := WOOL if q < 0 else (GLASS if q > 0 else GROUND)
	v.draw_rect(r, Color(col, 0.22))
	if q < 0:
		var n := maxi(3, int(r.size.x / 9.0))
		for k in n:
			var x := r.position.x + r.size.x * (k + 0.5) / n
			var h := 4.0 + 2.0 * sin(k * 1.7 + t * 2.0)
			v.draw_circle(Vector2(x, r.position.y + h), 4.5, Color(col, 0.75))
	elif q > 0:
		v.draw_rect(r, Color(col, 0.8), false, 2.0)
		var sweep := fposmod(t * 0.5, 1.6) - 0.3
		var x := r.position.x + r.size.x * sweep
		if sweep > 0.0 and sweep < 1.0:
			v.draw_line(Vector2(x, r.end.y), Vector2(x + 10.0, r.position.y), Color(Color.WHITE, 0.6), 3.0)
	else:
		v.draw_rect(r, Color(col, 0.9), false, 2.0)
		var c0 := Vector2(r.get_center().x, r.position.y - 6.0)
		for k in 3:
			var w := 12.0 - k * 4.0
			v.draw_line(c0 + Vector2(-w, -k * 4.0), c0 + Vector2(w, -k * 4.0), Color(col, 0.9), 2.0)
	var label := str(c.label)
	if label == "":
		label = "wool" if q < 0 else ("glass" if q > 0 else "ground")
	var sign_txt := " (" + glyph(q) + ")" if q != 0 else " (0)"
	MomentumView._label(v, Vector2(r.get_center().x, r.position.y - (20.0 if q == 0 else 8.0)), label + sign_txt,
		clampi(int(s * 0.42), 12, 15), Color(col, 0.95))


## A magnetic field out of the screen is a grid of dots, into it a grid of
## crosses. They pulse slowly so the zone reads as "something is here".
static func _draw_magnet(v: WorldView, m: Dictionary, s: float, t: float) -> void:
	var r := v.rect_to_screen(m.rect)
	var b := float(m.b)
	v.draw_rect(r, Color(MAGNET, 0.06 + 0.03 * absf(b)))
	v.draw_rect(r, Color(MAGNET, 0.35), false, 1.5)
	var step := maxf(s * 1.5, 34.0)
	var a := 0.35 + 0.15 * sin(t * 2.0)
	var y := r.position.y + step * 0.5
	while y < r.end.y:
		var x := r.position.x + step * 0.5
		while x < r.end.x:
			var p := Vector2(x, y)
			if b > 0.0:
				v.draw_circle(p, 2.5, Color(MAGNET, a))
				v.draw_arc(p, 7.0, 0, TAU, 16, Color(MAGNET, a * 0.7), 1.5, true)
			else:
				v.draw_line(p + Vector2(-5, -5), p + Vector2(5, 5), Color(MAGNET, a), 2.0, true)
				v.draw_line(p + Vector2(-5, 5), p + Vector2(5, -5), Color(MAGNET, a), 2.0, true)
			x += step
		y += step
	if str(m.label) != "":
		MomentumView._label(v, r.position + Vector2(r.size.x * 0.5, 18.0), str(m.label), 13, Color(MAGNET, 0.9))


## A loop of wire seen at a slant: an ellipse. Lit once Bob made a current.
static func _draw_coil(v: WorldView, c: Dictionary, t: float) -> void:
	var r := v.rect_to_screen(c.rect)
	var on: bool = c.lit
	var col := Color(WIRE, 0.95 if on else 0.55)
	var center := r.get_center()
	var n := 3
	for k in n:
		var x := r.position.x + r.size.x * (k + 0.5) / n
		var pts := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			pts.append(Vector2(x + cos(a) * r.size.x * 0.18, center.y + sin(a) * r.size.y * 0.5))
		v.draw_polyline(pts, col, 3.0, true)
	if on or float(c.current) > 0.0:
		var k := 1.0 if on else float(c.current)
		UiKit.draw_glow(v, center, r.size.y * 0.9, Color(WIRE, 0.25 * k + 0.08 * sin(t * 6.0)))
	var label := str(c.label)
	if label != "":
		MomentumView._label(v, Vector2(center.x, r.position.y - 8.0), label, 13, col)


static func _draw_door(v: WorldView, d: Dictionary) -> void:
	var r := v.rect_to_screen(d.rect)
	if d.open:
		MomentumView._dashed(v, r, Color(WIRE, 0.4))
		return
	v.draw_rect(r, Palette.WALL)
	v.draw_rect(r, Color(WIRE, 0.7), false, 2.0)
	# A little wire squiggle: this door wants a current.
	var c := r.get_center()
	var k := minf(r.size.x, r.size.y) * 0.3
	v.draw_arc(c, k, PI * 0.2, PI * 1.8, 12, Color(WIRE, 0.8), 1.5, true)


# ── Events (called by WorldView) ────────────────────────────────────────

## Notice what changed since the last frame: Bob's charge, loops lighting
## up, doors opening. Signals for the sound.
static func track(v: WorldView, em: EMModule) -> void:
	SmashView.track(v, em)
	var seen: Dictionary = v.em_seen
	if int(seen.get("charge", 0)) != em.charge_serial:
		seen.charge = em.charge_serial
		seen.changed_at = v._anim
		var p := v.to_screen(v.session.bob.position)
		var col := sign_colour(em.bob_charge)
		v.add_ring(p, 55.0, 0.4, col)
		v.add_sparks(p, 10, col)
		v.em_event.emit("charge", float(em.bob_charge))
	if int(seen.get("coil", 0)) != em.coil_serial:
		seen.coil = em.coil_serial
		var c := v.rect_to_screen(em.coils[em.last_coil].rect).get_center()
		v.add_ring(c, 80.0, 0.6, WIRE)
		v.add_sparks(c, 18, WIRE)
		v.em_event.emit("coil", 1.0)
	if int(seen.get("door", 0)) != em.door_serial:
		seen.door = em.door_serial
		v.em_event.emit("door", 1.0)


static func sync(v: WorldView, em: EMModule) -> void:
	v.em_seen = {"charge": em.charge_serial, "coil": em.coil_serial, "door": em.door_serial}
	SmashView.sync(v, em)
