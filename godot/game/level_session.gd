class_name LevelSession
extends RefCounted
## A level being played: kernel + Bob + objectives, with no rendering and no
## input devices. The level screen feeds it a push vector each frame; the
## tests feed it a recorded solution. Both get identical physics.

enum State { PLAYING, WON, LOST }

const DT := SimKernel.FIXED_DT
const MAX_FRAME_DELTA := 0.25

var level: LevelData
var kernel: SimKernel
var bob: Particle
var state := State.PLAYING
## "hazard" when state is LOST (time never loses, see LevelData.par_time).
var fail_reason := ""
var fuel_left := INF
var elapsed := 0.0
## Whether Bob has been pushed at all this attempt (used for hints).
var has_pushed := false
## Abilities Bob may fire here. Starts as everything the level allows (the
## tests and the stored solutions); the level screen narrows it to the ones
## the player has unlocked.
var abilities := PackedStringArray()
## Counts uses, for the view and the sound.
var ability_serial := 0
## Uses left this attempt (-1 = as often as the cost allows).
var ability_uses_left := -1

var _push := Vector2.ZERO
var _accumulator := 0.0


func _init(p_level: LevelData) -> void:
	level = p_level
	abilities = level.abilities.duplicate()
	reset()


func reset() -> void:
	kernel = SimKernel.new(level.build_world())
	kernel.rules = DomainRegistry.build_stack(level.modules, {"push_force": level.push_force})
	bob = kernel.add_particle(Particle.new("bob", level.bob_start, level.bob_velocity, level.bob_mass))
	var wave := waves()
	if wave != null:
		wave.setup(level.world_def, kernel.world, bob)
	var light := optics()
	if light != null:
		light.setup(level.world_def, kernel.world, bob)
	var mom := momentum()
	if mom != null:
		mom.setup(level.world_def, kernel, bob)
	var heat := thermo()
	if heat != null:
		heat.setup(level.world_def, kernel.world, bob)
	var charge := em()
	if charge != null:
		charge.setup(level.world_def, kernel.world, bob)
	var nuc := nuclear()
	if nuc != null:
		nuc.setup(level.world_def, kernel.world, bob)
	var particles := gas()
	if particles != null:
		particles.setup(level.world_def, kernel.world, bob)
	var spin := rotation()
	if spin != null:
		spin.setup(level.world_def, kernel.world, bob)
	var rel := _rel()
	if rel != null:
		rel.setup(level.world_def, kernel.world, bob)
	state = State.PLAYING
	fail_reason = ""
	fuel_left = level.fuel if level.has_limited_fuel() else INF
	if mom != null and mom.throws_pebbles():
		fuel_left = mom.pebbles_left
	elapsed = 0.0
	has_pushed = false
	ability_uses_left = int(Abilities.ALL[active_ability()].uses) if active_ability() != "" else -1
	_push = Vector2.ZERO
	_accumulator = 0.0


## The oscillation layer, or null in levels without one.
func waves() -> WaveModule:
	return kernel.rules.get_module("wave") as WaveModule


## The light layer, or null in levels without one.
func optics() -> OpticsModule:
	return kernel.rules.get_module("optics") as OpticsModule


## The collisions layer (chapter 8), or null in levels without one.
func momentum() -> MomentumModule:
	return kernel.rules.get_module("momentum") as MomentumModule


## The heat layer (chapter 9), or null in levels without one.
func thermo() -> ThermoModule:
	return kernel.rules.get_module("thermo") as ThermoModule


## The electricity and magnetism layer (chapters 5 and 6), or null.
func em() -> EMModule:
	return kernel.rules.get_module("em") as EMModule


## The rotation layer (chapter "Bob Gets a Size"), or null.
func rotation() -> RotationModule:
	return kernel.rules.get_module("rotation") as RotationModule


## The gas particle layer (chapter 9, part 2), or null.
func gas() -> GasModule:
	return kernel.rules.get_module("gas") as GasModule


## The Speed Limit layer (relativity), or null.
func _rel() -> RelativityModule:
	return kernel.rules.get_module("relativity") as RelativityModule


## The radioactivity layer (chapter 7), or null.
func nuclear() -> NuclearModule:
	return kernel.rules.get_module("nuclear") as NuclearModule


## Bob carries pebbles: the stick throws them instead of pushing.
func throws_pebbles() -> bool:
	var mom := momentum()
	return mom != null and mom.throws_pebbles()


## Bob sits in a lamp (the stick aims the beam) or a stove (the stick
## works the knob): either way it costs no juice.
func in_lamp() -> bool:
	var light := optics()
	if light != null and light.is_holding_bob():
		return true
	var heat := thermo()
	if heat != null and heat.is_holding_bob():
		return true
	var spin := rotation()
	if spin != null and spin.is_holding_bob():
		return true
	var particles := gas()
	return particles != null and particles.is_holding_bob()


## Desired push, length <= 1. In 1D levels the vertical part is dropped.
func set_push(v: Vector2) -> void:
	_push = v.limit_length(1.0)
	if level.dimensions == 1:
		_push.y = 0.0


func current_push() -> Vector2:
	var light := optics()
	if light != null and light.mute_left > 0.0:
		return Vector2.ZERO
	var heat := thermo()
	if heat != null and heat.mute_left > 0.0 and _push.y < 0.0:
		return Vector2.ZERO  # the thumb is still pulling down from the hop
	var particles := gas()
	if particles != null and particles.mute_left > 0.0 and _push.y < 0.0:
		return Vector2.ZERO
	var spin := rotation()
	if spin != null and spin.mute_left > 0.0:
		return Vector2.ZERO
	if momentum() != null and not throws_pebbles() and _push.length() < MomentumModule.AIM_ZONE:
		return Vector2.ZERO  # a light touch only aims the cue line
	return _push if fuel_left > 0.0 or in_lamp() else Vector2.ZERO


## The ability the button fires, or "".
func active_ability() -> String:
	return abilities[0] if not abilities.is_empty() else ""


## Fire the active ability. Returns whether it did anything.
func use_ability() -> bool:
	if state != State.PLAYING or ability_uses_left == 0:
		return false
	var done := false
	match active_ability():
		"brake":
			done = _brake()
		"flip":
			var charge := em()
			if charge != null and charge.bob_charge != 0:
				charge.bob_charge = -charge.bob_charge
				charge.charge_serial += 1
				done = true
	if done:
		ability_serial += 1
		if ability_uses_left > 0:
			ability_uses_left -= 1
	return done


## Stop Bob. Taking away speed v costs v / push_force seconds of juice,
## exactly what pushing against him would cost; with too little juice he
## only slows down.
func _brake() -> bool:
	var v := bob.velocity.length()
	if v < 1e-3 or in_lamp():
		return false
	var dv := v
	if level.has_limited_fuel():
		dv = minf(v, fuel_left * level.push_force)
		if dv <= 1e-6:
			return false
		fuel_left = maxf(0.0, fuel_left - dv / level.push_force)
	bob.velocity -= bob.velocity / v * dv
	return true


func fuel_fraction() -> float:
	if throws_pebbles():
		return float(momentum().pebbles_left) / momentum().pebbles_total
	if not level.has_limited_fuel() or level.fuel <= 0.0:
		return 1.0
	return clampf(fuel_left / level.fuel, 0.0, 1.0)


## Advance by a real frame delta; runs as many fixed steps as fit.
## Returns the number of steps taken.
func advance(delta: float) -> int:
	_accumulator += minf(delta, MAX_FRAME_DELTA)
	var steps := 0
	while _accumulator >= DT and state == State.PLAYING:
		_step()
		_accumulator -= DT
		steps += 1
	return steps


## Replay a solution ({push, duration} segments), then coast for up to
## `coast_seconds` until the level ends. Returns the final state.
func run_solution(segments: Array, coast_seconds := 60.0) -> State:
	for seg in segments:
		if seg.has("ability"):
			use_ability()
		var p: Array = seg.get("push", [0, 0])
		set_push(Vector2(float(p[0]), float(p[1])))
		var n := int(round(float(seg.get("duration", 0.0)) / DT))
		for i in n:
			if state != State.PLAYING:
				return state
			_step()
	set_push(Vector2.ZERO)
	var n_coast := int(coast_seconds / DT)
	for i in n_coast:
		if state != State.PLAYING:
			break
		_step()
	return state


func _step() -> void:
	var push := current_push()
	var smash := em().smash if em() != null else null
	if smash != null and smash.holds_bob():
		smash.stick = _push  # the launcher reads the raw stick, juice or not
		push = Vector2.ZERO
	bob.thrust = push * level.push_force
	var mom := momentum()
	if mom != null and mom.throws_pebbles():
		bob.thrust = Vector2.ZERO
		mom.stick = push
	elif push != Vector2.ZERO and level.has_limited_fuel() and not in_lamp():
		fuel_left = maxf(0.0, fuel_left - push.length() * DT)
	if push != Vector2.ZERO:
		has_pushed = true
	var particles := gas()
	if particles != null:
		particles.can_open = fuel_left > 0.0 or not level.has_limited_fuel()
	kernel.step(DT)
	if particles != null and particles.gate_open and level.has_limited_fuel():
		fuel_left = maxf(0.0, fuel_left - float(particles.seat.cost) * DT)
	if mom != null and mom.throws_pebbles():
		fuel_left = mom.pebbles_left
	elapsed += DT
	_evaluate()


func _evaluate() -> void:
	var w := kernel.world
	var nuc := nuclear()
	var rel := _rel()
	if w.in_hazard(bob.position) or (nuc != null and nuc.hit) or (rel != null and rel.hit):
		_lose("hazard")
		return
	if rel != null and rel.melted:
		_lose("melted")
		return
	var smash := em().smash if em() != null else null
	if smash != null and smash.failed:
		_lose("missed")
		return
	if smash != null and smash.won:
		state = State.WON
		return
	if w.goal.has_point(bob.position):
		if smash != null and not smash.catchers_done():
			smash.park(bob)  # he waits at his flag for the other track
			return
		if w.goal_max_speed < 0.0 or bob.velocity.length() <= w.goal_max_speed:
			state = State.WON
			bob.thrust = Vector2.ZERO
			return


func _lose(reason: String) -> void:
	state = State.LOST
	fail_reason = reason
	bob.thrust = Vector2.ZERO


## The clock the par star counts: Bob's own time once he knows relativity
## (Tom, 2026-12-18), the world clock before.
func par_clock() -> float:
	var rel := _rel()
	return rel.tau if rel != null else elapsed


## Won within the level's par time: the bonus clock star.
func beat_par() -> bool:
	return level.par_time > 0.0 and par_clock() <= level.par_time
