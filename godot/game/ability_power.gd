class_name AbilityPower
extends RefCounted
## What each ability does when the button fires (docs/design/abilities.md),
## and whether it would do anything right now (the button glows then).
## Costs are physics, not mana: juice, nuclei, pebbles.

## Speed an alpha kick adds (m/s): a jump without juice.
const ALPHA_KICK := 4.0
## Mass of a thrown pebble (kg); Bob (1 kg) recoils by m * THROW_SPEED / M
## and gets lighter, so the third throw kicks hardest (1.1, 1.3, 1.6 m/s).
const PEBBLE_MASS := 0.15
## Juice per use (s of pushing) of the juice abilities.
const JUICE := {"hum": 0.4, "glow": 0.5, "warm": 0.5}
## How far the hum carries (m).
const HUM_RADIUS := 6.0
## How much warmer one Warm up makes Bob's zone (temperature 0..1).
const WARM_STEP := 0.3


## Fire `id` for the session. Returns whether it did anything.
static func fire(s: LevelSession, id: String) -> bool:
	if not can_pay(s, id):
		return false
	var done := true
	match id:
		"brake":
			done = _brake(s)
		"flip":
			done = _flip(s)
		"alpha":
			s.bob.velocity += s.aim * ALPHA_KICK
		"pebble":
			_pebble(s)
		"hum":
			done = s.waves() != null and s.waves().hum(s.bob.position, HUM_RADIUS) > 0
		"glow":
			done = s.optics() != null and s.optics().glow(s.bob.position)
		"warm":
			done = s.thermo() != null and s.thermo().warm_zone_at(s.bob.position, WARM_STEP)
		_:
			done = false
	if done and JUICE.has(id) and s.level.has_limited_fuel():
		s.fuel_left = maxf(0.0, s.fuel_left - float(JUICE[id]))
	return done


## Whether firing now would do something worth doing (the button glows).
static func ready(s: LevelSession, id: String) -> bool:
	if not can_pay(s, id):
		return false
	var yes := false
	match id:
		"brake":
			yes = s.bob.velocity.length() > 1.0
		"flip":
			yes = s.em() != null and s.em().bob_charge != 0
		"alpha", "pebble":
			yes = true
		"hum":
			yes = s.waves() != null and s.waves().hum(s.bob.position, HUM_RADIUS, true) > 0
		"glow":
			yes = s.optics() != null and s.optics().sleeping_near(s.bob.position) >= 0
		"warm":
			var heat := s.thermo()
			var z := heat.zone_at(s.bob.position) if heat != null else -1
			yes = z >= 0 and float(heat.zones[z].temp) < 0.99
	return yes


static func can_pay(s: LevelSession, id: String) -> bool:
	return not JUICE.has(id) or not s.level.has_limited_fuel() or s.fuel_left >= float(JUICE[id]) - 1e-6


static func _flip(s: LevelSession) -> bool:
	var charge := s.em()
	if charge == null or charge.bob_charge == 0:
		return false
	charge.bob_charge = -charge.bob_charge
	charge.charge_serial += 1
	return true


## Throw one pebble along the aim; Bob recoils and gets lighter. In
## momentum levels the pebble is a real puck (it presses plates).
static func _pebble(s: LevelSession) -> void:
	var mom := s.momentum()
	if mom != null:
		mom.throw_pebble(-s.aim, PEBBLE_MASS)
	else:
		s.bob.mass -= PEBBLE_MASS
		s.bob.velocity -= s.aim * PEBBLE_MASS * MomentumModule.THROW_SPEED / s.bob.mass


## Stop Bob. Taking away speed v costs v / push_force seconds of juice,
## exactly what pushing against him would cost; with too little juice he
## only slows down.
static func _brake(s: LevelSession) -> bool:
	var v := s.bob.velocity.length()
	if v < 1e-3 or s.in_lamp():
		return false
	var dv := v
	if s.level.has_limited_fuel():
		dv = minf(v, s.fuel_left * s.level.push_force)
		if dv <= 1e-6:
			return false
		s.fuel_left = maxf(0.0, s.fuel_left - dv / s.level.push_force)
	s.bob.velocity -= s.bob.velocity / v * dv
	return true
