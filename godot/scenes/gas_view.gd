class_name GasView
extends RefCounted
## Draws the gas particle layer (GasModule) for a WorldView: the box with
## its real particles (blue and red gas; warmer particles draw a short
## tail), inner walls, the divider handle, eyes that look at the gas,
## their doors and the gate seat. Pure view: it only reads the module.

const BLUE := Color("5aaaff")
const RED := Color("ff6e5a")
const EYE_OK := Color("4ef0a0")
const EYE_NO := Color("98a2bd")
const PARTICLE := [BLUE, RED]


static func draw_world(v: WorldView, gas: GasModule, t: float) -> void:
	var s := v.px_per_m()
	var box := v.rect_to_screen(gas.box)
	v.draw_rect(box, Color(0.5, 0.55, 0.75, 0.10))
	v.draw_rect(box, Color(0.5, 0.55, 0.75, 0.4), false, 1.5)
	var dot := clampf(s * 0.11, 2.0, 4.0)
	for i in gas.pos.size():
		var p := v.to_screen(gas.pos[i])
		var speed := gas.vel[i].length()
		var col: Color = PARTICLE[gas.colour[i] % 2]
		var d := gas.vel[i] / maxf(speed, 1e-3)
		var tail := clampf(speed * 0.13, 0.0, 1.6) * s * 0.35
		v.draw_line(p, p - Vector2(d.x, -d.y) * tail, Color(col, 0.35), dot * 0.7)
		v.draw_circle(p, dot, Color(col, 0.9))
	for i in gas.walls.size():
		_draw_wall(v, gas, i)
	for h in gas.handles:
		_draw_handle(v, h, s, t)
	for e in gas.eyes:
		_draw_eye(v, e, s)
	for d in gas.doors:
		_draw_door(v, d)
	if not gas.seat.is_empty():
		_draw_seat(v, gas, s)


static func _draw_wall(v: WorldView, gas: GasModule, i: int) -> void:
	var w: Dictionary = gas.walls[i]
	var r := v.rect_to_screen(w.rect)
	if w.kind == "lift" and w.open:
		v.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.8), Vector2(r.size.x, r.size.y * 0.2)),
			Color(Palette.WALL_EDGE, 0.5))
		return
	var open: bool = w.kind == "gate" and gas.gate_open and int(gas.seat.get("gate", -1)) == i
	if open and bool(gas.seat.get("sort", false)):
		_draw_sorting(v, gas, r)
		return
	if open:
		v.draw_rect(r, Color(Palette.ACCENT, 0.18))
		v.draw_rect(r, Color(Palette.ACCENT, 0.7), false, 2.0)
		return
	v.draw_rect(r, Palette.WALL_EDGE if w.kind != "gate" else Palette.ACCENT.darkened(0.2))
	v.draw_rect(Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 2)), Palette.WALL)


## Bob the demon at work: the gate glows in the colour he lets through,
## with an arrow for the way it may go.
static func _draw_sorting(v: WorldView, gas: GasModule, r: Rect2) -> void:
	var col: Color = RED if gas.gate_dir > 0 else BLUE
	v.draw_rect(r, Color(col, 0.22))
	v.draw_rect(r, Color(col, 0.8), false, 2.0)
	var c := r.get_center()
	var d := Vector2(float(gas.gate_dir), 0.0) * 22.0
	UiKit.draw_arrow(v, c - d, c + d, Color(col, 0.95), 4.0)


static func _draw_handle(v: WorldView, h: Dictionary, s: float, t: float) -> void:
	var p := v.to_screen(h.pos)
	var tilt := 0.7 if h.used else 0.0
	var tip := p + Vector2(-sin(tilt), -cos(tilt)) * s * 0.9
	v.draw_line(p, tip, Palette.ACCENT, 4.0)
	v.draw_circle(tip, 7.0, Palette.ACCENT)
	if not h.used:
		UiKit.draw_glow(v, tip, 20.0 + 3.0 * sin(t * 4.0), Color(Palette.ACCENT, 0.3))


static func _draw_eye(v: WorldView, e: Dictionary, s: float) -> void:
	var c := v.rect_to_screen(e.rect).get_center()
	var col: Color = EYE_OK if e.happy else EYE_NO
	var r := maxf(10.0, s * 0.45)
	v.draw_rect(v.rect_to_screen(e.rect), Color(col, 0.35), false, 1.0)
	v.draw_arc(c, r, 0, TAU, 20, Color(col, 0.85), 2.5, true)
	v.draw_circle(c, r * 0.42, col)
	if e.want == "pure":
		v.draw_circle(c + Vector2(r * 0.1, -r * 0.1), r * 0.14, PARTICLE[int(e.colour) % 2].lightened(0.3))
	elif e.want == "hot":
		_draw_heat_gauge(v, e)


## A thermometer for a "hot" eye: how warm its box is against the start,
## with a tick where the eye is happy.
static func _draw_heat_gauge(v: WorldView, e: Dictionary) -> void:
	var box := v.rect_to_screen(e.rect)
	var h := clampf(box.size.y * 0.6, 30.0, 80.0)
	var w := 7.0
	var at := Vector2(box.end.x - w - 10.0, box.position.y + 10.0)
	var top := float(e.level) * 1.25
	var fill := clampf(float(e.value) / top, 0.0, 1.0)
	var col: Color = ThermoView.temp_colour((float(e.value) - 1.0) / maxf(0.01, float(e.level) - 1.0) * 0.6 + 0.3)
	v.draw_rect(Rect2(at, Vector2(w, h)), Color(Palette.PANEL, 0.9))
	v.draw_rect(Rect2(at + Vector2(0, h * (1.0 - fill)), Vector2(w, h * fill)), col)
	v.draw_rect(Rect2(at, Vector2(w, h)), Color(Palette.TEXT_DIM, 0.8), false, 1.5)
	v.draw_circle(at + Vector2(w * 0.5, h + 4.0), 5.5, col)
	var y := at.y + h * (1.0 - float(e.level) / top)
	var c := Color(Palette.TEXT, 0.95) if e.happy else Color(Palette.TEXT_DIM, 0.8)
	v.draw_line(Vector2(at.x - 5.0, y), Vector2(at.x + w + 5.0, y), c, 2.0)
	var font := UiKit.font(700)
	var tw := font.get_string_size("hot", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	v.draw_string(font, Vector2(at.x - tw - 8.0, y + 4.0), "hot", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)


static func _draw_door(v: WorldView, d: Dictionary) -> void:
	var r := v.rect_to_screen(d.rect)
	if d.open:
		v.draw_rect(r, Color(EYE_OK, 0.12))
		v.draw_rect(r, Color(EYE_OK, 0.5), false, 1.5)
	else:
		v.draw_rect(r, Palette.WALL_EDGE)
		v.draw_rect(Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 2)), Palette.WALL)


static func _draw_seat(v: WorldView, gas: GasModule, s: float) -> void:
	var p := v.to_screen(gas.seat.pos)
	var r := maxf(18.0, 0.75 * s)
	var seated := gas.bob_seated
	UiKit.draw_cup(v, p + Vector2(0, r * 0.2), r * 0.8, Vector2.UP, Color(Palette.BOB_GLOW, 0.85 if seated else 0.5))


## On top of Bob while he sits in the gate: sideways opens it, down leaves.
static func draw_exit_hint(v: WorldView, ci: CanvasItem, gas: GasModule, t: float) -> void:
	if not gas.bob_seated:
		return
	var p := v.to_screen(gas.seat.pos)
	var r := maxf(18.0, 1.1 * v.px_per_m())
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	var k := gas.exit_progress
	UiKit.draw_arrow(ci, p + Vector2(0, r + 4.0), p + Vector2(0, r + 26.0 + 6.0 * k),
		Color(Palette.TEXT, 0.55 + 0.25 * pulse + 0.2 * k), 4.0)
	var sort := bool(gas.seat.get("sort", false))
	var right: Color = RED if sort else Palette.ACCENT
	var left: Color = BLUE if sort else Palette.ACCENT
	var on_r := 1.0 if gas.gate_open and (gas.gate_dir >= 0 or not sort) else 0.0
	var on_l := 1.0 if gas.gate_open and (gas.gate_dir <= 0 or not sort) else 0.0
	UiKit.draw_arrow(ci, p + Vector2(r + 4.0, 0), p + Vector2(r + 26.0, 0), Color(right, 0.45 + 0.55 * on_r), 4.0)
	UiKit.draw_arrow(ci, p - Vector2(r + 4.0, 0), p - Vector2(r + 26.0, 0), Color(left, 0.45 + 0.55 * on_l), 4.0)
	if k > 0.0:
		ci.draw_arc(p, r + 3.0, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(Palette.BOB_GLOW, 0.9), 3.0, true)


## Notice what the gas layer did since the last frame; true while Bob is seated.
static func track(v: WorldView, gas: GasModule, riding: bool) -> bool:
	var seen: Dictionary = v.gas_seen
	if int(seen.get("seat", 0)) != gas.seat_serial:
		seen.seat = gas.seat_serial
		v.add_ring(v.to_screen(v.session.bob.position), 55.0, 0.4, Palette.ACCENT)
		if gas.bob_seated:
			v.seated.emit()
		else:
			v.hopped.emit()
	if int(seen.get("handle", 0)) != gas.handle_serial:
		seen.handle = gas.handle_serial
		v.add_ring(v.to_screen(v.session.bob.position), 70.0, 0.5, Palette.ACCENT)
		v.thermo_event.emit("melt", 0.0)
	if int(seen.get("door", 0)) != gas.door_serial:
		seen.door = gas.door_serial
		v.thermo_event.emit("knob", 0.3)
	return riding or gas.bob_seated


static func sync(v: WorldView, gas: GasModule) -> void:
	v.gas_seen = {"seat": gas.seat_serial, "handle": gas.handle_serial, "door": gas.door_serial}
