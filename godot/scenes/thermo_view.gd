class_name ThermoView
extends RefCounted
## Draws the heat layer (chapter 9) for a WorldView: gas zones full of
## jiggling particles (faster and warmer in colour the hotter they are),
## a thermometer per zone, stoves, piston lids and ice. Pure view: it only
## reads the ThermoModule. The particles are drawn, not simulated, so they
## cost nothing in the physics and nothing in a replay.

const COLD := Color("6f93c9")
const HOT := Color("e0874e")
const ICE := Color("bfe6ff")
## Particles per square metre of gas, and the most one zone draws.
const DENSITY := 1.4
const MAX_DOTS := 36


static func temp_colour(t: float) -> Color:
	return COLD.lerp(HOT, clampf(t, 0.0, 1.0))


## Everything that sits in the world, drawn under Bob.
static func draw_world(v: WorldView, heat: ThermoModule, t: float) -> void:
	var s := v.px_per_m()
	for i in heat.zones.size():
		_draw_zone(v, heat, i, s, t)
	for p in heat.pistons:
		_draw_lid(v, p)
	for i in heat.ratchets.size():
		_draw_ratchet(v, heat, i, s)
	for c in heat.ice:
		_draw_ice(v, c, t)
	for i in heat.heaters.size():
		_draw_stove(v, heat, i, s, t)


## The gas a zone holds. Under a piston the gas fills the space up to the lid.
static func _gas_rect(heat: ThermoModule, i: int) -> Rect2:
	var r: Rect2 = heat.zones[i].rect
	for p in heat.pistons:
		if p.zone == i:
			var lid: Rect2 = p.rect
			return Rect2(Vector2(r.position.x, r.position.y), Vector2(r.size.x, maxf(0.1, lid.position.y - r.position.y)))
	return r


static func _draw_zone(v: WorldView, heat: ThermoModule, i: int, s: float, t: float) -> void:
	var z: Dictionary = heat.zones[i]
	var temp: float = z.temp
	var col := temp_colour(temp)
	var gas := _gas_rect(heat, i)
	var r := v.rect_to_screen(gas)
	v.draw_rect(r, Color(col, 0.12 + 0.1 * temp))
	v.draw_rect(r, Color(col, 0.35), false, 1.5)
	# The particles: each wanders on its own Lissajous path, faster with heat.
	var n := clampi(int(gas.size.x * gas.size.y * DENSITY), 6, MAX_DOTS)
	var speed := 0.15 + 2.2 * sqrt(temp)
	var dot := clampf(s * 0.07, 1.6, 3.2)
	for k in n:
		var h1 := fposmod(k * 0.618034, 1.0)
		var h2 := fposmod(k * 0.414214 + 0.3, 1.0)
		var ph := t * speed * (0.6 + 0.8 * h1)
		var u := 0.5 + 0.47 * sin(ph * 1.3 + k * 2.1) * (0.5 + 0.5 * h2) + (h1 - 0.5) * 0.4
		var w := 0.5 + 0.47 * cos(ph * 1.7 + k * 1.3) * (0.5 + 0.5 * h1) + (h2 - 0.5) * 0.4
		var p := r.position + Vector2(clampf(u, 0.02, 0.98) * r.size.x, clampf(w, 0.02, 0.98) * r.size.y)
		v.draw_circle(p, dot, Color(col, 0.45 + 0.3 * temp))
	_draw_thermometer(v, heat.zones[i].rect, temp, str(z.label), s, _mark(v, heat, i))


## The temperature that matters in a zone, for a tick on its thermometer:
## where hot gas starts to float Bob, or where its ice melts.
## {t: float, text: String}, or empty.
static func _mark(v: WorldView, heat: ThermoModule, i: int) -> Dictionary:
	for c in heat.ice:
		if c.zone == i:
			return {"t": float(c.melt), "text": "melts"}
	var lift := float(heat.zones[i].lift)
	var g := v.session.kernel.world.gravity.length()
	if lift > 0.0 and g > 0.0 and g < lift:
		return {"t": g / lift, "text": "floats"}
	return {}


## A small thermometer in the zone's top right corner, filled to T, with a
## tick where something happens.
static func _draw_thermometer(v: WorldView, zone: Rect2, temp: float, label: String, s: float,
		mark: Dictionary) -> void:
	var r := v.rect_to_screen(zone)
	var h := clampf(r.size.y * 0.5, 26.0, 70.0)
	var w := 7.0
	# Top right, clear of the gravity hint (top left of the world).
	var at := Vector2(r.end.x - w - 10.0, r.position.y + 8.0)
	if r.size.y < h + 22.0:
		at = Vector2(r.position.x + 8.0, r.position.y - h - 18.0)  # flat zones (under a lid): above it
	var tube := Rect2(at, Vector2(w, h))
	v.draw_rect(tube, Color(Palette.PANEL, 0.9))
	v.draw_rect(Rect2(at + Vector2(0, h * (1.0 - temp)), Vector2(w, h * temp)), temp_colour(temp))
	v.draw_rect(tube, Color(Palette.TEXT_DIM, 0.8), false, 1.5)
	v.draw_circle(at + Vector2(w * 0.5, h + 4.0), 5.5, temp_colour(temp))
	if not mark.is_empty():
		var y := at.y + h * (1.0 - float(mark.t))
		var on := temp >= float(mark.t) - 1e-6
		var c := Color(Palette.TEXT, 0.95) if on else Color(Palette.TEXT_DIM, 0.8)
		v.draw_line(Vector2(at.x - 5.0, y), Vector2(at.x + w + 5.0, y), c, 2.0)
		var font := UiKit.font(700)
		var tw := font.get_string_size(str(mark.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		v.draw_string(font, Vector2(at.x - tw - 8.0, y + 4.0), str(mark.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
	if label != "" and s > 14.0:
		var font := UiKit.font(700)
		var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		v.draw_string(font, at + Vector2(-lw - 5.0, 12.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(Palette.TEXT_DIM, 0.9))


static func _draw_lid(v: WorldView, p: Dictionary) -> void:
	var r := v.rect_to_screen(p.rect)
	v.draw_rect(r, Palette.WALL_TOP)
	v.draw_rect(r, Palette.WALL_EDGE, false, 2.0)
	for k in 3:
		var x := r.position.x + r.size.x * (0.2 + 0.3 * k)
		v.draw_circle(Vector2(x, r.get_center().y), 2.0, Palette.WALL_EDGE)


## The tiny engine: a toothed rack, the carriage the piston pushes up (a rod
## from the lid while a stroke is running), the pawl, and one dot per notch
## that lights up when the pawl clicks in.
static func _draw_ratchet(v: WorldView, heat: ThermoModule, i: int, s: float) -> void:
	var r: Dictionary = heat.ratchets[i]
	var car := v.rect_to_screen(r.rect)
	var base := v.rect_to_screen(r.base)
	var top_y := base.end.y - (float(r.notches) * float(r.notch) + base.size.y / s) * s
	# The rack: a post left of the carriage with one tooth per notch.
	var rack := Rect2(Vector2(base.position.x - 0.35 * s, top_y), Vector2(0.28 * s, base.end.y - top_y))
	v.draw_rect(rack, Palette.WALL)
	v.draw_rect(rack, Palette.WALL_EDGE, false, 1.5)
	for k in int(r.notches) + 1:
		var y := base.position.y - k * float(r.notch) * s
		var tooth := PackedVector2Array([Vector2(rack.end.x, y), Vector2(rack.end.x + 0.16 * s, y - 0.12 * s),
			Vector2(rack.end.x, y - 0.24 * s)])
		v.draw_colored_polygon(tooth, Palette.WALL_EDGE)
	# The rod: from the piston lid to the carriage's underside, taut during a stroke.
	var lid: Rect2 = v.rect_to_screen(heat.pistons[r.piston].rect)
	var stroke := heat.ratchet_stroke(i)
	var rod_from := Vector2(lid.get_center().x, lid.position.y)
	var rod_to := Vector2(car.position.x + 0.2 * s, car.end.y - 0.1 * s)
	v.draw_line(rod_from, rod_to, Color(Palette.TEXT_DIM, 0.35 + 0.5 * stroke), 2.5, true)
	# The carriage plate.
	v.draw_rect(car, Palette.WALL)
	v.draw_rect(Rect2(car.position, Vector2(car.size.x, minf(6.0, car.size.y))), Palette.ACCENT.darkened(0.15))
	v.draw_rect(car, Palette.WALL_EDGE, false, 2.0)
	# The pawl: a small yellow wedge on the rack at the carriage's height.
	var py := car.position.y + 3.0
	v.draw_colored_polygon(PackedVector2Array([Vector2(rack.end.x, py - 5.0), Vector2(car.position.x, py),
		Vector2(rack.end.x, py + 5.0)]), Palette.ACCENT)
	# Cycle dots above the rack.
	var d := clampf(0.16 * s, 5.0, 9.0)
	var n := int(r.notches)
	for k in n:
		var c := Vector2(rack.get_center().x + (k - (n - 1) * 0.5) * d * 2.6, top_y - d * 2.2)
		var done := k < int(r.count)
		v.draw_circle(c, d, Palette.ACCENT if done else Color(Palette.TEXT_DIM, 0.35))
		if done:
			UiKit.draw_glow(v, c, d * 2.2, Color(Palette.ACCENT, 0.25))


static func _draw_ice(v: WorldView, c: Dictionary, t: float) -> void:
	var r := v.rect_to_screen(c.rect)
	if c.melted:
		var y := r.end.y - 3.0
		v.draw_line(Vector2(r.position.x - 10.0, y), Vector2(r.end.x + 10.0, y), Color(ICE, 0.45 + 0.1 * sin(t * 2.0)),
			3.0, true)
		return
	v.draw_rect(r, Color(ICE, 0.35))
	v.draw_rect(r, Color(ICE, 0.85), false, 2.0)
	# A few facets, and the temperature it gives up at.
	var n := maxi(2, int(r.size.y / 26.0))
	for k in n:
		var y := r.position.y + r.size.y * (k + 0.5) / n
		v.draw_line(Vector2(r.position.x + 3, y), Vector2(r.end.x - 3, y - 8), Color(Color.WHITE, 0.4), 1.5, true)
	var font := UiKit.font(700)
	var txt := "melts at %d%%" % int(round(float(c.melt) * 100.0))
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	v.draw_string(font, Vector2(r.get_center().x - tw * 0.5, r.position.y - 6.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		Color(ICE, 0.9))


## A stove: a little pot with a flame that grows with its zone's heat and
## turns blue while Bob turns it down.
static func _draw_stove(v: WorldView, heat: ThermoModule, i: int, s: float, t: float) -> void:
	var h: Dictionary = heat.heaters[i]
	var p := v.to_screen(heat.heater_pos(i))
	var r := maxf(22.0, 0.7 * s)
	var temp: float = heat.zones[h.zone].temp
	var seated := heat.bob_heater == i
	var cooling := seated and heat.knob < -0.05
	var flame := Color("7fc4ff") if cooling else temp_colour(maxf(temp, 0.6))
	var size := r * (0.35 + 0.7 * temp) * (1.0 + 0.08 * sin(t * 13.0 + i))
	var base := p + Vector2(0, r * 0.75)
	UiKit.draw_glow(v, base, r * (1.2 + temp), Color(flame, 0.25))
	var tip := base + Vector2(0.15 * size * sin(t * 9.0), -size)
	v.draw_colored_polygon(PackedVector2Array([base + Vector2(-r * 0.32, 0), tip, base + Vector2(r * 0.32, 0)]),
		Color(flame, 0.85))
	UiKit.draw_cup(v, p + Vector2(0, r * 0.2), r * 0.75, Vector2.UP, Color(Palette.BOB_GLOW, 0.85 if seated else 0.5))


## On top of Bob while he sits in a stove: which way heats, which cools,
## and which way to pull to hop out.
static func draw_exit_hint(v: WorldView, ci: CanvasItem, heat: ThermoModule, t: float) -> void:
	if heat.bob_heater < 0:
		return
	var p := v.to_screen(heat.heater_pos(heat.bob_heater))
	var r := maxf(18.0, 1.1 * v.px_per_m())
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	var k := heat.exit_progress
	UiKit.draw_arrow(ci, p + Vector2(0, r + 4.0), p + Vector2(0, r + 26.0 + 6.0 * k),
		Color(Palette.TEXT, 0.55 + 0.25 * pulse + 0.2 * k), 4.0)
	var hot := clampf(heat.knob, 0.0, 1.0)
	var cold := clampf(-heat.knob, 0.0, 1.0)
	UiKit.draw_arrow(ci, p + Vector2(r + 4.0, 0), p + Vector2(r + 26.0, 0), Color(HOT, 0.45 + 0.55 * hot), 4.0)
	UiKit.draw_arrow(ci, p - Vector2(r + 4.0, 0), p - Vector2(r + 26.0, 0), Color(COLD, 0.45 + 0.55 * cold), 4.0)
	if k > 0.0:
		ci.draw_arc(p, r + 3.0, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(Palette.BOB_GLOW, 0.9), 3.0, true)


# ── Events (called by WorldView) ────────────────────────────────────────

## Notice what the heat layer did since the last frame. Returns whether
## Bob's velocity jump this frame was a hop out of a stove (not a bonk).
static func track(v: WorldView, heat: ThermoModule, riding: bool) -> bool:
	var seen: Dictionary = v.thermo_seen
	if int(seen.get("enter", 0)) != heat.enter_serial:
		seen.enter = heat.enter_serial
		riding = true
		v.add_ring(v.to_screen(v.session.bob.position), 60.0, 0.45, HOT)
		v.seated.emit()
	if int(seen.get("release", 0)) != heat.release_serial:
		seen.release = heat.release_serial
		riding = true
		v.add_ring(v.to_screen(v.session.bob.position), 50.0, 0.35, Palette.BOB_GLOW)
		v.hopped.emit()
	if int(seen.get("click", 0)) != heat.click_serial:
		seen.click = heat.click_serial
		for r in heat.ratchets:
			var c := v.rect_to_screen(r.rect)
			v.add_ring(Vector2(c.position.x, c.position.y), 50.0, 0.4, Palette.ACCENT)
		v.thermo_event.emit("melt", 0.0)
	if int(seen.get("melt", 0)) != heat.melt_serial:
		seen.melt = heat.melt_serial
		var c := v.rect_to_screen(heat.ice[heat.last_melt].rect).get_center()
		v.add_ring(c, 80.0, 0.6, ICE)
		v.add_sparks(c, 24, ICE)
		v.thermo_event.emit("melt", float(heat.last_melt))
	if heat.bob_heater >= 0 and absf(heat.knob) > 0.05:
		v.thermo_event.emit("knob", heat.knob)
	if heat.bob_heater >= 0:
		riding = true
	return riding


## Start counting from the session's current state (after a reset).
static func sync(v: WorldView, heat: ThermoModule) -> void:
	v.thermo_seen = {"enter": heat.enter_serial, "release": heat.release_serial, "melt": heat.melt_serial,
		"click": heat.click_serial}
