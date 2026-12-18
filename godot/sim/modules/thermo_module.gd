class_name ThermoModule
extends DomainModule
## Heat (chapter 9), a layer above mechanics.
##
## Temperature is jiggle: every zone holds a gas whose particles move faster
## the hotter it is (the view draws them). The game keeps one number per
## zone, its temperature T from 0 (cold) to 1 (hot), and everything follows
## from it, analytically and exactly repeatably:
##
##   zones    {rect, temp, lift, leak, ambient, label}. Hot gas hits harder:
##            inside a zone Bob is pushed up by `lift` * T newtons per kg
##            (in a gravity level a hot enough zone floats him). `leak`
##            pulls T towards `ambient` (per second).
##   flows    {a, b, rate}: heat flows from the hotter zone to the colder one
##            on its own, rate * (Ta - Tb) per second. Nothing is lost on the
##            way: the sum of the temperatures stays the same.
##   heaters  stove sockets Bob sits in, each warming one `zone`. Seated,
##            the stick works the knob: right heats, left cools (HEAT_RATE
##            per second at full tilt), pulling down for EXIT_HOLD s hops
##            him out (`launch` m/s up). Sitting costs no juice. A heater
##            with `piston` rides on that piston's lid.
##   pistons  {zone, rect, rise}: a lid (solid, Bob can stand on it) whose
##            height follows its zone: rect at T = 0, `rise` metres higher
##            at T = 1. More heat, more pressure, the lid goes up.
##   ice      {rect, zone, melt}: solid until the zone reaches `melt`, then
##            gone for good (a puddle).
##   ratchets {piston, rect, notch, notches, cold, hot}: a toothed carriage
##            (solid, rect at the start) that the piston pushes up. Heating
##            from `cold` to `hot` pushes it one `notch` higher; the pawl
##            holds it there while the gas cools. Only a full cycle (cool to
##            `cold` again) arms the next stroke: a tiny heat engine that
##            climbs `notches` steps at most.

## How fast a Warm up heats its zone (temperature per second).
const WARM_RATE := 0.5
const HEAT_RATE := 0.5
## Below this stick length a seated Bob leaves the knob alone.
const KNOB_DEADZONE := 0.35
const EXIT_PUSH := 0.6
const EXIT_HOLD := 0.3
const HOP_MUTE := 0.4
const CAPTURE_RADIUS := 0.6
const RECAPTURE_DISTANCE := 1.5
## A stove takes Bob back this long after he hopped out if he came straight
## down again (less than RECAPTURE_SIDEWAYS off to the side): a hop that was
## too early drops him back into the seat. Leaving sideways still works.
const RECAPTURE_TIME := 0.9
const RECAPTURE_SIDEWAYS := 0.25

## Each: {rect: Rect2, temp: float, lift: float, leak: float, ambient: float, label: String}
var zones: Array[Dictionary] = []
## Each: {a: int, b: int, rate: float}
var flows: Array[Dictionary] = []
## Each: {pos: Vector2, zone: int, launch: float, piston: int}
var heaters: Array[Dictionary] = []
## Each: {zone: int, base: Rect2, rise: float, rect: Rect2 (where the lid is now)}
var pistons: Array[Dictionary] = []
## Each: {rect: Rect2, zone: int, melt: float, melted: bool}
var ice: Array[Dictionary] = []
## Each: {piston: int, base: Rect2, notch, notches, cold, hot, count: int,
## armed: bool, rect: Rect2 (where the carriage is now)}
var ratchets: Array[Dictionary] = []
## Index of the heater Bob sits in, or -1.
var bob_heater := -1
## The knob this step: -1 (cooling) .. 1 (heating), 0 when idle. For the view.
var knob := 0.0
## 0..1 while Bob pulls down to leave a heater.
var exit_progress := 0.0
## Seconds left in which the session ignores the stick (see HOP_MUTE).
var mute_left := 0.0
## Counters the view and the sound read to notice events between frames.
var enter_serial := 0
var release_serial := 0
var melt_serial := 0
var click_serial := 0
var last_melt := -1

## Counts Warm up uses (the view puffs the zone).
var warm_serial := 0
var _push_force := 4.0
var _hold := 0.0
var _cooldown := -1
var _since_hop := 0.0


func _init() -> void:
	id = "thermo"


func configure(rules: Dictionary) -> void:
	_push_force = float(rules.get("push_force", 4.0))


## Build the runtime state from the level's world block. Called by the
## session after the stack is built, with Bob already placed.
func setup(world_def: Dictionary, _world: WorldGeometry, bob: Particle) -> void:
	zones.clear()
	for z in world_def.get("zones", []):
		zones.append({
			"rect": LevelData._rect(z.get("rect")),
			"temp": clampf(float(z.get("temp", 0.2)), 0.0, 1.0),
			"lift": float(z.get("lift", 0.0)),
			"leak": maxf(0.0, float(z.get("leak", 0.0))),
			"ambient": clampf(float(z.get("ambient", 0.2)), 0.0, 1.0),
			"label": str(z.get("label", "")),
			"warming": 0.0,
		})
	flows.clear()
	for f in world_def.get("flows", []):
		flows.append({"a": int(f.get("a", 0)), "b": int(f.get("b", 0)), "rate": maxf(0.0, float(f.get("rate", 0.2)))})
	pistons.clear()
	for p in world_def.get("pistons", []):
		var base := LevelData._rect(p.get("rect"))
		pistons.append({"zone": int(p.get("zone", 0)), "base": base, "rise": float(p.get("rise", 2.0)), "rect": base})
	ice.clear()
	for c in world_def.get("ice", []):
		ice.append({"rect": LevelData._rect(c.get("rect")), "zone": int(c.get("zone", 0)),
			"melt": float(c.get("melt", 0.7)), "melted": false})
	heaters.clear()
	for h in world_def.get("heaters", []):
		heaters.append({"pos": LevelData._vec(h.get("position")), "zone": int(h.get("zone", 0)),
			"launch": float(h.get("launch", 3.0)), "piston": int(h.get("piston", -1))})
	_place_pistons()
	ratchets.clear()
	for c in world_def.get("ratchets", []):
		var base := LevelData._rect(c.get("rect"))
		var r := {"piston": int(c.get("piston", 0)), "base": base, "notch": float(c.get("notch", 1.0)),
			"notches": int(c.get("notches", 3)), "cold": float(c.get("cold", 0.3)), "hot": float(c.get("hot", 0.7)),
			"count": 0, "armed": false, "rect": base}
		ratchets.append(r)
	_turn_ratchets()
	bob_heater = -1
	_cooldown = -1
	_hold = 0.0
	knob = 0.0
	exit_progress = 0.0
	mute_left = 0.0
	if world_def.get("bob", {}).has("heater"):
		_seat(bob, int(world_def.bob.heater))


func is_holding_bob() -> bool:
	return bob_heater >= 0


func zone_at(point: Vector2) -> int:
	for i in zones.size():
		if (zones[i].rect as Rect2).has_point(point):
			return i
	return -1


## The Warm up ability: the zone Bob is in gets `step` warmer (at most
## hot), spread over a moment (WARM_RATE per second, so a lid rises
## instead of jumping past Bob). Returns whether there was a zone that
## could get warmer.
func warm_zone_at(point: Vector2, step: float) -> bool:
	var z := zone_at(point)
	if z < 0 or float(zones[z].temp) + float(zones[z].get("warming", 0.0)) >= 0.99:
		return false
	zones[z].warming = minf(1.0 - float(zones[z].temp), float(zones[z].get("warming", 0.0)) + step)
	warm_serial += 1
	return true


## Sum of all zone temperatures (heat in the level), for the tests.
func total_heat() -> float:
	var sum := 0.0
	for z in zones:
		sum += float(z.temp)
	return sum


func accumulate_forces(kernel: SimKernel, _dt: float) -> void:
	if bob_heater >= 0:
		return
	for p in kernel.particles:
		var i := zone_at(p.position)
		if i >= 0:
			p.apply_force(Vector2(0.0, float(zones[i].lift) * float(zones[i].temp) * p.mass))


func resolve_constraints(kernel: SimKernel, dt: float) -> void:
	var bob := kernel.find_particle("bob")
	var push := bob.thrust / _push_force if _push_force > 0.0 else Vector2.ZERO
	mute_left = maxf(0.0, mute_left - dt)
	_since_hop += dt
	knob = 0.0
	if bob_heater >= 0:
		_steer(bob, push, dt)
	_update_heat(dt)
	_place_pistons()
	_turn_ratchets()
	if bob_heater >= 0:
		bob.position = _heater_pos(bob_heater)
		return
	for p in pistons:
		MechanicsModule._collide_rect(bob, p.rect, 0.0)
	for r in ratchets:
		MechanicsModule._collide_rect(bob, r.rect, 0.0)
	for c in ice:
		if not c.melted:
			MechanicsModule._collide_rect(bob, c.rect, 0.2)
	_maybe_seat(bob)


## Bob is seated: sideways works the knob, pulling down leaves.
func _steer(bob: Particle, push: Vector2, dt: float) -> void:
	bob.velocity = Vector2.ZERO
	bob.acceleration = Vector2.ZERO
	if push.length() < KNOB_DEADZONE:
		_hold = 0.0
	elif push.y <= -EXIT_PUSH * push.length() and absf(push.y) > absf(push.x):
		_hold += dt
		if _hold >= EXIT_HOLD - 1e-6:
			bob.velocity = Vector2(0.0, float(heaters[bob_heater].launch))
			_cooldown = bob_heater
			bob_heater = -1
			_hold = 0.0
			mute_left = HOP_MUTE
			_since_hop = 0.0
			release_serial += 1
	elif absf(push.x) > absf(push.y):
		_hold = 0.0
		knob = clampf(push.x, -1.0, 1.0)
		var z: Dictionary = zones[heaters[bob_heater].zone]
		z.temp = clampf(float(z.temp) + knob * HEAT_RATE * dt, 0.0, 1.0)
	else:
		_hold = 0.0
	exit_progress = clampf(_hold / EXIT_HOLD, 0.0, 1.0)


func _update_heat(dt: float) -> void:
	for f in flows:
		var a: Dictionary = zones[f.a]
		var b: Dictionary = zones[f.b]
		var q := float(f.rate) * (float(a.temp) - float(b.temp)) * dt
		a.temp = float(a.temp) - q
		b.temp = float(b.temp) + q
	for z in zones:
		var gift := minf(float(z.get("warming", 0.0)), WARM_RATE * dt)
		if gift > 0.0:
			z.temp = float(z.temp) + gift
			z.warming = float(z.warming) - gift
		if float(z.leak) > 0.0:
			z.temp = float(z.temp) + float(z.leak) * (float(z.ambient) - float(z.temp)) * dt
		z.temp = clampf(float(z.temp), 0.0, 1.0)
	for i in ice.size():
		var c: Dictionary = ice[i]
		if not c.melted and float(zones[c.zone].temp) >= float(c.melt) - 1e-6:
			c.melted = true
			last_melt = i
			melt_serial += 1


func _place_pistons() -> void:
	for p in pistons:
		var r: Rect2 = p.base
		r.position.y += float(p.rise) * float(zones[p.zone].temp)
		p.rect = r


## Heat pushes the carriage up through one stroke; the pawl keeps every
## finished notch. Cooling back to `cold` arms the next stroke.
func _turn_ratchets() -> void:
	for r in ratchets:
		var temp := float(zones[pistons[r.piston].zone].temp)
		var count := int(r.count)
		var stroke := 0.0
		if count >= int(r.notches):
			r.armed = false
		elif not r.armed:
			r.armed = temp <= float(r.cold) + 1e-6
		if r.armed:
			stroke = clampf((temp - float(r.cold)) / maxf(1e-3, float(r.hot) - float(r.cold)), 0.0, 1.0)
			if stroke >= 1.0 - 1e-6:
				r.count = count + 1
				r.armed = false
				stroke = 0.0
				click_serial += 1
		var at: Rect2 = r.base
		at.position.y += (float(r.count) + stroke) * float(r.notch)
		r.rect = at


## How far the piston's gas is through the current stroke (0..1) for the view.
func ratchet_stroke(i: int) -> float:
	var r: Dictionary = ratchets[i]
	return (r.rect.position.y - r.base.position.y) / float(r.notch) - float(r.count)


func _heater_pos(i: int) -> Vector2:
	var h: Dictionary = heaters[i]
	if h.piston >= 0 and h.piston < pistons.size():
		var lid: Rect2 = pistons[h.piston].rect
		return Vector2(lid.get_center().x + (h.pos.x - (pistons[h.piston].base as Rect2).get_center().x),
			lid.end.y + (h.pos.y - (pistons[h.piston].base as Rect2).end.y))
	return h.pos


func heater_pos(i: int) -> Vector2:
	return _heater_pos(i)


func _maybe_seat(bob: Particle) -> void:
	var back := _cooldown >= 0 and _since_hop >= RECAPTURE_TIME - 1e-6 \
		and absf(bob.position.x - _heater_pos(_cooldown).x) < RECAPTURE_SIDEWAYS
	if _cooldown >= 0 and (back or bob.position.distance_to(_heater_pos(_cooldown)) > RECAPTURE_DISTANCE):
		_cooldown = -1
	for i in heaters.size():
		if i != _cooldown and bob.position.distance_to(_heater_pos(i)) < CAPTURE_RADIUS:
			_seat(bob, i)
			return


func _seat(bob: Particle, i: int) -> void:
	bob_heater = i
	bob.position = _heater_pos(i)
	bob.velocity = Vector2.ZERO
	enter_serial += 1
