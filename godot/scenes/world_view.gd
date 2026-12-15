class_name WorldView
extends Control
## Draws a LevelSession: the mechanics perception layer (trail, velocity
## and acceleration arrows) on top of the level geometry. Pure view: it
## never changes the simulation.
##
## The world is fitted into whatever rectangle the view gets, so the same
## level reads on a phone in landscape, a browser tab or a desktop window.

const MARGIN := 28.0
const TRAIL_SECONDS := 2.5
const TRAIL_SAMPLE := 1.0 / 30.0
## Arrow length in metres per unit of velocity / acceleration.
const V_SCALE := 0.35
const A_SCALE := 0.45

var session: LevelSession
var show_vectors := true

var _scale := 40.0
var _origin := Vector2.ZERO
var _trail: Array[Vector2] = []
var _trail_clock := 0.0
var _anim := 0.0
var _blink := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)


func set_session(s: LevelSession) -> void:
	session = s
	clear_trail()
	_fit()


func clear_trail() -> void:
	_trail.clear()
	_trail_clock = 0.0


func _process(delta: float) -> void:
	_anim += delta
	_blink -= delta
	if _blink < -3.0 - randf() * 3.0:
		_blink = 0.12
	if session != null:
		_trail_clock += delta
		if _trail_clock >= TRAIL_SAMPLE:
			_trail_clock = 0.0
			_trail.append(session.bob.position)
			var max_points := int(TRAIL_SECONDS / TRAIL_SAMPLE)
			while _trail.size() > max_points:
				_trail.pop_front()
	queue_redraw()


func _fit() -> void:
	if session == null:
		return
	var b := session.kernel.world.bounds
	var avail := size - Vector2(MARGIN, MARGIN) * 2.0
	_scale = maxf(1.0, minf(avail.x / b.size.x, avail.y / b.size.y))
	var used := b.size * _scale
	_origin = (size - used) * 0.5


func to_screen(p: Vector2) -> Vector2:
	var b := session.kernel.world.bounds
	return Vector2(_origin.x + (p.x - b.position.x) * _scale, _origin.y + (b.end.y - p.y) * _scale)


func rect_to_screen(r: Rect2) -> Rect2:
	var tl := to_screen(Vector2(r.position.x, r.end.y))
	return Rect2(tl, r.size * _scale)


func _draw() -> void:
	if session == null:
		return
	var w := session.kernel.world
	var screen_bounds := rect_to_screen(w.bounds)
	draw_rect(screen_bounds, Palette.PANEL)
	_draw_grid(w.bounds)
	for zone in w.force_zones:
		_draw_field_zone(zone.rect, zone.field, zone.label)
	if w.gravity != Vector2.ZERO:
		_draw_gravity_hint(w.bounds, w.gravity)
	_draw_goal(w.goal, w.goal_max_speed)
	for h in w.hazards:
		_draw_hazard(h)
	for wall in w.walls:
		var r := rect_to_screen(wall.rect)
		draw_rect(r, Palette.WALL)
		draw_rect(r, Palette.WALL_EDGE, false, 2.0)
	draw_rect(screen_bounds, Palette.BOUNDS, false, 2.0)
	_draw_trail()
	_draw_bob()
	_draw_stick()


func _draw_grid(b: Rect2) -> void:
	var step := 1.0 if _scale >= 18.0 else 5.0
	var x := ceilf(b.position.x / step) * step
	while x <= b.end.x:
		draw_line(to_screen(Vector2(x, b.position.y)), to_screen(Vector2(x, b.end.y)), Palette.GRID)
		x += step
	if session.level.dimensions == 2:
		var y := ceilf(b.position.y / step) * step
		while y <= b.end.y:
			draw_line(to_screen(Vector2(b.position.x, y)), to_screen(Vector2(b.end.x, y)), Palette.GRID)
			y += step
	else:
		# 1D: a track along the line Bob lives on.
		var yt := session.level.bob_start.y
		draw_line(to_screen(Vector2(b.position.x, yt)), to_screen(Vector2(b.end.x, yt)), Color(1, 1, 1, 0.18), 2.0)


func _draw_goal(r: Rect2, max_speed: float) -> void:
	var sr := rect_to_screen(r)
	var pulse := 0.12 + 0.06 * sin(_anim * 3.0)
	draw_rect(sr, Color(Palette.GOAL, pulse))
	draw_rect(sr, Palette.GOAL, false, 2.0)
	# A little flag.
	var pole := Vector2(sr.position.x + sr.size.x * 0.5, sr.position.y + 4.0)
	var top := pole + Vector2(0, -26)
	draw_line(pole, top, Palette.GOAL, 2.0)
	draw_colored_polygon(PackedVector2Array([top, top + Vector2(16, 5), top + Vector2(0, 10)]), Palette.GOAL)
	if max_speed >= 0.0:
		_label(Vector2(sr.position.x, sr.end.y + 16), "stop here", Palette.GOAL)


func _draw_hazard(r: Rect2) -> void:
	var sr := rect_to_screen(r)
	draw_rect(sr, Color(Palette.HAZARD, 0.25))
	# Spikes along every edge read as "don't" in any language.
	var n := maxi(2, int(sr.size.x / 14.0))
	var w := sr.size.x / n
	for i in n:
		var x0 := sr.position.x + i * w
		draw_colored_polygon(PackedVector2Array([
			Vector2(x0, sr.end.y), Vector2(x0 + w * 0.5, sr.position.y), Vector2(x0 + w, sr.end.y)]),
			Color(Palette.HAZARD, 0.8))


func _draw_field_zone(r: Rect2, field: Vector2, label: String) -> void:
	var sr := rect_to_screen(r)
	draw_rect(sr, Color(Palette.FIELD, 0.10))
	draw_rect(sr, Color(Palette.FIELD, 0.35), false, 1.0)
	if field == Vector2.ZERO:
		return
	# Chevrons drifting along the field show its direction and strength.
	var dir := Vector2(field.x, -field.y).normalized()
	var spacing := 1.6 * _scale
	var drift := fmod(_anim * field.length() * 0.6 * _scale, spacing)
	var normal := Vector2(-dir.y, dir.x)
	var inner := sr.grow(-6.0)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	var cols := int(sr.size.length() / spacing) + 2
	var center := sr.get_center()
	for i in range(-cols, cols + 1):
		for j in range(-cols, cols + 1):
			var p := center + dir * (i * spacing + drift) + normal * (j * spacing)
			if not inner.has_point(p):
				continue
			var c := Color(Palette.FIELD, 0.45)
			draw_line(p - dir * 6 + normal * 5, p, c, 2.0)
			draw_line(p - dir * 6 - normal * 5, p, c, 2.0)
	if label != "":
		_label(sr.position + Vector2(6, 16), label, Color(Palette.FIELD, 0.9))


func _draw_gravity_hint(b: Rect2, g: Vector2) -> void:
	var sb := rect_to_screen(b)
	var p := sb.position + Vector2(sb.size.x - 26, 26)
	var dir := Vector2(g.x, -g.y).normalized()
	_arrow(p - dir * 12, p + dir * 12, Palette.TEXT_DIM, 2.0)
	_label(p + Vector2(-60, 4), "gravity", Palette.TEXT_DIM)


func _draw_trail() -> void:
	if _trail.size() < 2:
		return
	for i in range(1, _trail.size()):
		var a := float(i) / _trail.size()
		draw_line(to_screen(_trail[i - 1]), to_screen(_trail[i]), Color(Palette.TRAIL, Palette.TRAIL.a * a), 2.0)


func _draw_bob() -> void:
	var bob := session.bob
	var p := to_screen(bob.position)
	var r := maxf(10.0, bob.radius * _scale)
	draw_circle(p, r * 2.6, Palette.BOB_GLOW)
	draw_circle(p, r, Palette.BOB)
	# Bob is a point, but a point with eyes. They look where he is going.
	var look := Vector2(bob.velocity.x, -bob.velocity.y)
	if look.length() < 0.2:
		look = Vector2(session.current_push().x, -session.current_push().y)
	look = look.normalized() * r * 0.25 if look != Vector2.ZERO else Vector2.ZERO
	var eye_h := 1.0 if _blink > 0.0 else r * 0.28
	for side in [-1.0, 1.0]:
		var e := p + Vector2(side * r * 0.36, -r * 0.12) + look
		draw_rect(Rect2(e - Vector2(r * 0.12, eye_h * 0.5), Vector2(r * 0.24, eye_h)), Palette.BACKGROUND)
	if show_vectors:
		if bob.velocity.length() > 0.05:
			var tip := to_screen(bob.position + bob.velocity * V_SCALE)
			_arrow(p, tip, Palette.VELOCITY, 3.0)
			_label(tip + Vector2(6, -6), "v", Palette.VELOCITY)
		if bob.acceleration.length() > 0.05:
			var tip_a := to_screen(bob.position + bob.acceleration * A_SCALE)
			_arrow(p, tip_a, Palette.ACCELERATION, 3.0)
			_label(tip_a + Vector2(6, 14), "a", Palette.ACCELERATION)


func _draw_stick() -> void:
	if not BobInput.pointer_active:
		return
	var a := BobInput.pointer_anchor - global_position
	var c := BobInput.pointer_current - global_position
	var radius := BobInput.STICK_RADIUS * maxf(0.5, get_viewport_rect().size.y / 720.0)
	draw_arc(a, radius, 0, TAU, 48, Color(1, 1, 1, 0.15), 2.0)
	var reach := (c - a).limit_length(radius)
	draw_line(a, a + reach, Palette.PUSH, 3.0)
	draw_circle(a + reach, 10.0, Palette.PUSH)


func _arrow(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var d := to - from
	if d.length() < 2.0:
		return
	draw_line(from, to, color, width)
	var n := d.normalized()
	var head := minf(10.0, d.length() * 0.5)
	draw_colored_polygon(PackedVector2Array([
		to, to - n * head + Vector2(-n.y, n.x) * head * 0.55, to - n * head - Vector2(-n.y, n.x) * head * 0.55]), color)


func _label(pos: Vector2, text: String, color: Color) -> void:
	draw_string(get_theme_default_font(), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)
