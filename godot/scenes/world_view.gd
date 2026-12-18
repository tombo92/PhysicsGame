class_name WorldView
extends Control
## Draws a LevelSession: the mechanics perception layer (trail, velocity
## and acceleration arrows) on top of the level geometry, plus all the
## juice: glow, particles, squash and stretch, screen shake. Pure view: it
## never changes the simulation.
##
## The world is fitted into whatever rectangle the view gets, so the same
## level reads on a phone in portrait or landscape, a browser tab or a
## desktop window.

const MARGIN := 22.0
const TRAIL_SECONDS := 2.0
const TRAIL_SAMPLE := 1.0 / 40.0
## Arrow length in metres per unit of velocity / acceleration.
const V_SCALE := 0.35
const A_SCALE := 0.45
## A velocity change bigger than this within one frame is a collision.
const BONK_DV := 1.5
const MAX_PARTICLES := 260

signal bonked(strength: float)
## Bob bounced off a springy pad (a wall with restitution >= BOUNCY).
signal boinged(strength: float)

## Bob hopped out of a cup.
signal hopped
## A pendulum cup went right over the top.
signal looped
## A clock pendulum (clock = true) or Bob's own cup passed the middle.
signal ticked(clock: bool)

## Chapter 7: Bob sat down in a lamp, turned its beam, bumped a mirror
## round a notch, or woke a sleeping lamp (index into receivers).
signal seated
signal aimed
signal mirror_turned
signal lamp_woke(index: int)
## Chapter 8: "clack" (value: the heavier mass), "stick", "throw", "press".
signal momentum_event(kind: String, value: float)
## Chapter 9: "seat", "hop", "melt" (value: ice index), "knob" (-1..1).
signal thermo_event(kind: String, value: float)
## Chapters 5-7: "charge", "coil", "door" (EM); "click", "crumble" (nuclear).
signal em_event(kind: String, value: float)
signal nuclear_event(kind: String, value: float)

## Walls at least this springy are drawn (and sound) as bounce pads.
const BOUNCY := 0.9

var session: LevelSession
## Short landscape phones: Bob's speech bubble rides inside the view, and
## WorldFit picks where (under the world or beside it). Null elsewhere.
var bubble: Control
## The bubble's height for a width (its text wraps): Callable(float) -> float.
var bubble_height := Callable()
## Room the fit leaves at the bottom right (the ability button), px.
var bubble_reserve := 0.0
var show_vectors := true
## Bob's face; the level screen sets it for wins and losses.
var mood := "normal"
## Bob's tank is empty: the stick greys out and says so.
var out_of_juice := false
## The tank is below the warning level: the tank rings turn red and pulse.
var juice_low := false

## Bounce pads ring like a damped spring after a hit (see pad_dip).
const PAD_HZ := 7.0
const PAD_DECAY := 0.12
const PAD_IDLE_PX := 1.5
const PAD_IDLE_HZ := 1.2
## Spikes glow brighter when Bob comes this close (metres).
const SPIKE_NEAR := 2.0

var _scale := 40.0
var _origin := Vector2.ZERO
var _trail: Array[Vector2] = []
var _trail_clock := 0.0
var _anim := 0.0
var _blink := 0.0
var _shake := 0.0
var _shake_offset := Vector2.ZERO
var _squash := 0.0  # impact wobble, decays
var _squash_dir := Vector2.RIGHT
var _last_velocity := Vector2.ZERO
var _bob_visible := true
var _emit_clock := 0.0
var _fx: Control
var _panel_box: StyleBoxFlat
var _wall_box: StyleBoxFlat
var _goal_box: StyleBoxFlat
var _hazard_box: StyleBoxFlat
var _zone_box: StyleBoxFlat
# Particles: position, velocity (px/s), life left, life total, size, colour.
var _parts: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
## Per bounce pad (wall index): time since the last hit, where it was hit
## (0..1 along the pad) and how hard (pixels of dip).
var _pad_hits := {}
## The ring around Bob that shows the tank, faded in while pushing.
var _tank_alpha := 0.0
var _empty_flash := 0.0
var _juice_toast := 0.0
var _last_release := 0
var _last_clock := 0
var _last_cup := 0
var _last_loop := 0
var _clock_flash := 0.0
var _cup_flash := 0.0
var _last_enter := 0
var _last_aim := 0
var _last_bump := 0
var _last_lit := 0
var _last_lamp_release := 0
## Chapter 7's darkness, a shader over the world (hidden elsewhere).
var _dark: ColorRect
## Above the darkness and the light: the stick and the lamp's exit hint.
var _over: Control
const DARK_SHADER := preload("res://scenes/darkness.gdshader")
# Ponds: per pond, an image refreshed every frame from precomputed distances.
var pond_cache: Array[Dictionary] = []
## Chapter 8 event counters already shown (MomentumView.track).
var mom_seen := {}
var thermo_seen := {}
var gas_seen := {}
var rot_seen := {}
var em_seen := {}
var nuc_seen := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	resized.connect(_fit)
	_dark = ColorRect.new()
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark.color = Color.WHITE
	var dm := ShaderMaterial.new()
	dm.shader = DARK_SHADER
	_dark.material = dm
	_dark.visible = false
	add_child(_dark)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_fx.material = add
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.draw.connect(_draw_over)
	add_child(_over)

	_panel_box = UiKit.box(Palette.WORLD, 14, Palette.BOUNDS, 2, 0)
	_panel_box.shadow_color = Color(0, 0, 0, 0.45)
	_panel_box.shadow_size = 24
	_panel_box.shadow_offset = Vector2(0, 8)
	_wall_box = UiKit.box(Palette.WALL, 6, Palette.WALL_EDGE, 0, 0)
	_wall_box.border_width_top = 3
	_wall_box.border_color = Palette.WALL_TOP
	_wall_box.shadow_color = Color(0, 0, 0, 0.4)
	_wall_box.shadow_size = 8
	_wall_box.shadow_offset = Vector2(0, 5)
	_goal_box = UiKit.box(Color(Palette.GOAL, 0.12), 10, Palette.GOAL, 2, 0)
	_goal_box.shadow_color = Color(Palette.GOAL, 0.35)
	_goal_box.shadow_size = 16
	_hazard_box = UiKit.box(Color(Palette.HAZARD_DARK, 0.85), 4, Color(Palette.HAZARD, 0.5), 1, 0)
	_hazard_box.shadow_color = Color(Palette.HAZARD, 0.25)
	_hazard_box.shadow_size = 12
	_zone_box = UiKit.box(Color(Palette.FIELD, 0.08), 10, Color(Palette.FIELD, 0.35), 1, 0)


func set_session(s: LevelSession) -> void:
	session = s
	pond_cache.clear()
	clear_trail()
	_fit()


func clear_trail() -> void:
	_trail.clear()
	_trail_clock = 0.0
	_bob_visible = true
	mood = "normal"
	_juice_toast = 0.0
	if session != null:
		_last_velocity = session.bob.velocity
		var wave := session.waves()
		if wave != null:
			_last_release = wave.release_serial
			_last_clock = wave.clock_serial
			_last_cup = wave.cup_serial
			_last_loop = wave.loop_serial
		var light := session.optics()
		if light != null:
			_last_enter = light.enter_serial
			_last_aim = light.aim_serial
			_last_bump = light.bump_serial
			_last_lit = light.lit_serial
			_last_lamp_release = light.release_serial
		if session.momentum() != null:
			MomentumView.sync(self, session.momentum())
		if session.thermo() != null:
			ThermoView.sync(self, session.thermo())
		if session.gas() != null:
			GasView.sync(self, session.gas())
		if session.rotation() != null:
			RotationView.sync(self, session.rotation())
		if session.em() != null:
			EMView.sync(self, session.em())
		if session.nuclear() != null:
			NuclearView.sync(self, session.nuclear())


# ── Effects the level screen triggers ──────────────────────────────────

func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func celebrate() -> void:
	mood = "happy"
	var p := to_screen(session.bob.position)
	_rings.append({"p": p, "t": 0.0, "life": 0.7, "color": Palette.GOAL, "r": 160.0})
	_rings.append({"p": p, "t": -0.12, "life": 0.7, "color": Palette.BOB_GLOW, "r": 110.0})
	for i in 70:
		var a := randf() * TAU
		var sp := randf_range(80.0, 420.0)
		var col: Color = [Palette.GOAL, Palette.BOB_GLOW, Palette.VELOCITY, Color.WHITE][i % 4]
		_spawn(p, Vector2(cos(a), sin(a)) * sp + Vector2(0, -120), randf_range(0.6, 1.3), randf_range(2.0, 5.0), col)


## The tank just ran dry: a few grey puffs, a sleepy face, a toast.
func sputter() -> void:
	var p := to_screen(session.bob.position)
	for i in 6:
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * randf_range(20, 60) + Vector2(0, -30)
		_spawn(p, v, randf_range(0.5, 0.8), randf_range(3.0, 5.0), Palette.TEXT_FAINT)
	_juice_toast = 1.5
	flash_empty()


## The player pushed an empty tank: the stick and tank ring flash.
func flash_empty() -> void:
	_empty_flash = 0.35
	if _juice_toast <= 0.0:
		_juice_toast = 1.0


func pop() -> void:
	## Bob met a spike. He pops into sparks and comes back on restart.
	mood = "dead"
	_bob_visible = false
	var p := to_screen(session.bob.position)
	_rings.append({"p": p, "t": 0.0, "life": 0.45, "color": Palette.HAZARD, "r": 90.0})
	for i in 40:
		var a := randf() * TAU
		var sp := randf_range(60.0, 360.0)
		var col: Color = Palette.HAZARD if i % 3 == 0 else Palette.BOB_GLOW
		_spawn(p, Vector2(cos(a), sin(a)) * sp, randf_range(0.4, 0.9), randf_range(2.0, 4.5), col)
	shake(14.0)


# ── Layout ──────────────────────────────────────────────────────────────

## Recompute the fit (the bubble moved in or out, or its text changed).
func refit() -> void:
	_fit()


func _fit() -> void:
	if session == null:
		return
	var b := session.kernel.world.bounds
	# The clock bar (levels with a par time) gets its own band at the top,
	# otherwise it covers whatever sits at the top of a tall world.
	var band := ClockBar.BAND if session.level.par_time > 0.0 else 0.0
	var fit := WorldFit.fit(size, b.size, band, MARGIN, bubble_height if bubble != null else Callable(), bubble_reserve)
	_scale = fit.scale
	_origin = fit.origin
	if bubble != null:
		bubble.custom_minimum_size.x = (fit.bubble as Rect2).size.x
		bubble.position = (fit.bubble as Rect2).position
		bubble.size = (fit.bubble as Rect2).size


## The world rectangle on screen, in this control's coordinates.
func world_rect() -> Rect2:
	return rect_to_screen(session.kernel.world.bounds) if session != null else Rect2()


## Effects other views (LightView) add: a ring and a burst of sparks.
func add_ring(p: Vector2, r: float, life: float, color: Color) -> void:
	_rings.append({"p": p, "r": r, "t": 0.0, "life": life, "color": color})


func add_sparks(p: Vector2, n: int, color: Color) -> void:
	for i in n:
		var a := randf() * TAU
		_spawn(p, Vector2(cos(a), sin(a)) * randf_range(60, 200), randf_range(0.4, 0.8), randf_range(1.5, 3.0), color)


func bob_shown() -> bool:
	return _bob_visible


## Pixels per metre at the current fit.
func px_per_m() -> float:
	return _scale


func to_screen(p: Vector2) -> Vector2:
	var b := session.kernel.world.bounds
	return Vector2(_origin.x + (p.x - b.position.x) * _scale, _origin.y + (b.end.y - p.y) * _scale) + _shake_offset


func rect_to_screen(r: Rect2) -> Rect2:
	var tl := to_screen(Vector2(r.position.x, r.end.y))
	return Rect2(tl, r.size * _scale)


# ── Simulation of the effects ──────────────────────────────────────────

func _process(delta: float) -> void:
	_anim += delta
	_blink -= delta
	if _blink < -2.5 - randf() * 3.0:
		_blink = 0.12
	_shake = maxf(0.0, _shake - delta * 40.0)
	_shake_offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	_squash = move_toward(_squash, 0.0, delta * 2.5)
	_empty_flash = maxf(0.0, _empty_flash - delta)
	_juice_toast = maxf(0.0, _juice_toast - delta)
	for k in _pad_hits:
		_pad_hits[k].t += delta
	if session != null:
		var show_tank := session.level.has_limited_fuel() and session.state == LevelSession.State.PLAYING \
			and not session.in_lamp() and (BobInput.get_push() != Vector2.ZERO or juice_low or _empty_flash > 0.0)
		_tank_alpha = move_toward(_tank_alpha, 1.0 if show_tank else 0.0, delta * (8.0 if show_tank else 2.5))
	_clock_flash = move_toward(_clock_flash, 0.0, delta * 3.0)
	_cup_flash = move_toward(_cup_flash, 0.0, delta * 6.0)
	if session != null:
		_track_bob(delta)
		LightView.update_darkness(self, _dark)
	_step_particles(delta)
	queue_redraw()
	_fx.queue_redraw()
	_over.queue_redraw()


func _track_bob(delta: float) -> void:
	var bob := session.bob
	var wave := session.waves()
	var riding := (wave != null and wave.bob_cup >= 0) or session.in_lamp()
	var light := session.optics()
	if light != null:
		riding = LightView.track(self, light, riding)
	if session.momentum() != null:
		riding = MomentumView.track(self, session.momentum(), riding)
	if session.thermo() != null:
		riding = ThermoView.track(self, session.thermo(), riding)
	if session.gas() != null:
		riding = GasView.track(self, session.gas(), riding)
	if session.rotation() != null:
		RotationView.track(self, session.rotation())
	if session.em() != null:
		EMView.track(self, session.em())
	if session.nuclear() != null:
		NuclearView.track(self, session.nuclear())
	if RelView.of(session) != null:
		RelView.track(self, RelView.of(session))
	if wave != null and wave.release_serial != _last_release:
		# Hopping out of a cup is a jump, not a collision.
		_last_release = wave.release_serial
		riding = true
		var hp := to_screen(bob.position)
		_rings.append({"p": hp, "r": 50.0, "t": 0.0, "life": 0.35, "color": Palette.BOB_GLOW})
		hopped.emit()
	if wave != null and wave.clock_serial != _last_clock:
		_last_clock = wave.clock_serial
		_clock_flash = 1.0
		ticked.emit(true)
	if wave != null and wave.loop_serial != _last_loop:
		_last_loop = wave.loop_serial
		_cup_flash = 1.0
		var lp := to_screen(bob.position)
		_rings.append({"p": lp, "r": 70.0, "t": 0.0, "life": 0.5, "color": Palette.BOB_GLOW})
		looped.emit()
	if wave != null and wave.cup_serial != _last_cup:
		_last_cup = wave.cup_serial
		if riding:
			_cup_flash = 1.0
			ticked.emit(false)
	if session.state == LevelSession.State.PLAYING and not riding:
		var dv := bob.velocity - _last_velocity
		if dv.length() > BONK_DV:
			var strength := clampf(dv.length() / 8.0, 0.2, 1.0)
			_squash = 0.35 * strength
			_squash_dir = Vector2(dv.x, -dv.y).normalized()
			var p := to_screen(bob.position)
			var pad := _touching_pad(bob.position)
			if pad >= 0:
				var wr: Rect2 = session.kernel.world.walls[pad].rect
				_pad_hits[pad] = {"t": 0.0, "u": clampf((bob.position.x - wr.position.x) / wr.size.x, 0.0, 1.0),
					"a": minf(6.0 + 8.0 * strength, 14.0)}
				for k in 4:
					_spawn(p + Vector2(randf_range(-20, 20), _bob_radius() * 0.8),
						Vector2(randf_range(-40, 40), randf_range(-160, -90)),
						randf_range(0.3, 0.6), randf_range(1.5, 2.5), Palette.GOAL)
				_rings.append({"p": p, "r": 40.0, "t": 0.0, "life": 0.3, "color": Palette.GOAL})
			else:
				shake(4.0 * strength)
			for i in int(6 + 10 * strength):
				var a := Vector2(-_squash_dir.y, _squash_dir.x) * randf_range(-1, 1) + _squash_dir * randf_range(0.2, 0.8)
				_spawn(p, a * randf_range(60, 200), randf_range(0.2, 0.5), randf_range(1.5, 3.0), Palette.BOB_GLOW)
			if pad >= 0:
				boinged.emit(strength)
			else:
				bonked.emit(strength)
		# Push exhaust: little puffs blown out opposite the push.
		var push := session.current_push()
		if push != Vector2.ZERO:
			_emit_clock += delta * (20.0 + 60.0 * push.length())
			var dir := Vector2(-push.x, push.y).normalized()
			var p := to_screen(bob.position)
			var r := _bob_radius()
			while _emit_clock >= 1.0:
				_emit_clock -= 1.0
				var spread := Vector2(-dir.y, dir.x) * randf_range(-0.35, 0.35)
				_spawn(p + dir * r, (dir + spread) * randf_range(90, 180) * (0.5 + push.length()),
					randf_range(0.25, 0.5), randf_range(1.5, 3.5), Palette.ACCELERATION.lerp(Palette.BOB_GLOW, randf()))
	_last_velocity = bob.velocity

	_trail_clock += delta
	if _trail_clock >= TRAIL_SAMPLE and _bob_visible:
		_trail_clock = 0.0
		_trail.append(bob.position)
		var max_points := int(TRAIL_SECONDS / TRAIL_SAMPLE)
		while _trail.size() > max_points:
			_trail.pop_front()
	# The goal breathes out a few sparkles.
	if randf() < delta * 10.0:
		var g := rect_to_screen(session.kernel.world.goal)
		var start := Vector2(randf_range(g.position.x, g.end.x), g.end.y - randf() * g.size.y * 0.3)
		_spawn(start, Vector2(randf_range(-8, 8), randf_range(-50, -25)), randf_range(0.8, 1.6), randf_range(1.0, 2.2),
				Palette.GOAL)


func _draw_over() -> void:
	if session == null:
		return
	var light := session.optics()
	if light != null:
		LightView.draw_exit_hint(self, _over, light, _anim)
	if session.thermo() != null:
		ThermoView.draw_exit_hint(self, _over, session.thermo(), _anim)
	if session.gas() != null:
		GasView.draw_exit_hint(self, _over, session.gas(), _anim)
	if session.rotation() != null:
		RotationView.draw_over(self, _over, session.rotation(), _anim)
	if session.em() != null:
		EMView.draw_bob_charge(self, _over, session.em(), _anim)
	if session.nuclear() != null:
		NuclearView.draw_rays(self, _over, session.nuclear(), _anim)
	if RelView.of(session) != null:
		RelView.draw_over(self, _over, RelView.of(session), _anim)
	_draw_stick()


## Index of the bounce pad Bob is touching, or -1.
func _touching_pad(p: Vector2) -> int:
	var walls := session.kernel.world.walls
	for i in walls.size():
		if walls[i].restitution >= BOUNCY and (walls[i].rect as Rect2).grow(session.bob.radius + 0.25).has_point(p):
			return i
	return -1


## How far (px, down) the top of bounce pad `index` sits at `u` (0..1
## along it): a damped 7 Hz ring around the last hit, plus a slow idle
## ripple. The hit fades out in ~0.45 s, as long as the boing sound.
func pad_dip(index: int, u: float) -> float:
	var idle := PAD_IDLE_PX * sin(TAU * PAD_IDLE_HZ * _anim - u * 5.0)
	if not _pad_hits.has(index):
		return idle
	var h: Dictionary = _pad_hits[index]
	var t: float = h.t
	if t > 0.8:
		return idle
	var d := absf(u - float(h.u)) / 0.4
	var bell := 0.5 + 0.5 * cos(PI * minf(d, 1.0))
	return idle + float(h.a) * exp(-t / PAD_DECAY) * cos(TAU * PAD_HZ * t) * bell


func _spawn(p: Vector2, v: Vector2, life: float, sz: float, color: Color) -> void:
	if _parts.size() >= MAX_PARTICLES:
		_parts.pop_front()
	_parts.append({"p": p, "v": v, "life": life, "total": life, "size": sz, "color": color})


func _step_particles(delta: float) -> void:
	var i := _parts.size() - 1
	while i >= 0:
		var q: Dictionary = _parts[i]
		q.life -= delta
		if q.life <= 0.0:
			_parts.remove_at(i)
		else:
			q.p += q.v * delta
			q.v *= pow(0.12, delta)  # drag
		i -= 1
	i = _rings.size() - 1
	while i >= 0:
		_rings[i].t += delta
		if _rings[i].t >= _rings[i].life:
			_rings.remove_at(i)
		i -= 1


func _bob_radius() -> float:
	# A heavier Bob looks a little rounder; his radius in the physics stays the same.
	var heft := 1.0 + 0.18 * log(maxf(session.bob.mass, 1.0)) / log(2.0)
	return clampf(session.bob.radius * _scale, 11.0, 18.0) * heft


# ── Drawing ─────────────────────────────────────────────────────────────

func _draw() -> void:
	if session == null:
		return
	var w := session.kernel.world
	var screen_bounds := rect_to_screen(w.bounds)
	_panel_box.draw(get_canvas_item(), screen_bounds)
	_draw_grid(w.bounds)
	for zone in w.force_zones:
		_draw_field_zone(zone.rect, zone.field, zone.label)
	if w.gravity != Vector2.ZERO:
		_draw_gravity_hint(w.bounds, w.gravity, w.goal)
	_draw_goal(w.goal, w.goal_max_speed)
	for h in w.hazards:
		_draw_hazard(h, w.bounds)
	for well in w.wells:
		_draw_well(well)
	for i in w.walls.size():
		var wall = w.walls[i]
		if wall.restitution >= BOUNCY:
			_draw_pad(i, rect_to_screen(wall.rect))
		else:
			_wall_box.draw(get_canvas_item(), rect_to_screen(wall.rect))
	var wave := session.waves()
	for i in w.ponds.size():
		WaveView.draw_pond(self, i, w.ponds[i])
	if wave != null:
		WaveView.draw_oscillators(self, wave)
		WaveView.draw_ropes(self, wave)
	if session.optics() != null:
		LightView.draw_world(self, session.optics(), _anim)
	if session.momentum() != null:
		MomentumView.draw_world(self, session.momentum(), _anim)
	if session.thermo() != null:
		ThermoView.draw_world(self, session.thermo(), _anim)
	if session.gas() != null:
		GasView.draw_world(self, session.gas(), _anim)
	if session.rotation() != null:
		RotationView.draw_world(self, session.rotation(), _anim)
	if session.em() != null:
		EMView.draw_world(self, session.em(), _anim)
	if session.nuclear() != null:
		NuclearView.draw_world(self, session.nuclear(), _anim)
	if RelView.of(session) != null:
		RelView.draw_world(self, RelView.of(session), _anim)
	if session.level.world_def.has("cannon"):
		CannonView.draw(self, session.level.world_def.cannon, session.elapsed)
	_draw_trail()
	if _bob_visible:
		_draw_bob()
	if wave != null:
		WaveView.draw_rods(self, wave)


func _draw_fx() -> void:
	# Additive layer: light that adds up where it overlaps.
	if session != null and session.optics() != null:
		LightView.draw_beams(self, _fx, session.optics(), _anim)
	for q in _parts:
		var k: float = q.life / q.total
		var c: Color = q.color
		c.a = k
		var s: float = q.size * (0.4 + 0.6 * k)
		_fx.draw_circle(q.p, s, c)
		UiKit.draw_glow(_fx, q.p, s * 4.0, Color(c, k * 0.25))
	for ring in _rings:
		var u: float = ring.t / ring.life
		if u < 0.0:
			continue
		var e := 1.0 - pow(1.0 - u, 3.0)
		_fx.draw_arc(ring.p, ring.r * e, 0, TAU, 48, Color(ring.color, (1.0 - u) * 0.8), 4.0 * (1.0 - u) + 1.0, true)
	if session != null and _trail.size() >= 2:
		# A soft light trail along Bob's path.
		var n := _trail.size()
		for i in range(1, n):
			var a := float(i) / n
			_fx.draw_line(to_screen(_trail[i - 1]), to_screen(_trail[i]), Color(Palette.TRAIL, 0.10 * a), 2.0 + 8.0 * a, true)


func _draw_grid(b: Rect2) -> void:
	var step := 1.0 if _scale >= 18.0 else 5.0
	if session.level.dimensions == 2:
		# A dot grid: reads as "space with coordinates" without the noise of lines.
		var x := ceilf(b.position.x / step) * step
		while x <= b.end.x:
			var y := ceilf(b.position.y / step) * step
			while y <= b.end.y:
				var major := is_equal_approx(fmod(x, 5.0), 0.0) and is_equal_approx(fmod(y, 5.0), 0.0)
				draw_circle(to_screen(Vector2(x, y)), 2.2 if major else 1.3, Palette.GRID * Color(1, 1, 1, 2.0 if major else 1.0))
				y += step
			x += step
	else:
		# 1D: a glowing rail with tick marks: the line Bob lives on.
		var yt := session.level.bob_start.y
		var a := to_screen(Vector2(b.position.x, yt))
		var e := to_screen(Vector2(b.end.x, yt))
		draw_line(a, e, Color(Palette.FIELD, 0.12), 10.0)
		draw_line(a, e, Color(0.8, 0.85, 1.0, 0.45), 2.0)
		var x := ceilf(b.position.x / step) * step
		while x <= b.end.x:
			var p := to_screen(Vector2(x, yt))
			var major := is_equal_approx(fmod(x, 5.0), 0.0)
			var h := 9.0 if major else 4.0
			draw_line(p - Vector2(0, h), p + Vector2(0, h), Palette.GRID * Color(1, 1, 1, 2.5 if major else 1.4), 1.5)
			x += step


func _draw_goal(r: Rect2, max_speed: float) -> void:
	var sr := rect_to_screen(r)
	var pulse := 0.5 + 0.5 * sin(_anim * 3.0)
	UiKit.draw_glow(self, sr.get_center(), sr.size.length() * (0.75 + 0.1 * pulse), Color(Palette.GOAL,
			0.10 + 0.05 * pulse))
	_goal_box.bg_color = Color(Palette.GOAL, 0.10 + 0.06 * pulse)
	_goal_box.draw(get_canvas_item(), sr)
	UiKit.draw_flag(self, Vector2(sr.position.x + sr.size.x * 0.5 - 8.0, sr.position.y + 2.0), 30.0, Palette.GOAL, _anim)
	if max_speed >= 0.0:
		var below := sr.end.y + 20.0
		var pos := Vector2(sr.position.x + 4.0, below)
		if below > world_rect().end.y - 4.0:
			pos = Vector2(sr.end.x + 8.0, sr.end.y - 6.0)  # no room below: beside it
			if pos.x + 70.0 > world_rect().end.x:
				pos.x = sr.position.x - 76.0
		_label(pos, "stop here", Palette.GOAL)


func _draw_hazard(r: Rect2, bounds: Rect2) -> void:
	var sr := rect_to_screen(r)
	# A calm red glow that warms up as Bob gets close.
	var near := 0.0
	if _bob_visible and session != null:
		var bp := session.bob.position
		var gap := Vector2(maxf(maxf(r.position.x - bp.x, bp.x - r.end.x), 0.0),
			maxf(maxf(r.position.y - bp.y, bp.y - r.end.y), 0.0)).length()
		near = clampf(1.0 - gap / SPIKE_NEAR, 0.0, 1.0)
	UiKit.draw_glow(self, sr.get_center(), maxf(sr.size.x, sr.size.y) * 0.8, Color(Palette.HAZARD, 0.10 + 0.12 * near))
	# Spikes point away from the wall they grow on, so a strip on the floor
	# points up, one on the ceiling points down, and so on.
	var eps := 0.01
	var dirs: Array[Vector2] = []
	if absf(r.position.y - bounds.position.y) < eps:
		dirs.append(Vector2.UP)
	if absf(r.end.y - bounds.end.y) < eps:
		dirs.append(Vector2.DOWN)
	if absf(r.position.x - bounds.position.x) < eps:
		dirs.append(Vector2.RIGHT)
	if absf(r.end.x - bounds.end.x) < eps:
		dirs.append(Vector2.LEFT)
	var thin := minf(r.size.x, r.size.y) <= 1.0
	if dirs.is_empty() or not thin:
		# A free-floating block or a big chunk: a slab with spikes on all
		# open sides.
		if not thin:
			_hazard_box.draw(get_canvas_item(), sr.grow(-minf(sr.size.x, sr.size.y) * 0.22))
		dirs = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
		if not thin:
			for d in dirs.duplicate():
				# Skip sides glued to the world's edge.
				if SpikeRows.side_on_edge(r, d, bounds, eps):
					dirs.erase(d)
		else:
			dirs = [SpikeRows.strip_facing(r, session.level.bob_start)]
	var depth := minf(minf(sr.size.x, sr.size.y) * (1.0 if thin else 0.3), 0.8 * _scale)
	for d in dirs:
		_spike_row(SpikeRows.row_rect(sr, d, dirs, depth), d, depth)


## One row of teeth along a side of `sr`, pointing along `d`. Each tooth
## is two triangles, the left flank lit by the moon and the right in
## shadow, on a dark base strip, with a bright tip. A glint runs along the
## row every few seconds instead of a flicker, so they look sharp, not busy.
func _spike_row(sr: Rect2, d: Vector2, depth: float) -> void:
	var along_x := d.y != 0.0
	var length := sr.size.x if along_x else sr.size.y
	# Teeth about as wide as they are tall (11-16 px), never stubby.
	var n := maxi(2, int(round(length / clampf(depth * 1.1, 11.0, 16.0))))
	var w := length / n
	var lit := Color(Palette.HAZARD, 0.9)
	var shade := Palette.HAZARD_DARK.lightened(0.2)
	var base_col := Palette.HAZARD_DARK
	# Base strip: the teeth grow out of something.
	var strip := 2.0
	var base_rect: Rect2
	if along_x:
		var y := sr.end.y - strip if d == Vector2.UP else sr.position.y
		base_rect = Rect2(sr.position.x, y, sr.size.x, strip)
	else:
		var x := sr.position.x if d == Vector2.RIGHT else sr.end.x - strip
		base_rect = Rect2(x, sr.position.y, strip, sr.size.y)
	for i in n:
		var a: Vector2
		var b: Vector2
		var tip: Vector2
		var mid: Vector2
		# The tip sits on the edge the spikes face; the base is depth inside.
		if along_x:
			var x0 := sr.position.x + i * w
			var tip_y := sr.position.y if d == Vector2.UP else sr.end.y
			var base_y := tip_y + depth if d == Vector2.UP else tip_y - depth
			a = Vector2(x0, base_y)
			b = Vector2(x0 + w, base_y)
			tip = Vector2(x0 + w * 0.5, tip_y)
		else:
			var y0 := sr.position.y + i * w
			var tip_x := sr.end.x if d == Vector2.RIGHT else sr.position.x
			var base_x := tip_x - depth if d == Vector2.RIGHT else tip_x + depth
			a = Vector2(base_x, y0)
			b = Vector2(base_x, y0 + w)
			tip = Vector2(tip_x, y0 + w * 0.5)
		mid = (a + b) * 0.5
		# Light from the upper left: the flank nearer to it is lit.
		var a_lit := (a.x + a.y) < (b.x + b.y)
		draw_colored_polygon(PackedVector2Array([a, tip, mid]), lit if a_lit else shade)
		draw_colored_polygon(PackedVector2Array([mid, tip, b]), shade if a_lit else lit)
		var glint := sin(_anim * 2.0 - i * 0.45)
		var tip_col := Palette.HAZARD.lightened(0.3 + (0.4 if glint > 0.92 else 0.0))
		draw_circle(tip - d * 1.5, 1.5 if glint <= 0.92 else 2.2, tip_col)
	draw_rect(base_rect, base_col)


func _draw_field_zone(r: Rect2, field: Vector2, label: String) -> void:
	var sr := rect_to_screen(r)
	_zone_box.draw(get_canvas_item(), sr)
	if field == Vector2.ZERO:
		return
	# Chevrons drifting along the field show its direction and strength.
	var dir := Vector2(field.x, -field.y).normalized()
	var spacing := 1.6 * _scale
	var drift := fmod(_anim * field.length() * 0.6 * _scale, spacing)
	var normal := Vector2(-dir.y, dir.x)
	var inner := sr.grow(-8.0)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	var cols := int(sr.size.length() / spacing) + 2
	var center := sr.get_center()
	for i in range(-cols, cols + 1):
		for j in range(-cols, cols + 1):
			var p := center + dir * (i * spacing + drift) + normal * (j * spacing)
			if not inner.has_point(p):
				continue
			# Fade in and out at the edges of the zone.
			var edge := minf(minf(p.x - inner.position.x, inner.end.x - p.x), minf(p.y - inner.position.y, inner.end.y - p.y))
			var c := Color(Palette.FIELD, 0.55 * clampf(edge / 20.0, 0.0, 1.0))
			draw_polyline(PackedVector2Array([p - dir * 7 + normal * 6, p, p - dir * 7 - normal * 6]), c, 2.5, true)
	if label != "":
		_label(sr.position + Vector2(8, 20), label, Color(Palette.FIELD, 0.9))


## A radial field: arrows on rings pointing in, shrinking with distance,
## and the heavy thing itself, dark with a glowing rim.
func _draw_well(well: Dictionary) -> void:
	var c := to_screen(well.center)
	var core := float(well.core) * _scale
	var strength := float(well.strength)
	for ring in [2.0, 3.5, 5.5, 8.0]:
		var r_m: float = ring
		var g := strength / (r_m * r_m)
		var a := clampf(g / 4.0, 0.12, 0.55)
		var n := int(clampf(r_m * 3.0, 8.0, 22.0))
		for i in n:
			var dir := Vector2.from_angle(TAU * (i + 0.5 * (int(r_m) % 2)) / n + _anim * 0.05)
			var p := c + dir * r_m * _scale
			var len := clampf(g * 0.35, 0.15, 0.6) * _scale
			var tip := p - dir * len
			draw_line(p, tip, Color(Palette.FIELD, a * 0.7), 2.0, true)
			var nrm := Vector2(-dir.y, dir.x)
			draw_polyline(PackedVector2Array([tip + dir * 6 + nrm * 5, tip, tip + dir * 6 - nrm * 5]),
					Color(Palette.FIELD, a), 2.0, true)
	# Ripples falling inwards.
	for i in 3:
		var k := fposmod(_anim * 0.35 + i / 3.0, 1.0)
		draw_arc(c, core + (1.0 - k) * 3.0 * _scale, 0, TAU, 48, Color(Palette.FIELD, 0.25 * k), 2.0, true)
	UiKit.draw_glow(self, c, core * 2.6, Color(Palette.FIELD, 0.3))
	draw_circle(c, core, Color("05060b"))
	# A sliver of light on its top left makes it a ball, lit like Bob.
	draw_arc(c, core * 0.78, deg_to_rad(-165.0), deg_to_rad(-100.0), 12, Color(Palette.FIELD, 0.4),
			maxf(1.5, core * 0.1), true)
	var rim := Palette.HAZARD if well.get("deadly", false) else Palette.FIELD
	draw_arc(c, core, 0, TAU, 48, Color(rim, 0.85 + 0.15 * sin(_anim * 4.0)), 3.0, true)
	if str(well.get("label", "")) != "":
		_label(c + Vector2(core + 8, -core - 6), str(well.label), Color(Palette.FIELD, 0.9))


## A springy pad: a dark base, a zig-zag spring and a glowing membrane on
## top. The membrane ripples gently at rest; a hit makes it dip under Bob
## and ring out like a damped spring (pad_dip), the spring squashes with
## it and the glow flares.
func _draw_pad(index: int, r: Rect2) -> void:
	draw_rect(r, Palette.WALL)
	var n := 16
	var top := PackedVector2Array()
	var deepest := 0.0
	# Bob sinking into the membrane presses it down under him before the
	# bounce, so he never draws through it.
	var press := 0.0
	var press_u := 0.5
	if _bob_visible and session.state != LevelSession.State.LOST:
		var bp := to_screen(session.bob.position)
		press_u = (bp.x - r.position.x) / r.size.x
		if press_u > -0.1 and press_u < 1.1:
			press = clampf(bp.y + _bob_radius() * 0.85 - r.position.y, 0.0, 16.0)
	for i in n + 1:
		var u := float(i) / n
		var dip := pad_dip(index, u)
		if press > 0.0:
			var d := absf(u - press_u) / 0.35
			dip = maxf(dip, press * (0.5 + 0.5 * cos(PI * minf(d, 1.0))))
		deepest = maxf(deepest, dip)
		top.append(Vector2(r.position.x + r.size.x * u, r.position.y + dip))
	var flare := 0.0
	if _pad_hits.has(index):
		flare = clampf(1.0 - float(_pad_hits[index].t) / 0.3, 0.0, 1.0)
	UiKit.draw_glow(self, Vector2(r.get_center().x, r.position.y), r.size.x * (0.6 + 0.2 * flare),
		Color(Palette.GOAL, 0.12 + 0.23 * flare))
	# The spring: squashed by the membrane above it.
	var squash := clampf(1.0 - 0.6 * deepest / 14.0, 0.4, 1.2)
	var coils := int(maxf(r.size.x / 14.0, 3.0))
	var base_y := r.end.y - 2.0
	var spring := PackedVector2Array()
	for i in coils + 1:
		var u := float(i) / coils
		var y_top := top[int(round(u * n))].y
		var h := (base_y - y_top) * squash
		spring.append(Vector2(r.position.x + r.size.x * u, base_y - h * (0.25 if i % 2 == 0 else 0.8)))
	draw_polyline(spring, Color(Palette.GOAL, 0.45 + 0.3 * flare), 2.0, true)
	# Membrane: a soft under-glow line, then the bright edge.
	draw_polyline(top, Color(Palette.GOAL, 0.25), 8.0, true)
	draw_polyline(top, Palette.GOAL.lerp(Color.WHITE, 0.35 * flare), 3.5, true)
	# End posts hold the membrane.
	for x in [r.position.x, r.end.x]:
		draw_circle(Vector2(x, r.position.y), 3.5, Palette.WALL_EDGE)


func _draw_gravity_hint(b: Rect2, g: Vector2, goal: Rect2) -> void:
	var p := HintSpots.gravity_spot(self, rect_to_screen(b), goal)
	var dir := Vector2(g.x, -g.y).normalized()
	var bounce := sin(_anim * 3.0) * 3.0
	UiKit.draw_arrow(self, p - dir * (12 - bounce), p + dir * (12 + bounce), Palette.TEXT_DIM, 2.5)
	_label(p + Vector2(-78, 6), "gravity", Palette.TEXT_DIM)


func _draw_trail() -> void:
	if _trail.size() < 2:
		return
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in _trail.size():
		pts.append(to_screen(_trail[i]))
		cols.append(Color(Palette.TRAIL, 0.55 * float(i) / _trail.size()))
	draw_polyline_colors(pts, cols, 2.0, true)


func _draw_bob() -> void:
	var bob := session.bob
	var p := to_screen(bob.position)
	var r := _bob_radius()
	var vel := Vector2(bob.velocity.x, -bob.velocity.y)
	var look := vel
	if look.length() < 0.2:
		var push := session.current_push()
		look = Vector2(push.x, -push.y)
	# Stretch along the motion, plus a wobble after hitting something.
	var stretch := vel.normalized() * clampf(vel.length() * 0.025, 0.0, 0.3) if vel.length() > 0.5 else Vector2.ZERO
	if _squash > 0.0:
		var wob := sin((0.35 - _squash) * 40.0) * _squash
		stretch = Vector2(-_squash_dir.y, _squash_dir.x) * absf(wob) + stretch * 0.3
	stretch = RelView.squish(session, stretch)
	var face := mood
	if face == "normal" and _blink > 0.0:
		face = "blink"
	if face == "normal" and session.state == LevelSession.State.PLAYING and vel.length() > 9.0:
		face = "wow"
	if out_of_juice and face == "normal" and _juice_toast > 0.0:
		face = "sleep"
	UiKit.draw_bob(self, p, r, look, stretch, face, 1.0, session.level.drawn_form())
	_draw_tank(p, r)
	if show_vectors and session.state != LevelSession.State.LOST:
		if bob.velocity.length() > 0.05:
			var tip := to_screen(bob.position + bob.velocity * V_SCALE)
			if tip.distance_to(p) > r + 4.0:
				UiKit.draw_arrow(self, p + (tip - p).normalized() * r, tip, Palette.VELOCITY, 4.0)
				_tag(tip + (tip - p).normalized() * 14.0, "v", Palette.VELOCITY)
		if bob.acceleration.length() > 0.05:
			var tip_a := to_screen(bob.position + bob.acceleration * A_SCALE)
			if tip_a.distance_to(p) > r + 4.0:
				UiKit.draw_arrow(self, p + (tip_a - p).normalized() * r, tip_a, Palette.ACCELERATION, 4.0)
				_tag(tip_a + (tip_a - p).normalized() * 14.0, "a", Palette.ACCELERATION)


## Colour of the tank: orange, red and pulsing when low, grey when empty.
func _tank_color() -> Color:
	if out_of_juice:
		return Palette.TEXT_FAINT
	if juice_low:
		return Color(Palette.HAZARD, 0.55 + 0.45 * absf(sin(_anim * TAU * 2.0)))
	return Palette.ACCELERATION


## A thin arc around Bob shows what is left in the tank while he pushes
## (and always once it runs low), so the eyes never have to leave him.
func _draw_tank(p: Vector2, r: float) -> void:
	if _tank_alpha <= 0.01 or not session.level.has_limited_fuel():
		return
	var f := session.fuel_fraction()
	var ring := r + 7.0
	draw_arc(p, ring, 0, TAU, 40, Color(1, 1, 1, 0.10 * _tank_alpha), 3.0, true)
	if f > 0.0:
		var col := _tank_color()
		col.a *= _tank_alpha
		draw_arc(p, ring, -PI * 0.5, -PI * 0.5 + TAU * f, maxi(6, int(40 * f)), col, 3.0, true)
	if _juice_toast > 0.0:
		var k := clampf(_juice_toast / 0.3, 0.0, 1.0)
		var txt := "out of pebbles!" if session.throws_pebbles() else "out of juice!"
		var font := UiKit.font(700)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var at := p + Vector2(-tw * 0.5, -ring - 14.0 - (1.5 - _juice_toast) * 6.0)
		draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(Palette.WORLD, 0.9 * k))
		draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Palette.HAZARD.lightened(0.2), k))


## The floating joystick. With a limited tank its ring is the tank: the
## lit part shrinks as juice runs out. Empty: the knob shrinks and greys,
## the arrow turns into a faint dashed line and the stick says "empty".
func _draw_stick() -> void:
	if not BobInput.pointer_active:
		return
	var a := BobInput.pointer_anchor - global_position
	var c := BobInput.pointer_current - global_position
	var radius := BobInput.stick_radius()
	var tank := session != null and session.level.has_limited_fuel()
	var empty := tank and session.fuel_left <= 0.0
	var reach := (c - a).limit_length(radius)
	var k := reach.length() / radius
	_over.draw_circle(a, radius, Color(1, 1, 1, 0.05))
	_over.draw_arc(a, radius, 0, TAU, 64, Color(1, 1, 1, 0.22 if not tank else 0.10), 2.5, true)
	if tank and not empty:
		var col := _tank_color()
		_over.draw_arc(a, radius, -PI * 0.5, -PI * 0.5 + TAU * session.fuel_fraction(), 64, col, 5.0, true)
	if empty:
		var flash := _empty_flash / 0.35
		if reach.length() > 4.0:
			_over.draw_dashed_line(a, a + reach, Color(Palette.TEXT_FAINT, 0.3 + 0.5 * flash), 3.0, 8.0, true, true)
		_over.draw_arc(a, radius, 0, TAU, 64, Color(Palette.HAZARD, 0.5 * flash), 4.0, true)
		_over.draw_circle(a + reach, 11.0, Color(Palette.TEXT_FAINT, 0.8))
		var f := UiKit.font(700)
		var w := f.get_string_size("empty", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var label_a := clampf(_juice_toast / 0.3, 0.0, 1.0) * (0.6 + 0.4 * flash)
		if label_a > 0.01:
			_over.draw_string(f, a + Vector2(-w * 0.5, radius + 22.0), "empty", HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
				Color(Palette.HAZARD.lightened(0.2), label_a))
		return
	if reach.length() > 4.0:
		UiKit.draw_arrow(_over, a, a + reach, Color(Palette.ACCELERATION, 0.4 + 0.5 * k), 5.0)
	UiKit.draw_glow(_over, a + reach, 44.0, Color(Palette.ACCELERATION, 0.25 * k))
	_over.draw_circle(a + reach, 22.0, Color(1, 1, 1, 0.18))
	_over.draw_circle(a + reach, 15.0, Color(1, 1, 1, 0.7))


func _label(pos: Vector2, text: String, color: Color) -> void:
	draw_string(UiKit.font(600), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)


## A tiny pill-backed letter for the v and a arrows, readable on any background.
func _tag(center: Vector2, text: String, color: Color) -> void:
	draw_circle(center, 10.0, Color(Palette.WORLD, 0.85))
	draw_string(UiKit.font(700), center + Vector2(-5, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, color)


# ── Waves (chapter 6) ───────────────────────────────────────────────────
